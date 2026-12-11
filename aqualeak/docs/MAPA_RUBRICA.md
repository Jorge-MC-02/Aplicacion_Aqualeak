# Mapa contra la rúbrica de Tecnologías Web (TEB-2603)

| # | Criterio (pts) | Qué se entrega | Dónde verlo |
|---|---|---|---|
| 1 | BD con ER, llaves y relaciones (15) | 6 tablas con PK/FK, restricciones únicas y diagrama ER | `backend/app/models.py`, `docs/diagrama_ER.png` |
| 2 | Frontend responsivo con validaciones (15) | Flutter Web: barra lateral en PC, menú en celular, formularios con validadores | `lib/web/shell.dart`, `lib/web/validators.dart` |
| 3 | Backend y CRUD con validación (20) | API REST por capas (modelos, esquemas, routers, servicios); CRUD de dispositivos, eventos y usuarios | `backend/app/routers/`, `schemas.py` |
| 4 | Usuarios, roles y permisos (15) | Registro/login, roles `admin`/`user`, permisos en el servidor (401/403/404) | `backend/app/deps.py`, `tests/test_api.py` |
| 5 | Panel de administrador (10) | Usuarios, roles, activar/desactivar, contraseña, resumen; el admin gestiona todos los dispositivos y eventos | `lib/web/admin_page.dart`, `routers/users.py` |
| 6 | Seguridad y sesiones (10) | bcrypt, JWT con caducidad y revocación, secretos en variables de entorno | `backend/app/security.py`, `config.py` |
| 7 | Despliegue remoto (15) | `render.yaml` y guía; frontend, backend y BD en un servidor público | `render.yaml`, `docs/GUIA_DESPLIEGUE.md` |

## Estado real (qué está comprobado y qué falta)

- **Comprobado:** backend con 23 pruebas automáticas (hash, validación, caducidad y revocación de JWT, permisos por rol, CRUD, registro automático de fugas, errores de ThingsBoard).
- **Sin compilar todavía:** el frontend Flutter se escribió sin poder ejecutar `flutter` en el entorno de trabajo. Ejecuta `flutter analyze` y `flutter run -d chrome -t lib/main_web.dart` y corrige lo que marque.
- **Falta hacer (te toca a ti):** compilar la web, subir a GitHub, publicar en Render y probar con tu dispositivo real. Sin la URL pública, el criterio 7 vale 0 (queda en localhost).
- **Para la demostración:** captura pantallas del login, panel, bitácora y administración, y pasa por el flujo: registro → usuario normal intenta entrar a /admin (bloqueado) → admin cambia rol.
