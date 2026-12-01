# Firestore/Auth Emulator — resultado de reglas

- Proyecto emulado: `demo-smartpantry`
- Firestore Emulator: `127.0.0.1:8083`
- Auth Emulator: `127.0.0.1:9099`
- Comando: `npm run test:rules`
- Resultado más reciente: **17 pruebas aprobadas, 0 fallidas**
- Evidencia completa: `practice11_rules_run_latest.txt` (incluye el timestamp
  del emulador y el tiempo total de ejecución).
- Duración total del comando: **33.05 s**; duración reportada por TAP:
  **7.98 s**.
- Lecturas SDK locales: **26.14, 30.00 y 22.76 ms**; media **26.30 ms**.
  Son medidas de loopback al emulador y no representan Firebase remoto ni la
  latencia de internet.

Casos cubiertos:

- SEG-01 a SEG-10: autenticación válida/inválida, alta propia, UID suplantado,
  lectura/actualización/eliminación ajena, actualización propia, cambio del
  propietario y acceso sin sesión.
- DB-02/04/06/08: cada usuario opera sobre sus propios documentos.
- DB-03/05: consultas sin filtro propietario y lecturas cruzadas denegadas.
- DB-07: actualizaciones parciales concurrentes conservan campos diferentes.
- DB-09: Firestore rechaza campos incompletos y valores fuera de rango.
- DB-10: consulta del propietario con documento existente y sin coincidencias.
- DB-11: eliminación propia confirmada.
- DB-12: tres lecturas autenticadas cronometradas contra el emulador local.

Las reglas rechazan los intentos no autorizados con `permission-denied`; los
mensajes de ese código durante las pruebas son esperados. Esto valida el
emulador local, no una publicación o configuración remota de Firebase.

Consultas de rendimiento en Firestore real, transacción del cliente Flutter
contra emulador y verificaciones en dos dispositivos todavía deben ejecutarse
para completar las fases DB/NET. La consulta de un ID inexistente se prueba con
una query owner-filtered que no devuelve resultados: las reglas deniegan
correctamente un `get` directo sin propietario verificable, y no se debilitaron.
