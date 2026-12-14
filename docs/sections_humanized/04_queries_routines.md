## Multi-Table Queries

ShareVey relies on multi-table `INNER JOIN` and `LEFT JOIN` queries to power respondent matchmaking and researcher progress monitoring without exposing sensitive account attributes.

### Constraint-Based Matchmaking Feed

The matchmaking query joins `users`, `user_profiles`, `universities`, `surveys`, and `survey_criteria` (plus an optional `LEFT JOIN` to `universities` for university-restricted studies) to return only active, unexpired surveys that have remaining quota slots and match the target respondent (`user_id = 6`). Wildcard rules (`NULL` for `min_age`, `max_age`, `required_region`, and `required_university_id`; `'any'` for `required_gender` and `required_year_level`) allow broad surveys to match without restriction while strict surveys filter accurately. Self-surveys and previously attempted surveys are excluded, and eligible results rank by `is_promoted DESC`, `promotion_boost DESC`, and remaining quota urgency `(target_quota - current_responses) ASC`.

<!-- INJECT_SQL: inner_join_matchmaking -->

<!-- INJECT_OUT: inner_join_matchmaking -->

### Researcher Survey Dashboard

The researcher dashboard query starts from `surveys` and uses `LEFT JOIN` to `survey_participations` and `fraud_flags` so surveys with zero responses (such as `survey_id = 4`) still appear with `0` verified completions and `0` pending fraud flags which an inner join would drop.

<!-- INJECT_SQL: left_join_dashboard -->

<!-- INJECT_OUT: left_join_dashboard -->

## Subqueries and Transactions

Correlated subqueries and multi-step ACID transactions handle fraud heuristic detection, duplicate-attempt exclusion, and atomic completion settlement.

### Speed-Run Anomaly Detection and Unattempted Survey Filtering

The first query identifies suspicious speed-running participations whose `completion_seconds` falls below 30% of the survey's `est_duration_sec`, computed via a correlated scalar subquery against `surveys`. The second query uses `NOT IN` against `survey_participations` to retrieve active surveys not yet attempted by respondent `user_id = 6`.

<!-- INJECT_SQL: subquery_speeders -->

<!-- INJECT_OUT: subquery_speeders -->

### Atomic Verified Completion Transaction

When Google Apps Script sends a verified completion webhook (demonstrated on `survey_id = 1`, `participation_id = 40`, token `11111111-1111-4111-8111-111111111140`), ShareVey executes a multi-statement `START TRANSACTION` block. Following the global lock order (`surveys` then `survey_participations` then `users`), it acquires `FOR UPDATE` locks, validates that the survey is active with remaining quota and the participation is `'initiated'`, updates `survey_participations` to `'verified'`, increments `surveys.current_responses`, inserts an `'earn_completion'` entry in `credit_ledger`, updates `users.credit_balance`, and executes `COMMIT` (or `ROLLBACK` on validation failure).

<!-- INJECT_SQL: txn_verify_completion -->

<!-- INJECT_OUT: txn_verify_completion -->

## Views and Stored Procedures

Database views and stored procedures encapsulate business rules at the database layer so application clients cannot bypass privacy boundaries or credit validation.

### PII-Protected Active Survey View

The view `v_eligible_active_surveys` joins `surveys`, `survey_criteria`, and `universities` for all active, unexpired surveys with remaining quota (`current_responses < target_quota`). It computes `remaining_slots` dynamically while omitting researcher PII (`users.email`, `users.password_hash`, and `users.full_name`).

<!-- INJECT_SQL: view_eligible_surveys -->

<!-- INJECT_OUT: view_eligible_surveys -->

### Survey Promotion Stored Procedure

`sp_promote_survey(IN p_researcher_id INT, IN p_survey_id INT, IN p_credit_cost INT)` executes credit-funded survey boosting inside an atomic transaction protected by `DECLARE EXIT HANDLER FOR SQLEXCEPTION` (rolling back and re-signaling any SQL error). It validates positive credit cost, locks `surveys` before `users` (`FOR UPDATE`), verifies survey ownership, active survey status, active researcher account status, and sufficient `credit_balance`, then deducts credits, inserts a `'spend_promotion'` row into `credit_ledger`, sets `is_promoted = 1`, increments `promotion_boost`, and commits.

<!-- INJECT_SQL: sp_promote_survey -->

<!-- INJECT_OUT: sp_promote_survey -->

## Triggers and Error Handling

Three database triggers enforce participation guardrails and maintain an immutable audit trail without mutating-table conflicts (`Error 1442`).

### Pre-Participation Guard Trigger

`trg_before_participation_insert` (`BEFORE INSERT ON survey_participations`) reads only from `surveys` (relying on `UNIQUE KEY uq_survey_respondent` to reject duplicate attempts natively) and invokes `SIGNAL SQLSTATE '45000'` (`ERROR 1644`) to block three invalid conditions: missing or non-active/expired surveys, researcher self-participation (`v_researcher_id = NEW.respondent_id`), and surveys whose `current_responses >= target_quota`.

<!-- INJECT_SQL: trg_before_participation_insert -->

<!-- INJECT_OUT: trg_before_participation_insert -->

### Fraud Alert Audit Trigger

`trg_after_fraud_flag_insert` (`AFTER INSERT ON fraud_flags`) retrieves `respondent_id` from `survey_participations` and writes a `'SECURITY_ALERT'` row into `audit_logs` summarizing the triggered rule, severity, and diagnostic details.

<!-- INJECT_SQL: trg_after_fraud_flag_insert -->

<!-- INJECT_OUT: trg_after_fraud_flag_insert -->

### Credit Ledger Audit Trigger

`trg_after_credit_ledger_insert` (`AFTER INSERT ON credit_ledger`) automatically records an `'INSERT'` entry in `audit_logs` whenever any signup bonus, completion reward, promotion spend, or administrative adjustment is committed, ensuring full traceability of `amount` and `balance_after`.

<!-- INJECT_SQL: trg_after_credit_ledger_insert -->

<!-- INJECT_OUT: trg_after_credit_ledger_insert -->
