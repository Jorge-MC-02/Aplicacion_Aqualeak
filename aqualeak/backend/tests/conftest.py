import os
import tempfile

# Configuración de pruebas ANTES de importar la app
_db = os.path.join(tempfile.mkdtemp(), "test.db")
os.environ["DATABASE_URL"] = f"sqlite:///{_db}"
os.environ["JWT_SECRET"] = "secreto-de-pruebas-" + "x" * 40
os.environ["ADMIN_EMAIL"] = "admin@aqualeak.com"
os.environ["ADMIN_PASSWORD"] = "Admin12345"
os.environ["POLL_SECONDS"] = "0"
os.environ["TB_API_KEY"] = "fake"
os.environ["WEB_DIR"] = "no_existe"

import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.services import thingsboard as tb

TB_ID = "11111111-2222-3333-4444-555555555555"


@pytest.fixture(scope="session")
def client():
    with TestClient(app) as c:
        yield c


@pytest.fixture()
def fake_tb(monkeypatch):
    state = {"estado": "NORMAL", "sent": []}

    def get_latest(_id):
        return {"flujo_entrada": 4.0, "flujo_salida": 4.0, "diferencia": 0.0,
                "presion_bar": 2.0, "fuga": state["estado"] == "FUGA",
                "estado": state["estado"], "valvula_principal": True,
                "valvula_emergencia": False, "ts": 1}

    def send_rpc(_id, method, value):
        state["sent"].append((method, value))

    monkeypatch.setattr(tb, "get_latest", get_latest)
    monkeypatch.setattr(tb, "send_rpc", send_rpc)
    return state


def make_user(client, name, email, password="Clave12345"):
    r = client.post("/api/auth/register", json={"name": name, "email": email, "password": password})
    assert r.status_code == 201, r.text
    return login(client, email, password)


def login(client, email, password="Clave12345"):
    r = client.post("/api/auth/login", json={"email": email, "password": password})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


@pytest.fixture(scope="session")
def admin(client):
    return login(client, "admin@aqualeak.com", "Admin12345")
