-- =============================================================================
-- ShareVey DBA Queries, Transactions, Concurrency Control, and Maintenance
-- Target Engine: MySQL 8.0+ / MariaDB 10.4+ (InnoDB, utf8mb4_unicode_ci)
-- =============================================================================

-- @SECTION: inner_join_matchmaking
USE sharevey_db;

SET @target_respondent_id = 6;

SELECT
    s.survey_id,
    s.title,
    s.credit_reward,
    s.est_duration_sec,
    s.is_promoted,
    s.promotion_boost,
    (s.target_quota - s.current_responses) AS remaining_slots,
    sc.required_gender,
    sc.required_year_level,
    sc.required_region,
    COALESCE(tu.university_name, 'Any University') AS target_university
FROM users u
INNER JOIN user_profiles up
    ON up.user_id = u.user_id
INNER JOIN universities ru
    ON ru.university_id = u.university_id
INNER JOIN surveys s
    ON s.researcher_id <> u.user_id
INNER JOIN survey_criteria sc
    ON sc.survey_id = s.survey_id
LEFT JOIN universities tu
    ON tu.university_id = sc.required_university_id
WHERE u.user_id = @target_respondent_id
  AND u.is_email_verified = 1
  AND u.account_status = 'active'
  AND ru.is_active = 1
  AND s.status = 'active'
  AND s.current_responses < s.target_quota
  AND s.expires_at > NOW()
  AND (sc.min_age IS NULL OR up.age >= sc.min_age)
  AND (sc.max_age IS NULL OR up.age <= sc.max_age)
  AND (sc.required_gender = 'any' OR up.gender = sc.required_gender)
  AND (sc.required_year_level = 'any' OR up.year_level = sc.required_year_level)
  AND (sc.required_region IS NULL OR up.region = sc.required_region)
  AND (sc.required_university_id IS NULL OR u.university_id = sc.required_university_id)
  AND NOT EXISTS (
      SELECT 1
      FROM survey_participations sp
      WHERE sp.survey_id = s.survey_id
        AND sp.respondent_id = u.user_id
  )
ORDER BY
    s.is_promoted DESC,
    s.promotion_boost DESC,
    (s.target_quota - s.current_responses) ASC,
    s.survey_id ASC;
-- @ENDSECTION

-- @SECTION: left_join_dashboard
USE sharevey_db;

SELECT
    s.survey_id,
    s.title,
    r.full_name AS researcher_name,
    s.status,
    s.target_quota,
    s.current_responses,
    s.is_promoted,
    COUNT(DISTINCT sp.participation_id) AS total_attempts,
    COUNT(DISTINCT CASE WHEN sp.status = 'verified' THEN sp.participation_id END) AS verified_responses,
    COUNT(DISTINCT CASE WHEN ff.review_status = 'pending' THEN ff.flag_id END) AS pending_fraud_flags,
    ROUND((s.current_responses / s.target_quota) * 100, 1) AS quota_attainment_pct
FROM surveys s
INNER JOIN users r
    ON r.user_id = s.researcher_id
LEFT JOIN survey_participations sp
    ON sp.survey_id = s.survey_id
LEFT JOIN fraud_flags ff
    ON ff.participation_id = sp.participation_id
GROUP BY
    s.survey_id,
    s.title,
    r.full_name,
    s.status,
    s.target_quota,
    s.current_responses,
    s.is_promoted
ORDER BY s.survey_id ASC;
-- @ENDSECTION

-- @SECTION: subquery_speeders
USE sharevey_db;

-- Query 1: Correlated subquery detecting suspicious speed-running participations (< 30% of estimated duration)
SELECT
    sp.participation_id,
    sp.survey_id,
    sp.respondent_id,
    u.full_name AS respondent_name,
    sp.completion_seconds,
    (SELECT s.est_duration_sec FROM surveys s WHERE s.survey_id = sp.survey_id) AS est_duration_sec,
    ROUND((sp.completion_seconds / (SELECT s.est_duration_sec FROM surveys s WHERE s.survey_id = sp.survey_id)) * 100, 1) AS completion_pct,
    sp.status
FROM survey_participations sp
INNER JOIN users u
    ON u.user_id = sp.respondent_id
WHERE sp.completion_seconds IS NOT NULL
  AND sp.completion_seconds < 0.30 * (SELECT s.est_duration_sec FROM surveys s WHERE s.survey_id = sp.survey_id)
ORDER BY sp.completion_seconds ASC;

-- Query 2: Active open surveys for respondent 6 excluding already-attempted surveys via NOT IN
SELECT
    s.survey_id,
    s.title,
    s.credit_reward,
    (s.target_quota - s.current_responses) AS remaining_slots,
    s.is_promoted
FROM surveys s
WHERE s.status = 'active'
  AND s.current_responses < s.target_quota
  AND s.expires_at > NOW()
  AND s.researcher_id <> 6
  AND s.survey_id NOT IN (
      SELECT sp.survey_id
      FROM survey_participations sp
      WHERE sp.respondent_id = 6
  )
ORDER BY s.is_promoted DESC, s.promotion_boost DESC, remaining_slots ASC;
-- @ENDSECTION

-- @SECTION: txn_verify_completion
USE sharevey_db;

START TRANSACTION;

-- 1. Lock target survey row first (global lock order: surveys -> survey_participations -> users)
SELECT
    target_quota,
    current_responses,
    credit_reward,
    status
INTO
    @v_quota,
    @v_curr,
    @v_reward,
    @v_survey_status
FROM surveys
WHERE survey_id = 1
FOR UPDATE;

-- 2. Lock initiated participation token row
SELECT
    participation_id,
    respondent_id,
    status
INTO
    @v_part_id,
    @v_resp_id,
    @v_part_status
FROM survey_participations
WHERE participation_id = 40
  AND survey_id = 1
  AND verification_token = '11111111-1111-4111-8111-111111111140'
  AND status = 'initiated'
FOR UPDATE;

-- Failure handling branch (used by application layer or stored routine when validation fails):
-- IF @v_part_id IS NULL OR @v_survey_status <> 'active' OR @v_curr >= @v_quota THEN
--     ROLLBACK;
-- END IF;

-- 3. Mark participation as verified with recorded completion time
UPDATE survey_participations
SET status = 'verified',
    completed_at = NOW(),
    completion_seconds = 195
WHERE participation_id = @v_part_id
  AND status = 'initiated';

-- 4. Increment survey response counter and auto-complete if quota is reached
UPDATE surveys
SET status = CASE WHEN current_responses + 1 >= target_quota THEN 'completed' ELSE status END,
    current_responses = current_responses + 1
WHERE survey_id = 1
  AND current_responses < target_quota;

-- 5. Lock respondent user row
SELECT credit_balance
INTO @v_bal
FROM users
WHERE user_id = @v_resp_id
FOR UPDATE;

-- 6. Compute post-reward balance
SET @v_new_bal = @v_bal + @v_reward;

-- 7. Credit respondent account
UPDATE users
SET credit_balance = @v_new_bal
WHERE user_id = @v_resp_id;

-- 8. Record immutable credit ledger entry (fires trg_after_credit_ledger_insert)
INSERT INTO credit_ledger (
    user_id,
    survey_id,
    participation_id,
    transaction_type,
    amount,
    balance_after
) VALUES (
    @v_resp_id,
    1,
    @v_part_id,
    'earn_completion',
    @v_reward,
    @v_new_bal
);

-- 9. Commit atomic unit of work
COMMIT;

-- Verification output for Section IV artifact capture
SELECT
    sp.participation_id,
    sp.survey_id,
    sp.respondent_id,
    sp.status AS participation_status,
    sp.completion_seconds,
    s.current_responses,
    s.target_quota,
    s.status AS survey_status,
    u.credit_balance AS respondent_credit_balance,
    cl.ledger_id,
    cl.transaction_type,
    cl.amount,
    cl.balance_after
FROM survey_participations sp
INNER JOIN surveys s
    ON s.survey_id = sp.survey_id
INNER JOIN users u
    ON u.user_id = sp.respondent_id
INNER JOIN credit_ledger cl
    ON cl.participation_id = sp.participation_id
   AND cl.transaction_type = 'earn_completion'
WHERE sp.participation_id = 40;
-- @ENDSECTION

-- @SECTION: backup_restore_cmds
-- Operational DBA Backup & Restore Commands (Bash / PowerShell host execution)
--
-- 1. Consistent logical backup with routines, triggers, events, and single-transaction snapshot:
--    mysqldump -u root -p --routines --triggers --events --single-transaction --no-tablespaces --default-character-set=utf8mb4 sharevey_db > output/sharevey_dump.sql
--
-- 2. Strip versioned DEFINER clauses and normalize MySQL 8.0 default collation for MariaDB/Workbench portability:
--    sed -E -e 's/\/\*!50013 DEFINER=[^*]*\*\///g' -e 's/\/\*!50017 DEFINER=[^*]*\*\///g' -e 's/DEFINER=[^ ]* //g' -e 's/utf8mb4_0900_ai_ci/utf8mb4_unicode_ci/g' output/sharevey_dump.sql > output/sharevey_dump.clean.sql
--
-- 3. Provision isolated round-trip verification database:
--    mysql -u root -p -e "CREATE DATABASE IF NOT EXISTS sharevey_restore_test CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
--
-- 4. Execute round-trip restore into verification database:
--    mysql -u root -p sharevey_restore_test < output/sharevey_dump.sql
-- @ENDSECTION

-- @SECTION: concurrency_for_update
USE sharevey_db;

START TRANSACTION;

SELECT
    survey_id,
    title,
    target_quota,
    current_responses,
    (target_quota - current_responses) AS remaining_slots,
    status
FROM surveys
WHERE survey_id = 3
FOR UPDATE;

UPDATE surveys
SET status = CASE WHEN current_responses + 1 >= target_quota THEN 'completed' ELSE status END,
    current_responses = current_responses + 1
WHERE survey_id = 3
  AND status = 'active'
  AND current_responses < target_quota;

COMMIT;

SELECT
    survey_id,
    title,
    target_quota,
    current_responses,
    status
FROM surveys
WHERE survey_id = 3;
-- @ENDSECTION

-- @SECTION: import_export_csv
USE sharevey_db;

LOAD DATA INFILE '/var/lib/mysql-files/sample_universities.csv'
INTO TABLE universities
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(university_name, email_domain, region, city, is_active);

SELECT
    s.survey_id,
    s.title,
    s.status,
    s.target_quota,
    s.current_responses,
    ROUND((s.current_responses / s.target_quota) * 100, 2) AS quota_attainment_pct,
    COUNT(DISTINCT CASE WHEN sp.status = 'verified' THEN sp.participation_id END) AS verified_count,
    COUNT(DISTINCT CASE WHEN sp.status = 'flagged' THEN sp.participation_id END) AS flagged_count
INTO OUTFILE '/var/lib/mysql-files/anonymized_recruitment_metrics.csv'
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
FROM surveys s
LEFT JOIN survey_participations sp
    ON sp.survey_id = s.survey_id
GROUP BY
    s.survey_id,
    s.title,
    s.status,
    s.target_quota,
    s.current_responses
ORDER BY s.survey_id ASC;

SELECT
    university_id,
    university_name,
    email_domain,
    region,
    city,
    is_active
FROM universities
WHERE university_id >= 6
ORDER BY university_id ASC;
-- @ENDSECTION
