#!/usr/bin/env python3
"""Docker MySQL 8.0 verification, Section IV capture, dump, and round-trip restore.

Usage: python scripts/verify_db.py [--skip-verify]
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CORE = ROOT / "db" / "core"
SEED = ROOT / "db" / "seed"
VERIFY = ROOT / "db" / "verify"
OUT = VERIFY / "outputs"
MYSQL_FILES = VERIFY / "mysql-files"
DUMP = ROOT / "output" / "sharevey_dump.sql"
STATUS = ROOT / "status" / "opencode.md"

CTR = f"sharevey_verify_{os.getpid()}"
PWD = "shar3vey_root"
SECTION_RE = re.compile(r"--\s*@SECTION:\s*([\w-]+)\s*\n(.*?)\n\s*--\s*@ENDSECTION", re.S)
TEST_RE = re.compile(r"--\s*@TEST:\s*([\w-]+)\s*\n(.*?)\n\s*--\s*@ENDTEST", re.S)

EXECUTABLE_TAGS = [
    "inner_join_matchmaking", "left_join_dashboard", "subquery_speeders",
    "txn_verify_completion", "concurrency_for_update", "import_export_csv",
]


def docker(*args: str, input_text: str | None = None, check: bool = True) -> subprocess.CompletedProcess[str]:
    proc = subprocess.run(
        ["docker", *args], input=input_text, text=True, encoding="utf-8",
        errors="replace", capture_output=True,
    )
    if check and proc.returncode:
        raise RuntimeError(f"docker {' '.join(args[:3])} failed: {proc.stderr.strip()}")
    return proc


def mysql(sql: str | None = None, *, database: str | None = None, table: bool = False,
          batch: bool = False, force: bool = False, check: bool = False) -> subprocess.CompletedProcess[str]:
    args = ["exec", "-i", "-e", f"MYSQL_PWD={PWD}", CTR, "mysql", "-uroot"]
    if table:
        args.append("--table")
    if batch:
        args.extend(["--batch", "--skip-column-names"])
    if force:
        args.append("--force")
    if database:
        args.append(database)
    return docker(*args, input_text=sql, check=check)


def log(message: str) -> None:
    STATUS.parent.mkdir(parents=True, exist_ok=True)
    with STATUS.open("a", encoding="utf-8") as handle:
        handle.write(f"- {message}\n")


def capture(tag: str, text: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"{tag}.txt").write_text(text.strip() + "\n", encoding="utf-8")


def result_text(proc: subprocess.CompletedProcess[str]) -> str:
    text = proc.stdout or ""
    if proc.stderr and "Using a password" not in proc.stderr:
        text += "\n[stderr]\n" + proc.stderr
    return text


def blocks(path: Path, pattern: re.Pattern[str]) -> dict[str, str]:
    if not path.exists():
        return {}
    text = path.read_text(encoding="utf-8", errors="replace")
    return {match.group(1).strip(): match.group(2).strip() for match in pattern.finditer(text)}


def start_container() -> None:
    docker("rm", "-f", CTR, check=False)
    docker(
        "run", "-d", "--name", CTR,
        "-e", f"MYSQL_ROOT_PASSWORD={PWD}",
        "-v", f"{ROOT}:/workspace:ro",
        "-v", f"{MYSQL_FILES}:/var/lib/mysql-files",
        "mysql:8.0",
        "--secure-file-priv=/var/lib/mysql-files",
        "--local-infile=1",
    )
    for _ in range(240):
        ping = docker("exec", "-e", f"MYSQL_PWD={PWD}", CTR, "mysqladmin", "ping", "-uroot", check=False)
        if ping.returncode == 0 and "alive" in (ping.stdout or ""):
            return
        time.sleep(0.5)
    raise RuntimeError("MySQL container did not become ready within 120s")


def export_dump() -> str:
    raw = docker(
        "exec", "-e", f"MYSQL_PWD={PWD}", CTR, "mysqldump",
        "--routines", "--triggers", "--events", "--single-transaction",
        "--no-tablespaces", "--default-character-set=utf8mb4", "sharevey_db", check=True,
    ).stdout
    raw = re.sub(r"/\*!\d+\s+DEFINER=.*?\*/", "", raw, flags=re.S)
    raw = re.sub(r"DEFINER=`[^`]*`@`[^`]*`", "", raw)
    raw = raw.replace("utf8mb4_0900_ai_ci", "utf8mb4_unicode_ci")
    DUMP.parent.mkdir(parents=True, exist_ok=True)
    DUMP.write_text(raw, encoding="utf-8")
    return raw


def round_trip(dump_sql: str) -> bool:
    mysql("CREATE DATABASE IF NOT EXISTS sharevey_restore_test "
          "CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci", check=True)
    restored = mysql(dump_sql, database="sharevey_restore_test", check=False)
    if restored.returncode:
        log(f"ROUND-TRIP import failed: {restored.stderr.strip()[:300]}")
        return False

    def count(query: str) -> int:
        proc = mysql(query, batch=True)
        values = [v for v in (proc.stdout or "").strip().splitlines() if v.strip()]
        try:
            return int(values[-1])
        except (ValueError, IndexError):
            return -1

    actual = {
        "tables": count("SELECT COUNT(*) FROM information_schema.tables "
                        "WHERE table_schema='sharevey_restore_test' AND table_type='BASE TABLE'"),
        "views": count("SELECT COUNT(*) FROM information_schema.tables "
                       "WHERE table_schema='sharevey_restore_test' AND table_type='VIEW'"),
        "procedures": count("SELECT COUNT(*) FROM information_schema.routines "
                            "WHERE routine_schema='sharevey_restore_test' AND routine_type='PROCEDURE'"),
        "triggers": count("SELECT COUNT(*) FROM information_schema.triggers "
                          "WHERE trigger_schema='sharevey_restore_test'"),
    }
    expected = {"tables": 9, "views": 1, "procedures": 1, "triggers": 3}
    ok = actual == expected
    detail = ", ".join(f"{k}={v}/{expected[k]}" for k, v in actual.items())
    log(f"ROUND-TRIP {'PASS' if ok else 'FAIL'}: {detail}")
    return ok


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--skip-verify", action="store_true", help="skip Section IV capture")
    args = ap.parse_args()

    for directory in (OUT, MYSQL_FILES):
        directory.mkdir(parents=True, exist_ok=True)
    source_csv = SEED / "sample_universities.csv"
    if source_csv.exists():
        (MYSQL_FILES / "sample_universities.csv").write_bytes(
            source_csv.read_bytes().replace(b"\r\n", b"\n")
        )

    sections: dict[str, str] = {}
    for sql_file in sorted(CORE.glob("*.sql")):
        sections.update(blocks(sql_file, SECTION_RE))
    tests = blocks(VERIFY / "test_suite.sql", TEST_RE)

    started = False
    try:
        start_container()
        started = True
        log("Docker MySQL 8.0 started with --secure-file-priv=/var/lib/mysql-files")

        for name in ("01_schema.sql", "02_seed.sql", "03_routines.sql"):
            path = SEED / name if name == "02_seed.sql" else CORE / name
            if not path.exists():
                raise RuntimeError(f"missing bootstrap file: {path}")
            proc = mysql(path.read_text(encoding="utf-8"), check=True)
            log(f"Loaded {name}: {'OK' if proc.returncode == 0 else proc.stderr[:200]}")

        if not args.skip_verify:
            for tag in EXECUTABLE_TAGS:
                block = sections.get(tag)
                if not block:
                    capture(tag, f"[MISSING SECTION: {tag}]")
                    continue
                if tag == "import_export_csv":
                    stale = MYSQL_FILES / "anonymized_recruitment_metrics.csv"
                    if stale.exists():
                        stale.unlink()
                proc = mysql(block, table=True, force=True)
                text = result_text(proc)
                if tag == "import_export_csv":
                    proof = mysql(
                        "SELECT university_id, university_name, email_domain, region, city "
                        "FROM universities WHERE university_id BETWEEN 6 AND 8",
                        database="sharevey_db", table=True,
                    )
                    text += "\n[loaded rows]\n" + (proof.stdout or "")
                    if stale.exists():
                        text += "\n[outfile]\n" + stale.read_text(encoding="utf-8", errors="replace")
                capture(tag, text)

            for tag in ("view_eligible_surveys", "sp_promote_survey",
                        "trg_before_participation_insert", "trg_after_fraud_flag_insert",
                        "trg_after_credit_ledger_insert"):
                if tag in tests:
                    capture(tag, result_text(mysql(tests[tag], table=True, force=True)))
                else:
                    capture(tag, f"[MISSING TEST: {tag}]")

            capture("ddl_full_schema", sections.get("ddl_full_schema", "[MISSING SECTION]"))
            capture("backup_restore_cmds", sections.get("backup_restore_cmds", "[MISSING SECTION]"))

        dump_sql = export_dump()
        log("Dump exported to output/sharevey_dump.sql (DEFINER stripped, utf8mb4_unicode_ci)")
        round_trip(dump_sql)
        return 0
    except Exception as exc:  # noqa: BLE001 - surfaced in status file
        print(f"ERROR: {exc}", file=sys.stderr)
        log(f"verify_db.py ERROR: {exc}")
        return 1
    finally:
        if started:
            docker("rm", "-f", CTR, check=False)


if __name__ == "__main__":
    raise SystemExit(main())
