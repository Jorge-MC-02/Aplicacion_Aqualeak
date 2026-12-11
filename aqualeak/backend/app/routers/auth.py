from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from .. import models, schemas
from ..config import settings
from ..database import get_db
from ..deps import get_current_user, get_token_payload
from ..security import create_token, hash_password, verify_password

router = APIRouter(prefix="/api/auth", tags=["auth"])

# Hash de relleno para que el tiempo de respuesta no revele si el correo existe
_DUMMY = hash_password("relleno-no-valido-123")


def user_out(u: models.User) -> schemas.UserOut:
    return schemas.UserOut(id=u.id, name=u.name, email=u.email, role=u.role.name,
                           is_active=u.is_active, created_at=u.created_at)


def get_role(db: Session, name: str) -> models.Role:
    return db.scalar(select(models.Role).where(models.Role.name == name))


@router.post("/register", response_model=schemas.UserOut, status_code=201)
def register(data: schemas.RegisterIn, db: Session = Depends(get_db)):
    """Registro público: siempre crea usuarios con rol 'user'."""
    email = data.email.lower()
    if db.scalar(select(models.User).where(models.User.email == email)):
        raise HTTPException(status.HTTP_409_CONFLICT, "Ese correo ya está registrado")
    user = models.User(name=data.name, email=email,
                       password_hash=hash_password(data.password),
                       role_id=get_role(db, "user").id)
    db.add(user)
    db.commit()
    db.refresh(user)
    return user_out(user)


@router.post("/login", response_model=schemas.TokenOut)
def login(data: schemas.LoginIn, db: Session = Depends(get_db)):
    user = db.scalar(select(models.User).where(models.User.email == data.email.lower()))
    ok = verify_password(data.password, user.password_hash if user else _DUMMY)
    if not user or not ok or not user.is_active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Correo o contraseña incorrectos")
    token, expires = create_token(user.id, user.role.name)
    return schemas.TokenOut(access_token=token, expires_in=expires, user=user_out(user))


@router.post("/logout", status_code=204)
def logout(payload: dict = Depends(get_token_payload), db: Session = Depends(get_db)):
    """Revoca el token actual: deja de servir aunque no haya expirado."""
    db.merge(models.RevokedToken(
        jti=payload["jti"], expires_at=datetime.fromtimestamp(payload["exp"], timezone.utc)))
    # limpieza de tokens ya vencidos
    db.query(models.RevokedToken).filter(
        models.RevokedToken.expires_at < datetime.now(timezone.utc)).delete()
    db.commit()


@router.get("/me", response_model=schemas.UserOut)
def me(user: models.User = Depends(get_current_user)):
    return user_out(user)
