## Project Name

ShareVey: A Survey Swap Application for Student Researchers (COMP 018 Database Administration Architectural Plan).

## Project Objectives

The general objective of ShareVey is to design, implement, and administer a relational database and web-based survey-exchange platform that helps Philippine university student researchers recruit eligible respondents through constraint-based demographic matchmaking, reciprocal survey participation, a non-monetary credit system, and multi-layered fraud prevention without mandatory recruitment fees.

Grounded in the project proposal (`reference/shareveyyyy.docx`), the system addresses four recurring research recruitment challenges through the following specific objectives:

1. Solve low undergraduate survey participation and survey fatigue (Fass-Holmes, 2022; Wu et al., 2022) by establishing an institutional survey-exchange community backed by a normalized MySQL 8.0+ InnoDB relational database (`sharevey_db`) using `utf8mb4_unicode_ci` collation.
2. Eliminate inefficient respondent targeting and demographic sampling bias on public social media feeds (Zindel, 2023; Basa-Martinez et al., 2018) by implementing constraint-based demographic and geographic matchmaking queries that evaluate respondent profiles against researcher-defined criteria before survey entry.
3. Replace expensive commercial research panels (Sobolewski et al., 2024; Luong & Lomanowska, 2022) with an optional, non-monetary credit economy grounded in strong reciprocity (Becker, 2023), safeguarded by an append-only transactional `credit_ledger` and atomic stored procedures.
4. Mitigate duplicate submissions, speed-running, bot activity, and participant misrepresentation (Comachio et al., 2025; Pinzón et al., 2024; Ward & Meade, 2023; Reed et al., 2024) through institutional email domain verification, unique UUID participation tokens, `BEFORE`/`AFTER` database triggers, and rule-based fraud flags while respecting respondent privacy.

## System Description

ShareVey operates as an academic survey-exchange coordination platform tailored to Philippine Higher Education Institutions (HEIs), building on evidence that localized, low-cost online recruitment can reach Filipino respondents effectively when paired with structured quality controls (Beam, 2023). Rather than re-implementing a full questionnaire authoring engine, ShareVey links directly to external survey instruments hosted on Google Forms.

For the COMP 018 Database Administration implementation, the original proposal's PostgreSQL/Supabase backend is intentionally replaced by **MySQL 8.0+ using the InnoDB storage engine (`utf8mb4`, `utf8mb4_unicode_ci`)**. InnoDB enforces strict parent-child foreign key constraints, `CHECK` constraints, ACID transactions, row-level `FOR UPDATE` locking, and trigger-based security auditing while maintaining direct dump compatibility with both MySQL 8.0 Workbench and XAMPP/MariaDB installations.

Crucially, ShareVey enforces a **strict zero-questionnaire-answer privacy boundary**. Student respondents complete research questionnaires solely inside Google Forms. When a form is submitted, Google Apps Script transmits only the participation `verification_token` and completion timing metadata to ShareVey. Actual questionnaire answers are never transmitted to, processed by, or persisted in `sharevey_db`.

## Proposed Features

The ShareVey database architecture supports six integrated operational modules:

1. **Institutional Identity & University Directory:** Validates student registrations against accredited HEI domains (`universities`) via outbound email verification (Brevo) and supports bulk institution onboarding via `LOAD DATA INFILE`.
2. **External Survey Publishing & Quota Lifecycle:** Allows student researchers to register external Google Forms URLs (`surveys`), define `target_quota` caps, specify `est_duration_sec` baselines, and set `expires_at` deadlines without storing survey questions or answers.
3. **Constraint-Based Demographic & Geographic Matchmaking:** Evaluates `user_profiles` (age, gender, year level, degree program, region, city) against `survey_criteria` filters (`min_age`, `max_age`, `required_gender`, `required_year_level`, `required_region`, `required_university_id`), where `NULL` or `'any'` acts as a wildcard.
4. **Atomic Non-Monetary Credit Ledger & Survey Promotion:** Awards credits upon verified survey completion and allows researchers to optionally boost feed visibility (`sp_promote_survey`) inside an atomic transaction recorded in `credit_ledger`.
5. **Token-Based Completion Verification & Rule-Based Fraud Detection:** Issues unique `CHAR(36)` UUID tokens per `(survey_id, respondent_id)` pair (`survey_participations`) and raises multi-indicator review alerts (`fraud_flags`: `speed_run`, `shared_ip`, `invalid_token`, `duplicate_attempt`, `profile_mismatch`) rather than blindly auto-banning students on shared campus Wi-Fi.
6. **Administrative Auditing & DBA Maintenance:** Logs security alerts and credit movements automatically into `audit_logs` via `AFTER INSERT` triggers, exposes PII-masked views (`v_eligible_active_surveys`), exports anonymized recruitment metrics, and enforces verified `mysqldump` backup and restore procedures.

## Project Roles

Team responsibilities follow the Group 3 (BSIT 3-1) Work Breakdown Structure (`reference_cache/wbs_extracted.md`) adapted to the COMP 018 Database Administration deliverables.

| Team Member | Role |
| :--- | :--- |
| Agacita, Juan Carlos | Project Manager, Scope and Schedule Lead, DBA Operations and Documentation Coordinator |
| Javier, Jamie Kim | Frontend/UI and Survey Management Developer, External Form Linking and Dashboard Analyst |
| Paniza, Jenella Catherina Marie | Quality Assurance Lead, Fraud Rule Testing and Data Integrity Verification |
| Toledo, Lumiere | Database Architect, Schema Normalization, Verification Token and Matchmaking Developer |

## Sprint Timeline

Development and database administration milestones follow the five-sprint schedule defined in `reference_cache/wbs_extracted.md`, culminating in final COMP 018 MySQL verification and documentation delivery on December 15, 2026.

| Sprint | Start Date | End Date | Goals / Tasks | Status |
| :--- | :--- | :--- | :--- | :--- |
| Sprint 1: Conception & Initiation | 2026-10-26 | 2026-11-01 | Define research problems, SMART goals, target student stakeholders, and project scope excluding a native survey builder | Completed |
| Sprint 2: Planning & Design | 2026-11-02 | 2026-11-08 | Gather functional and privacy requirements, build WBS and risk plan, and design the 9-table 3NF ERD and Level 0/1 DFDs | Completed |
| Sprint 3: Core Execution | 2026-11-09 | 2026-11-15 | Implement institutional email verification, Google Forms linking, transactional credit ledger, demographic matching, and fraud flags | Completed |
| Sprint 4: Monitoring & QA | 2026-11-16 | 2026-11-22 | Run functional, concurrency, and security test cases, tune dynamic speed-run thresholds, and validate SMART evaluation targets | Completed |
| Sprint 5: Closure & DBA Delivery | 2026-11-23 | 2026-12-15 | Finalize MySQL 8.0+ DDL, routines, triggers, Docker verification, round-trip dump/restore testing, and architectural documentation | Completed |
