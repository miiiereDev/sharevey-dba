-- =============================================================================
-- ShareVey Views, Stored Procedures, and Triggers
-- Target Engine: MySQL 8.0+ / MariaDB 10.4+ (InnoDB, utf8mb4_unicode_ci)
-- =============================================================================

USE sharevey_db;

-- @SECTION: view_eligible_surveys
CREATE OR REPLACE VIEW v_eligible_active_surveys AS
SELECT
    s.survey_id,
    s.title,
    s.description,
    s.external_form_url,
    s.target_quota,
    s.current_responses,
    (s.target_quota - s.current_responses) AS remaining_slots,
    s.est_duration_sec,
    s.credit_reward,
    s.is_promoted,
    s.promotion_boost,
    s.created_at,
    s.expires_at,
    sc.min_age,
    sc.max_age,
    sc.required_gender,
    sc.required_year_level,
    sc.required_region,
    sc.required_university_id,
    u.university_name AS required_university_name
FROM surveys s
INNER JOIN survey_criteria sc
    ON sc.survey_id = s.survey_id
LEFT JOIN universities u
    ON u.university_id = sc.required_university_id
WHERE s.status = 'active'
  AND s.current_responses < s.target_quota
  AND s.expires_at > NOW();
-- @ENDSECTION

-- @SECTION: sp_promote_survey
DROP PROCEDURE IF EXISTS sp_promote_survey;
DELIMITER //
CREATE PROCEDURE sp_promote_survey(
    IN p_researcher_id INT,
    IN p_survey_id     INT,
    IN p_credit_cost   INT
)
BEGIN
    DECLARE v_owner_id        INT         DEFAULT NULL;
    DECLARE v_survey_status   VARCHAR(20) DEFAULT NULL;
    DECLARE v_expires_at      DATETIME    DEFAULT NULL;
    DECLARE v_balance         INT         DEFAULT NULL;
    DECLARE v_account_status  VARCHAR(20) DEFAULT NULL;
    DECLARE v_new_balance     INT         DEFAULT 0;
    DECLARE v_is_promoted     TINYINT(1)  DEFAULT 0;
    DECLARE v_promotion_boost INT         DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF p_credit_cost IS NULL OR p_credit_cost <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Promotion credit cost must be a positive integer.';
    END IF;

    START TRANSACTION;

    -- Lock surveys first (global lock order: surveys -> survey_participations -> users)
    SELECT
        researcher_id,
        status,
        expires_at,
        is_promoted,
        promotion_boost
    INTO
        v_owner_id,
        v_survey_status,
        v_expires_at,
        v_is_promoted,
        v_promotion_boost
    FROM surveys
    WHERE survey_id = p_survey_id
    FOR UPDATE;

    IF v_owner_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Target survey does not exist.';
    END IF;

    IF v_owner_id <> p_researcher_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Only the survey owner can promote this survey.';
    END IF;

    IF v_survey_status <> 'active' OR v_expires_at <= NOW() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Only active, unexpired surveys can be promoted.';
    END IF;

    -- Lock users second
    SELECT
        credit_balance,
        account_status
    INTO
        v_balance,
        v_account_status
    FROM users
    WHERE user_id = p_researcher_id
    FOR UPDATE;

    IF v_account_status IS NULL OR v_account_status <> 'active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Researcher account must be active to promote a survey.';
    END IF;

    IF v_balance < p_credit_cost THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Insufficient credit balance to promote survey.';
    END IF;

    SET v_new_balance = v_balance - p_credit_cost;
    SET v_is_promoted = 1;
    SET v_promotion_boost = v_promotion_boost + p_credit_cost;

    UPDATE users
    SET credit_balance = v_new_balance
    WHERE user_id = p_researcher_id;

    INSERT INTO credit_ledger (
        user_id,
        survey_id,
        participation_id,
        transaction_type,
        amount,
        balance_after
    ) VALUES (
        p_researcher_id,
        p_survey_id,
        NULL,
        'spend_promotion',
        -p_credit_cost,
        v_new_balance
    );

    UPDATE surveys
    SET is_promoted = v_is_promoted,
        promotion_boost = v_promotion_boost
    WHERE survey_id = p_survey_id;

    COMMIT;

    SELECT
        survey_id,
        researcher_id,
        p_credit_cost AS credits_spent,
        v_new_balance AS new_credit_balance,
        is_promoted,
        promotion_boost
    FROM surveys
    WHERE survey_id = p_survey_id;
END //
DELIMITER ;
-- @ENDSECTION

-- @SECTION: trg_before_participation_insert
DROP TRIGGER IF EXISTS trg_before_participation_insert;
DELIMITER //
CREATE TRIGGER trg_before_participation_insert
BEFORE INSERT ON survey_participations
FOR EACH ROW
BEGIN
    DECLARE v_researcher_id     INT         DEFAULT NULL;
    DECLARE v_status            VARCHAR(20) DEFAULT NULL;
    DECLARE v_current_responses INT         DEFAULT 0;
    DECLARE v_target_quota      INT         DEFAULT 0;
    DECLARE v_expires_at        DATETIME    DEFAULT NULL;

    -- Read only surveys to avoid mutating-table Error 1442 on survey_participations
    SELECT
        researcher_id,
        status,
        current_responses,
        target_quota,
        expires_at
    INTO
        v_researcher_id,
        v_status,
        v_current_responses,
        v_target_quota,
        v_expires_at
    FROM surveys
    WHERE survey_id = NEW.survey_id;

    IF v_researcher_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Participation rejected: target survey does not exist.';
    END IF;

    IF v_researcher_id = NEW.respondent_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Participation rejected: researcher cannot participate in own survey.';
    END IF;

    IF v_status <> 'active' OR v_expires_at <= NOW() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Participation rejected: survey is not active or has expired.';
    END IF;

    IF v_current_responses >= v_target_quota THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Participation rejected: survey target quota has been reached.';
    END IF;
END //
DELIMITER ;
-- @ENDSECTION

-- @SECTION: trg_after_fraud_flag_insert
DROP TRIGGER IF EXISTS trg_after_fraud_flag_insert;
DELIMITER //
CREATE TRIGGER trg_after_fraud_flag_insert
AFTER INSERT ON fraud_flags
FOR EACH ROW
BEGIN
    DECLARE v_respondent_id INT DEFAULT NULL;

    SELECT respondent_id
    INTO v_respondent_id
    FROM survey_participations
    WHERE participation_id = NEW.participation_id;

    INSERT INTO audit_logs (
        table_name,
        record_id,
        action_type,
        actor_user_id,
        summary
    ) VALUES (
        'fraud_flags',
        NEW.flag_id,
        'SECURITY_ALERT',
        v_respondent_id,
        LEFT(CONCAT('Fraud flag [', NEW.severity, '] ', NEW.rule_triggered, ': ', NEW.details), 255)
    );
END //
DELIMITER ;
-- @ENDSECTION

-- @SECTION: trg_after_credit_ledger_insert
DROP TRIGGER IF EXISTS trg_after_credit_ledger_insert;
DELIMITER //
CREATE TRIGGER trg_after_credit_ledger_insert
AFTER INSERT ON credit_ledger
FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (
        table_name,
        record_id,
        action_type,
        actor_user_id,
        summary
    ) VALUES (
        'credit_ledger',
        NEW.ledger_id,
        'INSERT',
        NEW.user_id,
        LEFT(CONCAT('Credit ', NEW.transaction_type, ' delta=', NEW.amount, ', balance_after=', NEW.balance_after), 255)
    );
END //
DELIMITER ;
-- @ENDSECTION
