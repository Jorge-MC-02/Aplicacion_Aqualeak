"""Configuración leída de variables de entorno (nada sensible va en el código)."""
import os
import secrets


def _bool(v: str | None, default=False) -> bool:
    if v is None:
        return default
    return v.strip().lower() in ("1", "true", "yes", "si")


class Settings:
    # Base de datos: SQLite en local, PostgreSQL en producción (Render)
    DATABASE_URL: str = os.getenv("DATABASE_URL", "sqlite:///./aqualeak.db")

    # JWT
    JWT_SECRET: str = os.getenv("JWT_SECRET") or secrets.token_urlsafe(48)
    JWT_ALGORITHM: str = "HS256"
    JWT_EXPIRE_MINUTES: int = int(os.getenv("JWT_EXPIRE_MINUTES", "60"))

    # Primer administrador (se crea al arrancar si no existe)
    ADMIN_EMAIL: str | None = os.getenv("ADMIN_EMAIL")
    ADMIN_PASSWORD: str | None = os.getenv("ADMIN_PASSWORD")
    ADMIN_NAME: str = os.getenv("ADMIN_NAME", "Administrador")

    # ThingsBoard (la API key vive solo en el servidor, nunca en el frontend)
    TB_BASE_URL: str = os.getenv("TB_BASE_URL", "https://thingsboard.cloud")
    TB_API_KEY: str | None = os.getenv("TB_API_KEY")
    # Alternativa si tu ThingsBoard no acepta API keys: usuario y contraseña (tienen prioridad)
    TB_USERNAME: str | None = os.getenv("TB_USERNAME")
    TB_PASSWORD: str | None = os.getenv("TB_PASSWORD")

    # CORS: orígenes permitidos separados por coma ("*" solo para desarrollo)
    CORS_ORIGINS: list[str] = [
        o.strip() for o in os.getenv("CORS_ORIGINS", "*").split(",") if o.strip()
    ]

    # Carpeta del frontend Flutter compilado (si existe, el backend lo sirve)
    WEB_DIR: str = os.getenv("WEB_DIR", "web_build")


settings = Settings()
