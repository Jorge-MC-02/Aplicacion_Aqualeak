"""Cliente de ThingsBoard. La API key solo existe aquí, en el servidor."""
import time

import httpx

from ..config import settings

KEYS = ["flujo_entrada_Lmin", "flujo_salida_Lmin", "diferencia_Lmin", "presion_bar",
        "fuga_detectada", "estado", "valvula_principal_abierta", "valvula_emergencia_abierta"]


class ThingsBoardError(Exception):
    pass


_jwt = {"token": None, "exp": 0.0}


def _login() -> str:
    """Entra con usuario/contraseña de ThingsBoard y guarda el JWT unos minutos."""
    if _jwt["token"] and time.time() < _jwt["exp"]:
        return _jwt["token"]
    try:
        r = httpx.post(f"{settings.TB_BASE_URL}/api/auth/login",
                       json={"username": settings.TB_USERNAME, "password": settings.TB_PASSWORD},
                       timeout=10)
        r.raise_for_status()
    except httpx.HTTPError as e:
        raise ThingsBoardError(f"No se pudo iniciar sesión en ThingsBoard: {e}") from e
    _jwt["token"] = r.json()["token"]
    _jwt["exp"] = time.time() + 8 * 60  # el JWT de ThingsBoard dura ~2.5 h; renovamos antes
    return _jwt["token"]


def _headers() -> dict:
    if settings.TB_USERNAME and settings.TB_PASSWORD:
        return {"X-Authorization": f"Bearer {_login()}"}
    if settings.TB_API_KEY:
        return {"X-Authorization": f"ApiKey {settings.TB_API_KEY}"}
    raise ThingsBoardError("Falta TB_API_KEY (o TB_USERNAME y TB_PASSWORD) en el servidor")


def _num(v):
    try:
        return float(v)
    except (TypeError, ValueError):
        return None


def _bool(v):
    if isinstance(v, bool):
        return v
    return str(v).strip().lower() == "true"


def get_latest(tb_device_id: str) -> dict:
    url = (f"{settings.TB_BASE_URL}/api/plugins/telemetry/DEVICE/{tb_device_id}"
           f"/values/timeseries")
    try:
        r = httpx.get(url, params={"keys": ",".join(KEYS)}, headers=_headers(), timeout=10)
        r.raise_for_status()
    except httpx.HTTPError as e:
        raise ThingsBoardError(f"No se pudo leer ThingsBoard: {e}") from e
    raw = r.json()

    def last(k):
        arr = raw.get(k) or []
        return (arr[0]["value"], arr[0]["ts"]) if arr else (None, None)

    ts_list = [last(k)[1] for k in KEYS if last(k)[1]]
    return {
        "flujo_entrada": _num(last("flujo_entrada_Lmin")[0]),
        "flujo_salida": _num(last("flujo_salida_Lmin")[0]),
        "diferencia": _num(last("diferencia_Lmin")[0]),
        "presion_bar": _num(last("presion_bar")[0]),
        "fuga": _bool(last("fuga_detectada")[0]),
        "estado": last("estado")[0] or "DESCONOCIDO",
        "valvula_principal": _bool(last("valvula_principal_abierta")[0]),
        "valvula_emergencia": _bool(last("valvula_emergencia_abierta")[0]),
        "ts": max(ts_list) if ts_list else None,
    }


def send_rpc(tb_device_id: str, method: str, value: bool) -> None:
    url = f"{settings.TB_BASE_URL}/api/rpc/oneway/{tb_device_id}"
    try:
        r = httpx.post(url, json={"method": method, "params": value},
                       headers=_headers(), timeout=10)
        r.raise_for_status()
    except httpx.HTTPError as e:
        raise ThingsBoardError(f"No se pudo enviar el comando: {e}") from e
