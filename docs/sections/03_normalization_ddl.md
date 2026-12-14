## Table Creation

The complete Data Definition Language (DDL) script for `sharevey_db` creates nine InnoDB tables in strict parent-to-child dependency order so all foreign keys resolve cleanly during initial deployment and round-trip restore testing.

<!-- INJECT_SQL: ddl_full_schema -->

### Engine, Charset, and Cross-Platform Compatibility

Every table uses `ENGINE=InnoDB` with `DEFAULT CHARSET=utf8mb4` and `COLLATE=utf8mb4_unicode_ci`. Choosing `utf8mb4_unicode_ci` instead of MySQL 8.0's default `utf8mb4_0900_ai_ci` guarantees that `sharevey_dump.sql` imports cleanly across Docker MySQL 8.0, MySQL Workbench, and XAMPP/MariaDB 10.4+ without collation mismatch errors. InnoDB also provides row-level locking, crash recovery, and transactional rollback for credit accounting and quota updates.

### Referential Integrity, Check Constraints, and Indexing

Foreign key policies distinguish tight `1:1` or dependent child extensions from core historical records:

1. **Cascade Policies (`ON DELETE CASCADE`):** Applied to `user_profiles.user_id`, `survey_criteria.survey_id`, and `fraud_flags.participation_id` because profile records, eligibility filters, and participation flags have no standalone meaning if their parent user, survey, or participation row is removed.
2. **Restrict Policies (`ON DELETE RESTRICT`, `ON UPDATE CASCADE`):** Applied to `users.university_id`, `surveys.researcher_id`, `survey_criteria.required_university_id`, `survey_participations`, `credit_ledger`, and `audit_logs` to prevent accidental deletion of universities, users, or surveys that carry financial credit trails or audit history.
3. **Domain `CHECK` Constraints:** Enforced natively at the table layer for `credit_balance >= 0`, `age BETWEEN 15 AND 99`, `target_quota > 0`, `current_responses >= 0`, `current_responses <= target_quota` (`chk_surveys_quota_cap`), `est_duration_sec >= 30`, `credit_reward > 0`, `promotion_boost >= 0`, `min_age <= max_age` (`chk_criteria_age_range`), `completion_seconds >= 0`, `amount <> 0`, and `balance_after >= 0`.
4. **Performance Indexes:** Beyond primary keys and unique constraints (`uq_universities_name`, `uq_universities_domain`, `uq_users_email`, `uq_user_profiles_user`, `uq_survey_criteria_survey`, `uq_participations_token`, `uq_survey_respondent`), secondary composite indexes accelerate ShareVey's core workloads: `idx_users_university_status`, `idx_profiles_matchmaking` (`region, gender, year_level, age`), `idx_surveys_feed_rank` (`status, is_promoted, promotion_boost, expires_at`), `idx_surveys_researcher`, `idx_participations_respondent_status`, `idx_participations_ip_started`, `idx_ledger_user_created`, `idx_fraud_review_status`, and `idx_audit_table_logged`.

## Data Normalization

To eliminate insertion, update, and deletion anomalies while keeping matchmaking and credit accounting fast, the `sharevey_db` schema was systematically normalized from Unnormalized Form (UNF) through Third Normal Form (3NF).

### Unnormalized Form (UNF) to First Normal Form (1NF)

An unnormalized survey-swap log would store repeating groups inside a single user or survey record, such as comma-separated lists of `participated_survey_ids`, multi-valued `fraud_reasons` (`"speed_run, shared_ip"`), or concatenated credit transaction strings. Searching or enforcing uniqueness on delimited strings violates atomicity and prevents relational indexing.

To achieve **1NF**, every attribute is reduced to an atomic scalar value and repeating groups are extracted into dedicated child rows:
1. Individual respondent attempts become discrete rows in `survey_participations` with a single `verification_token` and scalar `ip_address`.
2. Multiple fraud alerts raised against a single participation become separate rows in `fraud_flags`, each carrying one `rule_triggered` enum value and one `severity` rating.
3. Credit balance changes become atomic rows in `credit_ledger` instead of an appended text log.

### First Normal Form (1NF) to Second Normal Form (2NF)

In a combined participation table keyed by the composite natural key `(survey_id, respondent_id)`, non-key attributes such as `survey_title`, `target_quota`, and `credit_reward` depend solely on `survey_id`, while `respondent_email` and `respondent_age` depend solely on `respondent_id`. Storing those attributes inside the junction table introduces partial dependencies: updating a survey title requires modifying every participation row, and a newly created survey with zero responses cannot exist without a placeholder participation.

To achieve **2NF**, all partial dependencies are eliminated:
1. Survey-level attributes move to `surveys` (keyed by `survey_id`).
2. User account attributes move to `users` (keyed by `user_id`).
3. `survey_participations` retains only attributes functionally dependent on the full participation key (`participation_id` / `UNIQUE(survey_id, respondent_id)`): `verification_token`, `status`, `started_at`, `completed_at`, `completion_seconds`, and `ip_address`.

### Second Normal Form (2NF) to Third Normal Form (3NF)

After removing partial dependencies, transitive dependencies (`A -> B -> C` where `A` is the primary key and `B` is a non-key attribute) still remain if institutional and optional attributes stay embedded in core entity tables. Resolving these produces ShareVey's final **3NF** design:

1. **Extracting `universities` from `users`:** Storing `university_name`, `email_domain`, `region`, and `city` directly inside `users` creates the transitive chain `user_id -> university_id -> (university_name, email_domain, region, city)`. Moving institutional fields into `universities` ensures a campus name or domain update occurs in exactly one row and allows bulk university imports before any student registers.
2. **Separating `user_profiles` (`1:1` with `users`) and `survey_criteria` (`1:1` with `surveys`):** Authentication credentials and credit balances (`users`) are separated from matchmaking demographics (`user_profiles`), while core survey metadata (`surveys`) is separated from optional filtering rules (`survey_criteria`). This prevents nullable filter columns from bloating core tables and isolates `ON UPDATE CURRENT_TIMESTAMP` profile writes from user account authentication lookups.
3. **Isolating `credit_ledger` and `audit_logs`:** Rather than overwriting a single mutable `last_transaction_amount` column on `users`, every credit change is appended to `credit_ledger`, preserving a full historical audit trail alongside the cached `users.credit_balance`. Similarly, `audit_logs` captures trigger-driven `SECURITY_ALERT` and `INSERT` events without mixing operational logging fields into transactional tables.
