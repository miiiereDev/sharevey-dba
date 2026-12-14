## Database Architecture Overview

ShareVey uses a relational database named `sharevey_db` running on MySQL 8.0+ with the InnoDB storage engine, `utf8mb4` character set, and `utf8mb4_unicode_ci` collation. Choosing InnoDB provides ACID-compliant transactions, row-level locking via `SELECT ... FOR UPDATE`, enforced foreign key referential integrity, and native `CHECK` constraints, while `utf8mb4_unicode_ci` keeps dump files portable across both MySQL 8.0 Workbench and MariaDB environments.

The schema is normalized to Third Normal Form (3NF) across nine core tables that separate institutional affiliation (`universities`), account credentials (`users`), demographic matching attributes (`user_profiles`), survey metadata (`surveys`), target eligibility filters (`survey_criteria`), participation tracking (`survey_participations`), immutable credit accounting (`credit_ledger`), rule-based anomaly detection (`fraud_flags`), and trigger-driven compliance logging (`audit_logs`). By design, ShareVey enforces a strict zero-questionnaire-answer privacy boundary: researchers host questionnaires externally on Google Forms, and `sharevey_db` stores only survey metadata, respondent eligibility rules, UUID verification tokens, elapsed completion durations, and credit ledger movements.

## Entity Relationship Diagram (ERD)

The Entity-Relationship Diagram in Figure 1 illustrates the nine tables in `sharevey_db`, their primary keys, foreign keys, unique keys, and Crow's Foot cardinalities. One university affiliates many users (`1:M`) and may optionally be targeted by many `survey_criteria` rows (`1:M`). Each user owns exactly one `user_profiles` record (`1:1`), and each survey defines exactly one `survey_criteria` record (`1:1`). The `survey_participations` table resolves the many-to-many (`M:N`) relationship between respondent `users` and `surveys`, enforcing one participation record per respondent per survey through `uq_survey_respondent` while linking downstream to `credit_ledger` and `fraud_flags`.

<!-- INJECT_IMG: erd.png -->
*Figure 1: ShareVey Entity-Relationship Diagram (Crow's Foot Notation)*

## Data Flow Diagrams (DFD)

Figure 2 presents the Context Diagram (Level 0 DFD), establishing the system boundary between the central ShareVey Survey Swap & Database System (`0.0`) and five external entities: Student Researcher, Student Respondent, Google Forms / Apps Script, University Email / Brevo, and System Administrator. Questionnaire answers travel exclusively from the Student Respondent to Google Forms; Apps Script returns only the UUID `verification_token` and completion timing metadata to ShareVey.

<!-- INJECT_IMG: dfd_level0.png -->
*Figure 2: ShareVey Context Diagram (Level 0 Data Flow Diagram)*

Figure 3 expands the system boundary into the Level 1 Data Flow Diagram, maintaining strict input and output balance with Level 0 across six processes (`1.0` through `6.0`) and five logical data stores (`D1 Users/Profiles`, `D2 Surveys/Criteria`, `D3 Participations/Tokens`, `D4 Credit Ledger`, and `D5 Fraud/Audit Logs`). Institutional email verification gates access to survey publishing and matchmaking, while completion verification (`4.0`) updates participation status, increments survey quotas, invokes credit settlement (`5.0`), and writes fraud or audit events (`D5`) for administrative moderation (`6.0`).

<!-- INJECT_IMG: dfd_level1.png -->
*Figure 3: ShareVey Level 1 Data Flow Diagram*

## Data Dictionary

The tables below document every column of the nine locked tables in `sharevey_db`, listed in parent-to-child foreign key creation order. All sample values correspond to Philippine Higher Education Institution (HEI) records used in the database seed scripts.

<!-- TABLE_META: universities | Stores accredited Philippine Higher Education Institutions (HEIs) and their institutional email domains for 3NF normalization and CSV bulk import. -->
| Key | Field Name | Data Type | Length | Field Validation | Description | Sample Data |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| PK | university_id | INT | 11 | AUTO_INCREMENT, NOT NULL | Surrogate primary key identifying an accredited university | 1 |
| UK | university_name | VARCHAR | 150 | NOT NULL, UNIQUE | Official full name of the higher education institution | Polytechnic University of the Philippines |
| UK | email_domain | VARCHAR | 100 | NOT NULL, UNIQUE | Institutional domain used to verify student email ownership | iskolarngbayan.pup.edu.ph |
| | region | VARCHAR | 100 | NOT NULL | Philippine administrative region of the university campus | National Capital Region |
| | city | VARCHAR | 100 | NOT NULL | City or municipality where the university campus operates | Quezon City |
| | is_active | TINYINT | 1 | NOT NULL, DEFAULT 1 | Flag indicating whether registration is open for this domain | 1 |
| | created_at | TIMESTAMP | | NOT NULL, DEFAULT CURRENT_TIMESTAMP | UTC timestamp when the university record was inserted | 2026-12-01 08:00:00 |

<!-- TABLE_META: users | Stores registered student researcher, respondent, and administrator accounts linked to an accredited university. -->
| Key | Field Name | Data Type | Length | Field Validation | Description | Sample Data |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| PK | user_id | INT | 11 | AUTO_INCREMENT, NOT NULL | Surrogate primary key identifying a ShareVey account | 6 |
| FK | university_id | INT | 11 | NOT NULL, FK to universities(university_id) | References the user's verified institutional affiliation | 1 |
| UK | email | VARCHAR | 120 | NOT NULL, UNIQUE | Institutional email address used for login and domain checks | respondent06@iskolarngbayan.pup.edu.ph |
| | password_hash | VARCHAR | 255 | NOT NULL | Salted cryptographic password digest (Argon2id format) | argon2id$sharevey$demo |
| | full_name | VARCHAR | 120 | NOT NULL | Registered full name of the student or administrator | Reyes, Ana Maria |
| | role | ENUM | | ENUM('student', 'admin'), NOT NULL, DEFAULT 'student' | Authorization role separating student users from DBAs | student |
| | is_email_verified | TINYINT | 1 | NOT NULL, DEFAULT 0 | Indicates whether Brevo OTP email verification succeeded | 1 |
| | credit_balance | INT | 11 | NOT NULL, DEFAULT 0, CHECK (credit_balance >= 0) | Current redeemable swap credit balance for survey promotion | 40 |
| | account_status | ENUM | | ENUM('active', 'flagged', 'suspended'), NOT NULL, DEFAULT 'active' | Moderation state controlling matchmaking and publishing access | active |
| | created_at | TIMESTAMP | | NOT NULL, DEFAULT CURRENT_TIMESTAMP | Timestamp when the user account was created | 2026-12-01 08:15:00 |

<!-- TABLE_META: user_profiles | Stores 1:1 demographic and geographic attributes used for constraint-based respondent matchmaking. -->
| Key | Field Name | Data Type | Length | Field Validation | Description | Sample Data |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| PK | profile_id | INT | 11 | AUTO_INCREMENT, NOT NULL | Surrogate primary key for the user profile record | 6 |
| UK, FK | user_id | INT | 11 | NOT NULL, UNIQUE, FK to users(user_id) ON DELETE CASCADE | One-to-one foreign key linking profile attributes to a user | 6 |
| | age | TINYINT UNSIGNED | 3 | NOT NULL, CHECK (age BETWEEN 15 AND 99) | Respondent age in years for age-band criteria matching | 20 |
| | gender | ENUM | | ENUM('male', 'female', 'non_binary', 'prefer_not_to_say'), NOT NULL | Self-reported gender identity used for demographic filtering | female |
| | year_level | ENUM | | ENUM('1st_year', '2nd_year', '3rd_year', '4th_year', '5th_year', 'graduate'), NOT NULL | Current academic standing of the student user | 3rd_year |
| | degree_program | VARCHAR | 120 | NOT NULL | Academic degree program or course of study | BS Information Technology |
| | region | VARCHAR | 100 | NOT NULL | Respondent residential or campus administrative region | National Capital Region |
| | city | VARCHAR | 100 | NOT NULL | Respondent city or municipality | Quezon City |
| | updated_at | TIMESTAMP | | NOT NULL, DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP | Timestamp recording the latest demographic profile update | 2026-12-01 08:20:00 |

<!-- TABLE_META: surveys | Stores researcher survey metadata, external Google Forms links, quota progress, and promotion state without storing questionnaire answers. -->
| Key | Field Name | Data Type | Length | Field Validation | Description | Sample Data |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| PK | survey_id | INT | 11 | AUTO_INCREMENT, NOT NULL | Surrogate primary key identifying a published survey | 1 |
| FK | researcher_id | INT | 11 | NOT NULL, FK to users(user_id) | References the student researcher who owns the survey | 1 |
| | title | VARCHAR | 200 | NOT NULL | Descriptive title shown on the respondent matchmaking feed | Campus Survey Swap Habits |
| | description | TEXT | | NOT NULL | Brief overview of research scope and respondent expectations | Study of how students exchange survey responses across PUP. |
| | external_form_url | VARCHAR | 500 | NOT NULL | External Google Forms URL hosting the actual questionnaire | https://docs.google.com/forms/d/e/1FAIpQLSf1/viewform |
| | target_quota | INT | 11 | NOT NULL, CHECK (target_quota > 0) | Maximum number of verified responses required by researcher | 20 |
| | current_responses | INT | 11 | NOT NULL, DEFAULT 0, CHECK (current_responses >= 0) | Running count of verified completions credited to the survey | 3 |
| | est_duration_sec | INT | 11 | NOT NULL, CHECK (est_duration_sec >= 30) | Estimated completion time in seconds used for speed-run checks | 600 |
| | credit_reward | INT | 11 | NOT NULL, DEFAULT 10, CHECK (credit_reward > 0) | Swap credits awarded to respondents upon verified completion | 10 |
| | is_promoted | TINYINT | 1 | NOT NULL, DEFAULT 0 | Flag indicating active credit-funded feed prioritization | 1 |
| | promotion_boost | INT | 11 | NOT NULL, DEFAULT 0, CHECK (promotion_boost >= 0) | Cumulative boost weight spent to rank the survey higher | 5 |
| | status | ENUM | | ENUM('draft', 'active', 'paused', 'completed', 'closed'), NOT NULL, DEFAULT 'active' | Lifecycle status governing matchmaking visibility and intake | active |
| | created_at | TIMESTAMP | | NOT NULL, DEFAULT CURRENT_TIMESTAMP | Timestamp when the survey listing was created | 2026-12-01 09:00:00 |
| | expires_at | DATETIME | | NOT NULL | Deadline after which new participations are blocked | 2027-01-15 09:00:00 |

<!-- TABLE_META: survey_criteria | Stores 1:1 constraint-based respondent eligibility rules for each survey, where NULL or 'any' permits unrestricted matching. -->
| Key | Field Name | Data Type | Length | Field Validation | Description | Sample Data |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| PK | criteria_id | INT | 11 | AUTO_INCREMENT, NOT NULL | Surrogate primary key for the survey criteria record | 6 |
| UK, FK | survey_id | INT | 11 | NOT NULL, UNIQUE, FK to surveys(survey_id) ON DELETE CASCADE | One-to-one foreign key tying eligibility filters to a survey | 6 |
| | min_age | TINYINT UNSIGNED | 3 | NULL | Minimum eligible respondent age (NULL allows any lower bound) | 18 |
| | max_age | TINYINT UNSIGNED | 3 | NULL, CHECK (min_age IS NULL OR max_age IS NULL OR min_age <= max_age) | Maximum eligible respondent age (NULL allows any upper bound) | 30 |
| | required_gender | ENUM | | ENUM('male', 'female', 'non_binary', 'any'), NOT NULL, DEFAULT 'any' | Target gender constraint for matchmaking | any |
| | required_year_level | ENUM | | ENUM('1st_year', '2nd_year', '3rd_year', '4th_year', '5th_year', 'graduate', 'any'), NOT NULL, DEFAULT 'any' | Target academic year level constraint | any |
| | required_region | VARCHAR | 100 | NULL | Target administrative region (NULL permits all regions) | National Capital Region |
| FK | required_university_id | INT | 11 | NULL, FK to universities(university_id) | Optional target university constraint (NULL allows all HEIs) | 2 |

<!-- TABLE_META: survey_participations | Resolves the M:N relationship between respondent users and surveys while tracking Apps Script verification tokens and completion timing. -->
| Key | Field Name | Data Type | Length | Field Validation | Description | Sample Data |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| PK | participation_id | INT | 11 | AUTO_INCREMENT, NOT NULL | Surrogate primary key identifying a participation attempt | 40 |
| FK | survey_id | INT | 11 | NOT NULL, FK to surveys(survey_id), UNIQUE(survey_id, respondent_id) | References the survey attempted by the respondent | 1 |
| FK | respondent_id | INT | 11 | NOT NULL, FK to users(user_id), UNIQUE(survey_id, respondent_id) | References the student respondent taking the survey | 7 |
| UK | verification_token | CHAR | 36 | NOT NULL, UNIQUE | UUID v4 token embedded in Google Forms for webhook verification | 11111111-1111-4111-8111-111111111140 |
| | status | ENUM | | ENUM('initiated', 'verified', 'flagged', 'rejected'), NOT NULL, DEFAULT 'initiated' | Verification state of the participation lifecycle | initiated |
| | started_at | DATETIME | | NOT NULL, DEFAULT CURRENT_TIMESTAMP | Timestamp when the respondent clicked into the external form | 2026-12-12 09:00:00 |
| | completed_at | DATETIME | | NULL | Timestamp reported by Apps Script upon form submission | 2026-12-12 09:07:30 |
| | completion_seconds | INT | 11 | NULL, CHECK (completion_seconds >= 0) | Elapsed seconds between started_at and completed_at | 450 |
| | ip_address | VARCHAR | 45 | NOT NULL | Client IPv4 or IPv6 address logged for shared-IP fraud checks | 122.54.39.40 |

<!-- TABLE_META: credit_ledger | Maintains an append-only transactional ledger of every swap credit addition and deduction across user accounts. -->
| Key | Field Name | Data Type | Length | Field Validation | Description | Sample Data |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| PK | ledger_id | INT | 11 | AUTO_INCREMENT, NOT NULL | Surrogate primary key identifying an immutable ledger entry | 3 |
| FK | user_id | INT | 11 | NOT NULL, FK to users(user_id) | References the user whose credit balance changed | 1 |
| FK | survey_id | INT | 11 | NULL, FK to surveys(survey_id) | Optional reference to the survey tied to earning or promotion | 2 |
| FK | participation_id | INT | 11 | NULL, FK to survey_participations(participation_id) | Optional reference to the verified participation earning credit | 1 |
| | transaction_type | ENUM | | ENUM('signup_bonus', 'earn_completion', 'spend_promotion', 'admin_adjustment'), NOT NULL | Categorizes the business event behind the credit movement | spend_promotion |
| | amount | INT | 11 | NOT NULL, CHECK (amount <> 0) | Signed credit delta (positive for credits earned, negative for spend) | -25 |
| | balance_after | INT | 11 | NOT NULL, CHECK (balance_after >= 0) | Running user credit balance immediately after this transaction | 55 |
| | created_at | TIMESTAMP | | NOT NULL, DEFAULT CURRENT_TIMESTAMP | Timestamp when the ledger entry was committed | 2026-12-02 10:30:00 |

<!-- TABLE_META: fraud_flags | Records multi-indicator rule-based fraud signals raised against participations for administrative review. -->
| Key | Field Name | Data Type | Length | Field Validation | Description | Sample Data |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| PK | flag_id | INT | 11 | AUTO_INCREMENT, NOT NULL | Surrogate primary key identifying a fraud alert record | 1 |
| FK | participation_id | INT | 11 | NOT NULL, FK to survey_participations(participation_id) ON DELETE CASCADE | References the flagged participation attempt | 1 |
| | rule_triggered | ENUM | | ENUM('speed_run', 'shared_ip', 'invalid_token', 'duplicate_attempt', 'profile_mismatch'), NOT NULL | Identifies the heuristic rule that triggered the alert | speed_run |
| | severity | ENUM | | ENUM('low', 'medium', 'high'), NOT NULL | Risk classification guiding administrator review priority | high |
| | details | VARCHAR | 255 | NOT NULL | Diagnostic explanation summarizing the anomaly threshold breach | Completed in 90s against 600s estimate. |
| | review_status | ENUM | | ENUM('pending', 'confirmed_fraud', 'cleared'), NOT NULL, DEFAULT 'pending' | Current moderation disposition assigned by an administrator | pending |
| | flagged_at | TIMESTAMP | | NOT NULL, DEFAULT CURRENT_TIMESTAMP | Timestamp when the rule violation was recorded | 2026-12-02 09:01:35 |

<!-- TABLE_META: audit_logs | Captures immutable trigger-generated and administrative audit records for security compliance and traceability. -->
| Key | Field Name | Data Type | Length | Field Validation | Description | Sample Data |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| PK | audit_id | BIGINT | 20 | AUTO_INCREMENT, NOT NULL | High-capacity 64-bit surrogate primary key for audit events | 5 |
| | table_name | VARCHAR | 64 | NOT NULL | Name of the database table where the audited event occurred | fraud_flags |
| | record_id | INT | 11 | NOT NULL | Primary key value of the affected row in the source table | 1 |
| | action_type | ENUM | | ENUM('INSERT', 'UPDATE', 'DELETE', 'SECURITY_ALERT'), NOT NULL | Event classification written by triggers or DBA procedures | SECURITY_ALERT |
| FK | actor_user_id | INT | 11 | NULL, FK to users(user_id) | Optional user associated with the action (NULL for system jobs) | 6 |
| | summary | VARCHAR | 255 | NOT NULL | Concise human-readable description of the audited change | Speed-run rule triggered on participation 1. |
| | logged_at | TIMESTAMP | | NOT NULL, DEFAULT CURRENT_TIMESTAMP | Timestamp when the audit record was persisted | 2026-12-02 09:01:35 |
