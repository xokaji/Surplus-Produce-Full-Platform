import os
import re
import docx
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_ALIGN_VERTICAL
from docx.enum.section import WD_ORIENT, WD_SECTION
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import nsdecls, qn


BASE_DIR = os.path.dirname(os.path.abspath(__file__))
MD_PATH = os.path.join(BASE_DIR, "API_TEST_CASE_SPECIFICATION_V2.md")
OUT_PATH = os.path.join(BASE_DIR, "API_TEST_CASE_SPECIFICATION_V2.docx")
LOGO_PATH = os.path.abspath(
    os.path.join(BASE_DIR, "..", "frontend", "user_app", "assets", "logos", "logo1.png")
)

COLOR_PRIMARY = RGBColor(20, 83, 45)      # Deep Forest Green #14532D (fits Surplify)
COLOR_SECONDARY = RGBColor(22, 101, 52)   # Emerald #166534
COLOR_DARK = RGBColor(31, 41, 55)         # Slate Charcoal #1F2937
COLOR_MUTED = RGBColor(100, 116, 139)     # Muted Gray #64748B
COLOR_PASS = RGBColor(21, 128, 61)        # Green #15803D

HEX_PRIMARY = "14532D"
HEX_SECONDARY = "166534"
HEX_ALT_ROW = "F0FDF4"
HEX_CALLOUT_BG = "F8FAFC"
HEX_BORDER = "CBD5E1"
HEX_PASS_BG = "DCFCE7"


def set_cell_bg(cell, hex_color):
    shading = parse_xml(f'<w:shd {nsdecls("w")} w:fill="{hex_color}"/>')
    cell._tc.get_or_add_tcPr().append(shading)


def set_cell_margins(cell, top=60, bottom=60, left=80, right=80):
    tcPr = cell._tc.get_or_add_tcPr()
    tcMar = OxmlElement("w:tcMar")
    for side, val in [("top", top), ("bottom", bottom), ("left", left), ("right", right)]:
        node = OxmlElement(f"w:{side}")
        node.set(qn("w:w"), str(val))
        node.set(qn("w:type"), "dxa")
        tcMar.append(node)
    tcPr.append(tcMar)


def set_table_borders(table, border_hex=HEX_BORDER):
    tblPr = table._tbl.tblPr
    borders = parse_xml(
        f"""
        <w:tblBorders {nsdecls("w")}>
            <w:top w:val="single" w:sz="6" w:space="0" w:color="{HEX_PRIMARY}"/>
            <w:bottom w:val="single" w:sz="8" w:space="0" w:color="{HEX_PRIMARY}"/>
            <w:insideH w:val="single" w:sz="4" w:space="0" w:color="{border_hex}"/>
            <w:insideV w:val="single" w:sz="4" w:space="0" w:color="{border_hex}"/>
            <w:left w:val="single" w:sz="4" w:space="0" w:color="{border_hex}"/>
            <w:right w:val="single" w:sz="4" w:space="0" w:color="{border_hex}"/>
        </w:tblBorders>
        """
    )
    tblPr.append(borders)


def set_repeat_header(row):
    trPr = row._tr.get_or_add_trPr()
    trPr.append(OxmlElement("w:tblHeader"))


def prevent_row_split(row):
    trPr = row._tr.get_or_add_trPr()
    trPr.append(OxmlElement("w:cantSplit"))


def clean_md(text):
    text = text.strip()
    text = re.sub(r"\*\*(.*?)\*\*", r"\1", text)
    text = re.sub(r"\*(.*?)\*", r"\1", text)
    text = text.replace("`", "")
    return text


def add_page_number_footer(section):
    footer = section.footer
    p = footer.paragraphs[0]
    p.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    run_left = p.add_run("Surplus Produce Platform (Surplify) — API Test Case Specification v2.0   |   Page ")
    run_left.font.name = "Calibri"
    run_left.font.size = Pt(8.5)
    run_left.font.color.rgb = COLOR_MUTED

    fld = OxmlElement("w:fldSimple")
    fld.set(qn("w:instr"), "PAGE")
    p._p.append(fld)


def add_styled_table(doc, headers, rows, col_widths_inches=None, font_size=8.0):
    table = doc.add_table(rows=1 + len(rows), cols=len(headers))
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    set_table_borders(table)

    # Header row
    hdr_row = table.rows[0]
    set_repeat_header(hdr_row)
    prevent_row_split(hdr_row)
    for idx, h_text in enumerate(headers):
        cell = hdr_row.cells[idx]
        if col_widths_inches:
            cell.width = Inches(col_widths_inches[idx])
        set_cell_bg(cell, HEX_PRIMARY)
        set_cell_margins(cell, top=75, bottom=75, left=70, right=70)
        cell.vertical_alignment = WD_ALIGN_VERTICAL.CENTER
        p = cell.paragraphs[0]
        p.paragraph_format.space_before = Pt(0)
        p.paragraph_format.space_after = Pt(0)
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER if idx in (0, 1, len(headers) - 1) else WD_ALIGN_PARAGRAPH.LEFT
        run = p.add_run(clean_md(h_text))
        run.font.name = "Calibri"
        run.font.size = Pt(font_size + 0.5)
        run.font.bold = True
        run.font.color.rgb = RGBColor(255, 255, 255)

    # Data rows
    for r_idx, row_vals in enumerate(rows):
        row = table.rows[r_idx + 1]
        prevent_row_split(row)
        is_alt = r_idx % 2 == 1
        for c_idx, val in enumerate(row_vals):
            cell = row.cells[c_idx]
            if col_widths_inches:
                cell.width = Inches(col_widths_inches[c_idx])
            text_clean = clean_md(val)
            is_status_pass = (c_idx == len(headers) - 1) and text_clean.lower() == "pass"

            if is_status_pass:
                set_cell_bg(cell, HEX_PASS_BG)
            elif is_alt:
                set_cell_bg(cell, HEX_ALT_ROW)

            set_cell_margins(cell, top=55, bottom=55, left=65, right=65)
            cell.vertical_alignment = WD_ALIGN_VERTICAL.TOP
            p = cell.paragraphs[0]
            p.paragraph_format.space_before = Pt(0)
            p.paragraph_format.space_after = Pt(0)
            p.paragraph_format.line_spacing = 1.08

            if c_idx in (0, 1) or is_status_pass:
                p.alignment = WD_ALIGN_PARAGRAPH.CENTER

            run = p.add_run(text_clean)
            run.font.name = "Calibri"
            run.font.size = Pt(font_size)
            if c_idx == 0 or is_status_pass or (text_clean == "Total"):
                run.font.bold = True
            if is_status_pass:
                run.font.color.rgb = COLOR_PASS
            else:
                run.font.color.rgb = COLOR_DARK

    spacer = doc.add_paragraph()
    spacer.paragraph_format.space_before = Pt(0)
    spacer.paragraph_format.space_after = Pt(6)


def parse_markdown_table(lines, start_idx):
    header_line = lines[start_idx].strip()
    headers = [c.strip() for c in header_line.strip("|").split("|")]
    idx = start_idx + 2  # skip separator row
    rows = []
    while idx < len(lines) and lines[idx].strip().startswith("|"):
        cols = [c.strip() for c in lines[idx].strip().strip("|").split("|")]
        if len(cols) < len(headers):
            cols.extend([""] * (len(headers) - len(cols)))
        rows.append(cols[: len(headers)])
        idx += 1
    return headers, rows, idx


def build_docx():
    with open(MD_PATH, "r", encoding="utf-8") as f:
        lines = f.readlines()

    doc = docx.Document()

    # Portrait Section 1: Cover Page + Executive Summary
    sec1 = doc.sections[0]
    sec1.orientation = WD_ORIENT.PORTRAIT
    sec1.page_width = Inches(8.5)
    sec1.page_height = Inches(11.0)
    sec1.top_margin = Inches(0.85)
    sec1.bottom_margin = Inches(0.85)
    sec1.left_margin = Inches(0.85)
    sec1.right_margin = Inches(0.85)
    sec1.different_first_page_header_footer = True
    add_page_number_footer(sec1)

    normal = doc.styles["Normal"]
    normal.font.name = "Calibri"
    normal.font.size = Pt(10.5)
    normal.font.color.rgb = COLOR_DARK

    # ---- COVER PAGE ----
    p_inst = doc.add_paragraph()
    p_inst.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_inst.paragraph_format.space_before = Pt(24)
    p_inst.paragraph_format.space_after = Pt(18)
    r_inst = p_inst.add_run(
        "GENERAL SIR JOHN KOTELAWALA DEFENCE UNIVERSITY (KDU)\n"
        "FACULTY OF COMPUTING"
    )
    r_inst.font.name = "Calibri"
    r_inst.font.size = Pt(11)
    r_inst.font.bold = True
    r_inst.font.color.rgb = COLOR_SECONDARY

    p_title = doc.add_paragraph()
    p_title.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_title.paragraph_format.space_before = Pt(10)
    p_title.paragraph_format.space_after = Pt(12)
    r_title = p_title.add_run(
        "A COMMUNITY-BASED PLATFORM FOR MANAGING SURPLUS PRODUCE IN HOME FARMING COMMUNITIES"
    )
    r_title.font.name = "Calibri"
    r_title.font.size = Pt(20)
    r_title.font.bold = True
    r_title.font.color.rgb = COLOR_PRIMARY

    p_sub = doc.add_paragraph()
    p_sub.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_sub.paragraph_format.space_after = Pt(24)
    r_sub = p_sub.add_run("API Test Case Specification — Version 2.0\n(Live System Verified)")
    r_sub.font.name = "Calibri"
    r_sub.font.size = Pt(14)
    r_sub.font.bold = True
    r_sub.font.color.rgb = COLOR_SECONDARY

    if os.path.exists(LOGO_PATH):
        p_img = doc.add_paragraph()
        p_img.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p_img.paragraph_format.space_before = Pt(12)
        p_img.paragraph_format.space_after = Pt(28)
        p_img.add_run().add_picture(LOGO_PATH, width=Inches(2.4))

    meta_table = doc.add_table(rows=5, cols=2)
    meta_table.alignment = WD_TABLE_ALIGNMENT.CENTER
    meta_table.autofit = False
    set_table_borders(meta_table)
    meta_rows = [
        ("Student Name", "MMRKB Mahiti"),
        ("Index Number", "D/BIT/22/0045"),
        ("Supervisor", "Dr. RMM Pradeep"),
        ("Document Version", "Version 2.0 (Updated & Live-Verified)"),
        ("Verification Date", "2026-12-02  |  58/58 Automated Tests Passed (82 API Cases)"),
    ]
    for i, (k, v) in enumerate(meta_rows):
        row = meta_table.rows[i]
        c0, c1 = row.cells[0], row.cells[1]
        c0.width = Inches(2.1)
        c1.width = Inches(4.5)
        set_cell_bg(c0, HEX_ALT_ROW)
        set_cell_bg(c1, "FFFFFF")
        set_cell_margins(c0, top=80, bottom=80, left=120, right=120)
        set_cell_margins(c1, top=80, bottom=80, left=120, right=120)
        p0 = c0.paragraphs[0]
        p0.paragraph_format.space_after = Pt(0)
        r0 = p0.add_run(k)
        r0.font.bold = True
        r0.font.color.rgb = COLOR_PRIMARY
        p1 = c1.paragraphs[0]
        p1.paragraph_format.space_after = Pt(0)
        r1 = p1.add_run(v)
        r1.font.color.rgb = COLOR_DARK

    doc.add_page_break()

    # Walk Markdown body starting from Executive Summary
    in_landscape = False
    i = 0
    # Skip top title/metadata/contents up to "## Executive Summary"
    while i < len(lines) and not lines[i].startswith("## Executive Summary"):
        i += 1

    while i < len(lines):
        line = lines[i].rstrip("\r\n")
        stripped = line.strip()

        if not stripped or stripped == "---":
            i += 1
            continue

        # Switch to Landscape when reaching Module 1 so 10-column tables look crisp!
        if stripped.startswith("## 1. ") and not in_landscape:
            sec_land = doc.add_section(WD_SECTION.NEW_PAGE)
            sec_land.orientation = WD_ORIENT.LANDSCAPE
            sec_land.page_width = Inches(11.0)
            sec_land.page_height = Inches(8.5)
            sec_land.top_margin = Inches(0.6)
            sec_land.bottom_margin = Inches(0.6)
            sec_land.left_margin = Inches(0.5)
            sec_land.right_margin = Inches(0.5)
            sec_land.different_first_page_header_footer = False
            add_page_number_footer(sec_land)
            in_landscape = True

        if stripped.startswith("## "):
            p = doc.add_paragraph()
            p.paragraph_format.space_before = Pt(12)
            p.paragraph_format.space_after = Pt(4)
            p.paragraph_format.keep_with_next = True
            r = p.add_run(clean_md(stripped[3:]))
            r.font.name = "Calibri"
            r.font.size = Pt(14)
            r.font.bold = True
            r.font.color.rgb = COLOR_PRIMARY
            i += 1
            continue

        if stripped.startswith("### "):
            p = doc.add_paragraph()
            p.paragraph_format.space_before = Pt(8)
            p.paragraph_format.space_after = Pt(3)
            p.paragraph_format.keep_with_next = True
            r = p.add_run(clean_md(stripped[4:]))
            r.font.name = "Calibri"
            r.font.size = Pt(11.5)
            r.font.bold = True
            r.font.color.rgb = COLOR_SECONDARY
            i += 1
            continue

        if stripped.startswith("#### "):
            p = doc.add_paragraph()
            p.paragraph_format.space_before = Pt(6)
            p.paragraph_format.space_after = Pt(3)
            p.paragraph_format.keep_with_next = True
            r = p.add_run(clean_md(stripped[5:]))
            r.font.name = "Calibri"
            r.font.size = Pt(10.5)
            r.font.bold = True
            r.font.color.rgb = COLOR_DARK
            i += 1
            continue

        if stripped.startswith("> "):
            p = doc.add_paragraph()
            p.paragraph_format.left_indent = Inches(0.2)
            p.paragraph_format.space_before = Pt(4)
            p.paragraph_format.space_after = Pt(6)
            r = p.add_run(clean_md(stripped[2:]))
            r.font.italic = True
            r.font.size = Pt(9.5)
            r.font.color.rgb = COLOR_SECONDARY
            i += 1
            continue

        if stripped.startswith("- "):
            p = doc.add_paragraph(style="List Bullet")
            p.paragraph_format.space_before = Pt(0)
            p.paragraph_format.space_after = Pt(2)
            r = p.add_run(clean_md(stripped[2:]))
            r.font.name = "Calibri"
            r.font.size = Pt(9.5)
            i += 1
            continue

        if stripped.startswith("|") and i + 1 < len(lines) and lines[i + 1].strip().startswith("|"):
            headers, rows, next_i = parse_markdown_table(lines, i)
            if len(headers) == 10:
                # Landscape total printable width = 10.0 inches
                widths = [0.78, 0.58, 1.15, 0.98, 0.92, 1.48, 0.72, 1.38, 1.48, 0.53]
                add_styled_table(doc, headers, rows, col_widths_inches=widths, font_size=7.5)
            elif len(headers) == 4:
                widths = [0.95, 1.95, 3.2, 0.7]
                add_styled_table(doc, headers, rows, col_widths_inches=widths, font_size=8.5)
            elif len(headers) == 6:
                widths = [2.15, 1.85, 0.75, 0.65, 0.65, 0.75]
                add_styled_table(doc, headers, rows, col_widths_inches=widths, font_size=8.5)
            else:
                add_styled_table(doc, headers, rows, font_size=8.5)
            i = next_i
            continue

        # Plain paragraph
        p = doc.add_paragraph()
        p.paragraph_format.space_before = Pt(2)
        p.paragraph_format.space_after = Pt(5)
        r = p.add_run(clean_md(stripped))
        r.font.name = "Calibri"
        r.font.size = Pt(10)
        i += 1

    doc.save(OUT_PATH)
    print(f"Generated: {OUT_PATH}")


if __name__ == "__main__":
    build_docx()
