#!/usr/bin/env python3
"""Parse the Group 3 WBS workbook into clean Markdown for the documentation lead."""
from __future__ import annotations

import re
from pathlib import Path

from openpyxl import load_workbook

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "reference" / "Group 3_Activity#6 WBS.xlsx"
TARGET = ROOT / "reference_cache" / "wbs_extracted.md"


def cell(value: object) -> str:
    if value is None:
        return ""
    text = str(value).replace("\r", " ").replace("\n", " ").strip()
    text = text.replace("—", "-").replace("–", "-")
    return text.replace("|", "\\|")


def main() -> int:
    if not SOURCE.exists():
        raise SystemExit(f"ERROR: missing {SOURCE}")
    wb = load_workbook(SOURCE, data_only=True, read_only=True)
    lines = ["# Group 3 Activity 6 WBS (extracted)", "", "> Auto-extracted from the read-only source workbook.", ""]

    for ws in wb.worksheets:
        rows: list[list[str]] = []
        for raw in ws.iter_rows(values_only=True):
            row = [cell(v) for v in raw]
            while row and row[-1] == "":
                row.pop()
            if any(row):
                rows.append(row)
        lines.extend([f"## {ws.title}", ""])
        if not rows:
            lines.extend(["_(empty sheet)_", ""])
            continue
        width = max(len(r) for r in rows)
        header = rows[0] + [""] * (width - len(rows[0]))
        lines.append("| " + " | ".join(header) + " |")
        lines.append("|" + "|".join(["---"] * width) + "|")
        for row in rows[1:]:
            padded = row + [""] * (width - len(row))
            lines.append("| " + " | ".join(padded) + " |")
        lines.append("")

    TARGET.parent.mkdir(parents=True, exist_ok=True)
    TARGET.write_text("\n".join(lines).rstrip() + "\n", encoding="utf-8")
    print(f"Wrote {TARGET.relative_to(ROOT)} ({len(wb.worksheets)} sheets)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
