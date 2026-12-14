# PLAN — OpenCode (DevOps / Automation / Verification / Humanizer)
Phase 0, 2026-12-14. Scope: `scripts/`, `reference_cache/`, `db/seed/`, `db/verify/`, `docs/diagrams/rendered/`, `docs/sections_humanized/`, `output/`, `status/opencode.md`.
SSOT: `AGENTS_PLAN.md`. Reference files stay READ-ONLY. Only this plan file is written now.

---

## 0. Verified local tool audit (drives all decisions)
| Tool | State | Consequence |
|---|---|---|
| Python 3.15.0 + pip 26.2.1 | OK, PyPI reachable (`pip index` works) | `pip install openpyxl python-docx pywin32` in Phase 1 |
| Pillow (`PIL`) | Installed | Image sanity checks / resize fallback |
| openpyxl, pandas, python-docx, matplotlib, pywin32, docx2pdf | **Absent** | Install only the 3 needed: `openpyxl`, `python-docx`, `pywin32` |
| Docker 29.7.2 | OK | MySQL 8.0 container for verify/dump/restore |
| Node + npm + npx | OK | `npx -y @mermaid-js/mermaid-cli@11` for diagram rasterization |
| Graphviz `dot`, `mmdc`, LibreOffice/soffice, ImageMagick | **Absent** | Do NOT propose DOT/LibreOffice paths |
| Word COM (`Word.Application\CLSID`) | **Registered** | DOCX→PDF via `pywin32` (`SaveAs`, FileFormat=17); no LibreOffice |
| `reference/Final Project Documentation - Template.docx` | **Present** (1,370,266 bytes, verified) | `build_docx.py` MUST clone it; no from-scratch build |

**Diagram format decision:** Antigravity writes Mermaid `.mmd`; `render_diagrams.py` runs `npx -y @mermaid-js/mermaid-cli@11 -i <in>.mmd -o <out>.png -b white -s 3` (scale 3 ≈ 300 DPI crisp PNG). Fallback if Chromium download fails: `pip install playwright && playwright install chromium`, render Mermaid in a local HTML file at `deviceScaleFactor=3`.

---

## 1. LOCKED contracts (Antigravity FINAL RESOLUTIONS)
1. **Injection markers** (exact, one per line, no extra attributes, no pipe captions, no backslashes):
   `<!-- INJECT_SQL: <tag> -->`, `<!-- INJECT_OUT: <tag> -->`, `<!-- INJECT_IMG: <name>.png -->` (`erd.png`, `dfd_level0.png`, `dfd_level1.png`; italic figure caption on the immediately following line), and `<!-- TABLE_META: <table_name> | <table_description> -->`.
   Parser regexes: `<!--\s*INJECT_(SQL|OUT|IMG):\s*([A-Za-z0-9_.-]+)\s*-->` and `<!--\s*TABLE_META:\s*([a-z0-9_]+)\s*\|\s*(.+?)\s*-->`.
2. **Section tags** — 13 total, each wrapped in core SQL as `-- @SECTION: <tag>` / `-- @ENDSECTION` (12 Section IV/V tags + `ddl_full_schema` in `01_schema.sql`):
   `ddl_full_schema`, `inner_join_matchmaking`, `left_join_dashboard`, `subquery_speeders`, `txn_verify_completion`,
   `view_eligible_surveys`, `sp_promote_survey`, `trg_before_participation_insert`,
   `trg_after_fraud_flag_insert`, `trg_after_credit_ledger_insert`, `backup_restore_cmds`,
   `concurrency_for_update`, `import_export_csv`.
3. **Diagram sources (LOCKED: Mermaid, NOT Graphviz DOT):** `docs/diagrams/erd.mmd`, `dfd_level0.mmd`, `dfd_level1.mmd` (no external image links, `%%` comments OK). Output names fixed: `erd.png`, `dfd_level0.png`, `dfd_level1.png`. DOT rejected locally (no `dot`; a Docker DOT container adds a needless dependency).
4. **Seed ID convention (LOCKED to Antigravity's pins):** universities `1..5` seeded in `02_seed.sql` (PUP, UP Diliman, FEU, UST, DLSU); CSV adds `6..8` (Ateneo, Mapua, NU). Users `1..5` researchers, `6..30` respondents; surveys `1..12`; participations `1..40`; credit_ledger `1..50`; fraud_flags `1..6`. Pins: `@target_respondent_id=6` (verified, ≥2 matching active surveys, ≥1 attempted); user 1 (`credit_balance` ≥ 50) owns active unpromoted survey 2 → `sp_promote_survey(1, 2, 25)`; `txn_verify_completion` on survey 1, participation 40, token `11111111-1111-4111-8111-111111111140`, status `initiated`; `concurrency_for_update` on survey 3 (`current_responses = target_quota - 1`); `left_join_dashboard` zero-response on survey 4 (0 participations); survey 5 full for the quota-full trigger test. All active `expires_at` values use `DATE_ADD(NOW(), INTERVAL n DAY)`.
5. **CSV format for `import_export_csv`:** `sample_universities.csv` = UTF-8, LF, comma-separated, header row `university_name,email_domain,region,city,is_active`, no quoting. Antigravity's `LOAD DATA INFILE` must use `FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 LINES` and `INTO OUTFILE` must target the mounted secure dir.

---

## 2. `scripts/` — pure-Python automation suite
All scripts stdlib-only unless noted; each has `argparse`, `--help`, clear exit codes, and writes only to owned paths.

**`safe_commit.py`** — `python scripts/safe_commit.py <agent> <type> <scope> "<msg>"`
- Allowlist agents `opencode|antigravity`; allowlist conventional types `feat|fix|docs|chore|test|refactor|build|ci`.
- Message: `<type>(<scope>): <msg> [<agent>]`.
- Retry loop on `.git/index.lock`: poll ≤60 s @0.5 s; retry the whole `git add`+`git commit` up to 3 times.
- Strict staging maps (never `git add .`):
  - `opencode`: `plans/plan_opencode.md`, `status/opencode.md`, `reference_cache/`, `scripts/`, `db/seed/`, `db/verify/`, `docs/diagrams/rendered/`, `docs/sections_humanized/`, `output/`.
  - `antigravity`: `plans/plan_antigravity.md`, `status/antigravity.md`, `db/core/`, `docs/sections/`, `docs/diagrams/` **minus** `docs/diagrams/rendered/`.
- Uses `git add -A -- <paths>` with explicit exclusion of the rendered subdir; aborts if nothing staged.

**`sync_status.py`** — `python scripts/sync_status.py`
- Prints `git log --oneline -n 10` then compact `status/*.md` (name + first 20 non-empty lines, 400-char cap each). No color, no decoration.

**`extract_wbs.py`** — `python scripts/extract_wbs.py`
- `openpyxl` reads `reference/Group 3_Activity#6 WBS.xlsx` (all sheets, values only), writes clean Markdown `reference_cache/wbs_extracted.md`: title, per-sheet `##` heading, header row + pipe-escaped table rows, blank-cell normalization. No em dashes introduced.

**`verify_db.py`** — `python scripts/verify_db.py [--skip-verify]`
- Docker run `mysql:8.0` with `MYSQL_ROOT_PASSWORD`, named volume/host dir `db/verify/mysql-files` mounted at `/var/lib/mysql-files` and `--secure-file-priv=/var/lib/mysql-files`; repo mounted read-only at `/workspace`, mysql-files dir read-write.
- Bootstrap with ONLY `01_schema.sql` → `02_seed.sql` → `03_routines.sql` (routines after seed so triggers do not reject historical rows). NEVER bulk-load `04_queries_dba.sql`.
- Captures each tag ONCE into `db/verify/outputs/<tag>.txt`: execute each executable `04_queries_dba.sql` section once via `mysql -t --table`; obtain the 5 `03_routines.sql` outputs by running `db/verify/test_suite.sql` calls (view SELECT, procedure CALL, three trigger tests); capture `ddl_full_schema` SQL text only (no re-execution); capture `backup_restore_cmds` as the dump + round-trip restore summary. For `import_export_csv`, delete any stale outfile first and append a follow-up SELECT proving the 3 new university rows plus outfile contents. Fire all three `SIGNAL SQLSTATE '45000'` cases (self-participation, non-active/expired, quota-full) and capture the `ERROR 1644` text.
- Records PASS/FAIL per tag (non-empty result unless the tag is an expected-error test).
- Dump: `mysqldump --routines --triggers --events --single-transaction --no-tablespaces --default-character-set=utf8mb4 sharevey_db`, then strip full versioned DEFINER wrappers (`/*!50013 DEFINER=... SQL SECURITY DEFINER */`, `/*!50017 DEFINER=...*/`, plain `DEFINER=...`) and rewrite `utf8mb4_0900_ai_ci` → `utf8mb4_unicode_ci`; write `output/sharevey_dump.sql`. Normalize `sample_universities.csv` to LF before copying into `db/verify/mysql-files/`.
- Round-trip: create blank `sharevey_restore_test`, import dump, assert via `information_schema`: 9 `TABLE_TYPE = 'BASE TABLE'`, 1 `TABLE_TYPE = 'VIEW'` (`v_eligible_active_surveys`), 1 procedure (`sp_promote_survey`), 3 triggers; append PASS/FAIL to `status/opencode.md`. Tear down container.

**`render_diagrams.py`** — `python scripts/render_diagrams.py`
- For each of the 3 `.mmd` sources, call `npx -y @mermaid-js/mermaid-cli@11 -i in -o docs/diagrams/rendered/<name>.png -b white -s 3`; verify PNG opens via Pillow and dimensions > 800 px; Playwright fallback per §0.

**`build_docx.py`** — `python scripts/build_docx.py`
- `shutil.copy2` template → `output/ShareVey_DBA_Architectural_Plan.docx` (original untouched).
- Inject `docs/sections_humanized/*.md` in order, replacing the typed markers: SQL marker → shaded/bordered Consolas 9 pt paragraph block from the core SQL block, OUT marker → formatted result-table/console box from `db/verify/outputs/<tag>.txt`, IMG marker → `add_picture` scaled to page width from `docs/diagrams/rendered/`.
- Build the 9 Data Dictionary tables ONLY from `docs/sections_humanized/02_database_design.md`: each `<!-- TABLE_META: <table_name> | <table_description> -->` line precedes its 7-column Markdown table; parse into the cloned template's merged-header Word tables. No generation from `AGENTS_PLAN` §4 (prevents duplicates).
- Fill PUP cover + Group 3 metadata + WBS sprint timeline from `reference_cache/wbs_extracted.md`, populating the template's verified tables exactly: `Team Member | Role` and `Sprint | Start Date | End Date | Goals / Tasks | Status`.
- Convert to PDF via `win32com.client.Dispatch("Word.Application")` → `Document.SaveAs(pdf, FileFormat=17)`; verify PDF exists and page count > 0. Template is confirmed present; cloning is mandatory, no from-scratch fallback.

---

## 3. `db/seed/` + `db/verify/`
**`db/seed/02_seed.sql`** — realistic PH university data, deterministic IDs:
- universities: `1 PUP` (`iskolarngbayan.pup.edu.ph`), `2 UP Diliman` (`up.edu.ph`), `3 FEU` (`feu.edu.ph`), `4 UST` (`ust.edu.ph`), `5 DLSU` (`dlsu.edu.ph`); regions/cities NCR, Quezon City/Manila.
- universities `6..8` live only in `sample_universities.csv` (Ateneo, Mapua, NU, UTF-8 LF) so `LOAD DATA INFILE` adds rows without unique collisions.
- users/profiles: 5 researchers (IDs 1..5, active, verified, varying credit balances incl. one high balance for `sp_promote_survey`) + 25 respondents (6..30) spread across universities/ages/genders/year levels/regions so every `survey_criteria` filter matches at least one row and at least one row is excluded by `NOT IN`.
- surveys 1..12: mix active/paused/completed/draft, promoted vs not, `target_quota` 3..30 with `current_responses` 0..quota (include one survey at exactly quota-1 for `FOR UPDATE` last-slot lock, and one full survey for the trigger test); criteria rows varied (NULL = any, plus specific gender/region/university/age bands).
- participations 1..40 with distinct UUID tokens, statuses `verified/initiated/flagged/rejected`, completion times both fast (`< 0.30 * est_duration_sec`) and normal, shared IP cluster for `shared_ip` rule; `credit_ledger` 1..50 with all four `transaction_type` values and consistent `balance_after`; `fraud_flags` 1..6 covering all five `rule_triggered` values; `audit_logs` pre-populated plus trigger-generated rows.
- Design rule: **every Section IV object returns ≥1 row** (or the documented expected 1644 error). Coverage matrix: join queries (multi-university respondents), speeders (fast rows), NOT IN (already-attempted respondent), txn (one eligible verified participation + quota-1 survey), view (active open surveys), procedure (researcher with sufficient credits), audit triggers (ledger/flag inserts), CSV import/export (3 new universities + anonymized metrics rows).

**`db/verify/test_suite.sql`** — explicit smoke tests per tag, including the 1644 self-participation case, procedure success + insufficient-credit case, and post-restore counts.

---

## 4. Humanizer pass (Phase 3) — exact workflow
1. Load the `humanizer` skill. For each `docs/sections/*.md`:
   - **Protect spans** before editing: replace fenced code blocks, inline code, table rows (`^|`), `<!-- ... -->` markers, and citation tokens with opaque placeholders (`@@P0@@`), keep a restore map.
   - Feed only prose to the humanizer; enforce academic IT-student tone, no stock AI words, no "not X but Y" triads, no one-line closers.
   - Restore placeholders verbatim; write `docs/sections_humanized/<same name>.md`.
2. Automated assertions (fail = do not ship):
   - zero `—` and zero `–` in every output file;
   - marker multiset in output == marker multiset in source (exact strings, including `INJECT_SQL` / `INJECT_OUT` / `INJECT_IMG` / `TABLE_META`);
   - locked identifiers unchanged (all 9 table names, all 13 `@SECTION` tags, `v_eligible_active_surveys`, `TABLE_META`, and all `INJECT_*` markers, case-sensitive);
   - count of `^|` table lines in output == source count.
3. Report any diff to `status/opencode.md`; never silently "fix" a protected token.

---

## 5. Gate order
Phase 1: install deps → create 6 scripts → run `extract_wbs.py` → `safe_commit.py opencode ...`.
Phase 2: write `db/seed/*` + `db/verify/test_suite.sql`; wait for `db/core/*`; run `verify_db.py`, log errors to `status/opencode.md`.
Phase 3: full verify + dump + round-trip → `render_diagrams.py` → humanizer pass → `build_docx.py` → commit outputs.

---

## 6. Blockers / open questions
NONE. All Phase 0 conflicts closed by Antigravity's FINAL RESOLUTIONS; template DOCX verified present (1,370,266 bytes). Local tool audit shows no missing CLI/library or Docker limitation for the locked toolchain.
