# Evidencias — SmartPantry

Esta carpeta contiene resultados generados por comandos ejecutados, no valores
inventados. La auditoría White Box está en `../docs/WHITE_BOX_AUDIT.md`; las
ejecuciones recientes de las Prácticas 13/14 y la rúbrica están resumidas en
`07_rubrica/validacion_final.md`.

## Ficha del entorno evaluado

- Aplicación: SmartPantry, Flutter `1.0.0+1`
- Flutter: `3.47.9` stable
- Dart: `3.13.7`
- Equipo/SO: Windows x64, Windows 11 (build 26200)
- Dispositivo web disponible: Chrome `157.0.8103.40`
- Base/servicio de pruebas: Firebase Auth Emulator y Firestore Emulator
- Proyecto de emulador: `demo-smartpantry`
- Firestore Emulator: puerto `8083`; Auth Emulator: puerto `9099`
- Fecha de primera ejecución: 2026-11-11. Las ampliaciones más recientes se
  registran en los archivos `practice11_*_latest.txt` (timestamp del emulador
  en UTC cuando está disponible).
- Servidor Firebase remoto/Hosting: no se midió en esta evidencia
- Tipo de conexión: no aplica a pruebas locales; completar para mediciones reales
- Estado histórico P11: el proyecto todavía no estaba versionado. La versión
  actual se publicó en `ZoeCVtSchool/recepies_app`, rama `main`, commit
  `cdd7999`; el workflow de Actions terminó exitosamente (run 2).
- Huella SHA-256 de archivos evaluados: `01_estatico/source_fingerprint.txt`

## Índice

- `01_estatico/`: `flutter analyze`, `dart pub outdated`, `dart fix --dry-run`
  y auditoría npm.
- `02_movil/`: pruebas históricas White Box y de interfaz; LCOV de la Práctica
  11; `practice11_flutter_run_latest.txt` registra el análisis y 25 pruebas de
  aquella ejecución (19 de lógica, 6 de widgets).
  `flutter_tests_latest.txt` es una evidencia histórica de una ejecución
  anterior; `flutter_build_web_latest.txt` registra el build web.
- `03_api/`: no hay API REST propia; se documenta como no aplicable.
- `04_db/`: Firestore rules test usa Auth/Firestore emulados. La ejecución más
  reciente fue 17 aprobadas / 0 fallidas; `practice11_rules_run_latest.txt`
  contiene la salida y tres mediciones de lectura al emulador local. Las
  mediciones de consulta remota siguen pendientes.
- `05_red/`: pendiente de medir ICMP y Hosting desde una conexión registrada.
- `06_carga/`: pendiente de elegir URL/endpoint propio de prueba y autorización.
- `07_rubrica/`: resultados actuales de análisis, pruebas Flutter/PWA/Firebase,
  builds, run remoto de GitHub Actions y limitaciones de verificación física.

No usar `demo-smartpantry` como proyecto de producción ni enviar cargas a
servicios ajenos. Registra dispositivo, sistema operativo, servidor, conexión y
fecha junto a cada ejecución nueva.
