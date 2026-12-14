#!/usr/bin/env python3
"""Apply the humanizer skill's prose edits while protecting technical content."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "docs" / "sections"
TARGET = ROOT / "docs" / "sections_humanized"

GLOBAL = [
    ("Crucially, ", ""),
    ("guarantees that", "ensures that"),
    ("systematically normalized", "normalized"),
    ("directly addressing", "addressing"),
    ("strictly omitting", "omitting"),
    ("strictly upholding", "upholding"),
    ("strictly isolating", "isolating"),
    ("rather than being dropped by an inner join", "which an inner join would drop"),
    ("rather than blindly auto-banning students on shared campus Wi-Fi",
     "and does not auto-ban students on shared campus Wi-Fi"),
    ("Rather than re-implementing a full questionnaire authoring engine, ShareVey links directly to",
     "ShareVey links to"),
    ("rather than infallible proof of fraud", "not proof of fraud"),
    ("require acknowledgment", "remain"),
    ("Rather than overwriting a single mutable `last_transaction_amount` column on `users`, every credit change is appended to `credit_ledger`,",
     "Every credit change is appended to `credit_ledger` instead of overwriting a mutable `last_transaction_amount` column on `users`,"),
    ("Together with ShareVey's zero-questionnaire-answer boundary (keeping all Google Forms responses outside `sharevey_db`), these database controls uphold ethical data minimization and institutional privacy compliance.",
     "ShareVey keeps all Google Forms responses outside `sharevey_db`, which limits the data the database must protect."),
    ("causing mutating-table conflicts", "mutating-table conflicts"),
    ("without causing mutating-table conflicts", "without mutating-table conflicts"),
]

IDENTIFIERS = [
    "universities", "users", "user_profiles", "surveys", "survey_criteria",
    "survey_participations", "credit_ledger", "fraud_flags", "audit_logs",
    "ddl_full_schema", "inner_join_matchmaking", "left_join_dashboard",
    "subquery_speeders", "txn_verify_completion", "view_eligible_surveys",
    "sp_promote_survey", "trg_before_participation_insert",
    "trg_after_fraud_flag_insert", "trg_after_credit_ledger_insert",
    "backup_restore_cmds", "concurrency_for_update", "import_export_csv",
    "v_eligible_active_surveys",
]
MARKER_RE = re.compile(r"<!--\s*(?:INJECT_SQL|INJECT_OUT|INJECT_IMG|TABLE_META):[^>]*-->")


def humanize(text: str) -> str:
    for old, new in GLOBAL:
        text = text.replace(old, new)
    text = text.replace("**", "")
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text


def validate(source: str, result: str, name: str) -> None:
    for forbidden, label in (("\u2014", "em dash"), ("\u2013", "en dash"), ("```", "code fence")):
        if forbidden in result:
            raise SystemExit(f"{name}: {label} present")
    if re.search(r"^# ", result, re.M):
        raise SystemExit(f"{name}: H1 heading present")
    if MARKER_RE.findall(source) != MARKER_RE.findall(result):
        raise SystemExit(f"{name}: injection markers changed")
    source_tables = [line for line in source.splitlines() if line.startswith("|")]
    result_tables = [line for line in result.splitlines() if line.startswith("|")]
    if source_tables != result_tables:
        raise SystemExit(f"{name}: Markdown tables changed")
    for token in IDENTIFIERS:
        if source.count(token) != result.count(token):
            raise SystemExit(f"{name}: identifier '{token}' count changed")


def main() -> int:
    TARGET.mkdir(parents=True, exist_ok=True)
    files = sorted(SOURCE.glob("*.md"))
    if not files:
        raise SystemExit(f"No sources in {SOURCE}")
    for path in files:
        source = path.read_text(encoding="utf-8")
        result = humanize(source)
        validate(source, result, path.name)
        (TARGET / path.name).write_text(result, encoding="utf-8")
        print(f"Humanized {path.name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
