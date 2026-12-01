from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import letter
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import cm
from reportlab.platypus import (
    SimpleDocTemplate,
    Paragraph,
    Spacer,
    Table,
    TableStyle,
    PageBreak,
)
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont


base_dir = Path(__file__).resolve().parent
output_path = base_dir / "PRACTICAS_13_14.pdf"

font_regular = r"C:\Windows\Fonts\arial.ttf"
font_bold = r"C:\Windows\Fonts\arialbd.ttf"
pdfmetrics.registerFont(TTFont("Arial", font_regular))
pdfmetrics.registerFont(TTFont("Arial-Bold", font_bold))

styles = getSampleStyleSheet()
styles["Title"].fontName = "Arial-Bold"
styles["Title"].fontSize = 18
styles["Title"].leading = 21
styles["Title"].textColor = colors.HexColor("#315C43")

normal = ParagraphStyle(
    "Normal",
    parent=styles["Normal"],
    fontName="Arial",
    fontSize=8.5,
    leading=11,
    textColor=colors.HexColor("#202A22"),
    spaceAfter=5,
)
heading1 = ParagraphStyle(
    "Heading1",
    parent=styles["Heading1"],
    fontName="Arial-Bold",
    fontSize=12,
    leading=14,
    textColor=colors.HexColor("#315C43"),
    spaceBefore=6,
    spaceAfter=4,
)
heading2 = ParagraphStyle(
    "Heading2",
    parent=styles["Heading2"],
    fontName="Arial-Bold",
    fontSize=10,
    leading=12,
    textColor=colors.HexColor("#315C43"),
    spaceBefore=4,
    spaceAfter=3,
)


def paragraph(text):
    return Paragraph(text.replace("`", ""), normal)


def heading(text, level=1):
    style = heading1 if level == 1 else heading2
    return Paragraph(text, style)


def table(data, widths):
    formatted = []
    for row_index, row in enumerate(data):
        formatted.append([
            Paragraph(str(cell).replace("`", ""), normal if row_index else
                      ParagraphStyle(
                          "TableHeader",
                          parent=normal,
                          fontName="Arial-Bold",
                          textColor=colors.white,
                          fontSize=8.5,
                          leading=10,
                      ))
            for cell in row
        ])
    result = Table(formatted, colWidths=widths, repeatRows=1, hAlign="LEFT")
    result.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#315C43")),
        ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
        ("GRID", (0, 0), (-1, -1), 0.5, colors.HexColor("#AAB4AC")),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1),
         [colors.HexColor("#F7F8F4"), colors.white]),
        ("LEFTPADDING", (0, 0), (-1, -1), 5),
        ("RIGHTPADDING", (0, 0), (-1, -1), 5),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
    ]))
    return result


story = [
    Paragraph("PRÁCTICAS 13 Y 14", styles["Title"]),
    Paragraph("Automatización de pruebas y validación continua",
              heading2),
    Spacer(1, 0.15 * cm),
    paragraph(
        "<b>Aplicación:</b> SmartPantry · <b>Versión:</b> 1.0.0+1 · "
        "<b>Tecnología:</b> Flutter/Dart, Firebase Auth y Cloud Firestore"
    ),
]

story += [
    heading("1. Selección de componentes críticos"),
    table(
        [
            ["Componente crítico", "Riesgo prevenido", "Pruebas"],
            ["Validación de acceso y registro",
             "Aceptar datos vacíos, correos inválidos o contraseñas menores al límite.",
             "Validadores, formulario de widget y mensajes de error."],
            ["Comunicación con Firebase Auth",
             "Aceptar credenciales incorrectas o no informar fallos.",
             "SEG-01 y SEG-02 con Auth Emulator."],
            ["Incidencias y alimentos escaneados",
             "Acceso ajeno, pérdida de cambios o mezcla local entre cuentas.",
             "Firestore Emulator y claves locales separadas por UID."],
        ],
        [4.2 * cm, 6.5 * cm, 5.4 * cm],
    ),
    Spacer(1, 0.1 * cm),
    paragraph(
        "La app no contiene una API REST propia. Por ello, la integración usa "
        "Firebase Authentication y Cloud Firestore mediante sus SDK y "
        "emuladores. No se atribuyen códigos HTTP a servicios inexistentes."
    ),
]

story += [
    heading("2. Automatización implementada"),
    heading("Pruebas unitarias", 2),
    paragraph(
        "Las 22 pruebas de lógica cubren correo, contraseña, campos requeridos, "
        "mensajes, códigos GTIN, claves locales por UID, precondiciones de "
        "incidencias y métricas. Una prueba verifica serialización de alimentos "
        "escaneados y agregados, compatibilidad con datos anteriores, además de "
        "siete pruebas widget para acceso, registro y pantalla estrecha. La "
        "suite Flutter suma 32 pruebas."
    ),
    heading("Pruebas de integración", 2),
    paragraph(
        "Siete pruebas de widget verifican validación, envío de datos y mensajes "
        "de error con callbacks controlados. Las 17 pruebas Firebase ejercitan "
        "Authentication, reglas, persistencia, límites y borrado. Adaptan la "
        "integración a la arquitectura SDK→Firebase."
    ),
    heading("PWA y dispositivo", 2),
    paragraph(
        "La cámara Android se integra mediante mobile_scanner y solicita "
        "permisos; el código leído se valida y se guarda por UID, pero su "
        "funcionamiento físico debe comprobarse en el teléfono. Cuatro pruebas "
        "validan el precache, fallback, primera visita sin red y recursos del "
        "service worker. Firebase requiere conexión incluso cuando el shell "
        "PWA está disponible offline."
    ),
]

story += [
    heading("3. Matriz de automatización"),
    table(
        [
            ["ID", "Tipo", "Verificación", "Resultado"],
            ["AUT-01", "Unitaria", "Entradas válidas y resultados esperados", "Aprobada"],
            ["AUT-02", "Unitaria", "Nulo, vacío y espacios", "Aprobada"],
            ["AUT-03", "Unitaria", "Límites y excepciones", "Aprobada"],
            ["AUT-04", "Integración", "Inicio de sesión válido e inválido", "Aprobada"],
            ["AUT-05", "Integración", "Guardado y rechazo por reglas", "Aprobada"],
            ["AUT-06", "Persistencia", "Firestore y claves locales por UID", "Aprobada localmente"],
            ["AUT-07", "CI", "Push/PR, pruebas y builds Web/Android", "Aprobada en run 2"],
            ["AUT-08", "CI", "Ejecución automática después del push", "Aprobada"],
        ],
        [1.4 * cm, 2.4 * cm, 8.7 * cm, 3.6 * cm],
    ),
]

story += [
    PageBreak(),
    heading("4. Resultados de ejecución"),
    table(
        [
            ["Ejecución", "Aprobadas", "Fallidas", "Tiempo"],
            ["flutter analyze lib test (actual)", "Sin problemas", "0", "10.6 s"],
            ["flutter test (actual)", "32", "0", "5 s observados"],
            ["npm run test:pwa", "4", "0", "0.24 s TAP"],
            ["npm run test:rules", "17", "0", "TAP 12.52 s"],
            ["flutter build apk --debug (actual)", "APK", "0", "67.0 s"],
            ["flutter build web --release (actual)", "Build", "0", "890.3 s"],
            ["GitHub Actions, revisión anterior", "Todos", "0", "Run 2: 8 min 4 s"],
        ],
        [5.5 * cm, 3.3 * cm, 2.5 * cm, 4.8 * cm],
    ),
    Spacer(1, 0.12 * cm),
    paragraph(
        "Las ejecuciones locales actuales de análisis y Flutter no tuvieron "
        "fallos. La suite PWA ampliada aprobó sus cuatro casos. Los mensajes "
        "PERMISSION_DENIED registrados "
        "por el emulador corresponden a casos que deben rechazar operaciones "
        "ajenas o anónimas. El análisis de Dart confirmó «No issues found!»."
    ),
    paragraph(
        "Las lecturas SDK al emulador midieron 27.53, 33.42 y 20.26 ms "
        "(media 27.07 ms); son tiempos locales, no métricas de Firebase remoto. "
        "Un get directo de un documento inexistente fue denegado correctamente "
        "por las reglas owner-only; se adaptó el caso a una consulta filtrada "
        "por propietario sin resultados, sin debilitar las reglas."
    ),
    paragraph(
        "Un intento no pudo iniciar porque el emulador demo-smartpantry ya "
        "ocupaba el puerto 8083. Se verificó el proceso específico, se liberó y "
        "el reintento completó las 17 pruebas."
    ),
    heading("Errores encontrados y correcciones"),
    paragraph(
        "Durante la preparación previa se corrigieron imports incompatibles de "
        "Firebase y se fijó @grpc/grpc-js a una versión compatible. Se resolvió "
        "el conflicto de puertos mediante Auth 9099 y Firestore 8083."
    ),
]

story += [
    heading("5. Integración continua"),
    paragraph(
        "El archivo .github/workflows/ci.yml se activa con push y pull_request. "
        "Instala Java, Flutter y Node.js; ejecuta análisis, pruebas Flutter, "
        "builds Web/Android, pruebas PWA y Firebase Emulator. No usa claves ni "
        "datos reales de producción."
    ),
    paragraph(
        "<b>Evidencia CI:</b> el proyecto está publicado en "
        '<link href="https://github.com/ZoeCVtSchool/recepies_app/actions/runs/46642146115" '
        'color="#315C43"><u>run 2 de GitHub Actions</u></link>, activado por '
        "push a main, terminó con éxito en análisis, 30 pruebas Flutter, builds "
        "Web/Android, PWA y Firebase Emulator. El run inicial detectó que Flutter "
        "3.50.1 reportaba el import Material como deprecado; se fijó CI a Flutter "
        "3.47.9, versión validada localmente. Este run antecede a los cambios "
        "locales actuales; falta publicar para obtener un run nuevo."
    ),
]

story += [
    heading("6. Conclusiones"),
    paragraph(
        "La automatización convierte validaciones y reglas de seguridad en "
        "comprobaciones repetibles. Las pruebas unitarias detectan entradas "
        "inválidas antes de que afecten la interfaz; las pruebas de widgets "
        "verifican comunicación y retroalimentación; y los emuladores previenen "
        "regresiones de autenticación y propiedad de datos."
    ),
    paragraph(
        "Al ejecutarse en CI, las pruebas deben aprobarse después de cada "
        "modificación antes de integrar el cambio. La evidencia actual demuestra "
        "el funcionamiento local y la preparación del pipeline; todavía debe "
        "completarse el push final para obtener la ejecución remota y conservar "
        "la trazabilidad en GitHub."
    ),
]

doc = SimpleDocTemplate(
    str(output_path),
    pagesize=letter,
    rightMargin=1.8 * cm,
    leftMargin=1.8 * cm,
    topMargin=1.3 * cm,
    bottomMargin=1.3 * cm,
    title="Prácticas 13 y 14 - Automatización y validación continua",
    author="SmartPantry",
)


def footer(canvas, document):
    canvas.saveState()
    canvas.setFont("Arial", 8)
    canvas.setFillColor(colors.HexColor("#778078"))
    canvas.drawString(
        1.8 * cm,
        1.0 * cm,
        "SmartPantry · Prácticas 13 y 14",
    )
    canvas.drawRightString(
        letter[0] - 1.8 * cm,
        1.0 * cm,
        f"Página {document.page}",
    )
    canvas.restoreState()


doc.build(story, onFirstPage=footer, onLaterPages=footer)
print(output_path)
