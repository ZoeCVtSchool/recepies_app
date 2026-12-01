# Auditoría técnica White Box — SmartPantry

**Fecha de preparación:** 2026-11-11  
**Versión declarada:** 1.0.0+1  
**Entorno medido:** Flutter 3.47.9 stable, Dart 3.13.7, Windows x64
(Windows 11 build 26200); navegador disponible Chrome 157.0.8103.40.  
**Git histórico P11:** el root detectado entonces era `C:/Users/HPIncUser` y la
carpeta todavía no estaba versionada. La versión actual está en
[`ZoeCVtSchool/recepies_app`](https://github.com/ZoeCVtSchool/recepies_app),
rama `main`; la evidencia histórica de P11 conserva la huella SHA-256 de
`evidencias/01_estatico/source_fingerprint.txt`.  
**Código evaluado:** Flutter/Dart en `lib/`, Firebase Authentication y Cloud
Firestore; reglas en `firestore.rules`.  
**Alcance:** preparación reproducible y resultados ejecutados en este entorno.
Las cifras no medidas y los resultados de servicios remotos se dejan pendientes.

### Actualización de validación

Se ampliaron las pruebas automatizadas que cubren el manejo de errores de red
en el formulario y las reglas de Firestore para campos incompletos/valores fuera
de rango, consultas sin coincidencias y borrado propio. La validación más
reciente aprobó **30 pruebas Flutter** (22 de lógica, 1 de serialización y 7 de
widgets), sin problemas en `flutter analyze lib test`, **3 pruebas PWA** y
**17 pruebas Auth/Firestore Emulator** (0 fallidas). TAP reportó **12.52 s**
para las pruebas de reglas. Tres lecturas del SDK contra el emulador local
midieron **27.53, 33.42 y 20.26 ms** (media: **27.07 ms**). Estas cifras son
únicamente de loopback/emulador; no describen Firebase remoto, Hosting,
internet ni rendimiento en dispositivo. El resumen actual está en
`evidencias/07_rubrica/validacion_final.md`; las ejecuciones históricas de P11
permanecen en `evidencias/02_movil/practice11_flutter_run_latest.txt` y
`evidencias/04_db/practice11_rules_run_latest.txt`.

## 1. Arquitectura y alcance

| Componente | Implementación | Qué se puede comprobar |
|---|---|---|
| Web/móvil | Una app Flutter compartida por web y Android | Análisis Dart, compilación web, pruebas unitarias y de widgets |
| Autenticación | Firebase Authentication, correo/contraseña | Inicio/registro y errores; requiere proveedor habilitado |
| Persistencia | Cloud Firestore, colección `incidencias` | CRUD, transacciones y reglas; validar con emulador/proyecto |
| API propia | No existe backend ni endpoint REST escrito para el proyecto | Pruebas HTTP/API de Postman no aplican a rutas propias |
| Transporte | SDK de Firebase se comunica con Firebase; la app no consume una API propia | Medir cliente↔Hosting por separado del cliente↔Firestore |

La app usa SDK Firebase directamente desde Flutter. Por ello, no se deben inventar
códigos HTTP para operaciones Firestore ni presentar el tiempo de descarga de la
página de Hosting como latencia de una consulta de base de datos. Para los
rechazos de Firestore se deben registrar `FirebaseException.code` (por ejemplo,
`permission-denied` o `unavailable`) y el resultado de las reglas.

## 2. Fase 1 — inspección estática

### Módulos inspeccionados

- `lib/main.dart`: inicialización, autenticación, navegación, validación de
  formularios, conversación y operaciones de incidencias.
- `lib/src/white_box_logic.dart`: validadores, precondiciones de alta/edición,
  creación de ID determinista y cálculo de métricas.
- `firestore.rules`: autenticación, propietario, campos y valores permitidos.
- `test/white_box_logic_test.dart`: rutas de éxito, rechazo, límites y errores.
- `test/firestore.rules.test.mjs`: pruebas automatizadas de seguridad para el
  emulador.

### Resultado real de análisis en este entorno

```text
flutter analyze
No issues found!
```

Las salidas completas se guardaron en `evidencias/01_estatico/`. `dart fix
--dry-run` reportó `Nothing to fix!`. `dart pub outdated` encontró 13
dependencias bloqueadas a versiones anteriores y `cupertino_icons` restringida
por la versión declarada; no se actualizaron dependencias durante la auditoría.

La compilación con la configuración local Firebase también se ejecutó:

```text
flutter build web --dart-define-from-file=firebase_config.json
Built build/web
```

La primera ejecución de `npm audit` reportó **5 avisos altos** en el árbol Node
de desarrollo por `@grpc/grpc-js@1.9.16`, alcanzado desde `firebase@11.10.0` y
Firestore. Se fijó un override compatible a `@grpc/grpc-js@^1.13.6` y se
repitieron las pruebas de reglas. El resultado actual de `npm audit` es **0
vulnerabilidades**; también `npm audit --omit=dev` reporta cero. Las salidas
actuales están en `evidencias/01_estatico/npm_audit_latest.json`,
`npm_audit_production_latest.txt` y `npm_tree_latest.txt`. Estos paquetes Node
se usan para las pruebas, no son dependencias Flutter empaquetadas en la app.
La configuración local no demuestra que proveedores, base o reglas estén
activos en la consola Firebase remota.

## 3. Fase 2 — White Box móvil/Flutter

### Métodos seleccionados y grafos de control

**WB-M1 — `validateEmailAddress` (validación)**

```text
Entrada → normalizar texto → ¿coincide con formato de correo?
                               ├─ sí → sin error
                               └─ no → mensaje de validación
```

Casos: nulo/vacío, sintaxis incompleta, dominio inválido, espacios exteriores,
correo normal y mayúsculas.

**WB-M2 — `validateIncidentSave` (procesamiento de reglas de negocio)**

```text
Entrada → ¿es edición y no existe en la lista propia?
             ├─ sí → rechazar actualización
             └─ no → ¿ID duplicado en otro documento?
                        ├─ sí → rechazar duplicado
                        └─ no → permitir alta/edición
```

Casos: ID nuevo, duplicado sin distinguir mayúsculas, edición válida y edición
de documento no cargado/ajeno.

**Cobertura de condiciones — tabla de decisión de `canSubmitMessage`:**

| Texto no vacío | Tiene adjunto | Resultado esperado |
|---|---|---|
| Verdadero | Falso | Permitir |
| Falso | Verdadero | Permitir |
| Falso | Falso | Rechazar |

Así cada operando toma valores verdadero y falso en los casos. Esto documenta
cobertura de condiciones para esta decisión; no afirma cobertura MC/DC de todos
los métodos de la app.

**WB-M3 — `_saveIncident` (comunicación Firestore)**

```text
Validar precondiciones → construir ID/datos → iniciar transacción
  → leer documento → ¿alta y ya existe? → rechazar conflicto
  → ¿edición y ya no existe? → rechazar conflicto
  → set/update → éxito confirmado
  → excepción de SDK/reglas/red → informar error, no éxito
```

La unidad de prueba aislada cubre las precondiciones del cliente. El flujo
transaccional y la respuesta real del SDK deben ejecutarse contra el emulador o
proyecto de pruebas; no se consideran cubiertos solo por las pruebas unitarias.
La suite `test/firestore.rules.test.mjs` incluye escenarios de permisos, pero
requiere ejecutar los emuladores.

**Complejidad ciclomática manual:** al contar cada `if`, `catch` y operador
ternario como una decisión, `_initializeServices` resulta aproximadamente
`V(G)=13` y `_saveIncident` aproximadamente `V(G)=10`. `_initializeServices`
presenta más caminos porque combina configuración, emuladores, eventos de
autenticación y recuperación de errores. Es un conteo manual con ese criterio,
no una salida de DCM; incluir una herramienta de complejidad es una mejora
pendiente si el docente exige valor automatizado.

### Matriz de pruebas White Box de Flutter

| ID | Ruta/caso | Evidencia actual | Estado |
|---|---|---|---|
| WB-01 | Cobertura de instrucciones del módulo puro | Evidencia histórica P11: 42/42; ejecución actual: `coverage/lcov.info`, 47/47 líneas ejecutables | 100% de líneas de `white_box_logic.dart` |
| WB-02 | Cobertura de decisiones | La ejecución histórica P11 registró 17/17 ramas; no se atribuye ese porcentaje al código agregado después | Sin porcentaje actualizado de ramas |
| WB-03 | Cobertura de condiciones | Casos para nulo, vacío, espacios, adjunto, duplicado y edición | Casos unitarios; cobertura MC/DC completa no la informa LCOV |
| WB-04 | Manejo de excepciones y límites | muestra vacía, bytes negativos y duración cero | Aprobada para las funciones de métricas |
| WB-05 | Validación de entradas | correo, contraseña mínima y campos requeridos | Aprobada en las funciones aisladas |
| WB-06 | Rendimiento de interfaz | Sin medición de dispositivo/perfil de Flutter | Pendiente |
| WB-07 | Validación de formulario de autenticación | `test/widget_test.dart`: validación, envío, errores Firebase/red y viewport estrecho | 7 pruebas aprobadas en la suite actual |

Ejecución:

```powershell
flutter test test/white_box_logic_test.dart --branch-coverage
```

La ejecución original de la Práctica 11 registró **19 pruebas**, **42/42 líneas**
y **17/17 ramas** de `white_box_logic.dart`. Después, las pruebas se ampliaron:
la ejecución actual registra **22 pruebas de lógica** y **47/47 líneas
ejecutables** de ese módulo. No se afirma un porcentaje de ramas actualizado.
Estas medidas cubren el módulo aislado, no toda la app ni `_saveIncident`, y no
demuestran cobertura de todos los operandos/condiciones MC/DC.

`test/widget_test.dart` ejercita el formulario de autenticación con callbacks
controlados, sin depender de cuentas remotas. La suite Flutter actual termina
con **30 pruebas aprobadas** (22 de lógica, 1 de serialización y 7 de widgets).
Las pruebas de widgets cubren validación, envío de credenciales y traducción de errores de
credenciales y conexión; no cubren el flujo transaccional de `_saveIncident`.

## 4. Fase 3 — sitio web/servicios

No hay controladores REST propios, rutas HTTP ni respuestas JSON de backend
implementadas en este repositorio. La app web es el cliente Flutter y consume
Authentication/Firestore por sus SDK. Por esta razón:

- `200/201/204/400/401/403/404/409/422/500` no son códigos de endpoints propios
  que esta app pueda afirmar o probar con Postman.
- La autorización se valida con reglas Firestore y errores del SDK, no con
  botones ocultos ni con una API propia.
- La evaluación HTTP aplicable al proyecto es la descarga de la app desplegada
  en Hosting; se debe informar como métrica de Hosting, separada de Firestore.
- No se registran tokens, contraseñas ni claves privadas en las respuestas del
  cliente. La configuración web de Firebase no es un secreto de servidor; las
  reglas son el control de acceso.

| ID | Verificación | Estado |
|---|---|---|
| WEB-01/02 | Estados HTTP exitosos y de error de una API propia | No aplica: no hay API propia |
| WEB-03 | Rechazo de datos en reglas Firestore | Suite Auth/Firestore Emulator: 17/17 aprobadas; remoto pendiente |
| WEB-04 | Autenticación/autorización remotas | Pendiente de ejecutar con dos cuentas |
| WEB-05 | 10 respuestas HTTP a Hosting | Herramienta lista; falta URL desplegada autorizada |
| WEB-06 | Consistencia de JSON HTTP propio | No aplica; validar documentos Firestore/SDK |

## 5. Fase 4 — base de datos

`firestore.rules` restringe lectura, escritura, actualización y borrado al UID
propietario; valida campos y valores permitidos; impide suplantar/cambiar
`creadoPor`. La app usa una transacción para evitar sobrescribir un documento
en altas concurrentes y comprueba el identificador en la lista cargada.

| ID | Operación | Evidencia/cómo ejecutarla | Estado |
|---|---|---|---|
| DB-01 | Insertar incidencia válida propia | Suite SEG-03 | Aprobada en emulador |
| DB-02 | Rechazar documento incompleto/UID ajeno | Suite SEG-04 y DB-09 (campos/rangos inválidos) | Aprobada en emulador |
| DB-03 | Leer existente/inexistente | SEG-05 y DB-10 (lectura propia y consulta sin coincidencias) | Aprobada; no se debilitan reglas para consultar IDs inexistentes |
| DB-04 | Actualizar documento propio y conservar propietario | Suite SEG-08/SEG-09 | Aprobada en emulador |
| DB-05 | Eliminar ajeno y comprobar permisos; verificar borrado propio | Suite SEG-07 y DB-11 | Aprobada en emulador |
| DB-06 | Escritura concurrente | Suite DB-07 | Aprobada en el escenario de campos parciales |
| DB-07 | Tres tiempos de consulta | DB-12: lecturas autenticadas del SDK al emulador local | Medidos: 26.14, 30.00 y 22.76 ms; no son métricas remotas |

Ejecución registrada en
`evidencias/04_db/practice11_rules_run_latest.txt`: **17 aprobadas, 0
fallidas** con Firestore Emulator en `8083` y Auth Emulator en `9099`. Cubre
SEG-01 a SEG-10, DB-09 a DB-12, sincronización privada, denegación de lecturas
cruzadas, borrado propio, validación de campos y actualizaciones concurrentes.
La duración total del comando fue **33.05 s** (TAP: **7.98 s**). Es evidencia
del emulador local; no sustituye pruebas contra el proyecto Firebase de
producción.

Durante la ampliación, una lectura directa de un ID inexistente fue denegada por
las reglas owner-only porque no hay `resource.data` con que comprobar el
propietario. La prueba se adaptó a una consulta de colección filtrada por UID
que devuelve cero coincidencias; las reglas de seguridad no se modificaron.

Durante la depuración se corrigieron los imports `deleteApp` (ahora desde
`firebase/app`) y `assertFails` (función exportada por
`@firebase/rules-unit-testing`). Los puertos 8080, 8081 y 8082 se encontraron
ocupados por procesos existentes, que no se detuvieron; la configuración final
usa 8083. Se detuvo después el proceso huérfano verificado del propio emulador y
se confirmó que 8083 quedó libre.

La decisión actual es *owner-only*: un usuario no puede leer los registros de otro.
Esto prioriza la seguridad de la Práctica 10; DB-03/DB-05 de lectura cruzada de
la Práctica 9 no se pueden declarar exitosos bajo esa política.

## 6. Fase 5 — conectividad y rendimiento

Se agregó `tool/measure_white_box.ps1`. Solo realiza solicitudes al URL que la
persona que ejecuta el script proporciona. No se ha ejecutado contra servicios
externos en esta auditoría.

```powershell
# Solo un host/endpoint propio o autorizado:
.\tool\measure_white_box.ps1 -Url "https://TU_HOSTING_AUTORIZADO"

# Además ejecuta 20 GET por escenario con concurrencia 1, 5 y 10.
.\tool\measure_white_box.ps1 -Url "https://TU_ENDPOINT_AUTORIZADO" -RunLoadTest

# Opcional: realiza tres POST de 1 MiB a un endpoint de carga propio.
# No usar con un endpoint que escriba datos de producción.
.\tool\measure_white_box.ps1 -Url "https://TU_HOSTING_AUTORIZADO" `
  -UploadUrl "https://TU_ENDPOINT_DE_SUBIDA_AUTORIZADO"
```

El archivo JSON que genera registra fecha UTC, equipo, sistema operativo,
PowerShell, solicitudes HTTP con código/tiempo/tamaño, promedio/mínimo/máximo/P95,
tres descargas, pérdida/min/avg/max/desviación ICMP y escenarios de carga. El
script se ejecutó como smoke test contra un servidor local: 2/2 GET correctos,
2/2 pings locales y 3 muestras de descarga. Esto verifica la herramienta, **no**
es una medición de Internet, Hosting ni Firestore y no se usa como resultado de
rendimiento del producto.

El ping mide ICMP, no Firebase ni la app. Firewall/DNS pueden bloquearlo. La
carga del script es GET al URL suministrado: si se usa una URL de Hosting, mide
Hosting y no lecturas/escrituras Firestore. Para medir Firestore hacen falta
operaciones autenticadas medidas con el SDK y un proyecto de prueba. La subida
solo se mide al proporcionar un endpoint que acepte POST; Firestore no ofrece en
esta app un endpoint de carga propio.

| ID | Medición | Estado |
|---|---|---|
| NET-01 | Ping: al menos 20 paquetes | Pendiente de ejecutarse en red elegida |
| NET-02 | 10 latencias HTTP y tamaños de respuesta | Pendiente de URL autorizada |
| NET-03 | 3 mediciones de descarga/Mbps | Pendiente de URL autorizada |
| NET-04 | 3 mediciones de subida/Mbps | Pendiente de endpoint POST propio |
| NET-05/06 | Desconexión/recuperación y duplicación | Pendiente de prueba controlada con Firebase |
| NET-07 | 20 solicitudes a concurrencia 1/5/10 | Pendiente; solo en entorno autorizado |

## 7. Fase 6 — hallazgos y acciones

| ID | Componente/severidad | Pasos para reproducir | Esperado vs. observado | Evidencia y corrección |
|---|---|---|---|---|
| WB-F01 | Tests Flutter — **Resuelto** | Ejecutar `flutter test` | Anteriormente las pruebas widget buscaban cuentas demo y fallaban antes de ejercitar la interfaz. Se reemplazaron por pruebas de formulario con servicios controlados. La suite ampliada actual registra 30 aprobadas. | `test/widget_test.dart`, `test/white_box_logic_test.dart`, `test/pantry_item_test.dart`; el flujo transaccional cliente-Firestore sigue cubierto por separado mediante Firebase Emulator y no por widget end-to-end. |
| WB-F02 | Mensajería local — **Resuelto parcialmente** | Enviar mensaje con una cuenta; cerrar sesión y entrar con otra en el mismo navegador | La clave compartida `smartpantry_messages` fue reemplazada por `smartpantry_messages_<UID>`, y la prueba unitaria verifica claves distintas por UID. Los datos no se sincronizan entre dispositivos ni están cifrados. | `lib/src/white_box_logic.dart` y `test/white_box_logic_test.dart`. La clave heredada no se migra porque no se puede atribuir a una cuenta; el acceso al dispositivo queda fuera de esta protección. |
| WB-F03 | Arquitectura web/API — **Media** | Buscar rutas de servidor/controladores y tratar de probar un endpoint propio | Esperado: endpoints del proyecto entregan estados HTTP documentados si el requisito los necesita. Observado: el repositorio solo implementa el cliente Flutter y usa SDK directo; no hay API REST propia. | `firebase.json`, `lib/main.dart`, `firestore.rules`. Aclarar con el docente que Firebase SDK/Firestore es el backend evaluado o agregar una API propia solo si el requisito lo exige. No representar Hosting como endpoint CRUD. |
| WB-F04 | Dependencias de pruebas — **Resuelto** | Ejecutar `npm audit` y `npm run test:rules` | Se fijó `@grpc/grpc-js` a una versión compatible no afectada. La última suite registra 17 pruebas de reglas aprobadas. | `package.json`, `package-lock.json`, `evidencias/01_estatico/npm_audit_latest.json`, `npm_tree_latest.txt` y `evidencias/04_db/practice11_rules_run_latest.txt`. |

## 8. Preguntas de análisis individual

1. **Instrucciones/decisiones/condiciones:** instrucciones mide líneas ejecutadas;
   decisiones, salidas de cada `if`; condiciones, cada operando booleano. En
   `canSubmitMessage`, probar texto no vacío sin adjunto y texto vacío con
   adjunto permite observar por separado los operandos del OR.
2. **Complejidad:** `_initializeServices` y `_saveIncident` concentran varios
   caminos (configuración, emuladores, eventos de auth, errores y transacción).
   Más ramas hacen más difícil probar estados límite; conviene extraer servicios
   cuando el proyecto crezca.
3. **Ping vs API:** ping es viaje ICMP al host; API/SDK incluye DNS, TLS,
   autenticación, procesamiento remoto, base de datos y tamaño de respuesta.
4. **30 ms ICMP y 2,000 ms HTTP:** posibles demoras de TLS/DNS, autenticación,
   consulta, cold start, tamaño de payload, congestión o reintentos.
5. **JSON mayor:** más bytes, tiempo de transferencia, parseo y memoria; paginar
   y pedir solo campos necesarios.
6. **Pérdida tras enviar:** el servidor podría haber confirmado sin que el
   cliente reciba respuesta; la operación queda ambigua. Consultar por ID
   idempotente antes de reintentar.
7. **Evitar duplicados:** ID determinista por UID/código y transacción; rechazar
   conflictos en las reglas/backend.
8. **Transacción:** lectura/escritura atómica frente a concurrencia y evita
   aplicar solo parte de una operación relacionada.
9. **Consulta directa vs app:** la app añade red, autenticación, SDK, reglas,
   parseo y UI; comparar misma consulta, datos y región con tiempos separados.
10. **Cuello de botella:** aún no se puede afirmar; medir por separado red,
    Authentication, Firestore y cliente antes de atribuirlo a un componente.

## 9. Conclusión provisional

La evidencia de Práctica 11 registró 42/42 líneas y 17/17 ramas del módulo
puro; tras añadir validación de códigos, la ejecución actual registra 47/47
líneas ejecutables, sin atribuir porcentaje actualizado de ramas. La suite
actual pasa 30 pruebas Flutter y 17 pruebas locales Auth/Firestore. El análisis
estático, build Web/Android y pruebas PWA también pasaron. Esto no demuestra el
flujo transaccional del widget contra Firestore, permisos remotos, rendimiento,
sincronización entre dispositivos ni funcionamiento de cámara física. La falta
de una API REST propia debe justificarse con el docente si exige endpoints del
proyecto; la mensajería sigue siendo local. Las métricas de conectividad y Firestore
remoto, el despliegue Hosting y la validación en dos dispositivos requieren
datos y acciones del propietario del proyecto.
