import time

import jwt
import pytest
from sqlalchemy import select

from app import models, security
from app.config import settings
from app.database import SessionLocal
from .conftest import TB_ID, login, make_user

# ---------------- seguridad y sesiones ----------------

def test_password_is_hashed_not_plain(client):
    make_user(client, "Ana Torres", "ana@test.com")
    with SessionLocal() as db:
        u = db.scalar(select(models.User).where(models.User.email == "ana@test.com"))
        assert u.password_hash != "Clave12345"
        assert u.password_hash.startswith("$2")          # bcrypt
        assert security.verify_password("Clave12345", u.password_hash)


@pytest.mark.parametrize("payload", [
    {"name": "A", "email": "x@test.com", "password": "Clave12345"},          # nombre corto
    {"name": "Nombre", "email": "no-es-correo", "password": "Clave12345"},   # correo inválido
    {"name": "Nombre", "email": "x@test.com", "password": "corta1"},         # < 8
    {"name": "Nombre", "email": "x@test.com", "password": "sololetras"},     # sin números
])
def test_register_validation(client, payload):
    assert client.post("/api/auth/register", json=payload).status_code == 422


def test_duplicate_email_and_wrong_login(client):
    make_user(client, "Beto Ruiz", "beto@test.com")
    r = client.post("/api/auth/register",
                    json={"name": "Beto 2", "email": "BETO@test.com", "password": "Clave12345"})
    assert r.status_code == 409
    bad = client.post("/api/auth/login", json={"email": "beto@test.com", "password": "mala12345"})
    assert bad.status_code == 401
    ghost = client.post("/api/auth/login", json={"email": "nadie@test.com", "password": "Clave12345"})
    assert ghost.status_code == 401 and ghost.json() == bad.json()   # no revela si existe


def test_public_register_never_creates_admin(client):
    r = client.post("/api/auth/register", json={"name": "Hack Er", "email": "hack@test.com",
                                                 "password": "Clave12345", "role": "admin"})
    assert r.status_code == 201 and r.json()["role"] == "user"


def test_no_token_and_garbage_token(client):
    assert client.get("/api/devices").status_code == 401
    assert client.get("/api/devices", headers={"Authorization": "Bearer abc"}).status_code == 401


def test_token_expires(client):
    h = make_user(client, "Caro Vega", "caro@test.com")
    uid = client.get("/api/auth/me", headers=h).json()["id"]
    old = jwt.encode({"sub": str(uid), "role": "user", "jti": "zzz",
                      "exp": int(time.time()) - 10}, settings.JWT_SECRET, algorithm="HS256")
    r = client.get("/api/auth/me", headers={"Authorization": f"Bearer {old}"})
    assert r.status_code == 401 and "expir" in r.json()["detail"].lower()


def test_logout_revokes_token(client):
    h = make_user(client, "Dani Paz", "dani@test.com")
    assert client.get("/api/auth/me", headers=h).status_code == 200
    assert client.post("/api/auth/logout", headers=h).status_code == 204
    assert client.get("/api/auth/me", headers=h).status_code == 401


def test_forged_token_with_other_secret_rejected(client):
    forged = jwt.encode({"sub": "1", "role": "admin", "jti": "f", "exp": int(time.time()) + 600},
                        "otro-secreto-" + "y" * 40, algorithm="HS256")
    assert client.get("/api/admin/users",
                      headers={"Authorization": f"Bearer {forged}"}).status_code == 401

# ---------------- roles y permisos (en el servidor) ----------------

def test_normal_user_blocked_from_admin_routes(client):
    h = make_user(client, "Eli Soto", "eli@test.com")
    for method, url in [("get", "/api/admin/users"), ("get", "/api/admin/stats"),
                        ("post", "/api/admin/users"), ("patch", "/api/admin/users/1"),
                        ("delete", "/api/admin/users/1")]:
        r = getattr(client, method)(url, headers=h, **({"json": {}} if method in ("post", "patch") else {}))
        assert r.status_code == 403, (method, url, r.status_code)


def test_admin_can_list_users_and_stats(client, admin):
    users = client.get("/api/admin/users", headers=admin).json()
    assert any(u["email"] == "admin@aqualeak.com" and u["role"] == "admin" for u in users)
    assert "devices" in client.get("/api/admin/stats", headers=admin).json()


def test_users_cannot_see_each_others_devices(client, admin):
    a = make_user(client, "Fer Luna", "fer@test.com")
    b = make_user(client, "Gil Mora", "gil@test.com")
    d = client.post("/api/devices", headers=a, json={"name": "Casa Fer"}).json()
    assert client.get(f"/api/devices/{d['id']}", headers=b).status_code == 404
    assert client.patch(f"/api/devices/{d['id']}", headers=b, json={"name": "robado"}).status_code == 404
    assert client.delete(f"/api/devices/{d['id']}", headers=b).status_code == 404
    assert d["id"] not in [x["id"] for x in client.get("/api/devices", headers=b).json()]
    assert d["id"] in [x["id"] for x in client.get("/api/devices", headers=admin).json()]


def test_only_admin_can_assign_owner_and_change_roles(client, admin):
    h = make_user(client, "Hugo Ibarra", "hugo@test.com")
    me = client.get("/api/auth/me", headers=h).json()
    other = make_user(client, "Iris Mena", "iris@test.com")
    other_id = client.get("/api/auth/me", headers=other).json()["id"]
    r = client.post("/api/devices", headers=h, json={"name": "Ajeno", "owner_id": other_id})
    assert r.status_code == 403
    r = client.post("/api/devices", headers=admin, json={"name": "Asignado", "owner_id": other_id})
    assert r.status_code == 201 and r.json()["owner_id"] == other_id
    # promover a admin: solo admin
    assert client.patch(f"/api/admin/users/{me['id']}", headers=h, json={"role": "admin"}).status_code == 403
    r = client.patch(f"/api/admin/users/{me['id']}", headers=admin, json={"role": "admin"})
    assert r.status_code == 200 and r.json()["role"] == "admin"
    # el token viejo conserva acceso real según la BD: ahora sí es admin
    assert client.get("/api/admin/users", headers=h).status_code == 200


def test_cannot_remove_last_admin_or_self(client, admin):
    me = client.get("/api/auth/me", headers=admin).json()
    # dejar al admin inicial como único administrador activo
    for u in client.get("/api/admin/users", headers=admin).json():
        if u["role"] == "admin" and u["id"] != me["id"]:
            assert client.patch(f"/api/admin/users/{u['id']}", headers=admin,
                                json={"role": "user"}).status_code == 200
    r = client.patch(f"/api/admin/users/{me['id']}", headers=admin, json={"role": "user"})
    assert r.status_code == 400 and "administrador" in r.json()["detail"]
    r = client.patch(f"/api/admin/users/{me['id']}", headers=admin, json={"is_active": False})
    assert r.status_code == 400
    assert client.delete(f"/api/admin/users/{me['id']}", headers=admin).status_code == 400


def test_deactivated_user_cannot_login_or_use_token(client, admin):
    h = make_user(client, "Jaz Rey", "jaz@test.com")
    uid = client.get("/api/auth/me", headers=h).json()["id"]
    assert client.patch(f"/api/admin/users/{uid}", headers=admin, json={"is_active": False}).status_code == 200
    assert client.get("/api/auth/me", headers=h).status_code == 401
    assert client.post("/api/auth/login", json={"email": "jaz@test.com", "password": "Clave12345"}).status_code == 401

# ---------------- CRUD y validación ----------------

def test_device_crud_and_validation(client):
    h = make_user(client, "Kari Sol", "kari@test.com")
    assert client.post("/api/devices", headers=h, json={"name": "x"}).status_code == 422
    assert client.post("/api/devices", headers=h, json={"name": "Casa", "tb_device_id": "no-uuid"}).status_code == 422
    d = client.post("/api/devices", headers=h, json={"name": "  Casa   Kari ", "location": "Patio",
                                                     "tb_device_id": TB_ID}).json()
    assert d["name"] == "Casa Kari"                                   # se limpia el texto
    assert client.post("/api/devices", headers=h, json={"name": "Casa Kari"}).status_code == 409
    u = client.patch(f"/api/devices/{d['id']}", headers=h, json={"location": "Cocina"})
    assert u.status_code == 200 and u.json()["location"] == "Cocina"
    assert client.delete(f"/api/devices/{d['id']}", headers=h).status_code == 204
    assert client.get(f"/api/devices/{d['id']}", headers=h).status_code == 404


def test_event_crud_validation_and_auto_event_protection(client, admin):
    h = make_user(client, "Lalo Cruz", "lalo@test.com")
    d = client.post("/api/devices", headers=h, json={"name": "Taller"}).json()
    assert client.post("/api/events", headers=h, json={"device_id": d["id"], "title": "ab"}).status_code == 422
    assert client.post("/api/events", headers=h, json={"device_id": d["id"], "title": "Nota válida",
                                                       "kind": "inventado"}).status_code == 422
    assert client.post("/api/events", headers=h, json={"device_id": 99999, "title": "Nota válida"}).status_code == 404
    e = client.post("/api/events", headers=h, json={"device_id": d["id"], "title": "Revisé la llave",
                                                    "severity": "warning"})
    assert e.status_code == 201
    eid = e.json()["id"]
    assert client.patch(f"/api/events/{eid}", headers=h, json={"title": "Revisé la llave de paso"}).status_code == 200
    assert len(client.get(f"/api/events?device_id={d['id']}", headers=h).json()) == 1
    assert client.delete(f"/api/events/{eid}", headers=h).status_code == 204
    assert client.get(f"/api/events/{eid}", headers=h).status_code == 404


def test_telemetry_registers_leak_event_with_duration(client, fake_tb):
    h = make_user(client, "Meli Ortiz", "meli@test.com")
    d = client.post("/api/devices", headers=h, json={"name": "Linea 1", "tb_device_id": TB_ID}).json()
    url = f"/api/devices/{d['id']}/telemetry"
    assert client.get(url, headers=h).json()["estado"] == "NORMAL"
    fake_tb["estado"] = "FUGA"
    assert client.get(url, headers=h).json()["fuga"] is True
    client.get(url, headers=h)                                         # repetir no duplica
    fake_tb["estado"] = "NORMAL"
    client.get(url, headers=h)
    evs = [e for e in client.get(f"/api/events?device_id={d['id']}", headers=h).json() if e["kind"] == "fuga"]
    assert len(evs) == 1
    assert evs[0]["source"] == "auto" and evs[0]["ended_at"] is not None and evs[0]["duration_s"] >= 0
    # un usuario normal no puede borrar el evento automático
    assert client.delete(f"/api/events/{evs[0]['id']}", headers=h).status_code == 403


def test_commands_validated_logged_and_authorized(client, fake_tb, admin):
    h = make_user(client, "Nico Gil", "nico@test.com")
    o = make_user(client, "Olga Paz", "olga@test.com")
    d = client.post("/api/devices", headers=h, json={"name": "Valvulas", "tb_device_id": TB_ID}).json()
    url = f"/api/devices/{d['id']}/commands"
    assert client.post(url, headers=h, json={"method": "formatearTodo"}).status_code == 422
    assert client.post(url, headers=o, json={"method": "setValvulaPrincipal", "value": False}).status_code == 404
    r = client.post(url, headers=h, json={"method": "setValvulaPrincipal", "value": False})
    assert r.status_code == 201 and r.json()["success"] is True
    assert fake_tb["sent"] == [("setValvulaPrincipal", False)]
    assert len(client.get(url, headers=h).json()) == 1


def test_thingsboard_failure_returns_502(client, monkeypatch):
    h = make_user(client, "Pepe Lara", "pepe@test.com")
    d = client.post("/api/devices", headers=h, json={"name": "Caido", "tb_device_id": TB_ID}).json()

    def boom(*a, **k):
        raise tb_mod.ThingsBoardError("sin conexión")
    from app.services import thingsboard as tb_mod
    monkeypatch.setattr(tb_mod, "get_latest", boom)
    assert client.get(f"/api/devices/{d['id']}/telemetry", headers=h).status_code == 502


def test_health(client):
    assert client.get("/api/health").json() == {"status": "ok"}
