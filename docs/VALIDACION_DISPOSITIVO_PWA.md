# Protocolo de validación física y recuperación

Este protocolo prepara evidencia para C3–C4, D1–D4 y E3. Las pruebas que
requieren un teléfono, navegador instalado o un sitio HTTPS deben completarse
en ese entorno. No se marcan aprobadas por el hecho de que el APK compile o el
service worker pase una simulación.

## Registro de ejecución

- Fecha/hora:
- Dispositivo y versión del sistema:
- Navegador y versión:
- URL HTTPS de la PWA (si aplica):
- Cuenta de prueba: usar una cuenta sin datos personales reales:
- Responsable:

## Cámara y permisos — D1, D2 y D4

1. En Android, abre la aplicación e inicia sesión.
2. Abre **Despensa → Escanear** y concede el permiso de cámara.
3. Enfoca un código EAN/UPC compatible. Comprueba que se valida, solicita el
   nombre y aparece únicamente en la cuenta activa.
4. Cierra sesión, entra con otra cuenta y confirma que el alimento no aparece.
5. En ajustes de Android, deniega o revoca el permiso; vuelve al escáner y
   comprueba que muestra una indicación útil y permite recuperarse al conceder
   el permiso.
6. Prueba un código ilegible/no compatible y confirma que la aplicación no lo
   registra como alimento.

| Caso | Esperado | Resultado real | Evidencia (captura/video sin datos sensibles) |
|---|---|---|---|
| Permitir cámara y leer código compatible | Leer, pedir nombre y guardar en la cuenta actual | Pendiente de ejecución física | Pendiente |
| Cambiar de cuenta | La despensa de la cuenta nueva no contiene ese alimento | La estudiante reportó separación por cuenta; adjuntar captura de la prueba | Pendiente |
| Denegar/revocar permiso | Explicar el permiso y no cerrar la app inesperadamente | Pendiente de ejecución física | Pendiente |
| Código no compatible | Avisar y no guardar el producto | Pendiente de ejecución física | Pendiente |

## Instalación y offline PWA — C3–C4

1. Con acceso autorizado al proyecto Firebase, compila y publica Hosting:

   ```powershell
   flutter build web --release --dart-define-from-file=firebase_config.json
   firebase deploy --only hosting --project <FIREBASE_PROJECT_ID>
   ```

   Sustituye el marcador por el ID del proyecto (no por una API key). El
   despliegue no se ha ejecutado desde esta tarea; requiere autenticarse con
   Firebase CLI y contar con autorización para publicar en ese Hosting.
2. Abre el dominio HTTPS de Hosting y comprueba que la configuración Firebase
   Web corresponde a ese proyecto.
3. Abre la URL con conexión, espera a que cargue el contenido y el service
   worker quede activo.
4. Instala la PWA desde la opción del navegador y vuelve a abrirla desde el
   icono instalado.
5. Desconecta temporalmente la red y confirma que abre el shell ya almacenado.
   Anota que la autenticación y Firestore requieren conexión.
6. Restaura la red y verifica que la app vuelve a funcionar sin perder la
   despensa local de la cuenta.

| Verificación | Resultado real | Evidencia |
|---|---|---|
| Primera carga HTTPS con red | Pendiente de publicación y prueba | Pendiente |
| Instalación desde navegador | Pendiente de prueba física | Pendiente |
| Reapertura offline del shell | Las pruebas simuladas cubren el fallback; verificación física pendiente | Pendiente |
| Recuperación al restaurar la red | Pendiente de prueba física | Pendiente |

## Recuperación y manejo de errores — E3

La suite automatizada cubre fallback offline de navegación y recursos, además
de respuestas de error de autenticación y fallos de persistencia notificados
en la interfaz. Complementa estas pruebas simuladas con una desconexión real:
desconecta internet durante la navegación, observa el mensaje, restaura la red
y confirma que la app recupera la sesión/servicio sin reportar operaciones no
confirmadas como exitosas.

No se deben guardar capturas que expongan contraseñas, tokens ni configuración
Firebase.
