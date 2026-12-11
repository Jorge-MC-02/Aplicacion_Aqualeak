"""CRUD de dispositivos + telemetría y control de válvulas."""
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from .. import models, schemas
from ..database import get_db
from ..deps import get_current_user, get_device_or_404, is_admin
from ..services import thingsboard as tb

router = APIRouter(prefix="/api/devices", tags=["devices"])


def device_out(d: models.Device) -> schemas.DeviceOut:
    return schemas.DeviceOut(
        id=d.id, name=d.name, location=d.location, tb_device_id=d.tb_device_id,
        owner_id=d.owner_id, owner_name=d.owner.name if d.owner else None,
        last_state=d.last_state, created_at=d.created_at)


@router.get("", response_model=list[schemas.DeviceOut])
def list_devices(user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    q = select(models.Device).order_by(models.Device.id)
    if not is_admin(user):
        q = q.where(models.Device.owner_id == user.id)
    return [device_out(d) for d in db.scalars(q).all()]


def _check_unique(db, owner_id, name, exclude_id=None):
    q = select(models.Device).where(models.Device.owner_id == owner_id,
                                    models.Device.name == name)
    other = db.scalar(q)
    if other and other.id != exclude_id:
        raise HTTPException(status.HTTP_409_CONFLICT, "Ya tienes un dispositivo con ese nombre")


@router.post("", response_model=schemas.DeviceOut, status_code=201)
def create_device(data: schemas.DeviceIn, user: models.User = Depends(get_current_user),
                  db: Session = Depends(get_db)):
    owner_id = user.id
    if data.owner_id is not None and data.owner_id != user.id:
        if not is_admin(user):
            raise HTTPException(403, "Solo un administrador puede asignar otro propietario")
        if not db.get(models.User, data.owner_id):
            raise HTTPException(422, "El propietario indicado no existe")
        owner_id = data.owner_id
    _check_unique(db, owner_id, data.name)
    d = models.Device(name=data.name, location=data.location,
                      tb_device_id=data.tb_device_id, owner_id=owner_id)
    db.add(d)
    db.commit()
    db.refresh(d)
    return device_out(d)


@router.get("/{device_id}", response_model=schemas.DeviceOut)
def get_device(device_id: int, user: models.User = Depends(get_current_user),
               db: Session = Depends(get_db)):
    return device_out(get_device_or_404(db, device_id, user))


@router.patch("/{device_id}", response_model=schemas.DeviceOut)
def update_device(device_id: int, data: schemas.DeviceUpdate,
                  user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    d = get_device_or_404(db, device_id, user)
    if data.owner_id is not None and data.owner_id != d.owner_id:
        if not is_admin(user):
            raise HTTPException(403, "Solo un administrador puede cambiar el propietario")
        if not db.get(models.User, data.owner_id):
            raise HTTPException(422, "El propietario indicado no existe")
        d.owner_id = data.owner_id
    if data.name is not None:
        d.name = " ".join(data.name.split())
    _check_unique(db, d.owner_id, d.name, exclude_id=d.id)
    if data.location is not None:
        d.location = " ".join(data.location.split()) or None
    if data.tb_device_id is not None:
        d.tb_device_id = data.tb_device_id
    db.commit()
    db.refresh(d)
    return device_out(d)


@router.delete("/{device_id}", status_code=204)
def delete_device(device_id: int, user: models.User = Depends(get_current_user),
                  db: Session = Depends(get_db)):
    d = get_device_or_404(db, device_id, user)
    db.delete(d)   # borra también su bitácora y comandos (cascade)
    db.commit()


# ---------- telemetría y control ----------
def sync_state(db: Session, dev: models.Device, estado: str) -> None:
    """Registra automáticamente en la bitácora los cambios de estado del sistema."""
    if estado == "DESCONOCIDO" or estado == dev.last_state:
        return
    now = datetime.now(timezone.utc)
    prev = dev.last_state
    # cerrar el evento abierto si el sistema vuelve a operar
    if dev.open_event_id and estado in ("NORMAL", "MANUAL"):
        ev = db.get(models.LeakEvent, dev.open_event_id)
        if ev and ev.ended_at is None:
            ev.ended_at = now
            started = ev.started_at if ev.started_at.tzinfo else ev.started_at.replace(tzinfo=timezone.utc)
            ev.duration_s = max(0.0, (now - started).total_seconds())
        dev.open_event_id = None
    if estado == "FUGA":
        ev = models.LeakEvent(device_id=dev.id, kind="fuga", severity="critical", source="auto",
                              title="Fuga detectada",
                              description="Principal cerrada y emergencia abierta automáticamente.")
    elif estado == "EMERGENCIA_MANUAL":
        ev = models.LeakEvent(device_id=dev.id, kind="emergencia", severity="warning", source="auto",
                              title="Emergencia manual activada")
    elif prev is not None:
        ev = models.LeakEvent(device_id=dev.id, kind="valvula", severity="info", source="auto",
                              title=f"Sistema en estado {estado}")
    else:
        ev = None
    if ev:
        db.add(ev)
        db.flush()
        if estado in ("FUGA", "EMERGENCIA_MANUAL"):
            dev.open_event_id = ev.id
    dev.last_state = estado
    db.commit()


@router.get("/{device_id}/telemetry")
def telemetry(device_id: int, user: models.User = Depends(get_current_user),
              db: Session = Depends(get_db)):
    d = get_device_or_404(db, device_id, user)
    if not d.tb_device_id:
        raise HTTPException(409, "El dispositivo no tiene ID de ThingsBoard configurado")
    try:
        data = tb.get_latest(d.tb_device_id)
    except tb.ThingsBoardError as e:
        raise HTTPException(502, str(e))
    sync_state(db, d, data["estado"])
    return data


@router.post("/{device_id}/commands", response_model=schemas.CommandOut, status_code=201)
def send_command(device_id: int, data: schemas.CommandIn,
                 user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    d = get_device_or_404(db, device_id, user)
    if not d.tb_device_id:
        raise HTTPException(409, "El dispositivo no tiene ID de ThingsBoard configurado")
    cmd = models.ValveCommand(device_id=d.id, user_id=user.id,
                              method=data.method, value=data.value, success=False)
    try:
        tb.send_rpc(d.tb_device_id, data.method, data.value)
        cmd.success = True
    except tb.ThingsBoardError as e:
        db.add(cmd)
        db.commit()
        raise HTTPException(502, str(e))
    db.add(cmd)
    db.add(models.LeakEvent(
        device_id=d.id, kind="emergencia" if data.method == "emergenciaManual" else "valvula",
        severity="warning" if data.method == "emergenciaManual" else "info", source="auto",
        title=f"Comando enviado: {data.method} = {str(data.value).lower()}",
        description=f"Enviado por {user.name}", created_by=user.id))
    db.commit()
    db.refresh(cmd)
    return cmd


@router.get("/{device_id}/commands", response_model=list[schemas.CommandOut])
def list_commands(device_id: int, user: models.User = Depends(get_current_user),
                  db: Session = Depends(get_db)):
    d = get_device_or_404(db, device_id, user)
    q = (select(models.ValveCommand).where(models.ValveCommand.device_id == d.id)
         .order_by(models.ValveCommand.id.desc()).limit(50))
    return db.scalars(q).all()
