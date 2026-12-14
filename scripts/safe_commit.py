#!/usr/bin/env python3
"""Lock-safe, path-scoped, Conventional Commit wrapper.

Usage: python scripts/safe_commit.py <agent> <type> <scope> "<message>"
Commit format: <type>(<scope>): <message> [<agent>]
"""
from __future__ import annotations

import argparse
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LOCK = ROOT / ".git" / "index.lock"

OWNED = {
    "opencode": [
        "plans/plan_opencode.md",
        "status/opencode.md",
        "reference_cache",
        "scripts",
        "db/seed",
        "db/verify",
        "docs/diagrams/rendered",
        "docs/sections_humanized",
        "output",
    ],
    "antigravity": [
        "plans/plan_antigravity.md",
        "status/antigravity.md",
        "db/core",
        "docs/sections",
        "docs/diagrams",
    ],
}
TYPES = {"feat", "fix", "docs", "chore", "test", "refactor", "build", "ci"}


def git(*args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", *args], cwd=ROOT, text=True, encoding="utf-8",
        errors="replace", capture_output=True,
    )


def wait_for_lock(timeout: float = 60.0) -> None:
    start = time.monotonic()
    while LOCK.exists() and time.monotonic() - start < timeout:
        time.sleep(0.5)
    if LOCK.exists():
        raise SystemExit("ERROR: .git/index.lock still present after 60s; aborting.")


def tracked(path: str) -> bool:
    return bool(git("ls-files", "--", path).stdout.strip())


def owned_paths(agent: str) -> list[str]:
    paths = [p for p in OWNED[agent] if (ROOT / p).exists() or tracked(p)]
    if agent == "antigravity":
        paths.append(":(exclude)docs/diagrams/rendered/")
    return paths


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("agent", choices=sorted(OWNED))
    ap.add_argument("type", help="Conventional Commit type")
    ap.add_argument("scope")
    ap.add_argument("message")
    args = ap.parse_args()

    if args.type not in TYPES:
        raise SystemExit(f"ERROR: type must be one of {sorted(TYPES)}")
    if not re.fullmatch(r"[a-z0-9_.-]+", args.scope):
        raise SystemExit("ERROR: scope must match [a-z0-9_.-]+")
    message = args.message.strip()
    if not message or "\n" in message:
        raise SystemExit("ERROR: message must be a single non-empty line")

    full_message = f"{args.type}({args.scope}): {message} [{args.agent}]"
    paths = owned_paths(args.agent)
    if not paths:
        raise SystemExit("ERROR: no owned paths exist to stage")

    for attempt in range(1, 4):
        wait_for_lock()
        added = git("add", "-A", "--", *paths)
        if added.returncode:
            if "index.lock" in added.stderr.lower():
                continue
            print(added.stderr.strip(), file=sys.stderr)
            return added.returncode

        staged = git("diff", "--cached", "--name-only")
        if not staged.stdout.strip():
            print("Nothing staged; no commit created.")
            return 0

        committed = git("commit", "-m", full_message)
        if committed.returncode == 0:
            print(f"Committed: {full_message}")
            print(staged.stdout.strip())
            return 0
        if "index.lock" in committed.stderr.lower():
            print(f"Lock collision on attempt {attempt}; retrying.")
            continue
        print(committed.stderr.strip(), file=sys.stderr)
        return committed.returncode

    print("ERROR: could not commit after 3 attempts due to index.lock", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
