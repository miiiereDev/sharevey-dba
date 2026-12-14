## Backup and Recovery Strategy

ShareVey protects institutional accounts, participation tokens, and credit ledger history through consistent logical backups and verified round-trip restores. Logical exports use `mysqldump` with `--single-transaction` so InnoDB produces a point-in-time snapshot without locking active student readers or writers, combined with `--routines --triggers --events --no-tablespaces --default-character-set=utf8mb4`.

Because shared-hosting and local XAMPP/MariaDB environments often use different privilege accounts than a container root user, the build pipeline strips versioned `DEFINER` clauses from exported views, stored procedures, and triggers before producing `output/sharevey_dump.sql`. For operational recovery, daily scheduled dumps combined with MySQL binary logging support a target Recovery Point Objective (RPO) of at most 24 hours (or near-zero data loss with binlog replay) and a Recovery Time Objective (RTO) under 15 minutes, verified by restoring `sharevey_dump.sql` into a clean `sharevey_restore_test` schema and asserting all 9 base tables, 1 view, 1 stored procedure, and 3 triggers.

<!-- INJECT_SQL: backup_restore_cmds -->

Docker MySQL 8.0 round-trip verification confirmed that `output/sharevey_dump.sql` imports cleanly into a fresh `sharevey_restore_test` schema with all 9 base tables, 1 view (`v_eligible_active_surveys`), 1 stored procedure (`sp_promote_survey`), 3 triggers, zero `DEFINER` clauses, and consistent `utf8mb4_unicode_ci` collation.

## Concurrency Control

High-demand surveys can experience simultaneous completion callbacks when only one quota slot remains (`current_responses = target_quota - 1`, demonstrated on `survey_id = 3`). Under InnoDB's default `REPEATABLE READ` isolation level, a naive read-then-update sequence would allow two concurrent transactions to read the same remaining slot and over-increment `current_responses` past `target_quota`.

ShareVey prevents lost updates and quota overruns by wrapping completion verification in `START TRANSACTION` and acquiring an exclusive row lock via `SELECT survey_id, target_quota, current_responses, status FROM surveys WHERE survey_id = 3 FOR UPDATE`. Any competing transaction targeting `survey_id = 3` blocks until the first transaction commits or rolls back, then sees the updated `current_responses` (and `status = 'completed'` if the final slot was taken). To eliminate circular deadlocks across concurrent procedures, all multi-table transactions (`sp_promote_survey`, `txn_verify_completion`, and quota-slot locking) acquire row locks in one strict global order: `surveys`, then `survey_participations`, then `users`, then `credit_ledger`.

<!-- INJECT_SQL: concurrency_for_update -->

<!-- INJECT_OUT: concurrency_for_update -->

## Data Import/Export

To streamline university onboarding and institutional reporting without manual `INSERT` scripts, ShareVey pairs server-side `LOAD DATA INFILE` imports with `SELECT ... INTO OUTFILE` analytics exports inside MySQL's `secure_file_priv` directory (`/var/lib/mysql-files/`):

1. **Bulk University Onboarding (`LOAD DATA INFILE`):** Imports accredited Philippine HEIs (`sample_universities.csv`, adding Ateneo de Manila University, Mapua University, and National University) into `universities` with UTF-8 encoding and header-row skipping (`IGNORE 1 LINES`).
2. **Anonymized Recruitment Metrics Export (`SELECT ... INTO OUTFILE`):** Exports aggregate quota attainment, average completion duration, and verification counts per survey to `/var/lib/mysql-files/anonymized_recruitment_metrics.csv`, strictly omitting student names, emails, password hashes, and IP addresses.

<!-- INJECT_SQL: import_export_csv -->

<!-- INJECT_OUT: import_export_csv -->

## Access Control and Data Privacy

Database privileges follow least-privilege separation across three operational roles:

1. **Application Service Account:** Granted `SELECT`, `INSERT`, and `UPDATE` on transactional tables plus `EXECUTE` on `sp_promote_survey` and `SELECT` on `v_eligible_active_surveys`, with no `DROP`, `ALTER`, or `DELETE` privileges on `credit_ledger` or `audit_logs`.
2. **Read-Only Reporting / Adviser View:** Restricted to `v_eligible_active_surveys` and anonymized aggregate exports so researcher emails, password hashes, and respondent IP addresses remain inaccessible.
3. **Database Administrator (DBA):** Retains schema migration, `LOAD DATA INFILE`, `audit_logs` inspection, `fraud_flags` moderation, and `mysqldump` backup privileges.

Together with ShareVey's zero-questionnaire-answer boundary (keeping all Google Forms responses outside `sharevey_db`), these database controls uphold ethical data minimization and institutional privacy compliance.
