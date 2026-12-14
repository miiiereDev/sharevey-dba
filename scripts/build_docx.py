#!/usr/bin/env python3
"""Clone the PUP template, purge residue, inject humanized content, and export PDF."""
from __future__ import annotations

import re
import shutil
import subprocess
from pathlib import Path

from PIL import Image
from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import nsdecls, qn
from docx.shared import Inches, Pt, RGBColor

ROOT = Path(__file__).resolve().parent.parent
TEMPLATE = ROOT / "reference" / "Final Project Documentation - Template.docx"
SECTIONS = ROOT / "docs" / "sections_humanized"
CORE = ROOT / "db" / "core"
OUTPUTS = ROOT / "db" / "verify" / "outputs"
IMAGES = ROOT / "docs" / "diagrams" / "rendered"
DOCX = ROOT / "output" / "ShareVey_DBA_Architectural_Plan.docx"
PDF = DOCX.with_suffix(".pdf")

MEMBERS = [
    "Agacita, Juan Carlos",
    "Javier, Jamie Kim",
    "Paniza, Jenella Catherina Marie",
    "Toledo, Lumiere",
]
HEADINGS = {
    "01_overview.md": "I. Project Overview",
    "02_database_design.md": "II. Database Architecture and Design",
    "03_normalization_ddl.md": "III. Database Implementation",
    "04_queries_routines.md": "IV. Advanced SQL & Business Logic",
    "05_dba_operations.md": "V. Database Administration",
    "06_conclusion.md": "VI. Conclusion",
}
DD_WIDTHS = [0.50, 1.30, 1.05, 0.55, 1.50, 1.55, 1.05]  # Total = 7.50 in
TOTAL_WIDTH_IN = 7.50

INJECT_RE = re.compile(r"<!--\s*INJECT_(SQL|OUT|IMG):\s*([\w.-]+)\s*-->")
META_RE = re.compile(r"<!--\s*TABLE_META:\s*([a-z0-9_]+)\s*\|\s*(.+?)\s*-->")
SECTION_RE = re.compile(r"--\s*@SECTION:\s*([\w-]+)\s*\n(.*?)\n\s*--\s*@ENDSECTION", re.S)
INLINE_RE = re.compile(r"(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`)")
BORDER_LINE_RE = re.compile(r"^\+[-+]+\+$")


def dxa(inches: float) -> int:
    return int(round(inches * 1440))


def set_cell_shading(cell, fill: str) -> None:
    tc_pr = cell._tc.get_or_add_tcPr()
    for old in tc_pr.findall(qn("w:shd")):
        tc_pr.remove(old)
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), fill)
    tc_pr.append(shd)


def set_cell_width(cell, width_in: float) -> None:
    tc_pr = cell._tc.get_or_add_tcPr()
    for old in tc_pr.findall(qn("w:tcW")):
        tc_pr.remove(old)
    tc_w = OxmlElement("w:tcW")
    tc_w.set(qn("w:w"), str(dxa(width_in)))
    tc_w.set(qn("w:type"), "dxa")
    tc_pr.append(tc_w)


def set_cell_borders(cell, color: str = "CBD5E1", sz: str = "4") -> None:
    tc_pr = cell._tc.get_or_add_tcPr()
    for old in tc_pr.findall(qn("w:tcBorders")):
        tc_pr.remove(old)
    borders = OxmlElement("w:tcBorders")
    for side in ("top", "left", "bottom", "right"):
        edge = OxmlElement(f"w:{side}")
        edge.set(qn("w:val"), "single")
        edge.set(qn("w:sz"), sz)
        edge.set(qn("w:space"), "0")
        edge.set(qn("w:color"), color)
        borders.append(edge)
    tc_pr.append(borders)


def set_row_flags(row, *, cant_split: bool = True, tbl_header: bool = False) -> None:
    tr_pr = row._tr.get_or_add_trPr()
    if cant_split and tr_pr.find(qn("w:cantSplit")) is None:
        tr_pr.append(OxmlElement("w:cantSplit"))
    if tbl_header and tr_pr.find(qn("w:tblHeader")) is None:
        tr_pr.append(OxmlElement("w:tblHeader"))


def apply_fixed_table(
    table,
    col_widths_in: list[float],
    *,
    border_color: str = "CBD5E1",
    pad_v: int = 45,
    pad_h: int = 70,
) -> None:
    table.autofit = False
    tbl_pr = table._tbl.tblPr
    for tag in ("w:tblW", "w:tblLayout", "w:tblCellMar", "w:tblBorders"):
        for old in tbl_pr.findall(qn(tag)):
            tbl_pr.remove(old)

    total_dxa = sum(dxa(w) for w in col_widths_in)
    tbl_pr.append(parse_xml(f'<w:tblW {nsdecls("w")} w:w="{total_dxa}" w:type="dxa"/>'))
    tbl_pr.append(parse_xml(f'<w:tblLayout {nsdecls("w")} w:type="fixed"/>'))
    tbl_pr.append(parse_xml(
        f'<w:tblCellMar {nsdecls("w")}>'
        f'<w:top w:w="{pad_v}" w:type="dxa"/>'
        f'<w:left w:w="{pad_h}" w:type="dxa"/>'
        f'<w:bottom w:w="{pad_v}" w:type="dxa"/>'
        f'<w:right w:w="{pad_h}" w:type="dxa"/>'
        f'</w:tblCellMar>'
    ))
    tbl_pr.append(parse_xml(
        f'<w:tblBorders {nsdecls("w")}>'
        f'<w:top w:val="single" w:sz="4" w:space="0" w:color="{border_color}"/>'
        f'<w:left w:val="single" w:sz="4" w:space="0" w:color="{border_color}"/>'
        f'<w:bottom w:val="single" w:sz="4" w:space="0" w:color="{border_color}"/>'
        f'<w:right w:val="single" w:sz="4" w:space="0" w:color="{border_color}"/>'
        f'<w:insideH w:val="single" w:sz="4" w:space="0" w:color="{border_color}"/>'
        f'<w:insideV w:val="single" w:sz="4" w:space="0" w:color="{border_color}"/>'
        f'</w:tblBorders>'
    ))

    tbl_grid = table._tbl.tblGrid
    for old in list(tbl_grid):
        tbl_grid.remove(old)
    for w_in in col_widths_in:
        col = OxmlElement("w:gridCol")
        col.set(qn("w:w"), str(dxa(w_in)))
        tbl_grid.append(col)


def format_cell_text(
    cell,
    text: str,
    *,
    font_name: str = "Calibri",
    font_size_pt: float = 8.0,
    bold: bool = False,
    italic: bool = False,
    color: RGBColor = RGBColor(0x0F, 0x17, 0x2A),
    align: WD_ALIGN_PARAGRAPH = WD_ALIGN_PARAGRAPH.LEFT,
) -> None:
    cell.text = ""
    p = cell.paragraphs[0]
    p.alignment = align
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(0)
    p.paragraph_format.line_spacing = 1.08
    run = p.add_run(text)
    run.font.name = font_name
    run.font.size = Pt(font_size_pt)
    run.bold = bold
    run.italic = italic
    run.font.color.rgb = color


def add_inline_runs(
    paragraph,
    text: str,
    *,
    base_size: float = 9.5,
    base_color: RGBColor = RGBColor(0x1E, 0x29, 0x3B),
    force_italic: bool = False,
) -> None:
    pos = 0
    for match in INLINE_RE.finditer(text):
        if match.start() > pos:
            r = paragraph.add_run(text[pos:match.start()])
            r.font.name = "Calibri"
            r.font.size = Pt(base_size)
            r.font.color.rgb = base_color
            r.italic = force_italic
        tok = match.group(0)
        if tok.startswith("**") and tok.endswith("**"):
            r = paragraph.add_run(tok[2:-2])
            r.font.name = "Calibri"
            r.font.size = Pt(base_size)
            r.bold = True
            r.italic = force_italic
            r.font.color.rgb = base_color
        elif tok.startswith("*") and tok.endswith("*"):
            r = paragraph.add_run(tok[1:-1])
            r.font.name = "Calibri"
            r.font.size = Pt(base_size)
            r.italic = True
            r.font.color.rgb = base_color
        elif tok.startswith("`") and tok.endswith("`"):
            r = paragraph.add_run(tok[1:-1])
            r.font.name = "Consolas"
            r.font.size = Pt(max(base_size - 1.0, 8.0))
            r.italic = force_italic
            r.font.color.rgb = RGBColor(0x0F, 0x17, 0x2A)
        pos = match.end()
    if pos < len(text):
        r = paragraph.add_run(text[pos:])
        r.font.name = "Calibri"
        r.font.size = Pt(base_size)
        r.font.color.rgb = base_color
        r.italic = force_italic


def sql_block(tag: str) -> str:
    for path in sorted(CORE.glob("*.sql")):
        for match in SECTION_RE.finditer(path.read_text(encoding="utf-8", errors="replace")):
            if match.group(1) == tag:
                return match.group(2).strip()
    return f"[MISSING SQL SECTION: {tag}]"


def output_text(tag: str) -> str:
    path = OUTPUTS / f"{tag}.txt"
    return path.read_text(encoding="utf-8", errors="replace") if path.exists() else f"[MISSING OUTPUT: {tag}]"


def parse_output_segments(raw_text: str) -> list[tuple[str, object]]:
    """Split MySQL capture text into native ASCII tables and console text blocks."""
    lines = raw_text.splitlines()
    segments: list[tuple[str, object]] = []
    console_buf: list[str] = []
    i = 0

    def flush_console() -> None:
        nonlocal console_buf
        cleaned = [ln for ln in console_buf if ln.strip() not in ("", "[loaded rows]")]
        if cleaned:
            segments.append(("console", "\n".join(cleaned)))
        console_buf = []

    while i < len(lines):
        if BORDER_LINE_RE.match(lines[i].strip()):
            tbl_lines: list[str] = []
            border_count = 0
            while i < len(lines) and (BORDER_LINE_RE.match(lines[i].strip()) or lines[i].lstrip().startswith("|")):
                cur = lines[i].strip()
                tbl_lines.append(cur)
                i += 1
                if BORDER_LINE_RE.match(cur):
                    border_count += 1
                    if border_count >= 3:
                        break
            data_rows = [
                [c.strip() for c in ln.strip("|").split("|")]
                for ln in tbl_lines
                if ln.startswith("|") and ln.endswith("|")
            ]
            if data_rows:
                flush_console()
                segments.append(("table", (data_rows[0], data_rows[1:])))
        else:
            console_buf.append(lines[i])
            i += 1
    flush_console()

    # Deduplicate identical or subset-duplicate consecutive tables (e.g. [loaded rows] in import_export_csv.txt)
    deduped: list[tuple[str, object]] = []
    for kind, payload in segments:
        if kind == "table" and deduped and deduped[-1][0] == "table":
            prev_h, prev_r = deduped[-1][1]  # type: ignore[misc]
            cur_h, cur_r = payload  # type: ignore[misc]
            if len(cur_h) <= len(prev_h) and cur_h == prev_h[:len(cur_h)] and len(cur_r) == len(prev_r):
                continue
        deduped.append((kind, payload))
    return deduped


def add_spacer(doc: Document, anchor, pts: float = 4.0) -> object:
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(pts)
    p.paragraph_format.line_spacing = 1.0
    anchor.addnext(p._p)
    return p._p


def add_code_box(
    doc: Document,
    anchor,
    text: str,
    *,
    fill: str = "F4F6F8",
    border_color: str = "CBD5E1",
    text_color: RGBColor = RGBColor(0x0F, 0x17, 0x2A),
    font_size_pt: float = 8.0,
) -> object:
    table = doc.add_table(rows=1, cols=1)
    apply_fixed_table(table, [TOTAL_WIDTH_IN], border_color=border_color, pad_v=65, pad_h=95)
    cell = table.cell(0, 0)
    set_cell_width(cell, TOTAL_WIDTH_IN)
    set_cell_shading(cell, fill)
    set_cell_borders(cell, color=border_color, sz="4")
    lines = text.strip().splitlines()
    set_row_flags(table.rows[0], cant_split=(len(lines) <= 28), tbl_header=False)

    cell.text = ""
    p = cell.paragraphs[0]
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(0)
    p.paragraph_format.line_spacing = 1.05
    run = p.add_run(text.strip())
    run.font.name = "Consolas"
    run.font.size = Pt(font_size_pt)
    run.font.color.rgb = text_color

    anchor.addnext(table._tbl)
    return add_spacer(doc, table._tbl, pts=4.0)


def compute_col_widths(headers: list[str], rows: list[list[str]], total_in: float = TOTAL_WIDTH_IN) -> list[float]:
    ncols = len(headers)
    if ncols == 0:
        return [total_in]
    weights: list[float] = []
    min_widths: list[float] = []
    char_in = 0.056 if ncols >= 10 else 0.062
    for idx in range(ncols):
        max_len = len(headers[idx])
        max_tok = max((len(w) for w in headers[idx].split()), default=4)
        for r in rows:
            if idx < len(r):
                val = r[idx]
                max_len = max(max_len, len(val))
                for tok in re.split(r"[\s]+", val):
                    if tok:
                        max_tok = max(max_tok, len(tok))
        # Ensure every column can fit its longest unbroken word/token without mid-word wrapping
        req_min = min(max_tok * char_in + 0.10, 1.35)
        min_widths.append(max(req_min, 0.42))
        weights.append(float(min(max(max_len, max_tok, 4), 24)))

    if sum(min_widths) >= total_in:
        scale = total_in / sum(min_widths)
        widths = [round(w * scale, 2) for w in min_widths]
        widths[-1] = round(total_in - sum(widths[:-1]), 2)
        return widths

    rem = total_in - sum(min_widths)
    extra_weights = [max(w - (mw / char_in), 0.5) for w, mw in zip(weights, min_widths)]
    tot_ew = sum(extra_weights) or 1.0
    widths = [round(mw + (ew / tot_ew) * rem, 2) for mw, ew in zip(min_widths, extra_weights)]
    widths[-1] = round(total_in - sum(widths[:-1]), 2)
    return widths


def add_output_block(doc: Document, anchor, tag: str) -> object:
    raw = output_text(tag)
    segments = parse_output_segments(raw)
    if not segments:
        return anchor

    for kind, payload in segments:
        if kind == "console":
            text = str(payload)
            is_err = "[stderr]" in text or "ERROR " in text
            fill = "FDF2F2" if is_err else "EEF6FF"
            border = "E5A9A9" if is_err else "BFDBFE"
            color = RGBColor(0x99, 0x1B, 0x1B) if is_err else RGBColor(0x0F, 0x17, 0x2A)
            anchor = add_code_box(doc, anchor, text, fill=fill, border_color=border, text_color=color, font_size_pt=8.0)
        else:
            headers, rows = payload  # type: ignore[misc]
            ncols = len(headers)
            font_sz = 6.5 if ncols >= 10 else 7.5
            pad_h = 30 if ncols >= 10 else 45
            disp_headers = [h.replace("_", " ") if ncols >= 10 else h for h in headers]
            widths = compute_col_widths(disp_headers, rows, TOTAL_WIDTH_IN)

            table = doc.add_table(rows=1 + len(rows), cols=ncols)
            apply_fixed_table(table, widths, border_color="CBD5E1", pad_v=32, pad_h=pad_h)

            hdr_row = table.rows[0]
            set_row_flags(hdr_row, cant_split=True, tbl_header=True)
            for c_idx, h_text in enumerate(disp_headers):
                cell = hdr_row.cells[c_idx]
                set_cell_width(cell, widths[c_idx])
                set_cell_shading(cell, "2B5B84")
                format_cell_text(
                    cell, h_text, font_name="Calibri", font_size_pt=font_sz,
                    bold=True, color=RGBColor(0xFF, 0xFF, 0xFF),
                )

            for r_idx, r_vals in enumerate(rows):
                row = table.rows[r_idx + 1]
                set_row_flags(row, cant_split=True, tbl_header=False)
                bg = "FFFFFF" if r_idx % 2 == 0 else "F1F5F9"
                for c_idx in range(ncols):
                    cell = row.cells[c_idx]
                    set_cell_width(cell, widths[c_idx])
                    set_cell_shading(cell, bg)
                    val = r_vals[c_idx] if c_idx < len(r_vals) else ""
                    format_cell_text(cell, val, font_name="Calibri", font_size_pt=font_sz)

            anchor.addnext(table._tbl)
            anchor = add_spacer(doc, table._tbl, pts=4.0)
    return anchor


def add_markdown_table(doc: Document, anchor, rows: list[list[str]], meta: tuple[str, str] | None) -> object:
    if not rows:
        return anchor
    ncols = len(rows[0])
    if meta and ncols == 7:
        widths = DD_WIDTHS
        body_font = 7.8
        hdr_font = 8.0
    elif ncols == 2:
        widths = [2.40, 5.10]
        body_font = 8.5
        hdr_font = 8.5
    elif ncols == 5:
        widths = [1.35, 0.85, 0.85, 3.65, 0.80]
        body_font = 8.2
        hdr_font = 8.5
    else:
        widths = compute_col_widths(rows[0], rows[1:], TOTAL_WIDTH_IN)
        body_font = 8.2
        hdr_font = 8.5

    extra_rows = 2 if meta else 0
    table = doc.add_table(rows=extra_rows + len(rows), cols=ncols)
    apply_fixed_table(table, widths, border_color="B8C4D4", pad_v=40, pad_h=60)

    row_cursor = 0
    if meta:
        # Row 0: Table Name merged across all 7 columns
        r0 = table.rows[row_cursor]
        set_row_flags(r0, cant_split=True, tbl_header=True)
        merged0 = r0.cells[0].merge(r0.cells[-1])
        set_cell_width(merged0, TOTAL_WIDTH_IN)
        set_cell_shading(merged0, "1F4E79")
        format_cell_text(
            merged0, f"Table Name: {meta[0]}", font_name="Calibri",
            font_size_pt=9.0, bold=True, color=RGBColor(0xFF, 0xFF, 0xFF),
        )
        row_cursor += 1

        # Row 1: Table Description merged across all 7 columns
        r1 = table.rows[row_cursor]
        set_row_flags(r1, cant_split=True, tbl_header=True)
        merged1 = r1.cells[0].merge(r1.cells[-1])
        set_cell_width(merged1, TOTAL_WIDTH_IN)
        set_cell_shading(merged1, "D9E2F3")
        format_cell_text(
            merged1, f"Table Description: {meta[1]}", font_name="Calibri",
            font_size_pt=8.2, bold=False, color=RGBColor(0x0F, 0x17, 0x2A),
        )
        row_cursor += 1

    for idx, values in enumerate(rows):
        row = table.rows[row_cursor + idx]
        is_hdr = idx == 0
        set_row_flags(row, cant_split=True, tbl_header=is_hdr)
        if is_hdr:
            fill = "E8EEF5" if meta else "1F4E79"
            txt_color = RGBColor(0x0F, 0x17, 0x2A) if meta else RGBColor(0xFF, 0xFF, 0xFF)
        else:
            fill = "FFFFFF" if idx % 2 == 1 else "F8FAFC"
            txt_color = RGBColor(0x0F, 0x17, 0x2A)

        for col_idx in range(ncols):
            cell = row.cells[col_idx]
            set_cell_width(cell, widths[col_idx])
            set_cell_shading(cell, fill)
            val = values[col_idx].replace("\\|", "|").strip() if col_idx < len(values) else ""
            f_sz = hdr_font if is_hdr else body_font
            f_name = "Consolas" if (meta and not is_hdr and col_idx == 1) else "Calibri"
            if meta and not is_hdr and col_idx == 1:
                f_sz = 7.5
            format_cell_text(
                cell, val, font_name=f_name, font_size_pt=f_sz,
                bold=is_hdr or (meta is not None and col_idx == 0 and bool(val)),
                color=txt_color,
                align=WD_ALIGN_PARAGRAPH.CENTER if (meta and col_idx in (0, 3)) else WD_ALIGN_PARAGRAPH.LEFT,
            )

    anchor.addnext(table._tbl)
    return add_spacer(doc, table._tbl, pts=5.0)


def add_picture(doc: Document, anchor, name: str) -> object:
    path = IMAGES / name
    if not path.exists():
        return add_paragraph(doc, anchor, f"[MISSING IMAGE: {name}]")
    with Image.open(path) as im:
        w_px, h_px = im.size
    max_w_in = 7.20
    max_h_in = 7.80
    aspect = (w_px / h_px) if h_px else 1.0
    width_in = min(max_w_in, max_h_in * aspect)

    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after = Pt(2)
    p.paragraph_format.keep_with_next = True
    run = p.add_run()
    run.add_picture(str(path), width=Inches(width_in))
    anchor.addnext(p._p)
    return p._p


def add_paragraph(doc: Document, anchor, text: str) -> object:
    stripped = text.strip()
    if stripped.startswith("#"):
        level = min(len(stripped) - len(stripped.lstrip("#")), 4)
        heading_txt = stripped.lstrip("#").strip()
        p = doc.add_paragraph()
        p.paragraph_format.space_before = Pt(8 if level == 2 else 6)
        p.paragraph_format.space_after = Pt(3)
        p.paragraph_format.keep_with_next = True
        r = p.add_run(heading_txt)
        r.font.name = "Calibri"
        r.font.size = Pt(12.5 if level == 2 else 11.0)
        r.bold = True
        r.font.color.rgb = RGBColor(0x1F, 0x4E, 0x79) if level == 2 else RGBColor(0x2B, 0x5B, 0x84)
        anchor.addnext(p._p)
        return p._p

    is_caption = stripped.startswith("*Figure ") and stripped.endswith("*") and stripped.count("*") == 2
    p = doc.add_paragraph()
    if is_caption:
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p.paragraph_format.space_before = Pt(2)
        p.paragraph_format.space_after = Pt(8)
        add_inline_runs(
            p, stripped[1:-1], base_size=8.5,
            base_color=RGBColor(0x47, 0x55, 0x69), force_italic=True,
        )
    elif re.match(r"^(\d+\.|-)\s+", stripped):
        p.paragraph_format.left_indent = Inches(0.22)
        p.paragraph_format.space_before = Pt(1)
        p.paragraph_format.space_after = Pt(3)
        p.paragraph_format.line_spacing = 1.12
        add_inline_runs(p, stripped, base_size=9.5)
    else:
        p.paragraph_format.space_before = Pt(0)
        p.paragraph_format.space_after = Pt(4)
        p.paragraph_format.line_spacing = 1.12
        add_inline_runs(p, stripped, base_size=9.5)

    anchor.addnext(p._p)
    return p._p


def render(doc: Document, anchor, lines: list[str]) -> object:
    meta: tuple[str, str] | None = None
    table_lines: list[str] = []

    def flush() -> object:
        nonlocal anchor, meta, table_lines
        if table_lines:
            rows = [
                [c.strip() for c in line.strip().strip("|").split("|")]
                for line in table_lines
                if not re.fullmatch(r"\|[\s:|-]+\|", line.strip())
            ]
            anchor = add_markdown_table(doc, anchor, rows, meta)
            table_lines = []
            meta = None
        return anchor

    for raw in lines:
        stripped = raw.strip()
        injection = INJECT_RE.fullmatch(stripped)
        meta_match = META_RE.fullmatch(stripped)
        if injection:
            anchor = flush()
            kind, tag = injection.groups()
            if kind == "SQL":
                anchor = add_code_box(doc, anchor, sql_block(tag), fill="F4F6F8", border_color="CBD5E1")
            elif kind == "OUT":
                anchor = add_output_block(doc, anchor, tag)
            else:
                anchor = add_picture(doc, anchor, tag)
        elif meta_match:
            anchor = flush()
            meta = (meta_match.group(1), meta_match.group(2))
        elif stripped.startswith("|") and stripped.endswith("|"):
            table_lines.append(stripped)
        elif not stripped:
            anchor = flush()
        else:
            anchor = flush()
            anchor = add_paragraph(doc, anchor, stripped)
    return flush()


def configure_margins_and_cover(doc: Document) -> None:
    for sec in doc.sections:
        sec.left_margin = Inches(0.50)
        sec.right_margin = Inches(0.50)
        sec.top_margin = Inches(0.65)
        sec.bottom_margin = Inches(0.65)

    names = list(MEMBERS)
    for paragraph in doc.paragraphs:
        text = paragraph.text.strip()
        if text == "PROJECT TITLE":
            paragraph.text = "ShareVey: A Survey Swap Application for Student Researchers"
            for r in paragraph.runs:
                r.font.name = "Calibri"
                r.bold = True
        elif "Student" in text and "Name" in text and names:
            paragraph.text = names.pop(0)
        elif text == "Group No":
            paragraph.text = "Group 3 (BSIT 3-1)"


def purge_template_residue(doc: Document) -> dict[str, object]:
    """Keep cover page + 6 Roman-numeral heading paragraphs; delete all template body residue."""
    anchors: dict[str, object] = {}
    heading_elements: set[object] = set()
    first_heading_el = None

    for filename, heading in HEADINGS.items():
        for paragraph in doc.paragraphs:
            if paragraph.text.strip().startswith(heading):
                anchors[filename] = paragraph._p
                heading_elements.add(paragraph._p)
                paragraph.paragraph_format.keep_with_next = True
                paragraph.paragraph_format.space_before = Pt(10)
                paragraph.paragraph_format.space_after = Pt(4)
                if filename == "01_overview.md":
                    paragraph.paragraph_format.page_break_before = True
                    first_heading_el = paragraph._p
                else:
                    paragraph.paragraph_format.page_break_before = True
                break

    if first_heading_el is None:
        raise RuntimeError("Could not locate 'I. Project Overview' anchor in template.")

    body = doc.element.body
    seen_first = False
    for child in list(body):
        if child is first_heading_el:
            seen_first = True
            continue
        if not seen_first:
            continue
        if child.tag == qn("w:sectPr"):
            break
        if child not in heading_elements:
            body.remove(child)

    return anchors


def main() -> int:
    if not TEMPLATE.exists():
        raise SystemExit(f"ERROR: template missing: {TEMPLATE}")
    DOCX.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(TEMPLATE, DOCX)
    doc = Document(DOCX)

    configure_margins_and_cover(doc)
    anchors = purge_template_residue(doc)

    for filename in HEADINGS:
        path = SECTIONS / filename
        if not path.exists():
            print(f"WARN: missing {path}")
            continue
        anchor = anchors.get(filename)
        if anchor is None:
            print(f"WARN: template heading not found for {HEADINGS[filename]}")
            continue
        render(doc, anchor, path.read_text(encoding="utf-8").splitlines())

    doc.save(DOCX)
    print(f"Saved {DOCX.relative_to(ROOT)}")

    import pythoncom
    import win32com.client

    pythoncom.CoInitialize()
    word = win32com.client.Dispatch("Word.Application")
    word.Visible = False
    try:
        document = word.Documents.Open(str(DOCX))
        document.SaveAs(str(PDF), FileFormat=17)
        document.Close()
        print(f"Saved {PDF.relative_to(ROOT)}")
    finally:
        word.Quit()
        pythoncom.CoUninitialize()

    result = subprocess.run(
        ["python", "-c", "from pypdf import PdfReader; import sys; print(len(PdfReader(sys.argv[1]).pages))", str(PDF)],
        cwd=ROOT, capture_output=True, text=True,
    )
    if result.returncode == 0:
        print(f"PDF pages: {result.stdout.strip()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
