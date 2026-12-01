# SmartPantry

SmartPantry es una aplicación Flutter para web y móvil que permite administrar
alimentos, descubrir recetas, organizar compras y gestionar incidencias técnicas.
Incluye una matriz interactiva para la evaluación de caja negra de la Práctica 8.

## Interfaz actual

- **Inicio:** resumen de la despensa, alimentos próximos a caducar y sugerencias.
- **Despensa:** inicia vacía para cuentas nuevas; agregar y escanear guarda los
  alimentos localmente por cuenta (UID).
- **Escaneo de alimentos:** captura códigos de barras compatibles con la cámara
  Android; se solicita el nombre y se guarda el artículo localmente por cuenta.
- **Recetas:** ideas de platillos con tiempo, dificultad y coincidencia de ingredientes.
- **Compras:** lista interactiva para marcar productos y agregar pendientes.
- **Acceso:** inicio de sesión y registro mediante Firebase Authentication.
- **Soporte:** alta, consulta, edición y eliminación de reportes; búsqueda por
  ID/equipo/descripción; conversación local con emisor, hora, contador y selección
  de archivos; matrices de requisitos, sincronización y seguridad.
- **Evaluación de calidad:** 14 requisitos con entradas, restricciones, salidas,
  criterios medibles y limitaciones. Permite registrar resultados observados,
  evidencia de referencia, fecha de ejecución y copiar el informe.

## Alcance y configuración

Los reportes usan Firestore y se filtran por el UID autenticado. Los resultados
de la matriz de caja negra se guardan en almacenamiento local y son específicos
de la cuenta. Los mensajes y alimentos de la despensa también se guardan
localmente por UID, pero no se sincronizan ni se cifran por la app. Recetas y
compras permanecen como datos demostrativos en memoria. Los dispositivos de la
práctica se simulan en la conversación; el adjunto seleccionado se representa
por su nombre y no se carga ni se transfiere.

La PWA precarga su shell y recursos Flutter para una visita posterior sin red.
La carga inicial requiere conexión, y autenticación/Firestore continúan
requiriéndola. La cámara en web requiere HTTPS o localhost; el permiso y el
escaneo real deben verificarse en un dispositivo.

Para ejecutar la app web se necesita un proyecto Firebase con Authentication
(correo/contraseña) y Firestore habilitados. La configuración se entrega mediante
variables `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`,
`FIREBASE_MESSAGING_SENDER_ID` y `FIREBASE_WEB_APP_ID`; no se incluyen valores de
un proyecto real en el repositorio. Por ejemplo, crea un archivo local ignorado
por Git llamado `firebase_config.json` con esas claves y sus valores del proyecto.

```sh
flutter pub get
flutter run -d chrome --dart-define-from-file=firebase_config.json
flutter build web --dart-define-from-file=firebase_config.json
```

La interfaz actual ofrece acceso y registro con correo/contraseña; no incluye
un botón de Google. Sin configuración Firebase, la app muestra una pantalla de
configuración requerida. Las pruebas remotas y de permisos no se declaran
aprobadas sin ejecutarlas contra Firebase o el dispositivo correspondiente.

## Práctica 7 — matriz de pruebas funcionales

| ID | Entrada/acción | Criterio de aceptación |
|---|---|---|
| TC01 | Guardar ID, equipo, descripción y prioridad válidos | El reporte aparece al consultarlo. |
| TC02 | Guardar equipo o descripción vacíos | Se rechaza el formulario y se muestran errores. |
| TC03 | Crear dos veces el mismo ID | El registro existente no se sobrescribe. |
| TC04 | Cambiar prioridad de Media a Alta | La prioridad nueva permanece al consultar. |
| TC05 | Confirmar eliminación | El reporte deja de aparecer en la lista activa. |
| TC06 | Buscar REP999 | Se muestra un resultado vacío sin bloquear la app. |
| TC07 | Perder conexión durante una escritura | El error debe informarse al integrar el backend; no verificable en modo local. |
| TC08 | Cerrar y abrir la app | Los datos locales persisten; la persistencia en Firestore queda pendiente. |

## Práctica 8 — requisitos verificables de caja negra

La sección **Soporte → BD y caja negra** muestra los 14 requisitos clasificados:
cuatro de operaciones principales, cuatro validaciones, dos de persistencia y
consistencia, tres de navegación/permisos y uno de manejo de errores. Cada ficha
detalla entradas, restricciones, salidas esperadas, criterio medible y, cuando
aplica, una limitación de configuración.

Para registrar una prueba, selecciona **Registrar prueba**, elige Aprobada,
Fallida o No verificable y escribe la observación. Aprobada/Fallida exige una
referencia de evidencia (por ejemplo, nombre de captura, ID Firestore o log).
Los resultados se guardan en el navegador; **Copiar informe de resultados**
genera la matriz de texto para documentarla o adjuntarla a la entrega. No marques
como aprobada una prueba que no hayas ejecutado.

La práctica de base de datos usa reglas por propietario: las lecturas cruzadas
DB-03/DB-05 de la práctica 9 se esperan denegadas para cumplir la política de
seguridad de la práctica 10. Las pruebas entre dispositivos, desconexión,
persistencia remota y permisos reales requieren configurar Firebase y ejecutarse
con dos cuentas; no se consideran verificadas de antemano.

La auditoría White Box de la Práctica 11, su matriz y los pendientes de red/API
están documentados en [docs/WHITE_BOX_AUDIT.md](docs/WHITE_BOX_AUDIT.md). La
matriz A1–F2 de la rúbrica y sus pendientes de evidencia están en
[docs/RUBRICA_EVALUACION.md](docs/RUBRICA_EVALUACION.md). Los logs y reportes
reproducibles se guardan bajo [evidencias/](evidencias/).

La bitácora A2 con el historial verificable del repositorio está en
[docs/BITACORA_A2.md](docs/BITACORA_A2.md); la cronología real del resto del
cuatrimestre debe completarla la estudiante. Los wireframes y criterios B2 se
encuentran en [docs/DISENO_UX_SMARTPANTRY.md](docs/DISENO_UX_SMARTPANTRY.md) y
[docs/WIREFRAMES_SMARTPANTRY.svg](docs/WIREFRAMES_SMARTPANTRY.svg). El protocolo
para cámara, permisos, PWA HTTPS y recuperación física está en
[docs/VALIDACION_DISPOSITIVO_PWA.md](docs/VALIDACION_DISPOSITIVO_PWA.md).

## Ejecutar

```powershell
flutter pub get
flutter devices
flutter run -d <device-id> --dart-define-from-file=firebase_config.json
```

El último comando debe ejecutarse desde la raíz del proyecto y reconstruye la
app con Firebase configurado. No omitas `--dart-define-from-file`; sin él, la
aplicación muestra el aviso de configuración requerida. El archivo
`firebase_config.json` es local e ignorado por Git.

## Pruebas

```sh
flutter test
flutter test test/white_box_logic_test.dart --branch-coverage
npm run test:pwa
npm run test:rules
```

La suite Flutter verifica validaciones y el formulario de autenticación sin
acceder a Firebase; la suite de reglas usa Firebase Auth/Firestore Emulator.
Esto no sustituye pruebas de sincronización entre dos dispositivos ni mediciones
contra Firebase/Hosting desplegados. La auditoría técnica, el alcance de las
métricas y los hallazgos reproducibles están en
[docs/WHITE_BOX_AUDIT.md](docs/WHITE_BOX_AUDIT.md).

Los componentes, matriz AUT-01–AUT-08, resultados de ejecución local y alcance
del pipeline de las Prácticas 13 y 14 están en
[docs/PRACTICAS_13_14.md](docs/PRACTICAS_13_14.md). El workflow se ejecuta en
push y pull request. El run exitoso del push a `main` está en
[GitHub Actions](https://github.com/ZoeCVtSchool/recepies_app/actions/runs/46642146115).
El reporte está también en
[PDF](docs/PRACTICAS_13_14.pdf).

La descripción institucional de módulos, arquitectura, almacenamiento,
seguridad, configuración, pruebas y limitaciones está en
[docs/INFORME_TECNICO_SMARTPANTRY.md](docs/INFORME_TECNICO_SMARTPANTRY.md) y
[su versión PDF](docs/INFORME_TECNICO_SMARTPANTRY.pdf).

Para recolectar mediciones HTTP/ICMP en un endpoint propio/autorizado (no contra
producción sin permiso), usa `tool/measure_white_box.ps1`. Los resultados solo se
generan al ejecutar el script en la red elegida; no se inventan en el informe.
