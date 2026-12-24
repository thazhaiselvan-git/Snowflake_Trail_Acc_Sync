--liquibase formatted sql

-- Run BEFORE CALENDAR_DATE_to_DATE_Liquibase_Deployment_CTAS_V2.sql.
-- Stop and consume the transaction stream before cutover; querying it does not advance its offset.


-- changeset root:WPA_CAL_DATE_V2_PRECHECK_OBJECTS runAlways:true runInTransaction:false stripComments:false
--preconditions onFail:HALT onError:HALT
--precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM DEV_WPA_HOLDINGS_DB.INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'CORE' AND TABLE_NAME = 'WPA_AC_POSN_VALN_CAL'
--precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM DEV_WPA_HOLDINGS_DB.INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'CORE' AND TABLE_NAME = 'WPA_TRAN_AC_POSN_VALN_CAL'
--precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM DEV_WPA_HOLDINGS_DB.INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'CORE' AND TABLE_NAME = 'WPA_AC_POSITION'
--precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM DEV_WPA_HOLDINGS_DB.INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'CORE' AND TABLE_NAME IN ('WPA_AC_POSN_VALN_CAL_CALDATE_CHG','WPA_AC_POSN_VALN_CAL_V2_NEW','WPA_TRAN_AC_POSN_VALN_CAL_CALDATE_CHG','WPA_TRAN_AC_POSN_VALN_CAL_V2_NEW','WPA_AC_POSITION_CALDATE_CHG','WPA_AC_POSITION_V2_NEW')
SELECT 1;


-- changeset root:WPA_CAL_DATE_V2_PRECHECK_MIDNIGHT runAlways:true runInTransaction:false stripComments:false
--preconditions onFail:HALT onError:HALT
--precondition-sql-check expectedResult:0 SELECT COUNT_IF(CALENDAR_DATE IS NULL OR CALENDAR_DATE <> DATE_TRUNC('DAY', CALENDAR_DATE)) FROM DEV_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL
--precondition-sql-check expectedResult:0 SELECT COUNT_IF(CALENDAR_DATE IS NULL OR CALENDAR_DATE <> DATE_TRUNC('DAY', CALENDAR_DATE)) FROM DEV_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL
--precondition-sql-check expectedResult:0 SELECT COUNT_IF(CALENDAR_DATE IS NULL OR CALENDAR_DATE <> DATE_TRUNC('DAY', CALENDAR_DATE)) FROM DEV_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION
SELECT 1;


-- changeset root:WPA_CAL_DATE_V2_PRECHECK_TASK_IDLE runAlways:true runInTransaction:false stripComments:false
--preconditions onFail:HALT onError:HALT
--precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM TABLE(DEV_WPA_HOLDINGS_DB.INFORMATION_SCHEMA.TASK_HISTORY(TASK_NAME => 'WPA_POSN_EXEC_CONTROLLER_TASK')) WHERE STATE = 'EXECUTING'
SELECT 1;


-- changeset root:WPA_CAL_DATE_V2_PRECHECK_STREAM_EMPTY runAlways:true runInTransaction:false stripComments:false
--preconditions onFail:HALT onError:HALT
--precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM DEV_WPA_TRANSACTION_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL_PE_STRM
SELECT 1;


-- changeset root:WPA_CAL_DATE_V2_PRECHECK_POSITION_STREAM_EMPTY runAlways:true runInTransaction:false stripComments:false
--preconditions onFail:HALT onError:HALT
--precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM DEV_WPA_ASSET_DB.CORE.WPA_AC_POSITION_STRM
SELECT 1;
