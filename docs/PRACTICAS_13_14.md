# Prácticas 13 y 14 — SmartPantry

## Automatización de pruebas y validación continua

**Aplicación:** SmartPantry · **Versión:** 1.0.0+1 · **Plataforma:** Flutter
(web y móvil) · **Servicios:** Firebase Authentication y Cloud Firestore.

Esta adaptación toma como antecedente la auditoría de la
[Práctica 11](WHITE_BOX_AUDIT.md). SmartPantry no implementa API REST propia:
la app se comunica con Firebase mediante sus SDK. Por eso, las pruebas de
integración verifican el intercambio entre cliente SDK, Authentication,
Firestore y sus reglas usando emuladores. No se inventan códigos HTTP ni
resultados de un servidor propio inexistente.

## 1. Componentes críticos y riesgo identificado

| Componente | Selección para SmartPantry | Riesgo / antecedente de Práctica 11 |
|---|---|---|
| Función de la app | Validación de inicio de sesión y registro | **WB-F01 (resuelto):** las pruebas anteriores dependían de cuentas demo; se reemplazaron por pruebas de formulario con callbacks controlados, para validar la interfaz sin depender de un servicio remoto. |
| Comunicación | Firebase Authentication y Firestore desde la app | Una credencial incorrecta, una sesión anónima o un usuario que intente acceder a registros ajenos no debe considerarse una operación exitosa. |
| Persistencia | Incidencias en Firestore y artículos escaneados en almacenamiento local | Las reglas deben restringir documentos al propietario; los artículos escaneados no deben mezclarse entre cuentas ni perderse al reiniciar. |

**Riesgo corregido:** WB-F02 observó que los mensajes locales usaban una clave
compartida por todas las cuentas del mismo navegador. Ahora se guardan bajo
`smartpantry_messages_<UID>` y los alimentos escaneados bajo
`smartpantry_scanned_pantry_<UID>`. La lógica prueba que las claves difieren por
UID. Los valores siguen siendo locales y no están cifrados; no se migró el
historial heredado porque no se puede atribuir a una cuenta de forma segura.

## 2. Pruebas unitarias

`test/white_box_logic_test.dart` contiene **22 pruebas** de lógica de negocio.
Incluye validación de campos, correo y contraseña; envío de mensaje con o sin
adjunto; creación determinista del ID de incidencia; precondiciones de alta y
edición; validación de códigos de barras compatibles; separación de claves
locales por UID; y cálculo de métricas.

Casos cubiertos: entrada válida, nula/vacía o con espacios; límite de contraseña
de 5/6 caracteres; clave nueva, duplicada y edición; validación de GTIN;
cálculo esperado; y excepciones `ArgumentError` para muestras vacías, bytes
negativos y duración cero. `coverage/lcov.info` registra 47/47 líneas ejecutables
para `white_box_logic.dart`; corresponde solo a ese módulo, no a toda la app.

`test/pantry_item_test.dart` verifica que el código de barras se conserva al
serializar/restaurar un alimento escaneado. `test/widget_test.dart` agrega
**7 pruebas** de interfaz: login vacío, errores de credenciales/conexión, envío
del login, validación/envío del registro y layout en un viewport de 320×640. En
total, la suite Flutter ejecuta **30 pruebas**.

## 3. Pruebas de integración y persistencia

`test/firestore.rules.test.mjs` incluye **17 pruebas** con Firebase Auth y
Firestore Emulator. Verifican: autenticación válida e inválida (`SEG-01/02`);
creación de incidencia propia (`SEG-03`); rechazo de suplantación, lectura,
actualización y eliminación de datos ajenos (`SEG-04–07`); actualización propia
y conservación del propietario (`SEG-08/09`); rechazo de acceso anónimo
(`SEG-10`); sincronización de documentos por cuenta; denegación de consultas
sin propietario; validación de campos/rangos; consulta propia sin coincidencias;
eliminación propia verificada; actualización parcial concurrente; y tres
mediciones recientes de lecturas al emulador (27.53, 33.42 y 20.26 ms, media
27.07 ms).
Estas mediciones son loopback al emulador local, no Firebase remoto.

La suite prueba operaciones reales del SDK y reglas locales, pero **no es una
prueba end-to-end del widget Flutter contra Firebase**, ni certifica un
proyecto remoto. La persistencia se verifica leyendo de nuevo los documentos
escritos en el emulador.

`test/pwa_service_worker.test.mjs` incluye **3 pruebas** del precache de
recursos Flutter, fallback de navegación offline y recuperación de recursos
estáticos desde caché. No afirma que autenticación o Firestore funcionen sin red.

<!-- pagebreak -->

## 4. Matriz de automatización

| ID | Tipo | Caso adaptado al proyecto | Resultado |
|---|---|---|---|
| AUT-01 | Unitaria | Entrada válida y resultado esperado de validadores | Aprobada |
| AUT-02 | Unitaria | Entradas nulas, vacías y espacios en blanco | Aprobada |
| AUT-03 | Unitaria | Límites y excepciones de lógica/métricas | Aprobada |
| AUT-04 | Integración | Authentication: credencial válida e inválida | Aprobada en emulador |
| AUT-05 | Integración | Firestore: autorización, rechazo y actualización propia | Aprobada en emulador |
| AUT-06 | Persistencia | Guardar y volver a leer incidencias; claves locales por UID | Aprobada en emulador y pruebas unitarias |
| AUT-07 | CI | Workflow para `push`/`pull_request`, análisis, pruebas, builds Web/Android y Firebase Emulator | Configurado y aprobado en GitHub Actions |
| AUT-08 | CI | Evidencia de ejecución automática posterior a un push | Aprobada; [run 2 exitoso](https://github.com/ZoeCVtSchool/recepies_app/actions/runs/46642146115) |

## 5. Validación y resultados

Las ejecuciones registradas en este entorno (Windows x64; Flutter 3.47.9,
Dart 3.13.7 y Node.js 20.20.0) dieron:

| Comando | Aprobadas | Fallidas | Tiempo total observado |
|---|---:|---:|---:|
| `flutter analyze lib test` | Sin problemas | 0 | 71.9 s |
| `flutter test --coverage` | 30 | 0 | El runner reportó 8 s |
| `npm run test:pwa` | 3 | 0 | TAP reportó 1.95 s |
| `npm run test:rules` | 17 | 0 | TAP reportó 12.52 s |
| `flutter build web --release` | Build completado | 0 | 116.7 s |
| `flutter build apk --debug` | APK generado | 0 | 456.2 s |
| GitHub Actions, `push` en `main` | Todos los pasos aprobados | 0 | [Run 2](https://github.com/ZoeCVtSchool/recepies_app/actions/runs/46642146115) |

Las salidas `PERMISSION_DENIED` del emulador son respuestas esperadas de las
pruebas que verifican rechazos de acceso, no pruebas fallidas. No se reportan
fallos en estas ejecuciones. La Práctica 11 registra como corrección previa de
WB-F01 la sustitución de dependencias de cuentas demo por callbacks controlados.
La suite actual tiene 30 pruebas Flutter aprobadas. En esta adaptación se
aislaron datos locales por UID, se añadió la integración de cámara y se configuró
el precache PWA. No se atribuyen a esta entrega las correcciones anteriores de
imports Firebase ni de `@grpc/grpc-js`.

La suite de Firestore se amplió para cubrir entradas incompletas/fuera de rango,
una consulta autenticada sin resultados y borrado propio confirmado. Un `get`
directo de documento inexistente fue denegado correctamente por las reglas
owner-only; la prueba se ajustó a una consulta filtrada por UID, sin debilitar
la política. En una repetición, la suite no pudo arrancar porque un proceso del
emulador ocupaba el puerto 8083; se verificó que correspondía al proyecto
`demo-smartpantry`, se liberó ese proceso concreto y la ejecución siguiente
completó las 17 pruebas. Los resultados recientes están resumidos en
`evidencias/07_rubrica/validacion_final.md`; las evidencias históricas están en
`evidencias/02_movil/practice11_flutter_run_latest.txt` y
`evidencias/04_db/practice11_rules_run_latest.txt`.

El primer run remoto detectó que Flutter `stable` instaló la versión 3.50.1,
donde el import `package:flutter/material.dart` ya genera avisos incompatibles
con el análisis configurado. Se fijó el workflow a Flutter 3.47.9, la versión
probada localmente. El run 2 terminó exitosamente: análisis, 30 pruebas
Flutter, build Web, APK Android, prueba PWA y Firebase Emulator.

**Reproducción local:**

```sh
flutter analyze lib test
flutter test --coverage
npm run test:pwa
npm run test:rules
flutter build web --release
flutter build apk --debug
```

## 6. Pipeline, evidencia y limitaciones

El pipeline está en `.github/workflows/ci.yml`. Se activa en cada `push` y
`pull_request`; prepara Java, Flutter y Node, ejecuta análisis Dart, pruebas
Flutter con cobertura, builds Web/Android, pruebas del service worker y pruebas
de Auth/Firestore Emulator. No requiere credenciales Firebase de producción.

**Evidencia automática:** el proyecto se publicó en
[`ZoeCVtSchool/recepies_app`](https://github.com/ZoeCVtSchool/recepies_app).
El push a `main` activó el workflow y el [run 2 terminó en success](https://github.com/ZoeCVtSchool/recepies_app/actions/runs/46642146115).
El run inicial fallido está corregido al fijar Flutter 3.47.9. El commit que
actualiza esta evidencia también dispara CI por el evento `push`.

## 7. Conclusión técnica

La suite convierte validaciones, mensajes de autenticación y reglas de
propiedad/persistencia en verificaciones repetibles. Así, los cambios futuros
pueden detectar regresiones antes de integrarse: las pruebas unitarias aíslan
la lógica, las de widget verifican la experiencia del login y los emuladores
comprueban la interacción con Firebase sin modificar datos reales. CI permite
ejecutarlas automáticamente en cada cambio. La validación local y el run remoto
están aprobados. El riesgo WB-F02 se mitigó separando claves por UID; el
almacenamiento local continúa sin cifrado.
