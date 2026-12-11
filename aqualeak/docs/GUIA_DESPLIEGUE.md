# AquaLeak Web: guía de uso y despliegue

Estructura (dentro de la carpeta del proyecto `aqualeak/`):

```
aqualeak/
├─ lib/main_web.dart, lib/web/      <- frontend web (Flutter). La app móvil (lib/main.dart) no cambia.
├─ backend/                         <- API FastAPI + base de datos + login
├─ render.yaml                      <- configuración de despliegue en Render
├─ build_web.ps1, run_local.ps1     <- scripts de Windows
└─ docs/                            <- diagrama ER, esta guía y el mapa contra la rúbrica
```

## 1. Probar en tu computadora

1. `cd backend` y `python -m venv .venv`, luego `.\.venv\Scripts\pip install -r requirements.txt`.
2. Copia `.env.example` a `.env` y llénalo (`ADMIN_EMAIL`, `ADMIN_PASSWORD`, `TB_API_KEY`, `JWT_SECRET`).
3. Arranca: `.\run_local.ps1` (o `uvicorn app.main:app --reload --port 8000`).
   La documentación interactiva de la API queda en http://localhost:8000/docs
4. Frontend en modo desarrollo (otra terminal, carpeta `aqualeak`):
   `flutter run -d chrome -t lib/main_web.dart --dart-define=API_URL=http://localhost:8000`
5. Entra con el administrador de tu `.env`, crea un dispositivo y pega el **UUID** del dispositivo de ThingsBoard.

Pruebas automáticas del backend: `cd backend && python -m pytest -q` (23 pruebas).

## 2. Compilar la página

En la carpeta `aqualeak`: `.\build_web.ps1`
Compila Flutter Web y copia el resultado a `backend/web_build/`. El backend sirve la página y la API desde la misma dirección, así que no hay problemas de CORS.

## 3. Publicar en Render (paso a paso)

1. **No subas la carpeta completa del proyecto**: la app móvil original puede traer credenciales de ThingsBoard dentro del código. Crea una carpeta de despliegue limpia con solo `backend/`, `render.yaml`, `docs/` y el código de la web (`lib/main_web.dart` y `lib/web/`), y sube esa a GitHub. Verifica con `git ls-files` que no aparezca `backend/.env` ni archivos `.db`, y que `backend/web_build/` **sí** se suba.
2. En https://render.com crea una cuenta y elige **New → Blueprint**, conecta tu repositorio. Render lee `render.yaml` y crea el servicio web y la base PostgreSQL.
3. Cuando lo pida, llena las variables secretas:
   - `ADMIN_EMAIL` y `ADMIN_PASSWORD`: tu cuenta de administrador inicial.
   - `TB_API_KEY`: la API key de ThingsBoard (genera una nueva en ThingsBoard → tu cuenta → API keys; la anterior estuvo dentro de la app móvil).
4. Espera a que termine el despliegue y abre la URL pública (`https://aqualeak-xxxx.onrender.com`).
5. Inicia sesión como administrador, crea el dispositivo con su UUID de ThingsBoard y prueba.

Notas del plan gratuito (revisa las condiciones vigentes en Render):
- El servicio se "duerme" tras un rato sin uso y la primera visita tarda en despertar. Ábrela antes de exponer.
- La base PostgreSQL gratuita tiene un tiempo de vida limitado. Si no defines `DATABASE_URL`, el servidor usa SQLite, pero esos datos se pierden en cada despliegue.

## 4. Roles y permisos

| Acción | Usuario | Administrador |
|---|---|---|
| Registrarse, iniciar y cerrar sesión | Sí | Sí |
| Ver, crear, editar y borrar **sus** dispositivos y notas | Sí | Sí (de todos) |
| Controlar válvulas de **sus** dispositivos | Sí | Sí (de todos) |
| Editar o borrar eventos automáticos | No | Sí |
| Panel de administración (usuarios, roles, estadísticas) | No (403) | Sí |
| Asignar un dispositivo a otro usuario | No | Sí |

El registro público siempre crea usuarios normales. Los administradores solo los crea o promueve otro administrador (o el `ADMIN_EMAIL` inicial).
Los permisos se validan en el servidor: aunque se escriba la URL a mano, la API responde 401/403/404.

## 5. Seguridad implementada

- Contraseñas con **bcrypt** (nunca en texto plano ni en el código).
- **JWT** firmado que caduca (60 min por defecto) y se **revoca al cerrar sesión**.
- Secretos (`JWT_SECRET`, `TB_API_KEY`, contraseña del admin, URL de la BD) solo en variables de entorno.
- La API key de ThingsBoard vive en el servidor: el navegador nunca la ve.
- Validación en servidor (Pydantic) además de las validaciones visuales del formulario.

Límites conocidos (decláralos si preguntan): no hay límite de intentos de login ni verificación de correo, y el token se guarda en el almacenamiento del navegador. Para producción real habría que añadir ambas cosas.

## 6. Bitácora automática

El servidor consulta ThingsBoard cada 20 s (`POLL_SECONDS`) y, cuando el estado cambia a FUGA o EMERGENCIA_MANUAL, registra el evento y su duración al volver a NORMAL. En el plan gratuito de Render, si el servicio está dormido no sondea; los eventos se registran mientras esté despierto o alguien tenga el panel abierto.
