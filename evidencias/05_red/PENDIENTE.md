# Evidencia de red

Todavía no se registran métricas de la red del usuario ni de Firebase Hosting.
El smoke test de `tool/measure_white_box.ps1` contra localhost solo comprueba que
la herramienta escribe sus campos correctamente; no representa latencia de
Internet, Hosting o Firestore.

Cuando exista una URL propia/autorizada, ejecutar 20 pings y 10 solicitudes HTTP
con la ficha de conexión/dispositivo. Adjuntar el JSON generado y revisar los
códigos de respuesta, tamaño y tiempos antes de concluir.

La subida y carga concurrente requieren un endpoint autorizado preparado para
recibir datos. No enviar POST ni pruebas de carga a Firebase Hosting o producción
sin un endpoint/permiso específico.
