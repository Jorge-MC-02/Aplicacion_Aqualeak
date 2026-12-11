"""Gestión de usuarios y roles: SOLO administradores."""
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from .. import models, schemas
from ..database import get_db
from ..deps import require_admin
from ..security import hash_password
from .auth import get_role, user_out

router = APIRouter(prefix="/api/admin", tags=["admin"], dependencies=[Depends(require_admin)])


def _admins_count(db: Session) -> int:
    return db.scalar(select(func.count()).select_from(models.User).join(models.Role)
                     .where(models.Role.name == "admin", models.User.is_active.is_(True)))


@router.get("/users", response_model=list[schemas.UserOut])
def list_users(db: Session = Depends(get_db)):
    users = db.scalars(select(models.User).order_by(models.User.id)).all()
    return [user_out(u) for u in users]


@router.post("/users", response_model=schemas.UserOut, status_code=201)
def create_user(data: schemas.AdminUserCreate, db: Session = Depends(get_db)):
    email = data.email.lower()
    if db.scalar(select(models.User).where(models.User.email == email)):
        raise HTTPException(status.HTTP_409_CONFLICT, "Ese correo ya está registrado")
    u = models.User(name=data.name, email=email, password_hash=hash_password(data.password),
                    role_id=get_role(db, data.role).id)
    db.add(u)
    db.commit()
    db.refresh(u)
    return user_out(u)


@router.patch("/users/{user_id}", response_model=schemas.UserOut)
def update_user(user_id: int, data: schemas.AdminUserUpdate,
                me: models.User = Depends(require_admin), db: Session = Depends(get_db)):
    u = db.get(models.User, user_id)
    if not u:
        raise HTTPException(404, "Usuario no encontrado")
    was_admin = u.role.name == "admin" and u.is_active
    new_role = data.role or u.role.name
    new_active = u.is_active if data.is_active is None else data.is_active
    # no dejar el sistema sin administradores
    if was_admin and not (new_role == "admin" and new_active) and _admins_count(db) <= 1:
        raise HTTPException(400, "Debe existir al menos un administrador activo")
    if data.name is not None:
        u.name = " ".join(data.name.split())
    if data.role is not None:
        u.role_id = get_role(db, data.role).id
    if data.is_active is not None:
        u.is_active = data.is_active
    if data.password:
        u.password_hash = hash_password(data.password)
    db.commit()
    db.refresh(u)
    return user_out(u)


@router.delete("/users/{user_id}", status_code=204)
def delete_user(user_id: int, me: models.User = Depends(require_admin),
                db: Session = Depends(get_db)):
    u = db.get(models.User, user_id)
    if not u:
        raise HTTPException(404, "Usuario no encontrado")
    if u.id == me.id:
        raise HTTPException(400, "No puedes eliminar tu propia cuenta")
    if u.devices:
        raise HTTPException(409, "El usuario tiene dispositivos; reasígnalos o elimínalos antes")
    if db.scalar(select(func.count()).select_from(models.ValveCommand)
                 .where(models.ValveCommand.user_id == u.id)):
        raise HTTPException(409, "El usuario tiene comandos en el historial; desactívalo en su lugar")
    db.query(models.LeakEvent).filter(models.LeakEvent.created_by == u.id).update(
        {"created_by": None})
    db.delete(u)
    db.commit()


@router.get("/stats")
def stats(db: Session = Depends(get_db)):
    def count(model, *where):
        return db.scalar(select(func.count()).select_from(model).where(*where))
    return {
        "users": count(models.User),
        "admins": _admins_count(db),
        "devices": count(models.Device),
        "events": count(models.LeakEvent),
        "leaks": count(models.LeakEvent, models.LeakEvent.kind == "fuga"),
        "commands": count(models.ValveCommand),
    }
