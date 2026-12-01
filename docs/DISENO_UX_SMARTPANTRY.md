# Diseño de interfaz y experiencia de usuario — B2

**Proyecto:** SmartPantry · **Estudiante:** Sanra Zoé Cabrera Velázquez ·
**Grupo:** IDGS16

## Wireframes de baja fidelidad

El prototipo describe tres estados móviles coherentes con la aplicación:
acceso, despensa vacía para una cuenta nueva y lectura de código. La vista de
despensa refleja el comportamiento implementado: no se muestran alimentos
precargados al iniciar una cuenta nueva; la persona puede agregarlos o
escanearlos.

![Wireframes móviles de SmartPantry](WIREFRAMES_SMARTPANTRY.svg)

El SVG se puede abrir en un navegador o editor vectorial desde
`docs/WIREFRAMES_SMARTPANTRY.svg`.

## Criterios de interacción

| Pantalla/estado | Objetivo | Elementos y respuesta |
|---|---|---|
| Acceso | Permitir que la persona entre o cree una cuenta | Campos de correo y contraseña; errores visibles; acción para crear cuenta |
| Despensa vacía | Explicar que aún no hay alimentos propios | Mensaje vacío con acciones claras para agregar o escanear |
| Despensa con alimentos | Consultar alimentos guardados por la cuenta activa | Elementos locales asociados al UID; no compartirlos con otra sesión |
| Escáner | Guiar la lectura y explicar fallos | Marco de enfoque; instrucción breve; aviso ante permiso denegado, cámara no compatible o código no válido |

La app adapta el ancho del contenido y tiene una prueba de widget para un
viewport de 320×640. Este artefacto documenta la intención visual; no equivale
a una prueba de usabilidad ni demuestra el funcionamiento real de la cámara.

## Guion de validación de usabilidad

No se ha realizado una sesión con participantes en esta entrega. Si el docente
solicita evidencia de usabilidad, registra observaciones reales sin incluir
contraseñas, correos completos u otros datos personales.

1. Crear o iniciar sesión y localizar la despensa.
2. Explicar qué significa que esté vacía y agregar un alimento.
3. Encontrar cómo escanear un código y responder a un permiso denegado.
4. Cerrar sesión, entrar con otra cuenta y comprobar que la despensa está vacía.
5. Registrar dudas, errores, duración y cambios sugeridos.

| Participante/código anónimo | Fecha | Tarea | Resultado observado | Cambio propuesto |
|---|---|---|---|---|
| Pendiente de prueba real |  |  |  |  |
| Pendiente de prueba real |  |  |  |  |

**Estado B2:** wireframes y criterios documentados; evaluación con usuarios
pendiente si forma parte de la evaluación del curso.
