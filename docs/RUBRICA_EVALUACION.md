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
La aplicación reúne una despensa demostrativa, ideas de recetas y una lista de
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
| **A2. Seguimiento de avances durante el cuatrimestre** | Pendiente parcial | Se puede demostrar el estado actual y sus pruebas, pero el historial completo de avances por fecha/cuatrimestre no está en el proyecto. Debe completarlo la estudiante con bitácora, entregas o commits reales; no se reconstruye de memoria. |
| **A3. Evidencia de decisiones y cambios** | Documentado para esta entrega | Las decisiones de usar cámara, validar GTIN, guardar localmente por UID, limitar el offline a recursos estáticos y no migrar el historial ambiguo se explican en la sección siguiente. La cronología anterior sigue pendiente. |
| **B1. Diseño de arquitectura** | Documentado | Diagrama anterior y `docs/INFORME_TECNICO_SMARTPANTRY.md`; aplicación Flutter cliente, Firebase Auth/Firestore y almacenamiento local por UID. |
| **B2. Diseño de interfaz y experiencia de usuario** | Parcial | Navegación móvil y adaptación a viewport de 320×640 están implementadas y una prueba de widget pasa. No hay prototipo/wireframes ni prueba de usabilidad con participantes. |
| **C1. Funcionamiento de la aplicación** | Parcial | Las compilaciones Web release y Android debug terminan correctamente; 30 pruebas Flutter pasan. Despensa inicial, recetas y compras siguen siendo demostrativas/locales y no se afirma que todas estén persistidas. |
| **C2. Manifiesto y configuración PWA** | Implementado | `web/manifest.json`, título, metadatos, iconos, display standalone y registro de `web/smartpantry-sw.js`. |
| **C3. Service Worker y funcionamiento offline** | Implementado con alcance limitado | El worker precarga shell y recursos Flutter, responde a navegación offline desde caché y prueba el fallback con 3 pruebas automatizadas. La primera carga requiere red; autenticación y Firestore no funcionan sin conexión. La verificación física de instalación en Hosting HTTPS queda pendiente. |
| **C4. Diseño responsivo e instalabilidad** | Parcial | Se limita el ancho de contenido y existe prueba a 320×640; manifest y service worker están listos para contexto seguro. No se verificó la instalación en un dominio HTTPS publicado ni en distintos modelos de teléfono. |
| **D1. Comunicación con el dispositivo inteligente** | Parcial | `mobile_scanner` integra la cámara del dispositivo Android. El APK compila, pero la captura real aún debe probarse con el teléfono de la estudiante. |
| **D2. Uso de capacidades o sensores** | Parcial | El escáner usa la cámara; no se añadieron otros sensores. Compilar no demuestra lectura real del sensor, por lo que queda pendiente la prueba física. |
| **D3. Intercambio y procesamiento de información** | Implementado localmente | Se acepta código numérico de 8, 12, 13 o 14 dígitos, se evita duplicar códigos y se guarda código/nombre por UID. El nombre es manual; no existe consulta a catálogo ni intercambio con API de productos. |
| **D4. Manejo de permisos y compatibilidad** | Parcial | Android declara permiso CAMERA y hardware opcional; iOS incluye descripción de uso; el escáner muestra errores de permiso/no compatibilidad. Falta comprobar permitir/denegar en dispositivo y cámara web mediante HTTPS. |
| **E1. Protección de información y autenticación** | Parcial | Firebase Authentication y reglas Firestore restringen incidencias al propietario. Mensajes y artículos locales usan claves por UID, pero SharedPreferences no cifra los datos. No se describe como cifrado ni protección contra acceso al dispositivo. |
| **E2. Pruebas y validación** | Implementado localmente | `flutter analyze lib test` sin problemas; 30 pruebas Flutter, 17 pruebas Auth/Firestore Emulator y 3 pruebas PWA aprobadas. El workflow está configurado; falta una ejecución remota de GitHub Actions. |
| **E3. Rendimiento, estabilidad y recuperación** | Parcial | Hay validación de errores de autenticación, permisos Firestore, lectura de cámara y almacenamiento; la PWA conserva el shell estático. No hay prueba de carga contra servicio desplegado ni mediciones físicas de rendimiento. |
| **F1. Demostración funcional** | Pendiente de presentación | Requiere que la estudiante presente la app y pruebe cámara, persistencia, responsive y los límites sin conexión. Esta evidencia no se puede generar en su nombre. |
| **F2. Dominio técnico y respuestas** | Pendiente de presentación | Requiere explicación oral. Se propone una guía de defensa al final, pero no equivale a la evaluación docente. |

## Decisiones y cambios de esta adaptación

| Decisión/cambio | Motivo | Verificación o límite |
|---|---|---|
| Añadir escaneo de código de barras con `mobile_scanner` | Integrar una capacidad física disponible en el teléfono Android | APK compilado; lectura en el teléfono aún pendiente |
| Aceptar GTIN numérico de 8, 12, 13 y 14 dígitos | Rechazar entradas vacías, alfabéticas o de longitud no compatible | Pruebas unitarias en `test/white_box_logic_test.dart` |
| Pedir el nombre después del escaneo | No existe catálogo de productos ni API propia | Persistencia local; el nombre no se obtiene del código |
| Guardar mensajes y productos escaneados con clave por UID | Prevenir mezcla accidental entre cuentas en el mismo navegador/dispositivo | Prueba de separación de claves; almacenamiento local sin cifrado |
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

No se afirma una ejecución de GitHub Actions: la carpeta no está conectada a un
repositorio Git del proyecto. Tampoco se afirma que cámara, permiso real,
instalación en HTTPS o sincronización desplegada hayan sido probados físicamente.

## Lista para completar antes de entregar

1. Abrir la app en el teléfono Android, permitir la cámara y escanear un código
   compatible; repetir denegando el permiso y guardar evidencia de ambos casos.
2. Cerrar sesión y entrar con otra cuenta para verificar separación local; no
   presentar SharedPreferences como cifrado.
3. Publicar en el repositorio correcto, ejecutar un `push` y guardar el enlace o
   captura de un run exitoso de GitHub Actions.
4. Completar A2 con fechas, avances y fuentes reales del cuatrimestre.
5. Instalar la PWA desde un origen HTTPS, hacer una primera carga online y luego
   comprobar el shell sin red; registrar qué funciones requieren Firebase.
6. Ensayar una demostración que explique arquitectura, reglas por propietario,
   cámara/permisos, pruebas, limitaciones offline y datos locales.

## Guía breve para defensa

Mostrar el inicio de sesión; abrir la despensa; permitir cámara; escanear un
código numérico compatible; asignar el nombre; cerrar y volver a abrir la cuenta
para verificar persistencia; probar un código inválido o repetido; explicar que
Firebase protege incidencias mediante UID y reglas, mientras que los datos
locales no están cifrados; finalmente mostrar la PWA, su manifest y el workflow
CI. Aclarar que el catálogo de productos y las funciones de autenticación en
Firebase requieren conexión y que la ejecución remota CI queda pendiente hasta
publicar el proyecto correctamente.
