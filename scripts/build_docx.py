#!/usr/bin/env python3
"""Clone the PUP template, inject humanized content, artifacts, and export PDF."""
from __future__ import annotations

import re
import shutil
import subprocess
from pathlib import Path

from docx import Document
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Inches, Pt

ROOT = Path(__file__).resolve().parent.parent
TEMPLATE = ROOT / "reference" / "Final Project Documentation - Template.docx"
SECTIONS = ROOT / "docs" / "sections_humanized"
CORE = ROOT / "db" / "core"
OUTPUTS = ROOT / "db" / "verify" / "outputs"
IMAGES = ROOT / "docs" / "diagrams" / "rendered"
WBS = ROOT / "reference_cache" / "wbs_extracted.md"
DOCX = ROOT / "output" / "ShareVey_DBA_Architectural_Plan.docx"
PDF = DOCX.with_suffix(".pdf")

MEMBERS = ["Agacita, Juan Carlos", "Javier, Jamie Kim",
           "Paniza, Jenella Catherina Marie", "Toledo, Lumiere"]
HEADINGS = {
    "01_overview.md": "I. Project Overview",
    "02_database_design.md": "II. Database Architecture and Design",
    "03_normalization_ddl.md": "III. Database Implementation",
    "04_queries_routines.md": "IV. Advanced SQL & Business Logic",
    "05_dba_operations.md": "V. Database Administration",
    "06_conclusion.md": "VI. Conclusion",
}
INJECT_RE = re.compile(r"<!--\s*INJECT_(SQL|OUT|IMG):\s*([\w.-]+)\s*-->")
META_RE = re.compile(r"<!--\s*TABLE_META:\s*([a-z0-9_]+)\s*\|\s*(.+?)\s*-->")
SECTION_RE = re.compile(r"--\s*@SECTION:\s*([\w-]+)\s*\n(.*?)\n\s*--\s*@ENDSECTION", re.S)


def shade(cell, fill: str) -> None:
    element = OxmlElement("w:shd")
    element.set(qn("w:fill"), fill)
    cell._tc.get_or_add_tcPr().append(element)
    borders = OxmlElement("w:tcBorders")
    for side in ("top", "left", "bottom", "right"):
        edge = OxmlElement(f"w:{side}")
        edge.set(qn("w:val"), "single")
        edge.set(qn("w:sz"), "4")
        edge.set(qn("w:color"), "BFBFBF")
        borders.append(edge)
    cell._tc.get_or_add_tcPr().append(borders)


def sql_block(tag: str) -> str:
    for path in sorted(CORE.glob("*.sql")):
        for match in SECTION_RE.finditer(path.read_text(encoding="utf-8", errors="replace")):
            if match.group(1) == tag:
                return match.group(2).strip()
    return f"[MISSING SQL SECTION: {tag}]"


def output_block(tag: str) -> str:
    path = OUTPUTS / f"{tag}.txt"
    return path.read_text(encoding="utf-8", errors="replace") if path.exists() else f"[MISSING OUTPUT: {tag}]"


def add_code(doc: Document, anchor, text: str, fill: str = "F2F2F2") -> object:
    table = doc.add_table(rows=1, cols=1)
    cell = table.cell(0, 0)
    cell.text = text.strip()
    shade(cell, fill)
    for paragraph in cell.paragraphs:
        for run in paragraph.runs:
            run.font.name = "Consolas"
            run.font.size = Pt(9)
    anchor.addnext(table._tbl)
    return table._tbl


def add_paragraph(doc: Document, anchor, text: str, style: str | None = None) -> object:
    clean = text.replace("**", "").replace("`", "").strip()
    if clean.startswith("#"):
        level = min(len(clean) - len(clean.lstrip("#")), 4)
        clean = clean.lstrip("#").strip()
        style = f"Heading {level}"
    paragraph = doc.add_paragraph(clean, style=style)
    anchor.addnext(paragraph._p)
    return paragraph._p


def add_picture(doc: Document, anchor, name: str) -> object:
    path = IMAGES / name
    if not path.exists():
        return add_paragraph(doc, anchor, f"[MISSING IMAGE: {name}]")
    width = doc.sections[0].page_width - Inches(1.5)
    picture = doc.add_picture(str(path), width=width)
    paragraph = picture._inline.getparent().getparent().getparent()
    anchor.addnext(paragraph)
    return paragraph


def add_table(doc: Document, anchor, rows: list[list[str]], meta: tuple[str, str] | None) -> object:
    columns = max((len(r) for r in rows), default=1)
    table = doc.add_table(rows=0, cols=columns)
    table.style = "Table Grid"
    if meta:
        for label, value in (("Table Name", meta[0]), ("Table Description", meta[1])):
            cells = table.add_row().cells
            merged = cells[0].merge(cells[-1])
            merged.text = f"{label}: {value}"
    for index, values in enumerate(rows):
        cells = table.add_row().cells
        for col, value in enumerate(values):
            if col < columns:
                cells[col].text = value.replace("\\|", "|").strip()
                if index == 0 and not meta:
                    for run in cells[col].paragraphs[0].runs:
                        run.bold = True
    anchor.addnext(table._tbl)
    return table._tbl


def render(doc: Document, anchor, lines: list[str]) -> object:
    meta: tuple[str, str] | None = None
    table_lines: list[str] = []

    def flush() -> object:
        nonlocal anchor, meta, table_lines
        if table_lines:
            rows = [[c.strip() for c in line.strip().strip("|").split("|")]
                    for line in table_lines
                    if not re.fullmatch(r"\|[\s:|-]+\|", line.strip())]
            anchor = add_table(doc, anchor, rows, meta)
            table_lines = []
            meta = None
        return anchor

    for raw in lines:
        line = raw.rstrip("\n")
        stripped = line.strip()
        injection = INJECT_RE.fullmatch(stripped)
        meta_match = META_RE.fullmatch(stripped)
        if injection:
            anchor = flush()
            kind, tag = injection.groups()
            if kind == "SQL":
                anchor = add_code(doc, anchor, sql_block(tag))
            elif kind == "OUT":
                anchor = add_code(doc, anchor, output_block(tag), fill="EAF1F8")
            else:
                anchor = add_picture(doc, anchor, tag)
        elif meta_match:
            anchor = flush()
            meta = (meta_match.group(1), meta_match.group(2))
        elif stripped.startswith("|") and stripped.endswith("|"):
            table_lines.append(stripped)
        elif not stripped:
            continue
        else:
            anchor = flush()
            anchor = add_paragraph(doc, anchor, stripped)
    return flush()


def populate_cover(doc: Document) -> None:
    names = list(MEMBERS)
    for paragraph in doc.paragraphs:
        text = paragraph.text.strip()
        if text == "PROJECT TITLE":
            paragraph.text = "ShareVey: A Survey Swap Application for Student Researchers"
        elif "Student" in text and "Name" in text and names:
            paragraph.text = names.pop(0)
        elif text == "Group No":
            paragraph.text = "Group 3 (BSIT 3-1)"


def main() -> int:
    if not TEMPLATE.exists():
        raise SystemExit(f"ERROR: template missing: {TEMPLATE}")
    DOCX.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(TEMPLATE, DOCX)
    doc = Document(DOCX)
    populate_cover(doc)

    for filename, heading in HEADINGS.items():
        path = SECTIONS / filename
        if not path.exists():
            print(f"WARN: missing {path}")
            continue
        anchor = None
        for paragraph in doc.paragraphs:
            if paragraph.text.strip().startswith(heading):
                anchor = paragraph._p
                break
        if anchor is None:
            print(f"WARN: template heading not found for {heading}")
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
        ["python", "-c",
         "from pypdf import PdfReader; import sys; "
         "print(len(PdfReader(sys.argv[1]).pages))", str(PDF)],
        cwd=ROOT, capture_output=True, text=True,
    )
    if result.returncode == 0:
        print(f"PDF pages: {result.stdout.strip()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
