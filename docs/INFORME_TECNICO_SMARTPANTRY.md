---
title: Informe técnico descriptivo del proyecto SmartPantry
institution: Universidad Tecnológica de Querétaro (UTEQ)
author: Sanra Zoé Cabrera Velázquez
group: IDGS16
program: IDGS
date: Querétaro, Qro. — 1 de diciembre de 2026
logo: ../logo_halcon_color.png
---

## 1. Resumen ejecutivo

SmartPantry es una aplicación de gestión doméstica de alimentos desarrollada
con Flutter y Dart. Reúne una despensa personal por cuenta, ideas de recetas, una lista
de compras, autenticación de usuarios y un centro de soporte con incidencias,
mensajería local y herramientas de evaluación académica. Firebase Authentication
administra las cuentas; Cloud Firestore guarda las incidencias y aplica
restricciones de acceso por propietario.

La aplicación se presenta como un cliente multiplataforma, pero la configuración
Firebase del código está definida específicamente para Web y Android. No existe
un backend REST propio. Los alimentos agregados o escaneados se guardan
localmente por UID; una cuenta nueva comienza con la despensa vacía. Recetas y
compras continúan como información demostrativa en memoria y no se sincronizan
con Firebase.

Este informe explica el propósito, la estructura, los módulos, el flujo de
datos, la seguridad, la configuración, las pruebas y el estado de desarrollo,
con base en los archivos existentes del proyecto.

## 2. Identificación del proyecto

| Dato | Descripción |
|---|---|
| Institución | Universidad Tecnológica de Querétaro (UTEQ) |
| Estudiante | Sanra Zoé Cabrera Velázquez |
| Grupo | IDGS16 |
| Programa | IDGS |
| Nombre visible | SmartPantry |
| Paquete Flutter | recepies_proyect |
| Versión declarada | 1.0.0+1 |
| Tecnologías principales | Flutter, Dart, Firebase Authentication, Cloud Firestore |

## 3. Objetivo y alcance funcional

El objetivo de SmartPantry es ofrecer en una sola interfaz una vista de
alimentos disponibles, sugerencias de recetas y productos por comprar, junto
con acceso a un área de reportes. La navegación principal contiene cinco
destinos:

| Sección | Funcionalidad actual | Fuente de datos y alcance |
|---|---|---|
| Inicio | Saludo de la cuenta, resumen de alimentos, productos por vencer e ideas de recetas | Muestra objetos precargados y cifras demostrativas; no calcula ahorros reales |
| Despensa | Presenta alimentos, cantidades y vencimientos; permite agregar elementos y escanear productos con la cámara | Los artículos agregados y escaneados se guardan localmente por UID; una cuenta nueva muestra un estado vacío. El nombre del producto escaneado se captura manualmente y no se consulta un catálogo externo |
| Recetas | Busca recetas por nombre, duración, dificultad o coincidencia; filtra por menos de 30 minutos y por dificultad fácil | Recetas precargadas localmente; no hay catálogo remoto |
| Compras | Agrega productos y permite marcarlos como completados; muestra el total pendiente | Lista local en memoria; no sincroniza ni conserva cambios al reiniciar |
| Soporte | Administra incidencias, muestra conversación local y ofrece matrices de calidad y seguridad | Incidencias en Firestore; mensajes y resultados de caja negra en almacenamiento local |

La autenticación permite crear cuenta con nombre, correo y contraseña, e iniciar
sesión con correo y contraseña. La aplicación valida campos, correo y longitud
mínima de contraseña, muestra errores de Authentication y permite cerrar
sesión. No se encontró un flujo de acceso con Google en la interfaz actual,
aunque se menciona OAuth en parte de la documentación del proyecto.

### Centro de soporte

El centro de soporte tiene cuatro subsecciones:

1. **Reportes:** alta, consulta en tiempo real, búsqueda, actualización de
   prioridad/estado y eliminación de incidencias propias.
2. **Mensajes:** conversación de prueba con emisor, rol simulado, hora, contador
   de mensajes y selección de un archivo. Los roles de dispositivos son
   simulados: no representan usuarios autenticados distintos.
3. **BD y caja negra:** catálogo de 14 requisitos RQ01–RQ14 y nueve escenarios
   DB-01–DB-09. Permite registrar estado, observación, evidencia y fecha, y copiar
   el informe de resultados.
4. **Seguridad:** muestra el UID de la sesión, permite intentar la lectura de un
   documento ajeno y presenta escenarios SEG-01–SEG-10.

## 4. Arquitectura y flujo de ejecución

La solución es una aplicación Flutter cliente. La mayor parte de la interfaz,
el estado de navegación y la lógica de coordinación reside actualmente en
`lib/main.dart`; las funciones puras de validación y métricas se encuentran en
`lib/src/white_box_logic.dart`.

**Secuencia de inicio:**

1. Flutter crea `SmartPantryApp` y verifica la configuración de Firebase.
2. Si faltan valores, muestra una pantalla de configuración requerida, sin
   intentar presentar la sesión como iniciada.
3. Si la configuración existe, inicializa Firebase Core, Authentication y
   Firestore. Opcionalmente conecta a emuladores.
4. Escucha `authStateChanges()` para decidir si muestra acceso o el espacio
   principal.
5. Restaura mensajes y alimentos de despensa desde `SharedPreferences` usando
   claves asociadas al UID de la sesión; si no hay datos para ese UID, la
   despensa permanece vacía.
6. El espacio autenticado presenta las cinco secciones con una navegación
   inferior y un `IndexedStack`.
7. El acceso a la cámara abre una pantalla de escaneo; tras leer un código de
   barras compatible, la persona captura el nombre y la app lo guarda en el
   dispositivo bajo una clave asociada al UID autenticado.

**Flujo de una incidencia:** el formulario valida identificador, equipo y
descripción; el cliente construye un ID determinista a partir del UID y código;
la operación de guardado ejecuta una transacción Firestore para comprobar
existencia y evitar sobrescrituras; el stream de la colección, filtrado por
`creadoPor`, actualiza la lista. Errores de permisos, red o disponibilidad se
presentan como errores y no como confirmaciones de éxito.

## 5. Datos, almacenamiento y seguridad

### Modelo de incidencia

La colección Firestore se llama `incidencias`. Sus documentos contienen:

| Campo | Significado |
|---|---|
| `codigo` | Identificador legible del reporte |
| `equipo` | Equipo relacionado con la incidencia |
| `descripcion` | Detalle del problema |
| `prioridad` | Baja, Media, Alta o Crítica según las reglas |
| `estado` | Abierto, En atención o Resuelto |
| `creadoPor` | UID autenticado propietario del documento |
| `creadoEn` | Fecha de creación, inmutable durante la actualización |
| `actualizadoEn` | Fecha de la última modificación |

Las reglas de `firestore.rules` requieren autenticación, validan campos
obligatorios y permitidos, tipos y límites de longitud; restringen lectura,
escritura, actualización y borrado al propietario; y protegen `creadoPor` y
`creadoEn` frente a cambios no autorizados. La aplicación escucha únicamente
incidencias con el UID autenticado.

### Persistencia local y datos demostrativos

| Información | Mecanismo actual | Observación |
|---|---|---|
| Incidencias | Cloud Firestore | Sincronización en tiempo real y control por UID |
| Mensajes | `SharedPreferences`, JSON bajo `smartpantry_messages_<UID>` | Locales por dispositivo y no cifrados por la app; la clave separa los historiales por cuenta, pero no protege frente a alguien con acceso al dispositivo |
| Despensa | `SharedPreferences`, JSON bajo `smartpantry_pantry_<UID>`; se reconoce la clave anterior `smartpantry_scanned_pantry_<UID>` | Agregados manuales y escaneados se guardan por cuenta en el dispositivo; no se sincronizan ni cifran. Cuenta nueva vacía; el nombre de escaneo lo proporciona la persona, sin catálogo |
| Resultados RQ01–RQ14 | `SharedPreferences`, clave `black_box_results_<UID>` | Locales por navegador/cuenta; no se sincronizan entre dispositivos |
| Despensa | Persistencia local por UID | Los elementos sobreviven al reinicio en ese dispositivo; no se sincronizan entre dispositivos. No se cargan alimentos de demostración en una cuenta nueva |
| Recetas | Datos precargados | Sin backend ni edición de catálogo |
| Compras | Estado en memoria | Agregar/marcar no crea persistencia |
| Archivos adjuntos | Se guarda el nombre seleccionado | El archivo no se carga ni transfiere a Firebase Storage |

Las claves separadas por UID reducen la mezcla accidental de datos entre
sesiones del mismo navegador. `SharedPreferences` no cifra la información y no
sustituye controles del sistema operativo; tampoco existe migración automática
del historial antiguo que usaba una clave común, porque no se puede atribuir a
una cuenta de forma segura. La aplicación no incorpora Firebase Storage para
adjuntos.

## 6. Organización del repositorio

| Ruta | Responsabilidad |
|---|---|
| `lib/main.dart` | Inicio, autenticación, navegación, pantallas y operaciones |
| `lib/src/barcode_scanner_page.dart` | Captura de códigos de barras con `mobile_scanner` y presentación de errores de cámara |
| `lib/src/white_box_logic.dart` | Validaciones, precondiciones, IDs y métricas puras |
| `lib/firebase_options.dart` | Lectura de configuración Firebase mediante `dart-define` |
| `test/white_box_logic_test.dart` | Pruebas unitarias de lógica |
| `test/widget_test.dart` | Pruebas de formulario de autenticación |
| `test/pantry_item_test.dart` | Serialización de artículos escaneados y agregados, compatibilidad de datos anteriores |
| `test/firestore.rules.test.mjs` | Pruebas de Authentication y reglas Firestore con emuladores |
| `test/pwa_service_worker.test.mjs` | Pruebas de precache, fallback offline, primera visita sin red y recursos estáticos |
| `docs/BITACORA_A2.md` | Historial real disponible y plantilla para completar avances del cuatrimestre |
| `docs/DISENO_UX_SMARTPANTRY.md` / `docs/WIREFRAMES_SMARTPANTRY.svg` | Wireframes móviles y criterios de interacción |
| `docs/VALIDACION_DISPOSITIVO_PWA.md` | Protocolo para pruebas físicas de cámara, permisos, PWA y recuperación |
| `web/smartpantry-sw.js` | Precarga de recursos Flutter y fallback del shell PWA |
| `firestore.rules` | Autorización y validación de documentos |
| `firebase.json` | Hosting, reglas y puertos de emuladores |
| `.github/workflows/ci.yml` | Pipeline de análisis y pruebas en push/PR |
| `docs/` | Auditorías y reportes técnicos |
| `evidencias/` | Resultados guardados de análisis, pruebas y compilación |
| `tool/measure_white_box.ps1` | Medición manual contra un URL autorizado |
| `android/`, `ios/`, `web/`, `windows/`, `macos/`, `linux/` | Estructuras de plataforma de Flutter |

`main.dart` concentra numerosos widgets y responsabilidades. Para una evolución
futura se recomienda separar pantallas, modelos y acceso a datos en módulos
dedicados; la arquitectura actual funciona como una app cliente, pero hace más
costoso mantener y probar flujos complejos.

## 7. Tecnologías y configuración

**Dependencias Flutter principales:** `firebase_core`, `firebase_auth`,
`cloud_firestore`, `shared_preferences`, `file_picker` y `cupertino_icons`.
Las pruebas Dart usan `flutter_test` y `flutter_lints`. La suite de reglas usa
Node.js, `firebase`, `@firebase/rules-unit-testing` y Firebase CLI.

La configuración se lee mediante variables `FIREBASE_API_KEY`,
`FIREBASE_PROJECT_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_WEB_APP_ID` y
`FIREBASE_ANDROID_APP_ID`. El proyecto local `firebase_config.json` está
ignorado por Git; no se debe reemplazar esa protección ni publicar credenciales
de servicio. Los valores cliente de Firebase no son credenciales de servidor;
las reglas Firestore son esenciales para controlar acceso.

**Ejecución web local:**

```sh
flutter pub get
flutter run -d chrome --dart-define-from-file=firebase_config.json
```

El escáner usa la cámara del dispositivo Android y solicita permiso en tiempo
de ejecución. La PWA usa HTTPS o localhost para que el navegador permita cámara
y service worker. El service worker guarda el shell y los recursos estáticos
del mismo origen; el primer acceso requiere red y las operaciones de Firebase
siguen requiriendo conectividad. El permiso y la captura deben comprobarse en un
dispositivo físico antes de certificar el comportamiento del sensor.

**Comprobaciones automatizadas:**

```sh
dart analyze lib test
flutter test --coverage
npm run test:rules
```

Authentication con correo/contraseña y Firestore deben estar habilitados en el
proyecto Firebase configurado. Para usar los emuladores, se activa
`USE_FIREBASE_EMULATORS` y se definen hosts; `firebase.json` configura Auth en
9099 y Firestore en 8083. Aunque el repositorio contiene plantillas de varias
plataformas Flutter, `firebase_options.dart` solo distingue explícitamente Web
y Android; las demás plataformas requieren revisar y completar su configuración
antes de presentarlas como compatibles con Firebase.

## 8. Verificación de calidad

La evidencia guardada en el proyecto registra:

| Verificación | Resultado reportado | Alcance |
|---|---|---|
| `flutter analyze` / `dart analyze lib test` | Sin problemas reportados | Análisis estático del proyecto |
| Pruebas Flutter (cambios actuales) | 32 aprobadas: 22 de lógica, 3 de despensa y 7 de widgets | Incluye códigos válidos/inválidos, claves locales por UID, serialización, formularios y viewport móvil estrecho |
| Auth/Firestore Emulator | 17 aprobadas, 0 fallidas | Cuentas de prueba, reglas, persistencia, límites y actualizaciones concurrentes en emuladores |
| Pruebas PWA | 4 aprobadas, 0 fallidas; TAP reportó 0.24 s | Precache, navegación offline, respuesta 503 antes de tener shell en caché y recuperación de recursos estáticos en entorno simulado |
| Cobertura del módulo puro | 47/47 líneas ejecutables registradas | Solo `white_box_logic.dart`; no equivale a cobertura total de la aplicación |
| Compilación web (actual) | `flutter build web --release --dart-define-from-file=firebase_config.json`, completada en 890.3 s | CanvasKit se sirve desde el mismo origen; el comando usó la configuración local Firebase |
| Compilación Android | `flutter build apk --debug`, completada en 67.0 s en la validación actual | La compilación no sustituye la prueba de cámara en dispositivo físico |

La última ejecución de la suite del emulador aprobó 17 pruebas; TAP reportó
**12.52 s** y tres lecturas SDK-loopback midieron **27.53, 33.42 y 20.26 ms**
(media **27.07 ms**). No equivalen a latencia de Firebase remoto ni a
rendimiento de red/dispositivo. Los resultados recientes están resumidos en
`evidencias/07_rubrica/validacion_final.md`; las ejecuciones históricas de
Práctica 11 están en `evidencias/02_movil/practice11_flutter_run_latest.txt` y
`evidencias/04_db/practice11_rules_run_latest.txt`.

La matriz de calidad de caja negra incluye 14 requisitos observables, pero los
resultados guardados por el usuario deben basarse en pruebas efectivamente
ejecutadas; los requisitos que necesitan Hosting, cuentas reales o dos
dispositivos no se consideran verificados por el emulador.

El workflow de GitHub Actions ejecuta análisis, pruebas Flutter y pruebas de
reglas en cada `push` y `pull_request`; también compila Web y Android, y ejecuta
pruebas PWA. El proyecto está publicado en
[`ZoeCVtSchool/recepies_app`](https://github.com/ZoeCVtSchool/recepies_app); el
[run de Actions 2](https://github.com/ZoeCVtSchool/recepies_app/actions/runs/46642146115)
se activó con un `push` a `main` y terminó exitosamente. El primer run detectó
que Flutter 3.50.1 introducía avisos deprecados; el workflow se fijó a Flutter
3.47.9 para usar el mismo SDK validado localmente.

## 9. Limitaciones y líneas de mejora

1. **Prueba física del escáner:** verificar en Android el permiso de cámara,
   captura de códigos y persistencia local. La estudiante reportó haber probado
   la separación por cuentas en su teléfono; no se adjuntó evidencia de lectura
   real del sensor ni de los casos de permiso permitido/denegado.
2. **Catálogo de productos:** el código escaneado se valida y almacena, pero el
   nombre se captura manualmente; no hay API de productos.
3. **Seguridad local:** mensajes y alimentos se guardan por UID, pero no están
   cifrados por la app ni protegidos frente al acceso al dispositivo.
4. **Sincronización de despensa y compras:** la despensa sí persiste localmente
   por UID, pero no se sincroniza entre dispositivos; compras siguen en memoria.
5. **Filtrado de despensa:** conectar los chips de categoría a la colección,
   pues actualmente solo se actualiza la selección visual.
6. **Adjuntos:** integrar almacenamiento autorizado si se necesita transferir
   archivos; hoy se conserva únicamente el nombre.
7. **Autenticación documentada:** alinear README y código; la pantalla actual
   muestra correo/contraseña y registro, no un botón Google implementado.
8. **Prioridad crítica:** Firestore admite `Crítica`, pero el formulario actual
   ofrece Baja, Media y Alta; validar si la opción debe existir también en la UI.
9. **Backend/API:** no hay endpoint REST propio; cualquier prueba HTTP debe
   señalar expresamente que mide Firebase Hosting u otro servicio autorizado,
   no una operación de Firestore.
10. **Plataformas:** agregar configuración Firebase y pruebas nativas para
   plataformas adicionales antes de garantizar compatibilidad.
11. **Prueba física/HTTPS:** verificar cámara y permisos en Android y la
   instalabilidad PWA desde un origen HTTPS publicado; seguir
   `docs/VALIDACION_DISPOSITIVO_PWA.md`.
12. **Historial del cuatrimestre:** el repositorio solo contiene tres commits,
   todos del 1 de diciembre de 2026. Completar A2 con fechas y evidencias reales
   anteriores usando `docs/BITACORA_A2.md`; no inventar cronología.
13. **Usabilidad:** existen wireframes en `docs/WIREFRAMES_SMARTPANTRY.svg`,
   pero la evaluación con participantes no se ha realizado.

Las pruebas de conectividad incluidas en `tool/measure_white_box.ps1` requieren
que el estudiante proporcione un destino propio o autorizado. No hay mediciones
remotas de latencia, carga, pérdida de paquetes o rendimiento de Firestore que
se deban inferir de los resultados del emulador.

## 10. Resumen de cumplimiento de la rúbrica

| Bloque | Estado comprobable | Pendiente principal |
|---|---|---|
| A. Seguimiento del proyecto | Problema, justificación, cambios actuales y tres commits del mismo día documentados | La bitácora histórica completa del cuatrimestre debe aportarla la estudiante |
| B. Diseño y arquitectura | Arquitectura descrita, wireframes de baja fidelidad y viewport estrecho probado | Validación de usabilidad con participantes pendiente |
| C. PWA | Manifiesto, service worker, build Web y pruebas del shell | Instalación/uso en HTTPS publicado requiere comprobación final |
| D. Dispositivo inteligente | Cámara integrada, validación de códigos, claves por UID y permisos declarados | Escaneo y permisos reales deben probarse en el teléfono Android |
| E. Seguridad y calidad | Auth, reglas Firestore, 32 pruebas Flutter locales y [CI previo exitoso](https://github.com/ZoeCVtSchool/recepies_app/actions/runs/46642146115) | SharedPreferences no cifra; CI de cambios actuales y prueba física/remota pendientes |
| F. Presentación | Guía de demostración preparada | La demostración y defensa oral las debe realizar la estudiante |

El detalle criterio por criterio, las decisiones verificables y los pasos
pendientes están en [docs/RUBRICA_EVALUACION.md](RUBRICA_EVALUACION.md). No se
asigna una puntuación sobre 100: la rúbrica compartida no especifica la
ponderación individual y varias evidencias dependen de ejecución física o
presentación.

## 11. Conclusión

SmartPantry reúne una interfaz funcional de organización del hogar con un módulo
de soporte que utiliza Authentication y Firestore con autorización por
propietario. Sus pruebas y evidencias proporcionan una base verificable para la
lógica de validación, los formularios y las reglas de persistencia. El alcance
actual debe describirse con precisión: la despensa personal se conserva en el
dispositivo por UID, recetas y compras siguen siendo demostrativas, el chat es
local y no existe API REST propia. Aún faltan evidencia física del escáner,
instalación HTTPS y rendimiento en servicios desplegados.

La automatización ayuda a conservar calidad al detectar regresiones en cada
cambio; el pipeline remoto ahora valida cada push y pull request. Probar el
escáner en hardware real, cifrar datos locales si el modelo de riesgo lo
requiere y mejorar la modularidad son siguientes pasos para fortalecer
mantenibilidad y confiabilidad.
