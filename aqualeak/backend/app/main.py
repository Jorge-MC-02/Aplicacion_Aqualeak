"""AquaLeak Web: API REST (FastAPI) + frontend Flutter Web compilado."""
import asyncio
import logging
import os
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles
from sqlalchemy import select

from . import models
from .config import settings
from .database import Base, SessionLocal, engine
from .routers import auth, devices, events, users
from .security import hash_password
from .services import thingsboard as tb

log = logging.getLogger("aqualeak")


def seed():
    Base.metadata.create_all(engine)
    with SessionLocal() as db:
        for name in ("admin", "user"):
            if not db.scalar(select(models.Role).where(models.Role.name == name)):
                db.add(models.Role(name=name))
        db.commit()
        if settings.ADMIN_EMAIL and settings.ADMIN_PASSWORD:
            email = settings.ADMIN_EMAIL.lower()
            if not db.scalar(select(models.User).where(models.User.email == email)):
                role = db.scalar(select(models.Role).where(models.Role.name == "admin"))
                db.add(models.User(name=settings.ADMIN_NAME, email=email,
                                   password_hash=hash_password(settings.ADMIN_PASSWORD),
                                   role_id=role.id))
                db.commit()
                log.info("Administrador inicial creado: %s", email)


def _poll_once():
    """Lee ThingsBoard y registra cambios de estado aunque nadie tenga la página abierta."""
    with SessionLocal() as db:
        for d in db.scalars(select(models.Device).where(models.Device.tb_device_id.is_not(None))):
            try:
                devices.sync_state(db, d, tb.get_latest(d.tb_device_id)["estado"])
            except Exception as e:  # noqa: BLE001
                log.warning("Sondeo fallido para %s: %s", d.name, e)


async def _poller(seconds: int):
    while True:
        await asyncio.sleep(seconds)
        if settings.TB_API_KEY:
            await asyncio.to_thread(_poll_once)


@asynccontextmanager
async def lifespan(app: FastAPI):
    seed()
    seconds = int(os.getenv("POLL_SECONDS", "20"))
    task = asyncio.create_task(_poller(seconds)) if seconds > 0 else None
    yield
    if task:
        task.cancel()


app = FastAPI(title="AquaLeak API", version="1.0.0", lifespan=lifespan)
app.add_middleware(CORSMiddleware, allow_origins=settings.CORS_ORIGINS,
                   allow_methods=["*"], allow_headers=["*"])

for r in (auth.router, users.router, devices.router, events.router):
    app.include_router(r)


@app.get("/api/health", tags=["meta"])
def health():
    return {"status": "ok"}


@app.exception_handler(Exception)
async def unhandled(_: Request, exc: Exception):
    log.exception("Error no controlado")
    return JSONResponse({"detail": "Error interno del servidor"}, status_code=500)


# ---- frontend Flutter Web (si fue compilado y copiado a web_build/) ----
_web = settings.WEB_DIR
if os.path.isdir(_web):
    if os.path.isdir(os.path.join(_web, "assets")):
        app.mount("/assets", StaticFiles(directory=os.path.join(_web, "assets")), name="assets")

    @app.get("/{path:path}", include_in_schema=False)
    def spa(path: str):
        if path.startswith("api/"):
            return JSONResponse({"detail": "No encontrado"}, status_code=404)
        full = os.path.realpath(os.path.join(_web, path))
        if path and full.startswith(os.path.realpath(_web)) and os.path.isfile(full):
            return FileResponse(full)
        return FileResponse(os.path.join(_web, "index.html"))
