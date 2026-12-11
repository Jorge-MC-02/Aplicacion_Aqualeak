# Compila la versión web y la copia al backend (ejecutar en la carpeta aqualeak).
flutter pub get
flutter build web --release -t lib/main_web.dart
if (Test-Path backend\web_build) { Remove-Item backend\web_build -Recurse -Force }
Copy-Item build\web backend\web_build -Recurse
Write-Host "Listo: backend\web_build contiene la página compilada."
