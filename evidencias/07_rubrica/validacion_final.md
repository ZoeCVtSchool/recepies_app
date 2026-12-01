# Evidencia local de validación — SmartPantry

## Entorno

- Sistema: Windows x64
- Flutter: 3.47.9 stable
- Dart: 3.13.7
- Node.js: 20.20.0
- Validación ejecutada localmente; no corresponde a un run de GitHub Actions.

## Resultados

| Comando / comprobación | Resultado | Tiempo reportado |
|---|---|---:|
| `flutter analyze lib test` | Sin problemas | 71.9 s |
| `flutter test --coverage` | 30 aprobadas, 0 fallidas | 8 s del runner |
| `flutter test test/white_box_logic_test.dart --branch-coverage` | 22 aprobadas; 47/47 líneas ejecutables registradas en `coverage/lcov.info` | Aprobada |
| `npm run test:pwa` | 3 aprobadas, 0 fallidas | 1.95 s |
| `npm run test:rules` | 17 aprobadas, 0 fallidas | 12.52 s reportados por TAP |
| Tres lecturas al Firestore Emulator | 27.53, 33.42 y 20.26 ms; media 27.07 ms | Loopback local |
| `flutter build web --release` | Completada | 116.7 s |
| `flutter build apk --debug` | APK generado correctamente | 456.2 s |

El build Android mostró una advertencia de compatibilidad futura del Kotlin
Gradle Plugin usado por Firebase Auth/Core; no impidió generar el APK. Las
respuestas `PERMISSION_DENIED` esperadas de las pruebas de reglas validan
rechazos de acceso, no son casos fallidos.

## Incidente de entorno

El primer intento de `npm run test:rules` no pudo iniciar Firestore porque el
puerto 8083 estaba ocupado. Se verificó que el PID correspondía al emulador
`demo-smartpantry` usando este proyecto y sus reglas; se detuvo ese PID
específico y se repitió el comando. El reintento terminó con 17/17 pruebas.
La salida fallida fue un conflicto de puerto previo a la ejecución de los casos,
no una prueba de software fallida.

## Alcance no verificado

- Las pruebas PWA validan el comportamiento offline del service worker en un
  entorno simulado. En localhost se observó el worker activo y los recursos de
  Flutter/CanvasKit en caché, pero no se registra aquí una comprobación completa
  de navegación offline en un dispositivo.
- El escáner y los permisos requieren comprobación física en el teléfono
  Android; compilar el APK no prueba el sensor.
- La instalación PWA en un dominio HTTPS publicado no se verificó.
- GitHub Actions está configurado en `.github/workflows/ci.yml`, pero no se
  ejecutó un push ni existe aquí evidencia de un run remoto. La carpeta del
  proyecto no está conectada a un repositorio Git independiente.
