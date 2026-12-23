"""Pure-Python ReportLab PDF report generator for AccessAudit scans."""

from __future__ import annotations

from io import BytesIO
from xml.sax.saxutils import escape

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import (
    Paragraph,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)

from app.schemas.scan import ScanDetailDTO

NAVY = colors.HexColor("#0B1F3A")
BLUE = colors.HexColor("#2563EB")
SLATE = colors.HexColor("#334155")
LIGHT_BG = colors.HexColor("#F1F5F9")
BORDER = colors.HexColor("#CBD5E1")
CRITICAL = colors.HexColor("#B91C1C")
SERIOUS = colors.HexColor("#C2410C")
MODERATE = colors.HexColor("#A16207")
MINOR = colors.HexColor("#1D4ED8")


def _severity_color(severity: str) -> colors.Color:
    return {
        "critical": CRITICAL,
        "serious": SERIOUS,
        "moderate": MODERATE,
        "minor": MINOR,
    }.get(severity.lower(), SLATE)


def build_pdf_report(scan: ScanDetailDTO) -> bytes:
    """Render a polished PDF accessibility report using ReportLab."""
    buffer = BytesIO()
    doc = SimpleDocTemplate(
        buffer,
        pagesize=A4,
        leftMargin=16 * mm,
        rightMargin=16 * mm,
        topMargin=16 * mm,
        bottomMargin=16 * mm,
        title=f"AccessAudit Report - {scan.final_url or scan.requested_url}",
    )

    styles = getSampleStyleSheet()
    title_style = ParagraphStyle(
        "TitleNavy",
        parent=styles["Title"],
        textColor=NAVY,
        fontSize=20,
        spaceAfter=4,
        alignment=0,
    )
    subtitle_style = ParagraphStyle(
        "Subtitle",
        parent=styles["Normal"],
        textColor=SLATE,
        fontSize=9.5,
        spaceAfter=10,
    )
    h2_style = ParagraphStyle(
        "Heading2Navy",
        parent=styles["Heading2"],
        textColor=NAVY,
        fontSize=13,
        spaceBefore=12,
        spaceAfter=6,
    )
    body_style = ParagraphStyle(
        "BodySmall",
        parent=styles["Normal"],
        textColor=SLATE,
        fontSize=8.5,
        leading=12,
    )
    code_style = ParagraphStyle(
        "CodeBlock",
        parent=styles["Code"],
        fontSize=7.2,
        leading=9.5,
        textColor=NAVY,
        backColor=LIGHT_BG,
        leftIndent=6,
        rightIndent=6,
    )

    story = []
    story.append(Paragraph("AccessAudit — Accessibility Report", title_style))
    story.append(
        Paragraph(
            f"Target: <b>{escape(scan.final_url or scan.requested_url)}</b><br/>"
            f"Page Title: {escape(scan.page_title or 'N/A')} &nbsp;|&nbsp; "
            f"Scanned: {scan.created_at.strftime('%Y-%m-%d %H:%M UTC')} &nbsp;|&nbsp; "
            f"Standard: WCAG 2.2 AA",
            subtitle_style,
        )
    )

    score_text = f"{scan.score_overall}/100" if scan.score_overall is not None else "N/A"
    summary_data = [
        ["Score", "Violations", "Critical", "Serious", "Moderate", "Minor", "Passed"],
        [
            score_text,
            str(scan.total_violations),
            str(scan.critical_count),
            str(scan.serious_count),
            str(scan.moderate_count),
            str(scan.minor_count),
            str(scan.passed_count),
        ],
    ]
    summary_table = Table(summary_data, colWidths=[25 * mm] * 7)
    summary_table.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, 0), NAVY),
                ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
                ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
                ("FONTSIZE", (0, 0), (-1, 0), 8.5),
                ("BACKGROUND", (0, 1), (-1, 1), LIGHT_BG),
                ("FONTNAME", (0, 1), (-1, 1), "Helvetica-Bold"),
                ("FONTSIZE", (0, 1), (-1, 1), 11),
                ("TEXTCOLOR", (0, 1), (0, 1), BLUE),
                ("TEXTCOLOR", (2, 1), (2, 1), CRITICAL),
                ("TEXTCOLOR", (3, 1), (3, 1), SERIOUS),
                ("ALIGN", (0, 0), (-1, -1), "CENTER"),
                ("GRID", (0, 0), (-1, -1), 0.5, BORDER),
                ("TOPPADDING", (0, 0), (-1, -1), 6),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
            ]
        )
    )
    story.append(summary_table)
    story.append(Spacer(1, 8))

    if scan.score_breakdown:
        story.append(Paragraph("Category Breakdown", h2_style))
        cat_rows = [["Category", "Score", "Passed", "Failed", "Incomplete", "Manual Review"]]
        for c in scan.score_breakdown:
            cat_rows.append(
                [
                    c.category,
                    f"{c.score}%" if c.score is not None else "N/A",
                    str(c.passed),
                    str(c.failed),
                    str(c.incomplete),
                    str(c.manual_review),
                ]
            )
        cat_table = Table(cat_rows, colWidths=[52 * mm, 24 * mm, 24 * mm, 24 * mm, 26 * mm, 26 * mm])
        cat_table.setStyle(
            TableStyle(
                [
                    ("BACKGROUND", (0, 0), (-1, 0), BLUE),
                    ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
                    ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
                    ("FONTSIZE", (0, 0), (-1, -1), 8.5),
                    ("ALIGN", (1, 0), (-1, -1), "CENTER"),
                    ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, LIGHT_BG]),
                    ("GRID", (0, 0), (-1, -1), 0.4, BORDER),
                    ("TOPPADDING", (0, 0), (-1, -1), 4),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
                ]
            )
        )
        story.append(cat_table)

    story.append(Paragraph(f"Findings ({len(scan.issues)})", h2_style))
    if not scan.issues:
        story.append(Paragraph("No accessibility findings were recorded for this scan.", body_style))
    else:
        for idx, issue in enumerate(scan.issues[:80], start=1):
            sev_hex = _severity_color(issue.severity).hexval().replace("0x", "#")
            header = (
                f"<b>{idx}. {escape(issue.title)}</b> "
                f'<font color="{sev_hex}">[{escape(issue.severity.upper())}]</font> '
                f"— WCAG {escape(issue.wcag_criterion)} ({escape(issue.wcag_level)})"
            )
            story.append(Paragraph(header, body_style))
            story.append(
                Paragraph(
                    f"{escape(issue.description)}<br/>"
                    f"<b>Selector:</b> {escape(issue.selector or 'N/A')} &nbsp;|&nbsp; "
                    f"<b>Confidence:</b> {escape(issue.confidence)}",
                    body_style,
                )
            )
            if issue.after_code:
                story.append(Paragraph(f"<b>Suggested Fix ({escape(issue.fix_type)}):</b>", body_style))
                story.append(Paragraph(escape(issue.after_code).replace("\n", "<br/>"), code_style))
            story.append(Spacer(1, 5))

    story.append(Spacer(1, 8))
    story.append(Paragraph(f"<i>Disclaimer: {escape(scan.disclaimer)}</i>", body_style))

    doc.build(story)
    return buffer.getvalue()
