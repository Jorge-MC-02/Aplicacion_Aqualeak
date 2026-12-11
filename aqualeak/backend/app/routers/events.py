"""CRUD de la bitácora de eventos."""
from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from .. import models, schemas
from ..database import get_db
from ..deps import get_current_user, get_device_or_404, is_admin

router = APIRouter(prefix="/api/events", tags=["events"])


def event_out(e: models.LeakEvent) -> schemas.EventOut:
    return schemas.EventOut(
        id=e.id, device_id=e.device_id, device_name=e.device.name if e.device else None,
        kind=e.kind, title=e.title, description=e.description, severity=e.severity,
        source=e.source, started_at=e.started_at, ended_at=e.ended_at, duration_s=e.duration_s)


def _event_or_404(db: Session, event_id: int, user: models.User) -> models.LeakEvent:
    e = db.get(models.LeakEvent, event_id)
    if e is None or (not is_admin(user) and e.device.owner_id != user.id):
        raise HTTPException(404, "Evento no encontrado")
    return e


@router.get("", response_model=list[schemas.EventOut])
def list_events(
    device_id: int | None = None,
    kind: schemas.Kind | None = None,
    limit: int = Query(100, ge=1, le=500),
    offset: int = Query(0, ge=0),
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    q = select(models.LeakEvent).join(models.Device)
    if not is_admin(user):
        q = q.where(models.Device.owner_id == user.id)
    if device_id is not None:
        q = q.where(models.LeakEvent.device_id == device_id)
    if kind is not None:
        q = q.where(models.LeakEvent.kind == kind)
    q = q.order_by(models.LeakEvent.started_at.desc(), models.LeakEvent.id.desc())
    return [event_out(e) for e in db.scalars(q.limit(limit).offset(offset)).all()]


@router.post("", response_model=schemas.EventOut, status_code=201)
def create_event(data: schemas.EventIn, user: models.User = Depends(get_current_user),
                 db: Session = Depends(get_db)):
    d = get_device_or_404(db, data.device_id, user)
    e = models.LeakEvent(device_id=d.id, kind=data.kind, title=data.title,
                         description=data.description, severity=data.severity,
                         source="manual", created_by=user.id)
    db.add(e)
    db.commit()
    db.refresh(e)
    return event_out(e)


@router.get("/{event_id}", response_model=schemas.EventOut)
def get_event(event_id: int, user: models.User = Depends(get_current_user),
              db: Session = Depends(get_db)):
    return event_out(_event_or_404(db, event_id, user))


@router.patch("/{event_id}", response_model=schemas.EventOut)
def update_event(event_id: int, data: schemas.EventUpdate,
                 user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    e = _event_or_404(db, event_id, user)
    if e.source == "auto" and not is_admin(user):
        raise HTTPException(403, "Los eventos automáticos solo los edita un administrador")
    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(e, field, value)
    db.commit()
    db.refresh(e)
    return event_out(e)


@router.delete("/{event_id}", status_code=204)
def delete_event(event_id: int, user: models.User = Depends(get_current_user),
                 db: Session = Depends(get_db)):
    e = _event_or_404(db, event_id, user)
    if e.source == "auto" and not is_admin(user):
        raise HTTPException(403, "Los eventos automáticos solo los elimina un administrador")
    db.delete(e)
    db.commit()
