#!/usr/bin/env python3
"""Rasterize Antigravity's Mermaid sources into high-DPI PNGs."""
from __future__ import annotations

import importlib.util
import shutil
import subprocess
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ROOT / "docs" / "diagrams"
TARGET = ROOT / "docs" / "diagrams" / "rendered"
NAMES = ("erd", "dfd_level0", "dfd_level1")


def mermaid_cli(source: Path, target: Path) -> bool:
    npx = shutil.which("npx") or "npx"
    proc = subprocess.run(
        [npx, "-y", "@mermaid-js/mermaid-cli@11", "-i", str(source),
         "-o", str(target), "-b", "white", "-s", "3"],
        cwd=ROOT, text=True, encoding="utf-8", errors="replace", capture_output=True,
    )
    if proc.returncode or not target.exists():
        print(proc.stderr.strip()[:800])
        return False
    return True


def playwright_fallback(source: Path, target: Path) -> bool:
    if not importlib.util.find_spec("playwright"):
        return False
    from playwright.sync_api import sync_playwright

    html = (
        "<html><body style='margin:0;background:white'><pre class='mermaid'>"
        + source.read_text(encoding="utf-8").replace("<", "&lt;")
        + "</pre><script type='module'>import mermaid from "
        "'https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.esm.min.mjs';"
        "mermaid.initialize({startOnLoad:true});</script></body></html>"
    )
    page_file = source.with_suffix(".html")
    page_file.write_text(html, encoding="utf-8")
    with sync_playwright() as pw:
        browser = pw.chromium.launch()
        page = browser.new_page(device_scale_factor=3, viewport={"width": 1800, "height": 1200})
        page.goto(page_file.as_uri())
        page.wait_for_timeout(2500)
        page.screenshot(path=str(target), full_page=True)
        browser.close()
    return target.exists()


def main() -> int:
    if not SOURCES.exists():
        raise SystemExit(f"ERROR: missing {SOURCES}")
    TARGET.mkdir(parents=True, exist_ok=True)
    failed: list[str] = []
    for name in NAMES:
        source = SOURCES / f"{name}.mmd"
        target = TARGET / f"{name}.png"
        if not source.exists():
            print(f"MISSING: {source}")
            failed.append(name)
            continue
        ok = mermaid_cli(source, target)
        if not ok:
            ok = playwright_fallback(source, target)
        if not ok:
            print(f"FAILED: {name} (install playwright + chromium for fallback)")
            failed.append(name)
            continue
        with Image.open(target) as image:
            width, height = image.size
        print(f"OK: {target.relative_to(ROOT)} {width}x{height}")
        if width < 800 or height < 300:
            print(f"WARN: {name} rendered small ({width}x{height})")

    if failed:
        raise SystemExit("Failed diagrams: " + ", ".join(failed))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
