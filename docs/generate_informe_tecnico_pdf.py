from html import escape
from pathlib import Path
import re

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER
from reportlab.lib.pagesizes import letter
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import (
    Image,
    PageBreak,
    Paragraph,
    Preformatted,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)


base_dir = Path(__file__).resolve().parent
source_path = base_dir / "INFORME_TECNICO_SMARTPANTRY.md"
output_path = base_dir / "INFORME_TECNICO_SMARTPANTRY.pdf"


def parse_front_matter(lines):
    if not lines or lines[0].strip() != "---":
        raise ValueError("El informe debe iniciar con metadatos YAML.")

    metadata = {}
    end_index = None
    for index in range(1, len(lines)):
        if lines[index].strip() == "---":
            end_index = index + 1
            break
        if ":" in lines[index]:
            key, value = lines[index].split(":", 1)
            metadata[key.strip()] = value.strip().strip('"')

    if end_index is None:
        raise ValueError("No se encontró el cierre de los metadatos YAML.")
    return metadata, lines[end_index:]


def inline_markup(text):
    value = escape(text, quote=False)
    value = re.sub(
        r"\[([^\]]+)\]\((https?://[^)]+)\)",
        lambda match: (
            f'<link href="{escape(match.group(2), quote=True)}" '
            f'color="#315C43"><u>{match.group(1)}</u></link>'
        ),
        value,
    )
    value = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", value)
    value = re.sub(r"`([^`]+)`", r'<font name="Courier">\1</font>', value)
    return value


styles = getSampleStyleSheet()
normal = ParagraphStyle(
    "ReportBody",
    parent=styles["BodyText"],
    fontName="Helvetica",
    fontSize=8.5,
    leading=11,
    textColor=colors.HexColor("#202A22"),
    spaceAfter=5,
)
heading_styles = {
    1: ParagraphStyle(
        "ReportHeading1",
        parent=styles["Heading1"],
        fontName="Helvetica-Bold",
        fontSize=16,
        leading=19,
        textColor=colors.HexColor("#315C43"),
        spaceBefore=10,
        spaceAfter=6,
    ),
    2: ParagraphStyle(
        "ReportHeading2",
        parent=styles["Heading2"],
        fontName="Helvetica-Bold",
        fontSize=12,
        leading=15,
        textColor=colors.HexColor("#315C43"),
        spaceBefore=8,
        spaceAfter=4,
    ),
    3: ParagraphStyle(
        "ReportHeading3",
        parent=styles["Heading3"],
        fontName="Helvetica-Bold",
        fontSize=10,
        leading=12,
        textColor=colors.HexColor("#315C43"),
        spaceBefore=6,
        spaceAfter=3,
    ),
}
table_body = ParagraphStyle(
    "ReportTableBody",
    parent=normal,
    fontSize=7.2,
    leading=9,
    spaceAfter=0,
)
table_header = ParagraphStyle(
    "ReportTableHeader",
    parent=table_body,
    fontName="Helvetica-Bold",
    textColor=colors.white,
)
code_style = ParagraphStyle(
    "ReportCode",
    parent=normal,
    fontName="Courier",
    fontSize=7,
    leading=9,
    leftIndent=8,
    backColor=colors.HexColor("#F2F4F1"),
)
cover_title = ParagraphStyle(
    "ReportCoverTitle",
    parent=styles["Title"],
    fontName="Helvetica-Bold",
    fontSize=24,
    leading=29,
    alignment=TA_CENTER,
    textColor=colors.HexColor("#315C43"),
    spaceAfter=12,
)
cover_subtitle = ParagraphStyle(
    "ReportCoverSubtitle",
    parent=normal,
    fontSize=13,
    leading=17,
    alignment=TA_CENTER,
)


def is_table_separator(line):
    cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
    return bool(cells) and all(re.fullmatch(r":?-{3,}:?", cell) for cell in cells)


def make_table(rows, page_width):
    column_count = len(rows[0])
    formatted = []
    for row_index, row in enumerate(rows):
        style = table_header if row_index == 0 else table_body
        formatted.append(
            [Paragraph(inline_markup(cell), style) for cell in row]
        )

    result = Table(
        formatted,
        colWidths=[page_width / column_count] * column_count,
        repeatRows=1,
        hAlign="LEFT",
    )
    result.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#315C43")),
                ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#AAB4AC")),
                ("VALIGN", (0, 0), (-1, -1), "TOP"),
                (
                    "ROWBACKGROUNDS",
                    (0, 1),
                    (-1, -1),
                    [colors.HexColor("#F7F8F4"), colors.white],
                ),
                ("LEFTPADDING", (0, 0), (-1, -1), 4),
                ("RIGHTPADDING", (0, 0), (-1, -1), 4),
                ("TOPPADDING", (0, 0), (-1, -1), 4),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
            ]
        )
    )
    return result


def footer(canvas, document):
    canvas.saveState()
    canvas.setFont("Helvetica", 8)
    canvas.setFillColor(colors.HexColor("#778078"))
    canvas.drawString(1.8 * cm, 1.0 * cm, "SmartPantry · Informe técnico")
    canvas.drawRightString(letter[0] - 1.8 * cm, 1.0 * cm, str(document.page))
    canvas.restoreState()


lines = source_path.read_text(encoding="utf-8").splitlines()
metadata, content = parse_front_matter(lines)
logo_path = (base_dir / metadata["logo"]).resolve()
if not logo_path.is_file():
    raise FileNotFoundError(f"No se encontró el logo institucional: {logo_path}")

page_width = letter[0] - 3.6 * cm
story = [
    Spacer(1, 1.2 * cm),
    Image(str(logo_path), width=4.2 * cm, height=4.2 * cm, kind="proportional"),
    Spacer(1, 0.8 * cm),
    Paragraph(escape(metadata["institution"]), cover_subtitle),
    Spacer(1, 0.8 * cm),
    Paragraph(escape(metadata["title"]), cover_title),
    Paragraph("Documento técnico del proyecto", cover_subtitle),
    Spacer(1, 1.3 * cm),
    Paragraph(
        f"<b>Estudiante:</b> {escape(metadata['author'])}<br/>"
        f"<b>Grupo:</b> {escape(metadata['group'])}<br/>"
        f"<b>Programa:</b> {escape(metadata['program'])}<br/>"
        f"<b>Fecha:</b> {escape(metadata['date'])}",
        cover_subtitle,
    ),
    PageBreak(),
]

paragraph_lines = []
index = 0
inside_code = False
code_lines = []


def flush_paragraph():
    if paragraph_lines:
        story.append(Paragraph(inline_markup(" ".join(paragraph_lines)), normal))
        paragraph_lines.clear()


while index < len(content):
    line = content[index]

    if line.strip().startswith("```"):
        flush_paragraph()
        if inside_code:
            story.append(Preformatted("\n".join(code_lines), code_style))
            code_lines.clear()
            inside_code = False
        else:
            inside_code = True
        index += 1
        continue

    if inside_code:
        code_lines.append(line)
        index += 1
        continue

    if line.strip() == "<!-- pagebreak -->":
        flush_paragraph()
        story.append(PageBreak())
        index += 1
        continue

    if line.startswith("|"):
        flush_paragraph()
        rows = []
        while index < len(content) and content[index].startswith("|"):
            table_line = content[index].strip()
            if not is_table_separator(table_line):
                rows.append(
                    [cell.strip() for cell in table_line.strip("|").split("|")]
                )
            index += 1
        if rows:
            story.append(make_table(rows, page_width))
            story.append(Spacer(1, 0.12 * cm))
        continue

    heading_match = re.match(r"^(#{1,3})\s+(.+)$", line)
    if heading_match:
        flush_paragraph()
        level = len(heading_match.group(1))
        story.append(
            Paragraph(inline_markup(heading_match.group(2)), heading_styles[level])
        )
        index += 1
        continue

    if not line.strip() or line.strip() == "---":
        flush_paragraph()
        index += 1
        continue

    bullet_match = re.match(r"^\s*[-*]\s+(.+)$", line)
    numbered_match = re.match(r"^\s*\d+\.\s+(.+)$", line)
    if bullet_match or numbered_match:
        flush_paragraph()
        item = bullet_match.group(1) if bullet_match else numbered_match.group(1)
        story.append(
            Paragraph(
                inline_markup(item),
                ParagraphStyle(
                    "ReportListItem",
                    parent=normal,
                    leftIndent=12,
                    firstLineIndent=-8,
                ),
                bulletText="•" if bullet_match else None,
            )
        )
        index += 1
        continue

    paragraph_lines.append(line.strip())
    index += 1

flush_paragraph()
if inside_code:
    story.append(Preformatted("\n".join(code_lines), code_style))

document = SimpleDocTemplate(
    str(output_path),
    pagesize=letter,
    rightMargin=1.8 * cm,
    leftMargin=1.8 * cm,
    topMargin=1.5 * cm,
    bottomMargin=1.6 * cm,
    title=metadata["title"],
    author=metadata["author"],
)
document.build(story, onFirstPage=footer, onLaterPages=footer)
print(output_path)
