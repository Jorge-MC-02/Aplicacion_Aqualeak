# Prueba local: API en http://localhost:8000 (sirve también la página si ya hiciste build_web.ps1)
cd backend
if (-not (Test-Path .venv)) { python -m venv .venv }
.\.venv\Scripts\pip install -r requirements.txt
if (-not (Test-Path .env)) { Copy-Item .env.example .env; Write-Host "Edita backend\.env y vuelve a ejecutar." ; exit }
Get-Content .env | ForEach-Object { if ($_ -match '^\s*([^#=]+)=(.*)$') { [Environment]::SetEnvironmentVariable($matches[1].Trim(), $matches[2].Trim()) } }
.\.venv\Scripts\uvicorn app.main:app --reload --port 8000
