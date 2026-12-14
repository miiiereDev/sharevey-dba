![ShareVey DBA Architectural Plan](docs/assets/banner.svg)

# ShareVey: A Survey Swap Application for Student Researchers

Database architecture, SQL implementation, verification suite, and final COMP 018 architectural plan for **ShareVey** (`sharevey_db`), built for **Polytechnic University of the Philippines (PUP) CCIS, BSIT 3-1 (Group 3)**.

---

## Quick Summary

ShareVey enables Philippine university student researchers to exchange survey responses without monetary fees through institutional email verification, constraint-based demographic and geographic matchmaking, an atomic non-monetary credit ledger, unique Google Apps Script completion tokens, and rule-based fraud signals.

- **Engine & Portability:** Strictly **MySQL 8.0+ (`InnoDB`, `utf8mb4`, `utf8mb4_unicode_ci`)**, compatible with both MySQL Workbench and XAMPP/MariaDB (`DEFINER` stripped and `--no-tablespaces`).
- **Normalized Schema (3NF):** 9 core tables (`universities`, `users`, `user_profiles`, `surveys`, `survey_criteria`, `survey_participations`, `credit_ledger`, `fraud_flags`, `audit_logs`).
- **Privacy Boundary:** Questionnaire answers remain strictly outside `sharevey_db` on external Google Forms; only verification tokens and elapsed durations return via Apps Script.
- **Database Integrity & Concurrency:** 1 PII-masked view (`v_eligible_active_surveys`), 1 transactional stored procedure (`sp_promote_survey` with `DECLARE EXIT HANDLER FOR SQLEXCEPTION`), 3 triggers (`trg_before_participation_insert` raising `SIGNAL SQLSTATE '45000'`, `trg_after_fraud_flag_insert`, `trg_after_credit_ledger_insert`), `FOR UPDATE` last-slot quota locking, and `LOAD DATA INFILE` / `SELECT ... INTO OUTFILE` CSV pipelines.

---

## Final Deliverables

| Deliverable | Description | Location |
| :--- | :--- | :--- |
| **Verified MySQL Dump** | Full DDL, Philippine HEI seed data, view, stored procedure, and triggers (`DEFINER`-free, round-trip verified in `sharevey_restore_test`) | [`output/sharevey_dump.sql`](output/sharevey_dump.sql) |
| **Architectural Plan (PDF)** | 33-page publication-ready PUP COMP 018 report with embedded diagrams, 9-table Data Dictionary, SQL, and captured MySQL execution results | [`output/ShareVey_DBA_Architectural_Plan.pdf`](output/ShareVey_DBA_Architectural_Plan.pdf) |
| **Architectural Plan (DOCX)** | Editable Word build cloned from the PUP template | [`output/ShareVey_DBA_Architectural_Plan.docx`](output/ShareVey_DBA_Architectural_Plan.docx) |

---

## Rasterized Architecture Diagrams

### Entity-Relationship Diagram (Crow's Foot Notation)

![ShareVey Entity-Relationship Diagram](docs/diagrams/rendered/erd.png)

### Context Diagram (Level 0 DFD)

![ShareVey Context Diagram (Level 0 DFD)](docs/diagrams/rendered/dfd_level0.png)

### Level 1 Data Flow Diagram

![ShareVey Level 1 Data Flow Diagram](docs/diagrams/rendered/dfd_level1.png)

---

## Repository Structure

```text
sharevey-dba/
├── db/
│   ├── core/                 # 01_schema.sql, 03_routines.sql, 04_queries_dba.sql
│   ├── seed/                 # 02_seed.sql, sample_universities.csv
│   └── verify/               # test_suite.sql and captured MySQL outputs/
├── docs/
│   ├── assets/               # banner.svg
│   ├── diagrams/             # Mermaid sources (.mmd) and rendered/ PNGs
│   ├── sections/             # Drafted Sections I through VI (Markdown)
│   └── sections_humanized/   # Polished Sections I through VI for DOCX/PDF build
├── output/                   # sharevey_dump.sql, ShareVey_DBA_Architectural_Plan.{docx,pdf}
├── reference/                # Course template, FoR proposal, RRL matrix, WBS workbook
├── reference_cache/          # Extracted WBS Markdown cache (wbs_extracted.md)
└── scripts/                  # Pure-Python verification, rendering, and DOCX/PDF automation
```

---

## Verification & Build Reproduction

```powershell
# 1. Verify schema, routines, triggers, Section IV outputs, and round-trip restore in Docker MySQL 8.0
python scripts/verify_db.py

# 2. Rasterize Mermaid diagram sources into high-DPI PNGs
python scripts/render_diagrams.py

# 3. Rebuild cloned DOCX and export PDF via Word COM
python scripts/build_docx.py
```

---

## Group 3 Contributors (BSIT 3-1)

| Team Member | Role |
| :--- | :--- |
| **Agacita, Juan Carlos** | Project Manager, Scope and Schedule Lead, DBA Operations and Documentation Coordinator |
| **Javier, Jamie Kim** | Frontend/UI and Survey Management Developer, External Form Linking and Dashboard Analyst |
| **Paniza, Jenella Catherina Marie** | Quality Assurance Lead, Fraud Rule Testing and Data Integrity Verification |
| **Toledo, Lumiere** | Database Architect, Schema Normalization, Verification Token and Matchmaking Developer |
