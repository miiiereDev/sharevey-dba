-- MySQL dump 10.13  Distrib 8.0.46, for Linux (x86_64)
--
-- Host: localhost    Database: sharevey_db
-- ------------------------------------------------------
-- Server version	8.0.46

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

--
-- Table structure for table `audit_logs`
--

DROP TABLE IF EXISTS `audit_logs`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `audit_logs` (
  `audit_id` bigint NOT NULL AUTO_INCREMENT,
  `table_name` varchar(64) COLLATE utf8mb4_unicode_ci NOT NULL,
  `record_id` int NOT NULL,
  `action_type` enum('INSERT','UPDATE','DELETE','SECURITY_ALERT') COLLATE utf8mb4_unicode_ci NOT NULL,
  `actor_user_id` int DEFAULT NULL,
  `summary` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `logged_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`audit_id`),
  KEY `idx_audit_table_logged` (`table_name`,`action_type`,`logged_at`),
  KEY `idx_audit_actor_user` (`actor_user_id`),
  CONSTRAINT `fk_audit_actor_user` FOREIGN KEY (`actor_user_id`) REFERENCES `users` (`user_id`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `audit_logs`
--

LOCK TABLES `audit_logs` WRITE;
/*!40000 ALTER TABLE `audit_logs` DISABLE KEYS */;
INSERT INTO `audit_logs` VALUES (1,'users',6,'INSERT',6,'Registered respondent 6 with verified PUP email.','2026-12-14 06:21:03'),(2,'surveys',2,'INSERT',1,'Researcher 1 created survey 2.','2026-12-14 06:21:03'),(3,'survey_participations',1,'UPDATE',6,'Participation 1 verified after token check.','2026-12-14 06:21:03'),(4,'credit_ledger',2,'INSERT',1,'Credit +30 for completion of survey 1.','2026-12-14 06:21:03'),(5,'fraud_flags',1,'SECURITY_ALERT',6,'Speed-run rule triggered on participation 1.','2026-12-14 06:21:03'),(6,'users',24,'UPDATE',NULL,'Account 24 suspended by administrator.','2026-12-14 06:21:03'),(7,'credit_ledger',51,'INSERT',7,'Credit earn_completion delta=10, balance_after=45','2026-12-14 06:21:04'),(8,'credit_ledger',52,'INSERT',1,'Credit spend_promotion delta=-25, balance_after=95','2026-12-14 06:21:05'),(9,'fraud_flags',7,'SECURITY_ALERT',8,'Fraud flag [low] shared_ip: Verification run: shared IP cluster.','2026-12-14 06:21:05'),(10,'credit_ledger',53,'INSERT',2,'Credit admin_adjustment delta=5, balance_after=85','2026-12-14 06:21:05');
/*!40000 ALTER TABLE `audit_logs` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `credit_ledger`
--

DROP TABLE IF EXISTS `credit_ledger`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `credit_ledger` (
  `ledger_id` int NOT NULL AUTO_INCREMENT,
  `user_id` int NOT NULL,
  `survey_id` int DEFAULT NULL,
  `participation_id` int DEFAULT NULL,
  `transaction_type` enum('signup_bonus','earn_completion','spend_promotion','admin_adjustment') COLLATE utf8mb4_unicode_ci NOT NULL,
  `amount` int NOT NULL,
  `balance_after` int NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`ledger_id`),
  KEY `idx_ledger_user_created` (`user_id`,`created_at`),
  KEY `idx_ledger_survey` (`survey_id`),
  KEY `idx_ledger_participation` (`participation_id`),
  CONSTRAINT `fk_ledger_participation` FOREIGN KEY (`participation_id`) REFERENCES `survey_participations` (`participation_id`) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `fk_ledger_survey` FOREIGN KEY (`survey_id`) REFERENCES `surveys` (`survey_id`) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `fk_ledger_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`user_id`) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `chk_ledger_amount` CHECK ((`amount` <> 0)),
  CONSTRAINT `chk_ledger_balance_after` CHECK ((`balance_after` >= 0))
) ENGINE=InnoDB AUTO_INCREMENT=54 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `credit_ledger`
--

LOCK TABLES `credit_ledger` WRITE;
/*!40000 ALTER TABLE `credit_ledger` DISABLE KEYS */;
INSERT INTO `credit_ledger` VALUES (1,1,NULL,NULL,'signup_bonus',50,50,'2026-12-14 06:21:03'),(2,1,1,1,'earn_completion',30,80,'2026-12-14 06:21:03'),(3,1,2,NULL,'spend_promotion',-25,55,'2026-12-14 06:21:03'),(4,1,NULL,NULL,'admin_adjustment',65,120,'2026-12-14 06:21:03'),(5,2,NULL,NULL,'signup_bonus',50,50,'2026-12-14 06:21:03'),(6,2,4,4,'earn_completion',30,80,'2026-12-14 06:21:03'),(7,3,NULL,NULL,'signup_bonus',50,50,'2026-12-14 06:21:03'),(8,3,5,5,'earn_completion',10,60,'2026-12-14 06:21:03'),(9,4,NULL,NULL,'signup_bonus',45,45,'2026-12-14 06:21:03'),(10,5,NULL,NULL,'signup_bonus',50,50,'2026-12-14 06:21:03'),(11,5,8,24,'earn_completion',40,90,'2026-12-14 06:21:03'),(12,6,NULL,NULL,'signup_bonus',40,40,'2026-12-14 06:21:03'),(13,7,NULL,NULL,'signup_bonus',35,35,'2026-12-14 06:21:03'),(14,8,2,2,'earn_completion',30,30,'2026-12-14 06:21:03'),(15,9,2,3,'earn_completion',28,28,'2026-12-14 06:21:03'),(16,10,3,4,'earn_completion',26,26,'2026-12-14 06:21:03'),(17,11,3,5,'earn_completion',24,24,'2026-12-14 06:21:03'),(18,12,6,6,'earn_completion',22,22,'2026-12-14 06:21:03'),(19,13,6,7,'earn_completion',20,20,'2026-12-14 06:21:03'),(20,14,7,8,'earn_completion',18,18,'2026-12-14 06:21:03'),(21,15,8,10,'earn_completion',16,16,'2026-12-14 06:21:03'),(22,16,NULL,NULL,'signup_bonus',14,14,'2026-12-14 06:21:03'),(23,17,9,12,'earn_completion',12,12,'2026-12-14 06:21:03'),(24,18,10,14,'earn_completion',10,10,'2026-12-14 06:21:03'),(25,19,NULL,NULL,'signup_bonus',10,10,'2026-12-14 06:21:03'),(26,20,NULL,NULL,'signup_bonus',10,10,'2026-12-14 06:21:03'),(27,21,NULL,NULL,'signup_bonus',10,10,'2026-12-14 06:21:03'),(28,22,NULL,NULL,'signup_bonus',10,10,'2026-12-14 06:21:03'),(29,23,NULL,NULL,'signup_bonus',10,10,'2026-12-14 06:21:03'),(30,24,NULL,NULL,'admin_adjustment',10,10,'2026-12-14 06:21:03'),(31,25,NULL,NULL,'signup_bonus',10,10,'2026-12-14 06:21:03'),(32,26,NULL,NULL,'signup_bonus',10,10,'2026-12-14 06:21:03'),(33,27,NULL,NULL,'signup_bonus',10,10,'2026-12-14 06:21:03'),(34,28,NULL,NULL,'signup_bonus',10,10,'2026-12-14 06:21:03'),(35,29,NULL,NULL,'signup_bonus',10,10,'2026-12-14 06:21:03'),(36,30,NULL,NULL,'signup_bonus',10,10,'2026-12-14 06:21:03'),(37,2,3,NULL,'spend_promotion',-10,70,'2026-12-14 06:21:03'),(38,3,7,NULL,'spend_promotion',-10,50,'2026-12-14 06:21:03'),(39,4,8,NULL,'spend_promotion',-5,40,'2026-12-14 06:21:03'),(40,5,9,NULL,'spend_promotion',-10,80,'2026-12-14 06:21:03'),(41,6,8,9,'earn_completion',10,40,'2026-12-14 06:21:03'),(42,7,10,35,'earn_completion',10,35,'2026-12-14 06:21:03'),(43,8,10,36,'earn_completion',10,30,'2026-12-14 06:21:03'),(44,9,11,37,'earn_completion',10,28,'2026-12-14 06:21:03'),(45,10,12,38,'earn_completion',10,26,'2026-12-14 06:21:03'),(46,11,12,39,'earn_completion',10,24,'2026-12-14 06:21:03'),(47,12,5,NULL,'admin_adjustment',5,22,'2026-12-14 06:21:03'),(48,13,5,NULL,'admin_adjustment',5,20,'2026-12-14 06:21:03'),(49,14,7,NULL,'admin_adjustment',2,18,'2026-12-14 06:21:03'),(50,15,8,NULL,'admin_adjustment',4,16,'2026-12-14 06:21:03'),(51,7,1,40,'earn_completion',10,45,'2026-12-14 06:21:04'),(52,1,2,NULL,'spend_promotion',-25,95,'2026-12-14 06:21:05'),(53,2,1,2,'admin_adjustment',5,85,'2026-12-14 06:21:05');
/*!40000 ALTER TABLE `credit_ledger` ENABLE KEYS */;
UNLOCK TABLES;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = latin1 */ ;
/*!50003 SET character_set_results = latin1 */ ;
/*!50003 SET collation_connection  = latin1_swedish_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
/*!50003 CREATE*/  /*!50003 TRIGGER `trg_after_credit_ledger_insert` AFTER INSERT ON `credit_ledger` FOR EACH ROW BEGIN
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
END */;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;

--
-- Table structure for table `fraud_flags`
--

DROP TABLE IF EXISTS `fraud_flags`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `fraud_flags` (
  `flag_id` int NOT NULL AUTO_INCREMENT,
  `participation_id` int NOT NULL,
  `rule_triggered` enum('speed_run','shared_ip','invalid_token','duplicate_attempt','profile_mismatch') COLLATE utf8mb4_unicode_ci NOT NULL,
  `severity` enum('low','medium','high') COLLATE utf8mb4_unicode_ci NOT NULL,
  `details` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `review_status` enum('pending','confirmed_fraud','cleared') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'pending',
  `flagged_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`flag_id`),
  KEY `idx_fraud_participation` (`participation_id`),
  KEY `idx_fraud_review_status` (`review_status`,`severity`,`flagged_at`),
  CONSTRAINT `fk_fraud_participation` FOREIGN KEY (`participation_id`) REFERENCES `survey_participations` (`participation_id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=8 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `fraud_flags`
--

LOCK TABLES `fraud_flags` WRITE;
/*!40000 ALTER TABLE `fraud_flags` DISABLE KEYS */;
INSERT INTO `fraud_flags` VALUES (1,1,'speed_run','high','Completed in 90s against 600s estimate.','pending','2026-12-14 06:21:03'),(2,2,'shared_ip','medium','Shared IP 122.54.12.8 across three accounts.','confirmed_fraud','2026-12-14 06:21:03'),(3,11,'invalid_token','low','Token failed Apps Script validation.','cleared','2026-12-14 06:21:03'),(4,13,'duplicate_attempt','medium','Duplicate respondent attempt on survey 10.','pending','2026-12-14 06:21:03'),(5,8,'profile_mismatch','low','Age outside declared criteria band.','cleared','2026-12-14 06:21:03'),(6,3,'speed_run','high','Completed in 110s against 400s estimate.','pending','2026-12-14 06:21:03'),(7,2,'shared_ip','low','Verification run: shared IP cluster.','pending','2026-12-14 06:21:05');
/*!40000 ALTER TABLE `fraud_flags` ENABLE KEYS */;
UNLOCK TABLES;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = latin1 */ ;
/*!50003 SET character_set_results = latin1 */ ;
/*!50003 SET collation_connection  = latin1_swedish_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
/*!50003 CREATE*/  /*!50003 TRIGGER `trg_after_fraud_flag_insert` AFTER INSERT ON `fraud_flags` FOR EACH ROW BEGIN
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
END */;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;

--
-- Table structure for table `survey_criteria`
--

DROP TABLE IF EXISTS `survey_criteria`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `survey_criteria` (
  `criteria_id` int NOT NULL AUTO_INCREMENT,
  `survey_id` int NOT NULL,
  `min_age` tinyint unsigned DEFAULT NULL,
  `max_age` tinyint unsigned DEFAULT NULL,
  `required_gender` enum('male','female','non_binary','any') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'any',
  `required_year_level` enum('1st_year','2nd_year','3rd_year','4th_year','5th_year','graduate','any') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'any',
  `required_region` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `required_university_id` int DEFAULT NULL,
  PRIMARY KEY (`criteria_id`),
  UNIQUE KEY `uq_survey_criteria_survey` (`survey_id`),
  KEY `idx_criteria_required_university` (`required_university_id`),
  CONSTRAINT `fk_survey_criteria_survey` FOREIGN KEY (`survey_id`) REFERENCES `surveys` (`survey_id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_survey_criteria_university` FOREIGN KEY (`required_university_id`) REFERENCES `universities` (`university_id`) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `chk_criteria_age_range` CHECK (((`min_age` is null) or (`max_age` is null) or (`min_age` <= `max_age`)))
) ENGINE=InnoDB AUTO_INCREMENT=13 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `survey_criteria`
--

LOCK TABLES `survey_criteria` WRITE;
/*!40000 ALTER TABLE `survey_criteria` DISABLE KEYS */;
INSERT INTO `survey_criteria` VALUES (1,1,18,25,'any','any',NULL,NULL),(2,2,18,24,'female','3rd_year','National Capital Region',NULL),(3,3,NULL,NULL,'any','any',NULL,NULL),(4,4,NULL,NULL,'any','any',NULL,NULL),(5,5,NULL,NULL,'any','any',NULL,NULL),(6,6,18,30,'any','any','National Capital Region',2),(7,7,18,26,'male','any',NULL,NULL),(8,8,NULL,NULL,'any','any',NULL,NULL),(9,9,20,35,'any','graduate',NULL,5),(10,10,17,30,'any','any',NULL,NULL),(11,11,18,28,'any','any',NULL,NULL),(12,12,22,40,'any','graduate',NULL,NULL);
/*!40000 ALTER TABLE `survey_criteria` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `survey_participations`
--

DROP TABLE IF EXISTS `survey_participations`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `survey_participations` (
  `participation_id` int NOT NULL AUTO_INCREMENT,
  `survey_id` int NOT NULL,
  `respondent_id` int NOT NULL,
  `verification_token` char(36) COLLATE utf8mb4_unicode_ci NOT NULL,
  `status` enum('initiated','verified','flagged','rejected') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'initiated',
  `started_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `completed_at` datetime DEFAULT NULL,
  `completion_seconds` int DEFAULT NULL,
  `ip_address` varchar(45) COLLATE utf8mb4_unicode_ci NOT NULL,
  PRIMARY KEY (`participation_id`),
  UNIQUE KEY `uq_participations_token` (`verification_token`),
  UNIQUE KEY `uq_survey_respondent` (`survey_id`,`respondent_id`),
  KEY `idx_participations_respondent_status` (`respondent_id`,`status`),
  KEY `idx_participations_ip_started` (`ip_address`,`started_at`),
  CONSTRAINT `fk_participations_respondent` FOREIGN KEY (`respondent_id`) REFERENCES `users` (`user_id`) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `fk_participations_survey` FOREIGN KEY (`survey_id`) REFERENCES `surveys` (`survey_id`) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `chk_participations_completion_seconds` CHECK ((`completion_seconds` >= 0))
) ENGINE=InnoDB AUTO_INCREMENT=41 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `survey_participations`
--

LOCK TABLES `survey_participations` WRITE;
/*!40000 ALTER TABLE `survey_participations` DISABLE KEYS */;
INSERT INTO `survey_participations` VALUES (1,1,6,'b0000000-0000-4000-8000-000000000001','verified','2026-12-02 09:00:00','2026-12-02 09:01:30',90,'122.54.12.8'),(2,2,8,'b0000000-0000-4000-8000-000000000002','verified','2026-12-02 10:00:00','2026-12-02 10:05:00',300,'122.54.12.8'),(3,2,9,'b0000000-0000-4000-8000-000000000003','verified','2026-12-02 11:00:00','2026-12-02 11:01:50',110,'122.54.12.8'),(4,3,10,'b0000000-0000-4000-8000-000000000004','verified','2026-12-03 09:00:00','2026-12-03 09:04:00',240,'122.54.19.4'),(5,3,11,'b0000000-0000-4000-8000-000000000005','verified','2026-12-03 10:00:00','2026-12-03 10:04:20',260,'122.54.19.5'),(6,6,12,'b0000000-0000-4000-8000-000000000006','verified','2026-12-03 11:00:00','2026-12-03 11:03:20',200,'122.54.20.6'),(7,6,13,'b0000000-0000-4000-8000-000000000007','verified','2026-12-03 12:00:00','2026-12-03 12:03:30',210,'122.54.20.7'),(8,7,14,'b0000000-0000-4000-8000-000000000008','verified','2026-12-04 09:00:00','2026-12-04 09:03:10',190,'122.54.21.8'),(9,8,6,'b0000000-0000-4000-8000-000000000009','verified','2026-12-04 10:00:00','2026-12-04 10:05:00',300,'122.54.12.8'),(10,8,15,'b0000000-0000-4000-8000-000000000010','verified','2026-12-04 11:00:00','2026-12-04 11:05:20',320,'122.54.22.10'),(11,9,16,'b0000000-0000-4000-8000-000000000011','flagged','2026-12-04 12:00:00','2026-12-04 12:01:00',60,'122.54.23.11'),(12,9,17,'b0000000-0000-4000-8000-000000000012','verified','2026-12-05 09:00:00','2026-12-05 09:06:40',400,'122.54.23.12'),(13,10,18,'b0000000-0000-4000-8000-000000000013','rejected','2026-12-05 10:00:00','2026-12-05 10:00:55',55,'122.54.24.13'),(14,10,19,'b0000000-0000-4000-8000-000000000014','verified','2026-12-05 11:00:00','2026-12-05 11:06:20',380,'122.54.24.14'),(15,11,20,'b0000000-0000-4000-8000-000000000015','verified','2026-12-05 12:00:00','2026-12-05 12:05:50',350,'122.54.25.15'),(16,11,21,'b0000000-0000-4000-8000-000000000016','verified','2026-12-06 09:00:00','2026-12-06 09:06:00',360,'122.54.25.16'),(17,12,22,'b0000000-0000-4000-8000-000000000017','initiated','2026-12-06 10:00:00',NULL,NULL,'122.54.26.17'),(18,1,23,'b0000000-0000-4000-8000-000000000018','verified','2026-12-06 11:00:00','2026-12-06 11:07:00',420,'122.54.12.18'),(19,1,24,'b0000000-0000-4000-8000-000000000019','verified','2026-12-06 12:00:00','2026-12-06 12:07:10',430,'122.54.12.19'),(20,2,25,'b0000000-0000-4000-8000-000000000020','verified','2026-12-07 09:00:00','2026-12-07 09:07:20',440,'122.54.27.20'),(21,3,26,'b0000000-0000-4000-8000-000000000021','verified','2026-12-07 10:00:00','2026-12-07 10:07:30',450,'122.54.19.21'),(22,6,27,'b0000000-0000-4000-8000-000000000022','verified','2026-12-07 11:00:00','2026-12-07 11:07:40',460,'122.54.20.22'),(23,7,28,'b0000000-0000-4000-8000-000000000023','verified','2026-12-07 12:00:00','2026-12-07 12:07:50',470,'122.54.21.23'),(24,8,29,'b0000000-0000-4000-8000-000000000024','verified','2026-12-08 09:00:00','2026-12-08 09:08:00',480,'122.54.22.24'),(25,9,30,'b0000000-0000-4000-8000-000000000025','verified','2026-12-08 10:00:00','2026-12-08 10:08:10',490,'122.54.23.25'),(26,5,6,'b0000000-0000-4000-8000-000000000026','verified','2026-12-08 11:00:00','2026-12-08 11:08:00',480,'122.54.12.8'),(27,5,7,'b0000000-0000-4000-8000-000000000027','verified','2026-12-08 12:00:00','2026-12-08 12:08:00',480,'122.54.28.27'),(28,5,8,'b0000000-0000-4000-8000-000000000028','verified','2026-12-09 09:00:00','2026-12-09 09:08:00',480,'122.54.12.8'),(29,5,9,'b0000000-0000-4000-8000-000000000029','verified','2026-12-09 10:00:00','2026-12-09 10:08:00',480,'122.54.29.29'),(30,5,10,'b0000000-0000-4000-8000-000000000030','verified','2026-12-09 11:00:00','2026-12-09 11:08:00',480,'122.54.30.30'),(31,5,11,'b0000000-0000-4000-8000-000000000031','verified','2026-12-09 12:00:00','2026-12-09 12:08:00',480,'122.54.31.31'),(32,5,12,'b0000000-0000-4000-8000-000000000032','verified','2026-12-10 09:00:00','2026-12-10 09:08:00',480,'122.54.32.32'),(33,5,13,'b0000000-0000-4000-8000-000000000033','verified','2026-12-10 10:00:00','2026-12-10 10:08:00',480,'122.54.33.33'),(34,10,6,'b0000000-0000-4000-8000-000000000034','verified','2026-12-10 11:00:00','2026-12-10 11:09:00',540,'122.54.12.8'),(35,10,7,'b0000000-0000-4000-8000-000000000035','verified','2026-12-10 12:00:00','2026-12-10 12:09:00',540,'122.54.34.35'),(36,11,8,'b0000000-0000-4000-8000-000000000036','verified','2026-12-11 09:00:00','2026-12-11 09:06:40',400,'122.54.35.36'),(37,11,9,'b0000000-0000-4000-8000-000000000037','verified','2026-12-11 10:00:00','2026-12-11 10:06:40',400,'122.54.36.37'),(38,12,10,'b0000000-0000-4000-8000-000000000038','verified','2026-12-11 11:00:00','2026-12-11 11:07:30',450,'122.54.37.38'),(39,12,11,'b0000000-0000-4000-8000-000000000039','verified','2026-12-11 12:00:00','2026-12-11 12:07:30',450,'122.54.38.39'),(40,1,7,'11111111-1111-4111-8111-111111111140','verified','2026-12-12 09:00:00','2026-12-14 06:21:04',195,'122.54.39.40');
/*!40000 ALTER TABLE `survey_participations` ENABLE KEYS */;
UNLOCK TABLES;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = latin1 */ ;
/*!50003 SET character_set_results = latin1 */ ;
/*!50003 SET collation_connection  = latin1_swedish_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
/*!50003 CREATE*/  /*!50003 TRIGGER `trg_before_participation_insert` BEFORE INSERT ON `survey_participations` FOR EACH ROW BEGIN
    DECLARE v_researcher_id     INT         DEFAULT NULL;
    DECLARE v_status            VARCHAR(20) DEFAULT NULL;
    DECLARE v_current_responses INT         DEFAULT 0;
    DECLARE v_target_quota      INT         DEFAULT 0;
    DECLARE v_expires_at        DATETIME    DEFAULT NULL;

    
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
END */;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;

--
-- Table structure for table `surveys`
--

DROP TABLE IF EXISTS `surveys`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `surveys` (
  `survey_id` int NOT NULL AUTO_INCREMENT,
  `researcher_id` int NOT NULL,
  `title` varchar(200) COLLATE utf8mb4_unicode_ci NOT NULL,
  `description` text COLLATE utf8mb4_unicode_ci NOT NULL,
  `external_form_url` varchar(500) COLLATE utf8mb4_unicode_ci NOT NULL,
  `target_quota` int NOT NULL,
  `current_responses` int NOT NULL DEFAULT '0',
  `est_duration_sec` int NOT NULL,
  `credit_reward` int NOT NULL DEFAULT '10',
  `is_promoted` tinyint(1) NOT NULL DEFAULT '0',
  `promotion_boost` int NOT NULL DEFAULT '0',
  `status` enum('draft','active','paused','completed','closed') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'active',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `expires_at` datetime NOT NULL,
  PRIMARY KEY (`survey_id`),
  KEY `idx_surveys_feed_rank` (`status`,`is_promoted`,`promotion_boost`,`expires_at`),
  KEY `idx_surveys_researcher` (`researcher_id`,`status`),
  CONSTRAINT `fk_surveys_researcher` FOREIGN KEY (`researcher_id`) REFERENCES `users` (`user_id`) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `chk_surveys_credit_reward` CHECK ((`credit_reward` > 0)),
  CONSTRAINT `chk_surveys_current_responses` CHECK ((`current_responses` >= 0)),
  CONSTRAINT `chk_surveys_est_duration` CHECK ((`est_duration_sec` >= 30)),
  CONSTRAINT `chk_surveys_promotion_boost` CHECK ((`promotion_boost` >= 0)),
  CONSTRAINT `chk_surveys_quota_cap` CHECK ((`current_responses` <= `target_quota`)),
  CONSTRAINT `chk_surveys_target_quota` CHECK ((`target_quota` > 0))
) ENGINE=InnoDB AUTO_INCREMENT=13 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `surveys`
--

LOCK TABLES `surveys` WRITE;
/*!40000 ALTER TABLE `surveys` DISABLE KEYS */;
INSERT INTO `surveys` VALUES (1,1,'Campus Survey Swap Habits','Study of how students exchange survey responses across PUP.','https://docs.google.com/forms/d/e/1FAIpQLSf1/viewform',20,4,600,10,1,5,'active','2026-12-14 06:21:03','2027-01-28 06:21:03'),(2,1,'University Email Verification Experience','Research on university email trust and verification friction.','https://docs.google.com/forms/d/e/1FAIpQLSf2/viewform',15,3,400,12,1,25,'active','2026-12-14 06:21:03','2027-01-13 06:21:03'),(3,1,'Final Slot Response Study','Short survey with one remaining quota slot for concurrency testing.','https://docs.google.com/forms/d/e/1FAIpQLSf3/viewform',4,4,300,15,1,3,'completed','2026-12-14 06:21:03','2027-01-03 06:21:03'),(4,2,'Zero Response Baseline Survey','Created to prove dashboards include surveys with no responses.','https://docs.google.com/forms/d/e/1FAIpQLSf4/viewform',10,0,500,10,0,0,'active','2026-12-14 06:21:03','2027-02-12 06:21:03'),(5,3,'Completed Credit Redemption Study','Full-quota survey used for the quota-full trigger guard test.','https://docs.google.com/forms/d/e/1FAIpQLSf5/viewform',8,8,480,10,1,2,'active','2026-12-14 06:21:03','2026-12-24 06:21:03'),(6,2,'UP Student Wellness Check','Wellness and academic load among UP Diliman students.','https://docs.google.com/forms/d/e/1FAIpQLSf6/viewform',10,3,360,10,0,0,'active','2026-12-14 06:21:03','2027-01-08 06:21:03'),(7,3,'FEU Male Student Mobility','Commute patterns restricted to male respondents.','https://docs.google.com/forms/d/e/1FAIpQLSf7/viewform',10,2,420,10,0,0,'active','2026-12-14 06:21:03','2027-01-18 06:21:03'),(8,4,'UST Study Habit Exchange','Study habit swap behaviour among UST students.','https://docs.google.com/forms/d/e/1FAIpQLSf8/viewform',12,3,300,10,1,7,'active','2026-12-14 06:21:03','2027-01-23 06:21:03'),(9,5,'DLSU Survey Trust','Trust in anonymous academic survey platforms.','https://docs.google.com/forms/d/e/1FAIpQLSf9/viewform',10,2,600,10,0,0,'paused','2026-12-14 06:21:03','2027-02-02 06:21:03'),(10,2,'Research Ethics Awareness','Awareness of research ethics among respondents.','https://docs.google.com/forms/d/e/1FAIpQLSf10/viewform',10,3,540,10,0,0,'active','2026-12-14 06:21:03','2026-12-29 06:21:03'),(11,3,'Campus Food Preference Archive','Draft questionnaire on food preferences.','https://docs.google.com/forms/d/e/1FAIpQLSf11/viewform',12,4,400,10,0,0,'draft','2026-12-14 06:21:03','2027-02-22 06:21:03'),(12,4,'Graduate Research Collaboration','Collaboration patterns of graduate students.','https://docs.google.com/forms/d/e/1FAIpQLSf12/viewform',10,2,450,10,0,0,'completed','2026-12-14 06:21:03','2026-12-19 06:21:03');
/*!40000 ALTER TABLE `surveys` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `universities`
--

DROP TABLE IF EXISTS `universities`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `universities` (
  `university_id` int NOT NULL AUTO_INCREMENT,
  `university_name` varchar(150) COLLATE utf8mb4_unicode_ci NOT NULL,
  `email_domain` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL,
  `region` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL,
  `city` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`university_id`),
  UNIQUE KEY `uq_universities_name` (`university_name`),
  UNIQUE KEY `uq_universities_domain` (`email_domain`)
) ENGINE=InnoDB AUTO_INCREMENT=9 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `universities`
--

LOCK TABLES `universities` WRITE;
/*!40000 ALTER TABLE `universities` DISABLE KEYS */;
INSERT INTO `universities` VALUES (1,'Polytechnic University of the Philippines','iskolarngbayan.pup.edu.ph','National Capital Region','Quezon City',1,'2026-12-14 06:21:03'),(2,'University of the Philippines Diliman','up.edu.ph','National Capital Region','Quezon City',1,'2026-12-14 06:21:03'),(3,'Far Eastern University','feu.edu.ph','National Capital Region','Manila',1,'2026-12-14 06:21:03'),(4,'University of Santo Tomas','ust.edu.ph','National Capital Region','Manila',1,'2026-12-14 06:21:03'),(5,'De La Salle University','dlsu.edu.ph','National Capital Region','Manila',1,'2026-12-14 06:21:03'),(6,'Ateneo de Manila University','ateneo.edu','National Capital Region','Quezon City',1,'2026-12-14 06:21:05'),(7,'Mapua University','mapua.edu.ph','National Capital Region','Manila',1,'2026-12-14 06:21:05'),(8,'National University','nu.edu.ph','National Capital Region','Manila',1,'2026-12-14 06:21:05');
/*!40000 ALTER TABLE `universities` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `user_profiles`
--

DROP TABLE IF EXISTS `user_profiles`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `user_profiles` (
  `profile_id` int NOT NULL AUTO_INCREMENT,
  `user_id` int NOT NULL,
  `age` tinyint unsigned NOT NULL,
  `gender` enum('male','female','non_binary','prefer_not_to_say') COLLATE utf8mb4_unicode_ci NOT NULL,
  `year_level` enum('1st_year','2nd_year','3rd_year','4th_year','5th_year','graduate') COLLATE utf8mb4_unicode_ci NOT NULL,
  `degree_program` varchar(120) COLLATE utf8mb4_unicode_ci NOT NULL,
  `region` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL,
  `city` varchar(100) COLLATE utf8mb4_unicode_ci NOT NULL,
  `updated_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`profile_id`),
  UNIQUE KEY `uq_user_profiles_user` (`user_id`),
  KEY `idx_profiles_matchmaking` (`region`,`gender`,`year_level`,`age`),
  CONSTRAINT `fk_user_profiles_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`user_id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `chk_user_profiles_age` CHECK ((`age` between 15 and 99))
) ENGINE=InnoDB AUTO_INCREMENT=31 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `user_profiles`
--

LOCK TABLES `user_profiles` WRITE;
/*!40000 ALTER TABLE `user_profiles` DISABLE KEYS */;
INSERT INTO `user_profiles` VALUES (1,1,23,'male','4th_year','BS Information Technology','National Capital Region','Quezon City','2026-12-14 06:21:03'),(2,2,22,'female','4th_year','BS Computer Science','National Capital Region','Quezon City','2026-12-14 06:21:03'),(3,3,21,'female','3rd_year','BS Information Technology','National Capital Region','Manila','2026-12-14 06:21:03'),(4,4,22,'male','4th_year','BS Information Systems','National Capital Region','Manila','2026-12-14 06:21:03'),(5,5,24,'non_binary','graduate','MS Computer Science','National Capital Region','Manila','2026-12-14 06:21:03'),(6,6,20,'female','3rd_year','BS Information Technology','National Capital Region','Quezon City','2026-12-14 06:21:03'),(7,7,19,'male','2nd_year','BS Computer Engineering','National Capital Region','Quezon City','2026-12-14 06:21:03'),(8,8,21,'female','3rd_year','BS Statistics','National Capital Region','Quezon City','2026-12-14 06:21:03'),(9,9,22,'male','4th_year','BS Computer Science','National Capital Region','Quezon City','2026-12-14 06:21:03'),(10,10,20,'female','3rd_year','BS Mathematics','National Capital Region','Quezon City','2026-12-14 06:21:03'),(11,11,18,'male','1st_year','BS Information Technology','National Capital Region','Quezon City','2026-12-14 06:21:03'),(12,12,21,'female','3rd_year','BS Accountancy','National Capital Region','Manila','2026-12-14 06:21:03'),(13,13,23,'female','4th_year','BS Marketing','National Capital Region','Manila','2026-12-14 06:21:03'),(14,14,20,'male','2nd_year','BS Economics','National Capital Region','Manila','2026-12-14 06:21:03'),(15,15,22,'female','4th_year','BS Psychology','National Capital Region','Manila','2026-12-14 06:21:03'),(16,16,19,'male','2nd_year','BS Biology','National Capital Region','Manila','2026-12-14 06:21:03'),(17,17,21,'female','3rd_year','BS Nursing','National Capital Region','Manila','2026-12-14 06:21:03'),(18,18,24,'male','graduate','MS Management','National Capital Region','Manila','2026-12-14 06:21:03'),(19,19,22,'female','4th_year','BS Finance','National Capital Region','Manila','2026-12-14 06:21:03'),(20,20,20,'male','3rd_year','BS Information Technology','National Capital Region','Quezon City','2026-12-14 06:21:03'),(21,21,23,'female','4th_year','BS Computer Science','National Capital Region','Quezon City','2026-12-14 06:21:03'),(22,22,19,'male','2nd_year','BS Information Technology','National Capital Region','Manila','2026-12-14 06:21:03'),(23,23,21,'female','3rd_year','BS Education','National Capital Region','Manila','2026-12-14 06:21:03'),(24,24,25,'male','5th_year','BS Engineering','National Capital Region','Manila','2026-12-14 06:21:03'),(25,25,18,'prefer_not_to_say','1st_year','BS Information Technology','National Capital Region','Quezon City','2026-12-14 06:21:03'),(26,26,20,'male','3rd_year','BS Physics','National Capital Region','Quezon City','2026-12-14 06:21:03'),(27,27,22,'female','4th_year','BS Tourism','National Capital Region','Manila','2026-12-14 06:21:03'),(28,28,21,'male','3rd_year','BS Architecture','National Capital Region','Manila','2026-12-14 06:21:03'),(29,29,23,'female','graduate','MBA','National Capital Region','Manila','2026-12-14 06:21:03'),(30,30,20,'male','2nd_year','BS Information Technology','National Capital Region','Quezon City','2026-12-14 06:21:03');
/*!40000 ALTER TABLE `user_profiles` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `users`
--

DROP TABLE IF EXISTS `users`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `users` (
  `user_id` int NOT NULL AUTO_INCREMENT,
  `university_id` int NOT NULL,
  `email` varchar(120) COLLATE utf8mb4_unicode_ci NOT NULL,
  `password_hash` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `full_name` varchar(120) COLLATE utf8mb4_unicode_ci NOT NULL,
  `role` enum('student','admin') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'student',
  `is_email_verified` tinyint(1) NOT NULL DEFAULT '0',
  `credit_balance` int NOT NULL DEFAULT '0',
  `account_status` enum('active','flagged','suspended') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'active',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`user_id`),
  UNIQUE KEY `uq_users_email` (`email`),
  KEY `idx_users_university_status` (`university_id`,`account_status`),
  CONSTRAINT `fk_users_university` FOREIGN KEY (`university_id`) REFERENCES `universities` (`university_id`) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT `chk_users_credit_balance` CHECK ((`credit_balance` >= 0))
) ENGINE=InnoDB AUTO_INCREMENT=31 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `users`
--

LOCK TABLES `users` WRITE;
/*!40000 ALTER TABLE `users` DISABLE KEYS */;
INSERT INTO `users` VALUES (1,1,'juan.agacita@iskolarngbayan.pup.edu.ph','argon2id$sharevey$demo','Agacita, Juan Carlos','admin',1,95,'active','2026-12-14 06:21:03'),(2,2,'jamie.javier@up.edu.ph','argon2id$sharevey$demo','Javier, Jamie Kim','student',1,80,'active','2026-12-14 06:21:03'),(3,3,'jenella.paniza@feu.edu.ph','argon2id$sharevey$demo','Paniza, Jenella Catherina Marie','student',1,60,'active','2026-12-14 06:21:03'),(4,4,'lumiere.toledo@ust.edu.ph','argon2id$sharevey$demo','Toledo, Lumiere','student',1,45,'active','2026-12-14 06:21:03'),(5,5,'researcher.dlsu@dlsu.edu.ph','argon2id$sharevey$demo','DLSU Researcher','student',1,90,'active','2026-12-14 06:21:03'),(6,1,'respondent06@iskolarngbayan.pup.edu.ph','argon2id$sharevey$demo','Reyes, Ana Maria','student',1,40,'active','2026-12-14 06:21:03'),(7,1,'respondent07@iskolarngbayan.pup.edu.ph','argon2id$sharevey$demo','Santos, Miguel','student',1,45,'active','2026-12-14 06:21:03'),(8,1,'respondent08@iskolarngbayan.pup.edu.ph','argon2id$sharevey$demo','Cruz, Jelyn','student',1,30,'active','2026-12-14 06:21:03'),(9,2,'respondent09@up.edu.ph','argon2id$sharevey$demo','Dela Cruz, Paolo','student',1,28,'active','2026-12-14 06:21:03'),(10,2,'respondent10@up.edu.ph','argon2id$sharevey$demo','Garcia, Marie','student',1,26,'active','2026-12-14 06:21:03'),(11,2,'respondent11@up.edu.ph','argon2id$sharevey$demo','Ramos, Ken','student',1,24,'active','2026-12-14 06:21:03'),(12,3,'respondent12@feu.edu.ph','argon2id$sharevey$demo','Villanueva, Shane','student',1,22,'active','2026-12-14 06:21:03'),(13,3,'respondent13@feu.edu.ph','argon2id$sharevey$demo','Lopez, Kathleen','student',1,20,'active','2026-12-14 06:21:03'),(14,3,'respondent14@feu.edu.ph','argon2id$sharevey$demo','Mendoza, Adrian','student',1,18,'active','2026-12-14 06:21:03'),(15,4,'respondent15@ust.edu.ph','argon2id$sharevey$demo','Tan, Sophia','student',1,16,'active','2026-12-14 06:21:03'),(16,4,'respondent16@ust.edu.ph','argon2id$sharevey$demo','Chua, Nathan','student',1,14,'active','2026-12-14 06:21:03'),(17,4,'respondent17@ust.edu.ph','argon2id$sharevey$demo','Yap, Camille','student',1,12,'active','2026-12-14 06:21:03'),(18,5,'respondent18@dlsu.edu.ph','argon2id$sharevey$demo','Sy, Lawrence','student',1,10,'active','2026-12-14 06:21:03'),(19,5,'respondent19@dlsu.edu.ph','argon2id$sharevey$demo','Que, Bianca','student',1,10,'active','2026-12-14 06:21:03'),(20,1,'respondent20@iskolarngbayan.pup.edu.ph','argon2id$sharevey$demo','Ibarra, Daniel','student',1,10,'flagged','2026-12-14 06:21:03'),(21,2,'respondent21@up.edu.ph','argon2id$sharevey$demo','Naval, Rica','student',1,10,'active','2026-12-14 06:21:03'),(22,3,'respondent22@feu.edu.ph','argon2id$sharevey$demo','Ocampo, Jerome','student',1,10,'active','2026-12-14 06:21:03'),(23,4,'respondent23@ust.edu.ph','argon2id$sharevey$demo','Bautista, Lea','student',0,10,'active','2026-12-14 06:21:03'),(24,5,'respondent24@dlsu.edu.ph','argon2id$sharevey$demo','Gonzales, Rico','student',1,10,'suspended','2026-12-14 06:21:03'),(25,1,'respondent25@iskolarngbayan.pup.edu.ph','argon2id$sharevey$demo','Ferrer, Angel','student',1,10,'active','2026-12-14 06:21:03'),(26,2,'respondent26@up.edu.ph','argon2id$sharevey$demo','Aguilar, Neil','student',1,10,'active','2026-12-14 06:21:03'),(27,3,'respondent27@feu.edu.ph','argon2id$sharevey$demo','Rivera, Joyce','student',1,10,'active','2026-12-14 06:21:03'),(28,4,'respondent28@ust.edu.ph','argon2id$sharevey$demo','Castillo, Mark','student',1,10,'active','2026-12-14 06:21:03'),(29,5,'respondent29@dlsu.edu.ph','argon2id$sharevey$demo','Villasenor, Ann','student',1,10,'active','2026-12-14 06:21:03'),(30,1,'respondent30@iskolarngbayan.pup.edu.ph','argon2id$sharevey$demo','Soriano, Paul','student',1,10,'active','2026-12-14 06:21:03');
/*!40000 ALTER TABLE `users` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Temporary view structure for view `v_eligible_active_surveys`
--

DROP TABLE IF EXISTS `v_eligible_active_surveys`;
/*!50001 DROP VIEW IF EXISTS `v_eligible_active_surveys`*/;
SET @saved_cs_client     = @@character_set_client;
/*!50503 SET character_set_client = utf8mb4 */;
/*!50001 CREATE VIEW `v_eligible_active_surveys` AS SELECT 
 1 AS `survey_id`,
 1 AS `title`,
 1 AS `description`,
 1 AS `external_form_url`,
 1 AS `target_quota`,
 1 AS `current_responses`,
 1 AS `remaining_slots`,
 1 AS `est_duration_sec`,
 1 AS `credit_reward`,
 1 AS `is_promoted`,
 1 AS `promotion_boost`,
 1 AS `created_at`,
 1 AS `expires_at`,
 1 AS `min_age`,
 1 AS `max_age`,
 1 AS `required_gender`,
 1 AS `required_year_level`,
 1 AS `required_region`,
 1 AS `required_university_id`,
 1 AS `required_university_name`*/;
SET character_set_client = @saved_cs_client;

--
-- Dumping events for database 'sharevey_db'
--

--
-- Dumping routines for database 'sharevey_db'
--
/*!50003 DROP PROCEDURE IF EXISTS `sp_promote_survey` */;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = latin1 */ ;
/*!50003 SET character_set_results = latin1 */ ;
/*!50003 SET collation_connection  = latin1_swedish_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
CREATE  PROCEDURE `sp_promote_survey`(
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
END ;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;

--
-- Final view structure for view `v_eligible_active_surveys`
--

/*!50001 DROP VIEW IF EXISTS `v_eligible_active_surveys`*/;
/*!50001 SET @saved_cs_client          = @@character_set_client */;
/*!50001 SET @saved_cs_results         = @@character_set_results */;
/*!50001 SET @saved_col_connection     = @@collation_connection */;
/*!50001 SET character_set_client      = latin1 */;
/*!50001 SET character_set_results     = latin1 */;
/*!50001 SET collation_connection      = latin1_swedish_ci */;
/*!50001 CREATE ALGORITHM=UNDEFINED */

/*!50001 VIEW `v_eligible_active_surveys` AS select `s`.`survey_id` AS `survey_id`,`s`.`title` AS `title`,`s`.`description` AS `description`,`s`.`external_form_url` AS `external_form_url`,`s`.`target_quota` AS `target_quota`,`s`.`current_responses` AS `current_responses`,(`s`.`target_quota` - `s`.`current_responses`) AS `remaining_slots`,`s`.`est_duration_sec` AS `est_duration_sec`,`s`.`credit_reward` AS `credit_reward`,`s`.`is_promoted` AS `is_promoted`,`s`.`promotion_boost` AS `promotion_boost`,`s`.`created_at` AS `created_at`,`s`.`expires_at` AS `expires_at`,`sc`.`min_age` AS `min_age`,`sc`.`max_age` AS `max_age`,`sc`.`required_gender` AS `required_gender`,`sc`.`required_year_level` AS `required_year_level`,`sc`.`required_region` AS `required_region`,`sc`.`required_university_id` AS `required_university_id`,`u`.`university_name` AS `required_university_name` from ((`surveys` `s` join `survey_criteria` `sc` on((`sc`.`survey_id` = `s`.`survey_id`))) left join `universities` `u` on((`u`.`university_id` = `sc`.`required_university_id`))) where ((`s`.`status` = 'active') and (`s`.`current_responses` < `s`.`target_quota`) and (`s`.`expires_at` > now())) */;
/*!50001 SET character_set_client      = @saved_cs_client */;
/*!50001 SET character_set_results     = @saved_cs_results */;
/*!50001 SET collation_connection      = @saved_col_connection */;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-12-14  6:21:06
