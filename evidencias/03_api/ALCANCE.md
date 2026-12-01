# Evidencia WEB/API

## Alcance del código

El proyecto no implementa backend ni endpoints REST propios. Es una aplicación
Flutter para web/móvil que usa Firebase Authentication y Cloud Firestore
directamente mediante sus SDK. Firebase/Firestore son servicios externos al
código de servidor de este repositorio.

Por este motivo, Postman/Newman no puede probar rutas CRUD locales inexistentes,
y no se asignan códigos HTTP ficticios a rechazos de reglas. La autorización se
verifica con la suite `test/firestore.rules.test.mjs` y códigos del SDK.

## Evidencia disponible

- `flutter build web`: compilación de la interfaz completada.
- Reglas: casos SEG-01 a SEG-10 y DB-09 a DB-12 en el emulador, con 17 pruebas
  aprobadas y cero fallidas. Las lecturas cronometradas son solo al emulador
  local; no son mediciones de un endpoint remoto.

## Pendiente

Si la entrega exige necesariamente tres endpoints HTTP, solicitar al docente si
Firestore SDK y sus reglas cuentan como backend. De lo contrario se requiere
diseñar e implementar una API propia antes de probar 200/201/400/401/403/404/409/
422/500. No medir Hosting como si fuera el endpoint de escritura Firestore.
