# Evidencia local de validación — SmartPantry

## Validación de cambios locales — 01-12-2026

Estos resultados corresponden a cambios locales posteriores al run remoto
`d760fce`; no se han publicado y no tienen aún una ejecución CI asociada.

| Comando / comprobación | Resultado | Tiempo reportado |
|---|---|---:|
| `flutter analyze lib test` | Sin problemas | 10.6 s |
| `flutter test` | 32 aprobadas, 0 fallidas | 5 s observados |
| `npm run test:pwa` | 4 aprobadas, 0 fallidas | 0.24 s TAP |
| `flutter build apk --debug` | APK generado correctamente | 67.0 s |
| `flutter build web --release --dart-define-from-file=firebase_config.json` | Build completado | 890.3 s |

La nueva prueba PWA comprueba que una primera navegación sin red y sin shell
almacenado responde con HTTP 503 y un mensaje explícito. La estudiante reportó
que la despensa quedó separada por cuenta en su teléfono; no se adjuntó una
captura ni se registró aquí una lectura física de cámara/permisos.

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

## GitHub Actions

- Repositorio: [ZoeCVtSchool/recepies_app](https://github.com/ZoeCVtSchool/recepies_app)
- Rama: `main`
- Commit validado: `cdd7999db84e1518c0d3cbe37e190e2428e95224`
- Resultado: [run 2, success](https://github.com/ZoeCVtSchool/recepies_app/actions/runs/46642146115)
- Tiempo observado del job: 8 min 4 s (12:02:02–12:10:06 UTC).
- Pasos aprobados: instalación de Flutter/Node, análisis Dart, pruebas Flutter,
  build Web, build APK Android, prueba del service worker y Firebase Emulator.

El run 1 falló en `Analyze Dart code`: `channel: stable` instaló Flutter 3.50.1,
que considera deprecado el import Material usado por esta app. Se fijó la acción
a Flutter 3.47.9, versión con la que el análisis local había pasado, y el run 2
terminó exitosamente.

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
- GitHub Actions pasó en el repositorio y commit listados arriba; la evidencia
  cubre esa revisión, no una prueba física del dispositivo.
