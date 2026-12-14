-- =============================================================================
-- ShareVey Database Schema (3NF)
-- Target Engine: MySQL 8.0+ / MariaDB 10.4+ (InnoDB, utf8mb4_unicode_ci)
-- =============================================================================

-- @SECTION: ddl_full_schema
CREATE DATABASE IF NOT EXISTS sharevey_db
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE sharevey_db;

DROP TABLE IF EXISTS
    audit_logs,
    fraud_flags,
    credit_ledger,
    survey_participations,
    survey_criteria,
    surveys,
    user_profiles,
    users,
    universities;

-- 1. universities
CREATE TABLE universities (
    university_id   INT          NOT NULL AUTO_INCREMENT,
    university_name VARCHAR(150) NOT NULL,
    email_domain    VARCHAR(100) NOT NULL,
    region          VARCHAR(100) NOT NULL,
    city            VARCHAR(100) NOT NULL,
    is_active       TINYINT(1)   NOT NULL DEFAULT 1,
    created_at      TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (university_id),
    UNIQUE KEY uq_universities_name (university_name),
    UNIQUE KEY uq_universities_domain (email_domain)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. users
CREATE TABLE users (
    user_id           INT                                    NOT NULL AUTO_INCREMENT,
    university_id     INT                                    NOT NULL,
    email             VARCHAR(120)                           NOT NULL,
    password_hash     VARCHAR(255)                           NOT NULL,
    full_name         VARCHAR(120)                           NOT NULL,
    role              ENUM('student', 'admin')               NOT NULL DEFAULT 'student',
    is_email_verified TINYINT(1)                             NOT NULL DEFAULT 0,
    credit_balance    INT                                    NOT NULL DEFAULT 0,
    account_status    ENUM('active', 'flagged', 'suspended') NOT NULL DEFAULT 'active',
    created_at        TIMESTAMP                              NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id),
    UNIQUE KEY uq_users_email (email),
    KEY idx_users_university_status (university_id, account_status),
    CONSTRAINT chk_users_credit_balance CHECK (credit_balance >= 0),
    CONSTRAINT fk_users_university
        FOREIGN KEY (university_id) REFERENCES universities (university_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. user_profiles
CREATE TABLE user_profiles (
    profile_id     INT                                                      NOT NULL AUTO_INCREMENT,
    user_id        INT                                                      NOT NULL,
    age            TINYINT UNSIGNED                                         NOT NULL,
    gender         ENUM('male', 'female', 'non_binary', 'prefer_not_to_say') NOT NULL,
    year_level     ENUM('1st_year', '2nd_year', '3rd_year', '4th_year', '5th_year', 'graduate') NOT NULL,
    degree_program VARCHAR(120)                                             NOT NULL,
    region         VARCHAR(100)                                             NOT NULL,
    city           VARCHAR(100)                                             NOT NULL,
    updated_at     TIMESTAMP                                                NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (profile_id),
    UNIQUE KEY uq_user_profiles_user (user_id),
    KEY idx_profiles_matchmaking (region, gender, year_level, age),
    CONSTRAINT chk_user_profiles_age CHECK (age BETWEEN 15 AND 99),
    CONSTRAINT fk_user_profiles_user
        FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 4. surveys
CREATE TABLE surveys (
    survey_id         INT                                                   NOT NULL AUTO_INCREMENT,
    researcher_id     INT                                                   NOT NULL,
    title             VARCHAR(200)                                          NOT NULL,
    description       TEXT                                                  NOT NULL,
    external_form_url VARCHAR(500)                                          NOT NULL,
    target_quota      INT                                                   NOT NULL,
    current_responses INT                                                   NOT NULL DEFAULT 0,
    est_duration_sec  INT                                                   NOT NULL,
    credit_reward     INT                                                   NOT NULL DEFAULT 10,
    is_promoted       TINYINT(1)                                            NOT NULL DEFAULT 0,
    promotion_boost   INT                                                   NOT NULL DEFAULT 0,
    status            ENUM('draft', 'active', 'paused', 'completed', 'closed') NOT NULL DEFAULT 'active',
    created_at        TIMESTAMP                                             NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at        DATETIME                                              NOT NULL,
    PRIMARY KEY (survey_id),
    KEY idx_surveys_feed_rank (status, is_promoted, promotion_boost, expires_at),
    KEY idx_surveys_researcher (researcher_id, status),
    CONSTRAINT chk_surveys_target_quota CHECK (target_quota > 0),
    CONSTRAINT chk_surveys_current_responses CHECK (current_responses >= 0),
    CONSTRAINT chk_surveys_quota_cap CHECK (current_responses <= target_quota),
    CONSTRAINT chk_surveys_est_duration CHECK (est_duration_sec >= 30),
    CONSTRAINT chk_surveys_credit_reward CHECK (credit_reward > 0),
    CONSTRAINT chk_surveys_promotion_boost CHECK (promotion_boost >= 0),
    CONSTRAINT fk_surveys_researcher
        FOREIGN KEY (researcher_id) REFERENCES users (user_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 5. survey_criteria
CREATE TABLE survey_criteria (
    criteria_id            INT                                                                     NOT NULL AUTO_INCREMENT,
    survey_id              INT                                                                     NOT NULL,
    min_age                TINYINT UNSIGNED                                                        NULL,
    max_age                TINYINT UNSIGNED                                                        NULL,
    required_gender        ENUM('male', 'female', 'non_binary', 'any')                             NOT NULL DEFAULT 'any',
    required_year_level    ENUM('1st_year', '2nd_year', '3rd_year', '4th_year', '5th_year', 'graduate', 'any') NOT NULL DEFAULT 'any',
    required_region        VARCHAR(100)                                                            NULL,
    required_university_id INT                                                                     NULL,
    PRIMARY KEY (criteria_id),
    UNIQUE KEY uq_survey_criteria_survey (survey_id),
    KEY idx_criteria_required_university (required_university_id),
    CONSTRAINT chk_criteria_age_range CHECK (min_age IS NULL OR max_age IS NULL OR min_age <= max_age),
    CONSTRAINT fk_survey_criteria_survey
        FOREIGN KEY (survey_id) REFERENCES surveys (survey_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_survey_criteria_university
        FOREIGN KEY (required_university_id) REFERENCES universities (university_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 6. survey_participations
CREATE TABLE survey_participations (
    participation_id   INT                                             NOT NULL AUTO_INCREMENT,
    survey_id          INT                                             NOT NULL,
    respondent_id      INT                                             NOT NULL,
    verification_token CHAR(36)                                        NOT NULL,
    status             ENUM('initiated', 'verified', 'flagged', 'rejected') NOT NULL DEFAULT 'initiated',
    started_at         DATETIME                                        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at       DATETIME                                        NULL,
    completion_seconds INT                                             NULL,
    ip_address         VARCHAR(45)                                     NOT NULL,
    PRIMARY KEY (participation_id),
    UNIQUE KEY uq_participations_token (verification_token),
    UNIQUE KEY uq_survey_respondent (survey_id, respondent_id),
    KEY idx_participations_respondent_status (respondent_id, status),
    KEY idx_participations_ip_started (ip_address, started_at),
    CONSTRAINT chk_participations_completion_seconds CHECK (completion_seconds >= 0),
    CONSTRAINT fk_participations_survey
        FOREIGN KEY (survey_id) REFERENCES surveys (survey_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT fk_participations_respondent
        FOREIGN KEY (respondent_id) REFERENCES users (user_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 7. credit_ledger
CREATE TABLE credit_ledger (
    ledger_id        INT                                                                       NOT NULL AUTO_INCREMENT,
    user_id          INT                                                                       NOT NULL,
    survey_id        INT                                                                       NULL,
    participation_id INT                                                                       NULL,
    transaction_type ENUM('signup_bonus', 'earn_completion', 'spend_promotion', 'admin_adjustment') NOT NULL,
    amount           INT                                                                       NOT NULL,
    balance_after    INT                                                                       NOT NULL,
    created_at       TIMESTAMP                                                                 NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (ledger_id),
    KEY idx_ledger_user_created (user_id, created_at),
    KEY idx_ledger_survey (survey_id),
    KEY idx_ledger_participation (participation_id),
    CONSTRAINT chk_ledger_amount CHECK (amount <> 0),
    CONSTRAINT chk_ledger_balance_after CHECK (balance_after >= 0),
    CONSTRAINT fk_ledger_user
        FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT fk_ledger_survey
        FOREIGN KEY (survey_id) REFERENCES surveys (survey_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT fk_ledger_participation
        FOREIGN KEY (participation_id) REFERENCES survey_participations (participation_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 8. fraud_flags
CREATE TABLE fraud_flags (
    flag_id          INT                                                                             NOT NULL AUTO_INCREMENT,
    participation_id INT                                                                             NOT NULL,
    rule_triggered   ENUM('speed_run', 'shared_ip', 'invalid_token', 'duplicate_attempt', 'profile_mismatch') NOT NULL,
    severity         ENUM('low', 'medium', 'high')                                                   NOT NULL,
    details          VARCHAR(255)                                                                    NOT NULL,
    review_status    ENUM('pending', 'confirmed_fraud', 'cleared')                                   NOT NULL DEFAULT 'pending',
    flagged_at       TIMESTAMP                                                                       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (flag_id),
    KEY idx_fraud_participation (participation_id),
    KEY idx_fraud_review_status (review_status, severity, flagged_at),
    CONSTRAINT fk_fraud_participation
        FOREIGN KEY (participation_id) REFERENCES survey_participations (participation_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 9. audit_logs
CREATE TABLE audit_logs (
    audit_id      BIGINT                                                 NOT NULL AUTO_INCREMENT,
    table_name    VARCHAR(64)                                            NOT NULL,
    record_id     INT                                                    NOT NULL,
    action_type   ENUM('INSERT', 'UPDATE', 'DELETE', 'SECURITY_ALERT')   NOT NULL,
    actor_user_id INT                                                    NULL,
    summary       VARCHAR(255)                                           NOT NULL,
    logged_at     TIMESTAMP                                              NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (audit_id),
    KEY idx_audit_table_logged (table_name, action_type, logged_at),
    KEY idx_audit_actor_user (actor_user_id),
    CONSTRAINT fk_audit_actor_user
        FOREIGN KEY (actor_user_id) REFERENCES users (user_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- @ENDSECTION
