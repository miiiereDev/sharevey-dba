-- ShareVey verification smoke tests.
-- Each -- @TEST: <tag> block is executed once by scripts/verify_db.py and captured
-- to db/verify/outputs/<tag>.txt. The full file is never bulk-loaded.

-- @TEST: view_eligible_surveys
USE sharevey_db;
SELECT survey_id, title, target_quota, current_responses, remaining_slots,
       required_gender, required_year_level, required_region
FROM v_eligible_active_surveys
ORDER BY survey_id;
-- @ENDTEST

-- @TEST: sp_promote_survey
USE sharevey_db;
CALL sp_promote_survey(1, 2, 25);
SELECT user_id, credit_balance FROM users WHERE user_id = 1;
SELECT survey_id, is_promoted, promotion_boost FROM surveys WHERE survey_id = 2;
-- @ENDTEST

-- @TEST: trg_before_participation_insert
USE sharevey_db;
-- Case 1: self-participation (researcher 1 on own survey 2).
INSERT INTO survey_participations
 (survey_id, respondent_id, verification_token, status, ip_address)
VALUES (2, 1, 'c0000000-0000-4000-8000-000000000001', 'initiated', '122.54.90.1');
-- Case 2: survey 11 is in draft status.
INSERT INTO survey_participations
 (survey_id, respondent_id, verification_token, status, ip_address)
VALUES (11, 2, 'c0000000-0000-4000-8000-000000000002', 'initiated', '122.54.90.2');
-- Case 3: survey 5 is already at full quota.
INSERT INTO survey_participations
 (survey_id, respondent_id, verification_token, status, ip_address)
VALUES (5, 4, 'c0000000-0000-4000-8000-000000000003', 'initiated', '122.54.90.3');
-- @ENDTEST

-- @TEST: trg_after_fraud_flag_insert
USE sharevey_db;
INSERT INTO fraud_flags
 (participation_id, rule_triggered, severity, details, review_status)
VALUES (2, 'shared_ip', 'low', 'Verification run: shared IP cluster.', 'pending');
SELECT audit_id, table_name, action_type, actor_user_id, summary
FROM audit_logs WHERE action_type = 'SECURITY_ALERT' ORDER BY audit_id DESC LIMIT 3;
-- @ENDTEST

-- @TEST: trg_after_credit_ledger_insert
USE sharevey_db;
INSERT INTO credit_ledger
 (user_id, survey_id, participation_id, transaction_type, amount, balance_after)
VALUES (2, 1, 2, 'admin_adjustment', 5, 85);
SELECT audit_id, table_name, action_type, actor_user_id, summary
FROM audit_logs WHERE table_name = 'credit_ledger' ORDER BY audit_id DESC LIMIT 3;
-- @ENDTEST

-- General smoke checks (not captured as Section IV artifacts).
SELECT COUNT(*) AS base_tables FROM information_schema.tables
 WHERE table_schema = 'sharevey_db' AND table_type = 'BASE TABLE';
SELECT COUNT(*) AS verified_participations FROM survey_participations WHERE status = 'verified';
SELECT COUNT(*) AS pending_fraud_flags FROM fraud_flags WHERE review_status = 'pending';
