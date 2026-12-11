"""Dependencias de autenticación y permisos (se aplican en el servidor)."""
from datetime import datetime, timezone

import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from . import models
from .database import get_db
from .security import decode_token

bearer = HTTPBearer(auto_error=False)


def get_token_payload(
    cred: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: Session = Depends(get_db),
) -> dict:
    if cred is None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "No autenticado",
                            headers={"WWW-Authenticate": "Bearer"})
    try:
        payload = decode_token(cred.credentials)
    except jwt.ExpiredSignatureError:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "La sesión expiró")
    except jwt.PyJWTError:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Token inválido")
    if db.get(models.RevokedToken, payload.get("jti")):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Sesión cerrada")
    return payload


def get_current_user(
    payload: dict = Depends(get_token_payload), db: Session = Depends(get_db)
) -> models.User:
    user = db.get(models.User, int(payload["sub"]))
    if user is None or not user.is_active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Usuario no disponible")
    return user


def require_admin(user: models.User = Depends(get_current_user)) -> models.User:
    if user.role.name != "admin":
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Se requiere rol de administrador")
    return user


def is_admin(user: models.User) -> bool:
    return user.role.name == "admin"


def get_device_or_404(db: Session, device_id: int, user: models.User) -> models.Device:
    """Devuelve el dispositivo solo si es del usuario (o si es admin)."""
    dev = db.get(models.Device, device_id)
    if dev is None or (not is_admin(user) and dev.owner_id != user.id):
        # mismo 404 para no revelar si existe
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Dispositivo no encontrado")
    return dev
