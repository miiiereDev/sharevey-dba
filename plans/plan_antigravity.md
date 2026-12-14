# Antigravity Execution Plan: ShareVey DBA Final Project (LOCKED)

- **Agent:** `antigravity` (Lead Database Architect & Documentation Lead)
- **Target Database Engine:** MySQL 8.0+ / MariaDB-Compatible (`InnoDB`, `utf8mb4`, `utf8mb4_unicode_ci`)
- **Schema Scope:** Locked 9-table 3NF Schema (`sharevey_db`) per `AGENTS_PLAN.md` Section 4
- **Owned Write Paths:** `plans/plan_antigravity.md`, `status/antigravity.md`, `db/core/`, `docs/diagrams/` (`.mmd` source files only, excluding `docs/diagrams/rendered/`), `docs/sections/`
- **Read-Only Partner Files:** Never write to `status/opencode.md` or any OpenCode-owned path; read `status/opencode.md` via `python scripts/sync_status.py` and write all Antigravity notes/handoffs strictly to `status/antigravity.md`.
- **Template Confirmed:** `reference/Final Project Documentation - Template.docx` is present in `reference/`. Final report build clones this template (never built from scratch).
- **Style Compliance:** Strict zero em dashes and zero en dashes in prose; technical academic tone ready for OpenCode's Phase 3 humanizer pass.

---

## 1. Sub-Agent Routine Architecture

During Phase 2 (Parallel Build), the Lead Coordinator (`antigravity`) will partition authoring work across two specialized sub-agents with strict, non-overlapping file ownership. Neither sub-agent runs Git commands directly; the Lead Coordinator performs contract validation and atomic commits sequentially via `python scripts/safe_commit.py`.

### 1.1 Partitioning & Ownership Matrix

| Role | Owned Write Paths | Responsibilities |
| :--- | :--- | :--- |
| **Lead Coordinator (`antigravity`)** | `plans/plan_antigravity.md`, `status/antigravity.md` | Runs `python scripts/sync_status.py` before milestones; dispatches sub-agents; verifies 100% Schema Contract compliance, exact `-- @SECTION:` / `<!-- INJECT_* -->` / `<!-- TABLE_META: -->` parity, and zero em/en dashes; executes sequential commits via `python scripts/safe_commit.py antigravity ...`; reads `status/opencode.md` and records all handoffs and verification responses strictly in `status/antigravity.md`. |
| **Sub-Agent A (`sql-architect`)** | `db/core/01_schema.sql`, `db/core/03_routines.sql`, `db/core/04_queries_dba.sql` | Engineers all MySQL 8.0+ / MariaDB-safe DDL, indexes, view, stored procedure, triggers, analytical/transactional queries, and DBA operational scripts with exact section markers and locked fixture IDs. |
| **Sub-Agent B (`docs-diagram-architect`)** | `docs/diagrams/erd.mmd`, `docs/diagrams/dfd_level0.mmd`, `docs/diagrams/dfd_level1.mmd`, `docs/sections/01_overview.md` through `06_conclusion.md` | Authors Mermaid `.mmd` diagrams plus all six documentation sections matching `Final Project Documentation - Template.docx`, the 9-table 7-column Data Dictionary, normalization walkthrough, and locked injection placeholders. |

### 1.2 Execution Cadence & Atomic Commit Protocol

1. **Wave 1 (Immediate Parallel Launch once Phase 1 completes):**
   - **Sub-Agent A** authors `db/core/01_schema.sql` first so OpenCode is unblocked immediately for schema + seed validation.
   - **Sub-Agent B** authors `docs/diagrams/erd.mmd`, `docs/diagrams/dfd_level0.mmd`, `docs/diagrams/dfd_level1.mmd`, and `docs/sections/02_database_design.md`.
   - **Coordinator** validates each artifact and runs:
     - `python scripts/safe_commit.py antigravity feat db-core "add 01_schema.sql with locked 9-table 3NF DDL"`
     - `python scripts/safe_commit.py antigravity feat diagrams "add Mermaid ERD, Level 0 DFD, and Level 1 DFD sources"`
     - Updates `status/antigravity.md` to signal OpenCode that `01_schema.sql` and `.mmd` sources are ready.
2. **Wave 2 (Routines + Remaining Sections):**
   - **Sub-Agent A** authors `db/core/03_routines.sql` -> Coordinator validates and commits (`feat db-core`).
   - **Sub-Agent A** authors `db/core/04_queries_dba.sql` using the locked seed IDs and `/var/lib/mysql-files/` paths -> Coordinator validates and commits (`feat db-core`).
   - **Sub-Agent B** reads `reference_cache/wbs_extracted.md` (produced by OpenCode in Phase 1) and authors `01_overview.md`, `03_normalization_ddl.md`, `04_queries_routines.md`, `05_dba_operations.md`, and `06_conclusion.md` -> Coordinator validates style/markers and commits (`docs sections`).
3. **Wave 3 (Verification Fix Loop):**
   - Coordinator reads `status/opencode.md` via `python scripts/sync_status.py`.
   - Any MySQL 8.0 / MariaDB syntax, lock, seed-ID, or diagram rendering issues are dispatched to Sub-Agent A or Sub-Agent B, verified, committed via `safe_commit.py`, and logged in `status/antigravity.md`.

---

## 2. SQL Core Plan (`db/core/`)

All SQL scripts strictly target **MySQL 8.0+ with MariaDB 10.4+ portability** (`ENGINE=InnoDB`, `DEFAULT CHARSET=utf8mb4`, `COLLATE=utf8mb4_unicode_ci`). PostgreSQL/Supabase syntax from the FoR proposal is excluded completely.

### 2.1 Engine Safety, Locking, and Trigger Design Rules

- **Cross-Engine Safety:** Use `utf8mb4_unicode_ci` everywhere (never `utf8mb4_0900_ai_ci`). Omit `DEFINER` clauses on all views, procedures, and triggers so dumps import cleanly across Docker MySQL 8.0, MySQL Workbench, and XAMPP/MariaDB.
- **Deterministic `CHECK` Constraints:** Every `CHECK` constraint from the Schema Contract is preserved verbatim, plus table-level guards `CHECK (current_responses <= target_quota)` on `surveys` and `CHECK (min_age IS NULL OR max_age IS NULL OR min_age <= max_age)` on `survey_criteria`.
- **Delimiter Discipline:** Every stored routine and trigger block uses explicit `DELIMITER //` ... `END //` ... `DELIMITER ;` guards and `DROP ... IF EXISTS` before creation for idempotent re-runs.
- **Zero Mutating-Table Trigger Bugs (No Error 1442):**
  - `trg_before_participation_insert` (`BEFORE INSERT ON survey_participations`) ONLY reads from `surveys` (duplicate `(survey_id, respondent_id)` attempts are rejected natively by `UNIQUE KEY uq_survey_respondent`).
  - `trg_after_fraud_flag_insert` (`AFTER INSERT ON fraud_flags`) reads `respondent_id` from `survey_participations` and inserts ONLY into `audit_logs`.
  - `trg_after_credit_ledger_insert` (`AFTER INSERT ON credit_ledger`) reads `NEW.*` columns and inserts ONLY into `audit_logs`.
- **Deadlock-Free Lock Ordering:** All multi-table transactions (`sp_promote_survey`, `txn_verify_completion`, `concurrency_for_update`) acquire `FOR UPDATE` row locks in a consistent global order: `surveys` -> `survey_participations` -> `users` -> `credit_ledger`.

### 2.2 File-by-File Layout & Locked 13 `@SECTION` Tags

#### A. `db/core/01_schema.sql` (1 tag: `ddl_full_schema`)
- **Marker:** `-- @SECTION: ddl_full_schema` ... `-- @ENDSECTION`
- **Contents:**
  1. `CREATE DATABASE IF NOT EXISTS sharevey_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; USE sharevey_db;`
  2. Strict parent-to-child creation order for all 9 locked tables (`universities`, `users`, `user_profiles`, `surveys`, `survey_criteria`, `survey_participations`, `credit_ledger`, `fraud_flags`, `audit_logs`) with exact locked columns, `CHECK` constraints, `UNIQUE` keys, and FK rules (`ON DELETE CASCADE` on `user_profiles.user_id`, `survey_criteria.survey_id`, `fraud_flags.participation_id`; `ON DELETE RESTRICT` on core transactional FKs).
  3. Secondary performance indexes (`idx_users_university_status`, `idx_profiles_matchmaking`, `idx_surveys_feed_rank`, `idx_surveys_researcher`, `idx_participations_respondent_status`, `idx_participations_ip_started`, `idx_ledger_user_created`, `idx_fraud_review_status`, `idx_audit_table_logged`).

#### B. `db/core/03_routines.sql` (5 tags)
1. **`-- @SECTION: view_eligible_surveys`** (`v_eligible_active_surveys`):
   - Joins `surveys`, `survey_criteria`, and `universities` (`LEFT JOIN` on `required_university_id`).
   - Filters `s.status = 'active' AND s.current_responses < s.target_quota AND s.expires_at > NOW()`.
   - Exposes survey metadata, `(s.target_quota - s.current_responses) AS remaining_slots`, reward/promotion fields, and all eligibility criteria while strictly hiding researcher PII (`users.email`, `users.password_hash`, `users.full_name`).
2. **`-- @SECTION: sp_promote_survey`** (`sp_promote_survey(IN p_researcher_id INT, IN p_survey_id INT, IN p_credit_cost INT)`):
   - Uses `DELIMITER //` and `DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;`.
   - Validates `p_credit_cost > 0`, starts transaction, locks `surveys` then `users` (`FOR UPDATE`), checks ownership (`v_owner_id = p_researcher_id`), `v_survey_status = 'active'`, `v_account_status = 'active'`, and `v_balance >= p_credit_cost`. Raises descriptive `SIGNAL SQLSTATE '45000'` on any failure.
   - Deducts `users.credit_balance`, inserts `'spend_promotion'` row into `credit_ledger` (`amount = -p_credit_cost`, `balance_after = v_new_balance`, firing `trg_after_credit_ledger_insert`), updates `surveys` (`is_promoted = 1`, `promotion_boost = promotion_boost + p_credit_cost`), and commits.
3. **`-- @SECTION: trg_before_participation_insert`** (`BEFORE INSERT ON survey_participations`):
   - Queries `researcher_id`, `status`, `current_responses`, `target_quota`, `expires_at` from `surveys WHERE survey_id = NEW.survey_id`.
   - Raises `SIGNAL SQLSTATE '45000'` with explicit `MESSAGE_TEXT` for all three guard cases:
     - Self-participation (`v_researcher_id = NEW.respondent_id`),
     - Non-active or expired survey (`v_status <> 'active' OR v_expires_at <= NOW()`),
     - Quota-full survey (`v_current_responses >= v_target_quota`).
4. **`-- @SECTION: trg_after_fraud_flag_insert`** (`AFTER INSERT ON fraud_flags`):
   - Looks up `respondent_id` from `survey_participations` and inserts a `'SECURITY_ALERT'` record into `audit_logs`.
5. **`-- @SECTION: trg_after_credit_ledger_insert`** (`AFTER INSERT ON credit_ledger`):
   - Inserts an `'INSERT'` audit record into `audit_logs` summarizing `transaction_type`, `amount`, and `balance_after`.

#### C. `db/core/04_queries_dba.sql` (7 tags, aligned to Locked Seed Fixtures)
`verify_db.py` bootstraps `01_schema.sql -> 02_seed.sql -> 03_routines.sql` ONLY and executes each executable section of `04_queries_dba.sql` once (never bulk-loaded beforehand):
1. **`-- @SECTION: inner_join_matchmaking`**:
   - Targets `@target_respondent_id = 6`, joining `users`, `user_profiles`, `universities`, `surveys`, and `survey_criteria` (plus optional target university join), enforcing all `NULL`/`'any'` wildcard constraints, excluding own and already-attempted surveys, ordered by `s.is_promoted DESC, s.promotion_boost DESC, (s.target_quota - s.current_responses) ASC`.
2. **`-- @SECTION: left_join_dashboard`**:
   - Researcher Dashboard from `surveys` (`INNER JOIN users`, `LEFT JOIN survey_participations`, `LEFT JOIN fraud_flags`), returning verified response counts and pending fraud flag counts including `survey_id = 4` (0 responses, 0 participations).
3. **`-- @SECTION: subquery_speeders`**:
   - Query 1: Correlated subquery detecting speed-running participations (`sp.completion_seconds < 0.30 * (SELECT s.est_duration_sec FROM surveys s WHERE s.survey_id = sp.survey_id)`).
   - Query 2: Active eligible surveys for respondent `user_id = 6` excluding already-attempted surveys via `s.survey_id NOT IN (SELECT sp.survey_id FROM survey_participations sp WHERE sp.respondent_id = 6)`.
4. **`-- @SECTION: txn_verify_completion`**:
   - Multi-step `START TRANSACTION;` ... `COMMIT;` verifying `survey_id = 1`, `participation_id = 40`, `verification_token = '11111111-1111-4111-8111-111111111140'` (`status = 'initiated'`), locking `surveys` -> `survey_participations` -> `users` (`FOR UPDATE`), updating status/completion_seconds, incrementing `current_responses`, crediting `users.credit_balance`, inserting `'earn_completion'` in `credit_ledger`, and committing (plus documented `ROLLBACK;` failure branch).
5. **`-- @SECTION: backup_restore_cmds`**:
   - SQL-commented operational reference containing exact `mysqldump --routines --triggers --events --single-transaction --no-tablespaces --default-character-set=utf8mb4 sharevey_db` backup, versioned `DEFINER` strip, and `mysql sharevey_restore_test < output/sharevey_dump.sql` restore commands.
6. **`-- @SECTION: concurrency_for_update`**:
   - Transactional `START TRANSACTION; SELECT survey_id, target_quota, current_responses, status FROM surveys WHERE survey_id = 3 FOR UPDATE;` locking the final remaining quota slot (`current_responses = target_quota - 1`) before conditional update and `COMMIT;`.
7. **`-- @SECTION: import_export_csv`**:
   - `LOAD DATA INFILE '/var/lib/mysql-files/sample_universities.csv' INTO TABLE universities FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 LINES (university_name, email_domain, region, city, is_active);` (inserting universities 6..8: Ateneo, Mapua, NU)
   - `SELECT ... INTO OUTFILE '/var/lib/mysql-files/anonymized_recruitment_metrics.csv'` exporting PII-free recruitment and quota-attainment metrics.

---

## 3. Diagrams Plan (`docs/diagrams/`, LOCKED: Mermaid `.mmd`)

Per local tool audit (no Graphviz `dot`; `node`/`npx` available), **Mermaid (`.mmd`)** is locked for all three diagrams. OpenCode rasterizes them via `npx -y @mermaid-js/mermaid-cli@11 -i <in>.mmd -o docs/diagrams/rendered/<name>.png -b white -s 3` (Playwright `deviceScaleFactor=3` fallback). No external image links are permitted inside `.mmd` files.

1. **`docs/diagrams/erd.mmd` -> `docs/diagrams/rendered/erd.png`:**
   - Mermaid `erDiagram` in Crow's Foot notation covering all 9 locked tables, PK/FK/UK markers, MySQL data types, and exact cardinalities (`1:1` for `users`-`user_profiles` and `surveys`-`survey_criteria`; `1:M` from `universities`, `users`, `surveys`, `survey_participations`; associative M:N resolution via `survey_participations` with `uq_survey_respondent`).
2. **`docs/diagrams/dfd_level0.mmd` -> `docs/diagrams/rendered/dfd_level0.png`:**
   - Mermaid `flowchart LR` Context Diagram with central process `0 ShareVey Survey Swap & Database System` and 5 external entities (`Student Researcher`, `Student Respondent`, `Google Forms / Apps Script`, `University Email / Brevo`, `System Administrator`) with crisp bidirectional labeled data flows (explicitly showing zero survey answers transmitted to ShareVey).
3. **`docs/diagrams/dfd_level1.mmd` -> `docs/diagrams/rendered/dfd_level1.png`:**
   - Mermaid `flowchart LR` balanced against Level 0 with 6 processes (`1.0 Identity & University Verification`, `2.0 Survey Publishing & Criteria Configuration`, `3.0 Constraint-Based Matchmaking Engine`, `4.0 Completion Verification & Rule-Based Fraud Detection`, `5.0 Credit Ledger & Survey Promotion Management`, `6.0 Admin Moderation, Auditing & DBA Operations`) and the 5 exact data stores (`D1 Users/Profiles`, `D2 Surveys/Criteria`, `D3 Participations/Tokens`, `D4 Credit Ledger`, `D5 Fraud/Audit Logs`).

---

## 4. Documentation Plan (`docs/sections/`, Aligned to Cloned Template)

All 6 files align verbatim to the headings and table schemas verified inside `reference/Final Project Documentation - Template.docx`, use zero em/en dashes, and follow the locked injection syntax.

| File | Template Section | Planned Content & Locked Markers |
| :--- | :--- | :--- |
| `docs/sections/01_overview.md` | **I. Project Overview** | Project Name, Project Objectives, System Description, Proposed Features grounded in `shareveyyyy.docx` and `shareveyyyy rrl matrix.docx` (full RRL citations) plus MySQL 8.0+ InnoDB rationale and privacy boundary; Project Roles table (`Team Member \| Role`) and Sprint Timeline table (`Sprint \| Start Date \| End Date \| Goals / Tasks \| Status`) mapped from `reference_cache/wbs_extracted.md`. |
| `docs/sections/02_database_design.md` | **II. Database Architecture and Design** | Architecture overview; ERD and DFD placeholders (`<!-- INJECT_IMG: erd.png -->`, `<!-- INJECT_IMG: dfd_level0.png -->`, `<!-- INJECT_IMG: dfd_level1.png -->`, each followed by an italicized figure caption on the next line); complete 9-table Data Dictionary where each table is preceded by `<!-- TABLE_META: <table_name> \| <table_description> -->` on its own line and uses the exact 7 columns (`Key \| Field Name \| Data Type \| Length \| Field Validation \| Description \| Sample Data`) with seed-aligned Philippine HEI sample values. |
| `docs/sections/03_normalization_ddl.md` | **III. Database Implementation (DDL & Integrity)** | Table Creation (`<!-- INJECT_SQL: ddl_full_schema -->` + InnoDB, `utf8mb4_unicode_ci`, constraint, cascade, and index design rationale) and concrete Data Normalization walkthrough (UNF -> 1NF -> 2NF -> 3NF using ShareVey's actual anomalies: splitting `universities`, 1:1 `user_profiles` and `survey_criteria`, associative `survey_participations`, append-only `credit_ledger`, and multi-indicator `fraud_flags`). |
| `docs/sections/04_queries_routines.md` | **IV. Advanced SQL & Business Logic** | Subsections matching template (`Multi-Table Queries`, `Subqueries and Transactions`, `Views and Stored Procedures`, `Triggers and Error Handling`), pairing concise business-logic explanations with both `<!-- INJECT_SQL: <tag> -->` and `<!-- INJECT_OUT: <tag> -->` for all 9 Section IV tags (`inner_join_matchmaking`, `left_join_dashboard`, `subquery_speeders`, `txn_verify_completion`, `view_eligible_surveys`, `sp_promote_survey`, `trg_before_participation_insert`, `trg_after_fraud_flag_insert`, `trg_after_credit_ledger_insert`). |
| `docs/sections/05_dba_operations.md` | **V. Database Administration & Maintenance** | Subsections matching template (`Backup and Recovery Strategy`, `Concurrency Control`, `Data Import/Export`) plus access-control summary, pairing operational justification with `<!-- INJECT_SQL: <tag> -->` and `<!-- INJECT_OUT: <tag> -->` for `backup_restore_cmds`, `concurrency_for_update`, and `import_export_csv`. |
| `docs/sections/06_conclusion.md` | **VI. Conclusion** | Concise synthesis mapping ShareVey's 3NF MySQL 8.0+ database implementation, matchmaking queries, atomic credit ledger, triggers, `FOR UPDATE` locking, and verified dump/restore pipeline back to the four research problems and specific objectives in `reference/shareveyyyy.docx`, noting scope limits honestly. |

---

## 5. Locked Cross-Agent Contracts (Final Sign-Off)

1. **Strict Ownership:** Antigravity writes ONLY to `plans/plan_antigravity.md`, `status/antigravity.md`, `db/core/`, `docs/diagrams/*.mmd`, and `docs/sections/`. `status/opencode.md` is strictly read-only for Antigravity.
2. **Exact Markers (All 13 SQL Tags + Image + Table Meta):**
   - SQL blocks: `-- @SECTION: <tag>` ... `-- @ENDSECTION` for `ddl_full_schema` + the 12 Section IV/V tags.
   - Markdown markers (one per line, no extra attributes, no literal backslashes): `<!-- INJECT_SQL: <tag> -->`, `<!-- INJECT_OUT: <tag> -->`, `<!-- INJECT_IMG: <name>.png -->`, and `<!-- TABLE_META: <table_name> | <table_description> -->`.
   - Regex compatibility: `<!--\s*INJECT_(SQL|OUT|IMG):\s*([A-Za-z0-9_.-]+)\s*-->` and `<!--\s*TABLE_META:\s*([a-z0-9_]+)\s*\|\s*(.+?)\s*-->`.
3. **Diagram Toolchain:** Mermaid `.mmd` (`erd.mmd`, `dfd_level0.mmd`, `dfd_level1.mmd`) -> `docs/diagrams/rendered/*.png` via `npx -y @mermaid-js/mermaid-cli@11 -b white -s 3` (Playwright fallback).
4. **Locked Seed Fixtures & Container Paths:**
   - Universities `1..5` (`02_seed.sql`: PUP, UP Diliman, FEU, UST, DLSU) + `6..8` (`sample_universities.csv`: Ateneo, Mapua, NU, UTF-8 LF).
   - Users `1..5` researchers, `6..30` respondents (`user_id = 6` for matchmaking & `NOT IN`; `user_id = 1` with `credit_balance >= 50` for `sp_promote_survey(1, 2, 25)`).
   - Surveys `1..12` with `DATE_ADD(NOW(), INTERVAL n DAY)` future expiries: `survey_id = 1` (`txn_verify_completion` with `participation_id = 40`, token `'11111111-1111-4111-8111-111111111140'`, `'initiated'`), `survey_id = 2` (active unpromoted owned by user 1), `survey_id = 3` (`current_responses = target_quota - 1` for `concurrency_for_update`), `survey_id = 4` (0 responses for `left_join_dashboard`), `survey_id = 5` (full quota for trigger test).
   - Participations `1..40` (including fast speeder `< 0.30 * est_duration_sec`), `credit_ledger` `1..50`, `fraud_flags` `1..6` (all 5 `rule_triggered` values + >= 1 `'pending'` on a verified participation).
   - Mounted container CSV paths: `/var/lib/mysql-files/sample_universities.csv` and `/var/lib/mysql-files/anonymized_recruitment_metrics.csv`.
5. **Verification, Dump/Restore & Build:**
   - Bootstrap `01_schema.sql -> 02_seed.sql -> 03_routines.sql` only; capture each `04_queries_dba.sql` section once + `test_suite.sql` captures for all 5 routine/trigger tags (including all 3 `SIGNAL SQLSTATE '45000'` trigger cases) + `backup_restore_cmds` summary.
   - Round-trip restore into `sharevey_restore_test` asserts `9` base tables (`TABLE_TYPE = 'BASE TABLE'`), `1` view (`v_eligible_active_surveys`), `1` procedure (`sp_promote_survey`), `3` triggers, with `--no-tablespaces`, full versioned `DEFINER` comment stripping, and `utf8mb4_unicode_ci`.
   - Clone `reference/Final Project Documentation - Template.docx` -> `output/ShareVey_DBA_Architectural_Plan.docx` -> `.pdf` via Word COM (`pywin32`, `FileFormat=17`), preserving all protected markers, 9 table names, 13 tags, and `v_eligible_active_surveys` during humanization.
