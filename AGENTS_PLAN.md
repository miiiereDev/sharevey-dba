# AGENTS_PLAN.md: ShareVey DBA Final Project (SSOT)

> **CRITICAL RULE:** This file and everything inside `reference/` are **READ-ONLY**. Do not modify them during execution. All agents must strictly follow the Schema Contract, Ownership Boundaries, Style Rules, and Execution Phases defined below.

---

## 1. Project Metadata & Hard Overrides

- **Project Title:** ShareVey: A Survey Swap Application for Student Researchers
- **Course:** COMP 018 - Database Administration (PUP CCIS, December 2026)
- **Group:** Group 3 (BSIT 3-1)
  - Agacita, Juan Carlos
  - Javier, Jamie Kim
  - Paniza, Jenella Catherina Marie
  - Toledo, Lumiere
- **Deadline:** December 15, 2026, 11:59 PM
- **Final Deliverables:**
  1. `output/sharevey_dump.sql`: Verified MySQL 8.0+ / MariaDB-safe dump (DDL + DML seed data + Views + Stored Procedures + Triggers, with `DEFINER` stripped and verified via round-trip restore).
  2. `output/ShareVey_DBA_Architectural_Plan.pdf` (plus intermediate `.docx` cloned from `reference/Final Project Documentation - Template.docx`).
- **HARD TECH OVERRIDE:** The FoR proposal (`reference/shareveyyyy.docx`) specifies PostgreSQL/Supabase. **IGNORE POSTGRESQL.** This project is strictly **MySQL 8.0+ (InnoDB, `utf8mb4`, `utf8mb4_unicode_ci`)** with NO frontend code required.
- **CROSS-ENGINE COMPATIBILITY:** Always use `utf8mb4_unicode_ci` (NEVER `utf8mb4_0900_ai_ci`) so the dump imports cleanly on both MySQL 8.0 Workbench and XAMPP/MariaDB.

---

## 2. Directory Structure & Strict Write Ownership

Agents may **READ** any file in the repo, but may **ONLY WRITE** to their owned paths:

```text
sharevey-dba/
├── AGENTS_PLAN.md                      # [READ-ONLY] Shared Source of Truth
├── reference/                          # [READ-ONLY] Template, FoR Proposal, RRL, WBS (.xlsx)
├── reference_cache/                    # [WRITE: opencode]    Extracted read-only caches
│   └── wbs_extracted.md                # Parsed from Group 3_Activity#6 WBS.xlsx
├── plans/
│   ├── plan_opencode.md                # [WRITE: opencode]    [READ: both]
│   └── plan_antigravity.md             # [WRITE: antigravity] [READ: both]
├── status/
│   ├── opencode.md                     # [WRITE: opencode]    [READ: both]
│   └── antigravity.md                  # [WRITE: antigravity] [READ: both]
├── scripts/                            # [WRITE: opencode]    Pure Python automation (NO .sh)
│   ├── safe_commit.py                  # Atomic lock-safe Git commits
│   ├── sync_status.py                  # Compact Git log + status/*.md reader
│   ├── extract_wbs.py                  # Parses WBS .xlsx -> reference_cache/wbs_extracted.md
│   ├── verify_db.py                    # Docker MySQL runner, output capturer, dump + restore test
│   ├── render_diagrams.py              # Rasterizes ERD + DFDs into high-DPI PNGs
│   └── build_docx.py                   # Clones template .docx, injects content/PNGs/SQL -> PDF
├── db/
│   ├── core/                           # [WRITE: antigravity] DDL, Routines, DBA Queries
│   │   ├── 01_schema.sql
│   │   ├── 03_routines.sql
│   │   └── 04_queries_dba.sql
│   ├── seed/                           # [WRITE: opencode]    DML & CSV test assets
│   │   ├── 02_seed.sql
│   │   └── sample_universities.csv
│   └── verify/                         # [WRITE: opencode]    Verification suite & captured logs
│       ├── test_suite.sql
│       └── outputs/                    # Captured tabular MySQL outputs for Section IV
├── docs/
│   ├── diagrams/                       # [WRITE: antigravity] Source diagram files (ERD, DFD0, DFD1)
│   │   └── rendered/                   # [WRITE: opencode]    Rasterized 300-DPI PNGs
│   ├── sections/                       # [WRITE: antigravity] Drafted report sections (01..06)
│   └── sections_humanized/             # [WRITE: opencode]    Humanized sections (post-skill pass)
└── output/                             # [WRITE: opencode]    Final submission artifacts
    ├── sharevey_dump.sql
    ├── ShareVey_DBA_Architectural_Plan.docx
    └── ShareVey_DBA_Architectural_Plan.pdf
```

---

## 3. Agent Roles & Token Strategy

| Agent | Role | Strategy |
| :--- | :--- | :--- |
| **Antigravity** | **Lead Database Architect & Documentation Lead** | Heavy lifting using **sub-agent routines** (e.g., Sub-Agent A for `db/core/` SQL engineering; Sub-Agent B for `docs/sections/` prose, Data Dictionary, and `docs/diagrams/` source files). Uses injection markers instead of duplicating raw SQL or query outputs. |
| **OpenCode** | **DevOps, Automation, Verification & Humanizer Engineer** | **Low-token surgical mode.** Owns all pure-Python automation scripts (`scripts/`), WBS Excel extraction, Philippine university seed data, MySQL 8.0 Docker verification + round-trip restore test, diagram rasterization (PNGs), **humanization pass** (using its built-in humanizer skill into `docs/sections_humanized/`), and final cloned `.docx` -> `.pdf` build. |

---

## 4. Locked MySQL 8.0+ Schema Contract (3NF)

Database Name: `sharevey_db` (Engine: `InnoDB`, Charset: `utf8mb4`, Collation: `utf8mb4_unicode_ci`).
**Exact table and column names below are LOCKED. Both agents must use these verbatim.**

1. **`universities`** (Supports 3NF & `LOAD DATA INFILE` bulk import)
   - `university_id` INT AUTO_INCREMENT PK
   - `university_name` VARCHAR(150) NOT NULL UNIQUE
   - `email_domain` VARCHAR(100) NOT NULL UNIQUE (e.g., `iskolarngbayan.pup.edu.ph`)
   - `region` VARCHAR(100) NOT NULL
   - `city` VARCHAR(100) NOT NULL
   - `is_active` TINYINT(1) NOT NULL DEFAULT 1
   - `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP

2. **`users`**
   - `user_id` INT AUTO_INCREMENT PK
   - `university_id` INT NOT NULL FK -> `universities(university_id)`
   - `email` VARCHAR(120) NOT NULL UNIQUE
   - `password_hash` VARCHAR(255) NOT NULL
   - `full_name` VARCHAR(120) NOT NULL
   - `role` ENUM('student','admin') NOT NULL DEFAULT 'student'
   - `is_email_verified` TINYINT(1) NOT NULL DEFAULT 0
   - `credit_balance` INT NOT NULL DEFAULT 0 CHECK (`credit_balance` >= 0)
   - `account_status` ENUM('active','flagged','suspended') NOT NULL DEFAULT 'active'
   - `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP

3. **`user_profiles`** (1:1 with `users`, demographic & geographic matching data)
   - `profile_id` INT AUTO_INCREMENT PK
   - `user_id` INT NOT NULL UNIQUE FK -> `users(user_id)` ON DELETE CASCADE
   - `age` TINYINT UNSIGNED NOT NULL CHECK (`age` BETWEEN 15 AND 99)
   - `gender` ENUM('male','female','non_binary','prefer_not_to_say') NOT NULL
   - `year_level` ENUM('1st_year','2nd_year','3rd_year','4th_year','5th_year','graduate') NOT NULL
   - `degree_program` VARCHAR(120) NOT NULL
   - `region` VARCHAR(100) NOT NULL
   - `city` VARCHAR(100) NOT NULL
   - `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP

4. **`surveys`** (1:M from `users` as researcher; external Google Forms only, no answers stored)
   - `survey_id` INT AUTO_INCREMENT PK
   - `researcher_id` INT NOT NULL FK -> `users(user_id)`
   - `title` VARCHAR(200) NOT NULL
   - `description` TEXT NOT NULL
   - `external_form_url` VARCHAR(500) NOT NULL
   - `target_quota` INT NOT NULL CHECK (`target_quota` > 0)
   - `current_responses` INT NOT NULL DEFAULT 0 CHECK (`current_responses` >= 0)
   - `est_duration_sec` INT NOT NULL CHECK (`est_duration_sec` >= 30)
   - `credit_reward` INT NOT NULL DEFAULT 10 CHECK (`credit_reward` > 0)
   - `is_promoted` TINYINT(1) NOT NULL DEFAULT 0
   - `promotion_boost` INT NOT NULL DEFAULT 0 CHECK (`promotion_boost` >= 0)
   - `status` ENUM('draft','active','paused','completed','closed') NOT NULL DEFAULT 'active'
   - `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
   - `expires_at` DATETIME NOT NULL

5. **`survey_criteria`** (1:1 with `surveys`, constraint-based matchmaking filters; NULL = any allowed)
   - `criteria_id` INT AUTO_INCREMENT PK
   - `survey_id` INT NOT NULL UNIQUE FK -> `surveys(survey_id)` ON DELETE CASCADE
   - `min_age` TINYINT UNSIGNED NULL
   - `max_age` TINYINT UNSIGNED NULL
   - `required_gender` ENUM('male','female','non_binary','any') NOT NULL DEFAULT 'any'
   - `required_year_level` ENUM('1st_year','2nd_year','3rd_year','4th_year','5th_year','graduate','any') NOT NULL DEFAULT 'any'
   - `required_region` VARCHAR(100) NULL
   - `required_university_id` INT NULL FK -> `universities(university_id)`

6. **`survey_participations`** (M:N junction between `users` & `surveys` + unique Apps Script tokens)
   - `participation_id` INT AUTO_INCREMENT PK
   - `survey_id` INT NOT NULL FK -> `surveys(survey_id)`
   - `respondent_id` INT NOT NULL FK -> `users(user_id)`
   - `verification_token` CHAR(36) NOT NULL UNIQUE
   - `status` ENUM('initiated','verified','flagged','rejected') NOT NULL DEFAULT 'initiated'
   - `started_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
   - `completed_at` DATETIME NULL
   - `completion_seconds` INT NULL CHECK (`completion_seconds` >= 0)
   - `ip_address` VARCHAR(45) NOT NULL
   - UNIQUE KEY `uq_survey_respondent` (`survey_id`, `respondent_id`)

7. **`credit_ledger`** (Immutable transaction-based credit audit trail)
   - `ledger_id` INT AUTO_INCREMENT PK
   - `user_id` INT NOT NULL FK -> `users(user_id)`
   - `survey_id` INT NULL FK -> `surveys(survey_id)`
   - `participation_id` INT NULL FK -> `survey_participations(participation_id)`
   - `transaction_type` ENUM('signup_bonus','earn_completion','spend_promotion','admin_adjustment') NOT NULL
   - `amount` INT NOT NULL CHECK (`amount` <> 0)
   - `balance_after` INT NOT NULL CHECK (`balance_after` >= 0)
   - `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP

8. **`fraud_flags`** (Multi-indicator rule-based review signals per Comachio 2025 & Pinzon 2024)
   - `flag_id` INT AUTO_INCREMENT PK
   - `participation_id` INT NOT NULL FK -> `survey_participations(participation_id)` ON DELETE CASCADE
   - `rule_triggered` ENUM('speed_run','shared_ip','invalid_token','duplicate_attempt','profile_mismatch') NOT NULL
   - `severity` ENUM('low','medium','high') NOT NULL
   - `details` VARCHAR(255) NOT NULL
   - `review_status` ENUM('pending','confirmed_fraud','cleared') NOT NULL DEFAULT 'pending'
   - `flagged_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP

9. **`audit_logs`** (Target table for `AFTER` triggers & security compliance)
   - `audit_id` BIGINT AUTO_INCREMENT PK
   - `table_name` VARCHAR(64) NOT NULL
   - `record_id` INT NOT NULL
   - `action_type` ENUM('INSERT','UPDATE','DELETE','SECURITY_ALERT') NOT NULL
   - `actor_user_id` INT NULL FK -> `users(user_id)`
   - `summary` VARCHAR(255) NOT NULL
   - `logged_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP

---

## 5. Required DBA Features, Exact Object Names & Section IV Outputs

All SQL objects in `db/core/03_routines.sql` and `db/core/04_queries_dba.sql` MUST use these exact names and be wrapped with `-- @SECTION: <tag>` / `-- @ENDSECTION` markers for clean injection. OpenCode's `verify_db.py` MUST capture actual MySQL execution outputs into `db/verify/outputs/<tag>.txt` so `build_docx.py` renders styled SQL boxes + real execution result tables in Section IV.

1. **Multi-Table Queries (`04_queries_dba.sql`):**
   - `inner_join_matchmaking`: Constraint-based Matchmaking Feed joining `users`, `user_profiles`, `surveys`, `survey_criteria`, and `universities` (ranked by `is_promoted DESC, promotion_boost DESC, (target_quota - current_responses) ASC`).
   - `left_join_dashboard`: Researcher Dashboard reporting all surveys, verified response counts, and pending fraud flag counts (including surveys with 0 responses).
2. **Subqueries & Transactions (`04_queries_dba.sql`):**
   - `subquery_speeders`: Detect suspicious speed-running participations (`completion_seconds < 0.30 * est_duration_sec`) and eligible surveys excluding already-attempted surveys (`NOT IN`).
   - `txn_verify_completion`: Multi-step `START TRANSACTION` / `COMMIT` / `ROLLBACK` verified completion flow (locks survey, validates token & quota, updates `survey_participations`, increments `surveys.current_responses`, inserts `credit_ledger`, updates `users.credit_balance`).
3. **Views & Stored Procedures (`03_routines.sql`):**
   - `view_eligible_surveys`: `v_eligible_active_surveys` (exposes active open surveys and criteria while hiding researcher PII/emails/passwords).
   - `sp_promote_survey`: `sp_promote_survey(IN p_researcher_id INT, IN p_survey_id INT, IN p_credit_cost INT)` using `DELIMITER //` and `DECLARE EXIT HANDLER FOR SQLEXCEPTION`, checking ownership & balance, deducting credits, logging `credit_ledger`, and setting `is_promoted = 1`.
4. **Triggers & Error Handling (`03_routines.sql`):**
   - `trg_before_participation_insert`: `BEFORE INSERT` on `survey_participations`, using `SIGNAL SQLSTATE '45000'` to block self-participation and entries on non-active or full surveys. (Capture the actual `ERROR 1644 (45000)` test output!)
   - `trg_after_fraud_flag_insert`: `AFTER INSERT` on `fraud_flags`, writing a `'SECURITY_ALERT'` record into `audit_logs`.
   - `trg_after_credit_ledger_insert`: `AFTER INSERT` on `credit_ledger`, logging credit movements into `audit_logs`.
5. **DBA Maintenance (`04_queries_dba.sql` & Section V):**
   - `backup_restore_cmds`: Exact `mysqldump` (`--routines --triggers --events --single-transaction`) and `mysql` restore commands.
   - `concurrency_for_update`: `SELECT target_quota, current_responses FROM surveys WHERE survey_id = ? FOR UPDATE` locking the last remaining quota slot.
   - `import_export_csv`: `LOAD DATA INFILE` for `sample_universities.csv` into `universities` + `SELECT ... INTO OUTFILE` exporting anonymized recruitment metrics CSV.

---

## 6. Diagrams & Cloned DOCX -> PDF Pipeline

- **Rasterized Diagrams (`docs/diagrams/rendered/`):**
  - `erd.png`: Crow's Foot ERD showing all 9 tables, PK/FK labels, and exact cardinalities (1:1, 1:M, M:N).
  - `dfd_level0.png`: Context Diagram (Level 0) matching the template's visual clarity (Student Researcher, Student Respondent, Google Forms/Apps Script, University Email/Brevo, Admin).
  - `dfd_level1.png`: Level 1 DFD showing processes, data flows, and data stores (`D1 Users/Profiles`, `D2 Surveys/Criteria`, `D3 Participations/Tokens`, `D4 Credit Ledger`, `D5 Fraud/Audit Logs`).
  - Both agents must agree in Phase 0 on the exact diagram source format (e.g., Mermaid or Graphviz DOT) that OpenCode can rasterize locally at high DPI with crisp typography.
- **Cloned `.docx` Template Build (`scripts/build_docx.py`):**
  - Clone `reference/Final Project Documentation - Template.docx` (never modify the original).
  - Populate PUP cover page, Group 3 metadata, Project Roles & Sprint Timeline (from `reference_cache/wbs_extracted.md`).
  - Embed rasterized `erd.png`, `dfd_level0.png`, and `dfd_level1.png` cleanly scaled to page width.
  - Generate all 9 Data Dictionary tables matching the template's exact merged header rows (`Table Name`, `Table Description`) and 7 columns (`Key | Field Name | Data Type | Length | Field Validation | Description | Sample Data`).
  - **Prettify Section IV:** Format every SQL script inside shaded, bordered, monospaced (Consolas/Courier New 9pt) code containers, immediately followed by a clean formatted execution-result table/console box pulled from `db/verify/outputs/`.
  - Convert `output/ShareVey_DBA_Architectural_Plan.docx` to `output/ShareVey_DBA_Architectural_Plan.pdf` (via Word COM / `docx2pdf` / available local PDF converter; verify page breaks and table wrapping).

---

## 7. Writing Style & Humanization Rules (STRICT)

1. **ZERO EM DASHES:** Never use em dashes (`—`) or en dashes (`–`) as sentence pauses in any documentation prose. Use commas, parentheses, colons, or split into shorter sentences instead.
2. **Academic IT-Student Tone:** Clear, concrete, and technical. Ban AI clichés ("delve", "landscape", "tapestry", "robust ecosystem", "seamless", "pivotal", "in today's digital age", "furthermore" spam).
3. **Humanizer Pass (Phase 3, OpenCode):** OpenCode runs its built-in **humanizer skill** on every file in `docs/sections/` and writes the polished versions to `docs/sections_humanized/`.
   - **Hard Safety Rule:** The humanizer pass MUST preserve all exact table/column names, SQL object names, citations, Markdown tables, and `<!-- INJECT: ... -->` placeholders verbatim.

---

## 8. Sync Protocol & Atomic Commits (Pure Python)

- **No Direct Git Collisions:** Never run raw `git add . && git commit`. Once `scripts/safe_commit.py` exists, ALL commits MUST use:
  ```bash
  python scripts/safe_commit.py <agent> <type> <scope> "<message>"
  # Example: python scripts/safe_commit.py antigravity feat db-core "add 01_schema.sql with 9 3NF tables"
  ```
  *(Waits out `.git/index.lock`, stages ONLY the agent's owned folders, enforces Conventional Commits, appends `[agent]`.)*
- **Real-Time Awareness:** Run `python scripts/sync_status.py` before starting a new milestone (prints last 10 commits + `status/*.md`).
- **Handoff Notes:** Write blockers, verification output, or handoff signals ONLY to `status/<agent>.md`.

---

## 9. Execution Phases (Strict Gatekeeping)

- **PHASE 0 (PLAN MODE & CROSS-CHECK, CURRENT PHASE):**
  - OpenCode writes `plans/plan_opencode.md`.
  - Antigravity writes `plans/plan_antigravity.md`.
  - **STOP.** Both agents cross-review each other's plan to eliminate clashes before Phase 1.
- **PHASE 1 (BOOTSTRAP, OpenCode):**
  - Create `scripts/safe_commit.py`, `scripts/sync_status.py`, `scripts/extract_wbs.py`, `scripts/verify_db.py`, `scripts/render_diagrams.py`, `scripts/build_docx.py`.
  - Run `extract_wbs.py` to generate `reference_cache/wbs_extracted.md` and commit.
- **PHASE 2 (PARALLEL BUILD):**
  - **Antigravity (with sub-agents):** Writes `db/core/*`, `docs/diagrams/*`, and `docs/sections/*`. Commits atomically after each file so OpenCode sees progress immediately.
  - **OpenCode (low-token surgical):** Writes `db/seed/*` and `db/verify/test_suite.sql`. As soon as `db/core/` lands, runs `verify_db.py` in Docker MySQL 8.0, captures Section IV outputs, and reports any SQL errors to `status/opencode.md`.
- **PHASE 3 (VERIFY, RASTERIZE, HUMANIZE & BUILD PDF, OpenCode):**
  - Run full MySQL 8.0 verification + strip `DEFINER` + export `output/sharevey_dump.sql` + execute **round-trip restore test** into fresh `sharevey_restore_test` DB.
  - Run `scripts/render_diagrams.py` to generate high-DPI PNGs in `docs/diagrams/rendered/`.
  - Run OpenCode's **humanizer skill** over `docs/sections/` -> `docs/sections_humanized/` (enforcing zero em dashes and preserving all markers/technical identifiers).
  - Run `scripts/build_docx.py` to clone the template, inject humanized sections, PNGs, styled Section IV SQL + captured outputs, and generate `output/ShareVey_DBA_Architectural_Plan.docx` and `.pdf`.