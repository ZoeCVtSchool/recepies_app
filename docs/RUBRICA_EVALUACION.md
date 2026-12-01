# Matriz de cumplimiento de la rúbrica — SmartPantry

**Institución:** Universidad Tecnológica de Querétaro (UTEQ)  
**Estudiante:** Sanra Zoé Cabrera Velázquez  
**Grupo:** IDGS16  
**Proyecto:** SmartPantry  
**Tecnología:** Flutter/Dart, Firebase Authentication, Cloud Firestore

Esta matriz contrasta la rúbrica con el código, pruebas y documentación
disponibles. No asigna puntos porque la rúbrica compartida no especifica la
ponderación individual de cada criterio. Los resultados que requieren una
presentación, cronología anterior o prueba en hardware se dejan explícitamente
como pendientes; no se sustituyen con evidencia simulada.

## Contexto y justificación

SmartPantry busca ayudar a una persona a consultar alimentos disponibles y sus
fechas de vencimiento para planear su consumo y reducir desperdicio doméstico.
La aplicación reúne una despensa personal por cuenta, ideas de recetas y una lista de
compras. La lectura de códigos de barras desde la cámara agiliza el registro de
un alimento; como no hay catálogo remoto, el nombre se captura manualmente.
Firebase Authentication y Firestore respaldan el acceso y los reportes técnicos.

## Arquitectura documentada

```text
┌──────────────────────────────────────────────────────────┐
│ Flutter UI: acceso, inicio, despensa, recetas, compras,  │
│ soporte y escáner de cámara                               │
└───────────────┬───────────────────────────┬──────────────┘
                │                           │
        lógica de negocio             cámara Android
        validación / UID              mobile_scanner
                │                           │
         ┌──────┴─────────┐          código compatible
         │                │                 │
 Firebase Auth     Cloud Firestore          ▼
 sesión por UID    incidencias       persistencia local
                   y reglas             por UID
                                        SharedPreferences

Mensajes locales ────────────────────► SharedPreferences por UID

PWA: manifest.json + smartpantry-sw.js + recursos Flutter estáticos
     (el shell puede abrirse sin red tras su carga inicial; Firebase no).
```

La mayor parte de las pantallas y coordinación permanece en `lib/main.dart`;
las validaciones puras están en `lib/src/white_box_logic.dart` y el flujo de
cámara en `lib/src/barcode_scanner_page.dart`. SmartPantry no implementa API
REST propia. La integración con backend usa los SDK de Firebase.

## Evaluación criterio por criterio

| Criterio | Estado | Evidencia y alcance |
|---|---|---|
| **A1. Planteamiento del problema y justificación** | Documentado | El contexto de desperdicio de alimentos y la justificación del escaneo aparecen en este informe y en `docs/INFORME_TECNICO_SMARTPANTRY.md`. |
| **A2. Seguimiento de avances durante el cuatrimestre** | Parcial | [`docs/BITACORA_A2.md`](BITACORA_A2.md) registra los tres commits disponibles, todos del 01-12-2026. No representan todo el cuatrimestre; la estudiante debe añadir fechas y evidencia real de las etapas anteriores. |
| **A3. Evidencia de decisiones y cambios** | Documentado para el estado actual | Esta matriz, [`docs/BITACORA_A2.md`](BITACORA_A2.md) y el informe describen la despensa local por UID, la pantalla vacía de cuentas nuevas y las limitaciones sin cifrado. Los cambios locales nuevos aún requieren commit/CI. |
| **B1. Diseño de arquitectura** | Documentado | Diagrama anterior y `docs/INFORME_TECNICO_SMARTPANTRY.md`; aplicación Flutter cliente, Firebase Auth/Firestore y almacenamiento local por UID. |
| **B2. Diseño de interfaz y experiencia de usuario** | Parcial | Wireframes móviles y criterios de interacción documentados en [`docs/DISENO_UX_SMARTPANTRY.md`](DISENO_UX_SMARTPANTRY.md); la adaptación a 320×640 tiene prueba de widget. No se ha realizado evaluación con participantes. |
| **C1. Funcionamiento de la aplicación** | Parcial | `flutter analyze lib test` terminó sin problemas, 32 pruebas Flutter pasaron y el APK Android debug se generó. La estudiante reportó que la separación entre cuentas ya funciona en el teléfono. Recetas y compras siguen siendo demostrativas/en memoria. |
| **C2. Manifiesto y configuración PWA** | Implementado | `web/manifest.json`, título, metadatos, iconos, display standalone y registro de `web/smartpantry-sw.js`. |
| **C3. Service Worker y funcionamiento offline** | Implementado con alcance limitado | El worker precarga el shell, responde a navegación offline desde caché y presenta 4 pruebas automatizadas, incluido el caso de primera carga sin caché. La primera carga requiere red; autenticación y Firestore no funcionan sin conexión. La verificación física publicada en HTTPS sigue pendiente. |
| **C4. Diseño responsivo e instalabilidad** | Parcial | El contenido se adapta al ancho, hay prueba a 320×640 y están configurados manifest/service worker. Falta probar instalación desde un dominio HTTPS publicado y en distintos modelos de teléfono. |
| **D1. Comunicación con el dispositivo inteligente** | Implementado; evidencia física pendiente | `mobile_scanner` integra cámara Android y la estudiante ya usa la aplicación en su teléfono. Se debe conservar evidencia de una lectura real de código y guardado. |
| **D2. Uso de capacidades o sensores** | Implementado; evidencia física pendiente | Se usa la cámara; no se añadieron otros sensores. La compilación no demuestra lectura real, por lo que se debe registrar una prueba en hardware. |
| **D3. Intercambio y procesamiento de información** | Implementado localmente | Se aceptan códigos numéricos de 8, 12, 13 o 14 dígitos, se evitan duplicados y se guarda alimento por UID. El nombre es manual; no hay catálogo/API de productos. |
| **D4. Manejo de permisos y compatibilidad** | Implementado en código; verificación física pendiente | Android declara CAMERA y hardware opcional; iOS documenta el uso; el escáner informa permiso denegado/cámara incompatible. Falta probar permitir/denegar en el teléfono y cámara web sobre HTTPS. |
| **E1. Protección de información y autenticación** | Parcial | Firebase Authentication y reglas Firestore limitan incidencias al propietario; la despensa y mensajes locales se separan por UID. `SharedPreferences` no cifra datos y no debe presentarse como almacenamiento seguro. |
| **E2. Pruebas y validación** | Validado localmente; CI de los últimos cambios pendiente | El último análisis local no encontró problemas, pasaron 32 pruebas Flutter y se generó APK debug. CI previo aprobó 30 pruebas Flutter, 17 de emulador y 3 PWA; el run nuevo debe ocurrir después de publicar los cambios actuales. |
| **E3. Rendimiento, estabilidad y recuperación** | Parcial | Se informan errores de autenticación, cámara, permisos Firestore y almacenamiento; la PWA dispone de fallback offline probado. La recuperación de red en el teléfono y mediciones de carga remota requieren evidencia física/desplegada. |
| **F1. Demostración funcional** | Pendiente de presentación | Requiere que la estudiante presente la app y pruebe cámara, persistencia, responsive y los límites sin conexión. Esta evidencia no se puede generar en su nombre. |
| **F2. Dominio técnico y respuestas** | Pendiente de presentación | Requiere explicación oral. Se propone una guía de defensa al final, pero no equivale a la evaluación docente. |

## Decisiones y cambios de esta adaptación

| Decisión/cambio | Motivo | Verificación o límite |
|---|---|---|
| Añadir escaneo de código de barras con `mobile_scanner` | Integrar una capacidad física disponible en el teléfono Android | APK compilado; lectura en el teléfono aún pendiente |
| Aceptar GTIN numérico de 8, 12, 13 y 14 dígitos | Rechazar entradas vacías, alfabéticas o de longitud no compatible | Pruebas unitarias en `test/white_box_logic_test.dart` |
| Pedir el nombre después del escaneo | No existe catálogo de productos ni API propia | Persistencia local; el nombre no se obtiene del código |
| Guardar mensajes y toda la despensa personal con clave por UID; no precargar productos en una cuenta nueva | Prevenir mezcla accidental entre cuentas y evitar datos ficticios en cuentas recién registradas | Prueba de claves distintas y serialización; la estudiante reportó separación en el teléfono; almacenamiento local sin cifrado |
| No migrar automáticamente `smartpantry_messages` | No puede determinarse qué cuenta era propietaria del historial compartido antiguo | La clave heredada queda sin leer; respaldar manualmente si se requiere conservar datos |
| Precargar Flutter y servir CanvasKit desde el origen | Evitar depender de CDN externo para cargar el shell PWA | Build web y pruebas de service worker aprobadas; autenticación sigue online |
| Probar viewport estrecho de 320×640 | Detectar desbordamiento en pantalla móvil | Prueba de widget aprobada; no reemplaza prueba en varios dispositivos |

## Resultados reproducibles y pendientes de evidencia

| Validación local | Resultado |
|---|---|
| `flutter analyze lib test` | Sin problemas; 71.9 s |
| `flutter test --coverage` | 30 aprobadas, 0 fallidas; runner reportó 8 s |
| `flutter test test/white_box_logic_test.dart --branch-coverage` | 22 aprobadas; 47/47 líneas ejecutables registradas en `coverage/lcov.info` |
| `npm run test:pwa` | 3 aprobadas, 0 fallidas; 1.95 s reportados por Node |
| `npm run test:rules` | 17 aprobadas, 0 fallidas; TAP reportó 12.52 s |
| `flutter build web --release` | Completada; 116.7 s |
| `flutter build apk --debug` | Completada; 456.2 s |

La suite de Firestore tuvo inicialmente un intento fallido porque un proceso del
emulador `demo-smartpantry` ya ocupaba el puerto 8083. Se verificó que el proceso
correspondía a este emulador y se liberó ese PID específico; el reintento terminó
con 17/17 pruebas aprobadas. Los `PERMISSION_DENIED` que aparecen dentro de la
salida son resultados esperados de casos que prueban rechazo de acceso.

El primer run de Actions falló en análisis porque tomó Flutter 3.50.1, donde el
import de Material genera avisos incompatibles con el análisis actual. El
workflow se fijó a Flutter 3.47.9 y el [run 2](https://github.com/ZoeCVtSchool/recepies_app/actions/runs/46642146115)
terminó con todos los pasos aprobados en 8 min 4 s. La cámara, permisos reales, instalación
PWA en HTTPS y sincronización desplegada aún requieren prueba física.

## Lista para completar antes de entregar

1. Completar [`docs/BITACORA_A2.md`](BITACORA_A2.md) con fechas/evidencias
   reales de las etapas del cuatrimestre que no aparecen en Git.
2. Ejecutar el protocolo de cámara, permisos, PWA HTTPS y recuperación de red
   en [`docs/VALIDACION_DISPOSITIVO_PWA.md`](VALIDACION_DISPOSITIVO_PWA.md);
   guardar capturas reales sin datos sensibles.
3. La separación por cuenta fue reportada como probada en el teléfono; guardar
   evidencia visual de cuenta A, cuenta B vacía y regreso a cuenta A.
4. Publicar los cambios locales en GitHub y confirmar el nuevo run de Actions;
   el run exitoso actual corresponde a una revisión anterior.
5. Si se requiere instalabilidad PWA, desplegar en HTTPS, completar Firebase
   Web y documentar primera carga online, instalación y shell offline.
6. Ensayar una demostración que explique arquitectura, reglas por propietario,
   cámara/permisos, pruebas, límites offline y datos locales no cifrados.

## Guía breve para defensa

Mostrar el inicio de sesión; abrir la despensa; permitir cámara; escanear un
código numérico compatible; asignar el nombre; cerrar y volver a abrir la cuenta
para verificar persistencia; probar un código inválido o repetido; explicar que
Firebase protege incidencias mediante UID y reglas, mientras que los datos
locales no están cifrados; finalmente mostrar la PWA, su manifest y el workflow
CI. Aclarar que el catálogo de productos y las funciones de autenticación en
Firebase requieren conexión y que la ejecución remota CI queda pendiente hasta
publicar el proyecto correctamente.
