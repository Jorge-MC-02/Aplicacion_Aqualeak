"""Esquemas de entrada/salida. Aquí se valida todo antes de guardar."""
import re
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator

Kind = Literal["fuga", "valvula", "emergencia", "nota"]
Severity = Literal["info", "warning", "critical"]
RoleName = Literal["admin", "user"]
Method = Literal["setValvulaPrincipal", "setValvulaEmergencia",
                 "emergenciaManual", "modoAutomatico"]


def _clean(v: str) -> str:
    return re.sub(r"\s+", " ", v).strip()


class _Out(BaseModel):
    model_config = ConfigDict(from_attributes=True)


# ---------- auth / usuarios ----------
class RegisterIn(BaseModel):
    name: str = Field(min_length=2, max_length=80)
    email: EmailStr
    password: str = Field(min_length=8, max_length=72)

    @field_validator("name")
    @classmethod
    def name_ok(cls, v):
        return _clean(v)

    @field_validator("password")
    @classmethod
    def pwd_ok(cls, v):
        if not re.search(r"[A-Za-z]", v) or not re.search(r"\d", v):
            raise ValueError("La contraseña debe tener letras y números")
        return v


class LoginIn(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=72)


class UserOut(_Out):
    id: int
    name: str
    email: str
    role: str
    is_active: bool
    created_at: datetime


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_in: int
    user: UserOut


class AdminUserCreate(RegisterIn):
    role: RoleName = "user"


class AdminUserUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=80)
    role: RoleName | None = None
    is_active: bool | None = None
    password: str | None = Field(default=None, min_length=8, max_length=72)


# ---------- dispositivos ----------
class DeviceIn(BaseModel):
    name: str = Field(min_length=2, max_length=80)
    location: str | None = Field(default=None, max_length=120)
    tb_device_id: str | None = Field(
        default=None, pattern=r"^[0-9a-fA-F-]{36}$",
        description="UUID del dispositivo en ThingsBoard")
    owner_id: int | None = None   # solo lo puede fijar un admin

    @field_validator("name", "location")
    @classmethod
    def trim(cls, v):
        return _clean(v) if isinstance(v, str) else v


class DeviceUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=80)
    location: str | None = Field(default=None, max_length=120)
    tb_device_id: str | None = Field(default=None, pattern=r"^[0-9a-fA-F-]{36}$")
    owner_id: int | None = None


class DeviceOut(_Out):
    id: int
    name: str
    location: str | None
    tb_device_id: str | None
    owner_id: int
    owner_name: str | None = None
    last_state: str | None
    created_at: datetime


# ---------- bitácora ----------
class EventIn(BaseModel):
    device_id: int
    kind: Kind = "nota"
    title: str = Field(min_length=3, max_length=120)
    description: str | None = Field(default=None, max_length=1000)
    severity: Severity = "info"

    @field_validator("title")
    @classmethod
    def trim(cls, v):
        return _clean(v)


class EventUpdate(BaseModel):
    kind: Kind | None = None
    title: str | None = Field(default=None, min_length=3, max_length=120)
    description: str | None = Field(default=None, max_length=1000)
    severity: Severity | None = None


class EventOut(_Out):
    id: int
    device_id: int
    device_name: str | None = None
    kind: str
    title: str
    description: str | None
    severity: str
    source: str
    started_at: datetime
    ended_at: datetime | None
    duration_s: float | None


# ---------- comandos / telemetría ----------
class CommandIn(BaseModel):
    method: Method
    value: bool = True


class CommandOut(_Out):
    id: int
    device_id: int
    method: str
    value: bool
    success: bool
    created_at: datetime
