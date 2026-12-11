"""Modelo de datos (ver docs/diagrama_ER.md).

roles 1──N users 1──N devices 1──N leak_events
                 │          └──N valve_commands
                 └──N valve_commands / leak_events (created_by)
revoked_tokens: JWT cerrados con logout
"""
from datetime import datetime, timezone

from sqlalchemy import (Boolean, DateTime, Float, ForeignKey, Integer, String,
                        Text, UniqueConstraint)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from .database import Base


def now():
    return datetime.now(timezone.utc)


class Role(Base):
    __tablename__ = "roles"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(20), unique=True)  # admin | user
    users: Mapped[list["User"]] = relationship(back_populates="role")


class User(Base):
    __tablename__ = "users"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(80))
    email: Mapped[str] = mapped_column(String(120), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(100))
    role_id: Mapped[int] = mapped_column(ForeignKey("roles.id"))
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

    role: Mapped[Role] = relationship(back_populates="users")
    devices: Mapped[list["Device"]] = relationship(back_populates="owner")


class Device(Base):
    __tablename__ = "devices"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(80))
    location: Mapped[str | None] = mapped_column(String(120), nullable=True)
    tb_device_id: Mapped[str | None] = mapped_column(String(60), nullable=True)
    owner_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    last_state: Mapped[str | None] = mapped_column(String(30), nullable=True)
    open_event_id: Mapped[int | None] = mapped_column(Integer, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

    owner: Mapped[User] = relationship(back_populates="devices")
    events: Mapped[list["LeakEvent"]] = relationship(
        back_populates="device", cascade="all, delete-orphan")
    commands: Mapped[list["ValveCommand"]] = relationship(
        back_populates="device", cascade="all, delete-orphan")
    __table_args__ = (UniqueConstraint("owner_id", "name", name="uq_device_owner_name"),)


class LeakEvent(Base):
    """Bitácora: fugas, cambios de válvula, emergencias y notas."""
    __tablename__ = "leak_events"
    id: Mapped[int] = mapped_column(primary_key=True)
    device_id: Mapped[int] = mapped_column(ForeignKey("devices.id"), index=True)
    kind: Mapped[str] = mapped_column(String(20))        # fuga|valvula|emergencia|nota
    title: Mapped[str] = mapped_column(String(120))
    description: Mapped[str | None] = mapped_column(Text, nullable=True)
    severity: Mapped[str] = mapped_column(String(10), default="info")  # info|warning|critical
    source: Mapped[str] = mapped_column(String(10), default="manual")  # manual|auto
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)
    ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    duration_s: Mapped[float | None] = mapped_column(Float, nullable=True)
    created_by: Mapped[int | None] = mapped_column(ForeignKey("users.id"), nullable=True)

    device: Mapped[Device] = relationship(back_populates="events")


class ValveCommand(Base):
    __tablename__ = "valve_commands"
    id: Mapped[int] = mapped_column(primary_key=True)
    device_id: Mapped[int] = mapped_column(ForeignKey("devices.id"), index=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"))
    method: Mapped[str] = mapped_column(String(40))
    value: Mapped[bool] = mapped_column(Boolean, default=True)
    success: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)

    device: Mapped[Device] = relationship(back_populates="commands")


class RevokedToken(Base):
    __tablename__ = "revoked_tokens"
    jti: Mapped[str] = mapped_column(String(64), primary_key=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
