#!/usr/bin/env python3
"""Print the last 10 commits plus a compact view of status/*.md."""
from __future__ import annotations

import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STATUS = ROOT / "status"


def main() -> int:
    log = subprocess.run(
        ["git", "log", "--oneline", "-n", "10"], cwd=ROOT,
        text=True, encoding="utf-8", errors="replace", capture_output=True,
    )
    print("=== git log --oneline -n 10 ===")
    print(log.stdout.strip() or "(no commits)")

    print("=== status/*.md ===")
    files = sorted(STATUS.glob("*.md")) if STATUS.exists() else []
    if not files:
        print("(none)")
        return 0
    for path in files:
        print(f"--- {path.name} ---")
        lines = [line.rstrip() for line in path.read_text(encoding="utf-8", errors="replace").splitlines()]
        shown = 0
        for line in lines:
            if not line.strip():
                continue
            print(line[:400])
            shown += 1
            if shown >= 20:
                print("... (truncated)")
                break
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
