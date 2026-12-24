create or replace task PROD_WPA_HOLDINGS_DB.CORE.WPA_POSN_EXEC_CONTROLLER_TASK
	target_completion_interval='60 MINUTES'
	USER_TASK_MANAGED_INITIAL_WAREHOUSE_SIZE='SMALL'
	USER_TASK_TIMEOUT_MS=21600000
	when SYSTEM$STREAM_HAS_DATA('PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_SRC_STRM')  OR
	(SYSTEM$STREAM_HAS_DATA('PROD_WPA_HOLDINGS_DB.CORE.WPA_POSITION_STRM') and
	SYSTEM$STREAM_HAS_DATA('PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM')) OR
	SYSTEM$STREAM_HAS_DATA('PROD_WPA_HOLDINGS_DB.CORE.WPA_CUST_AC_ALIAS_STRM')
	as call PROD_WPA_HOLDINGS_DB.CORE.WPA_POSN_EXEC_CONTROLLER();
	
	CREATE OR REPLACE PROCEDURE "WPA_POSN_EXEC_CONTROLLER"()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
declare 
V_NEW_ACCT_CNT number;
V_AC_SUM_CNT number;
V_BATCH_CNT number;
V_EOM_CNT number;

BEGIN
    ----- Check batch stream has any data to give priority to the batch process

    WITH STRM AS (SELECT DISTINCT DATA_LOAD_DATE,DATA_SRC_ID,SRC_STRM_ID FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_SRC_STRM where DATA_LOAD_FINISHED = ''COMPLETED'')  SELECT COUNT(*) INTO :V_EOM_CNT FROM PROD_WPA_HOLDINGS_DB.CORE.WCA_WPA_DATA_LOAD_END_OF_MARKER_VW EOM,STRM S WHERE EOM.DATA_LOAD_DATE=S.DATA_LOAD_DATE and EOM.DATA_SRC_ID=S.DATA_SRC_ID and EOM.SRC_STRM_ID=S.SRC_STRM_ID;
    SELECT COUNT(*) INTO :V_BATCH_CNT FROM (SELECT distinct DATA_SRC_ID,SRC_STRM_ID,DATA_LOAD_DATE from PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_SRC_STRM where DATA_LOAD_FINISHED = ''COMPLETED'');
    SELECT COUNT(*) INTO :V_NEW_ACCT_CNT FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_NEW_ACCOUNT_ENROLLMENT_BATCH_VW;
    SELECT COUNT(*) INTO :V_AC_SUM_CNT FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM;
    
    IF ( :V_BATCH_CNT > 0 and :V_EOM_CNT = :V_BATCH_CNT ) THEN
        CALL PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_LOAD_BATCH_PROC();
        RETURN ''Batch proc is triggered - Since batch stream has data'';
    ----- Else check stream2 and stream3 for teh real time data processs
    
    ELSEIF ((SYSTEM$STREAM_HAS_DATA(''PROD_WPA_HOLDINGS_DB.CORE.WPA_POSITION_STRM''))  and ( :V_AC_SUM_CNT > 0 )) THEN
        ----- Re-check batch stream to give priority to the batch process before  triggering realtime process
        
        SELECT COUNT(*) INTO :V_BATCH_CNT FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_SRC_STRM;
        WITH STRM AS (SELECT DISTINCT DATA_LOAD_DATE,DATA_SRC_ID,SRC_STRM_ID FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_SRC_STRM where DATA_LOAD_FINISHED = ''COMPLETED'')  SELECT COUNT(*) INTO :V_EOM_CNT FROM PROD_WPA_HOLDINGS_DB.CORE.WCA_WPA_DATA_LOAD_END_OF_MARKER_VW EOM,STRM S WHERE EOM.DATA_LOAD_DATE=S.DATA_LOAD_DATE and EOM.DATA_SRC_ID=S.DATA_SRC_ID and EOM.SRC_STRM_ID=S.SRC_STRM_ID;
        IF ( :V_BATCH_CNT > 0 and :V_EOM_CNT = :V_BATCH_CNT) THEN
            CALL PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_LOAD_BATCH_PROC();
            RETURN ''Batch proc is triggered - Since Batch stream has data (on re-check)'';
        ELSE
            CALL PROD_WPA_HOLDINGS_DB.CORE.WPA_LOAD_AC_POSITION_PROC();
            RETURN ''Realtime proc for data source 6 7 12  triggered - since position and sum_ac has data'';
        END IF;

    ----- Else check Account alias stream for any new accounts added in the process
    ELSEIF ( (SELECT COUNT(*) FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_NEW_ACCOUNT_ENROLLMENT_BATCH_VW) > 0 ) THEN
        CALL PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_ALS_POSN_LOAD();
        RETURN ''New account added process is triggered - since only New account stream has data'';
    ----- Chcking if we have any GFO enrolment accouns are not if there is no GFO accounts then cleanup the stream data to avoid the multiple triggers 
    ELSEIF ( (SELECT COUNT(*) FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_NEW_ACCOUNT_ENROLLMENT_BATCH_VW) = 0 and (SELECT COUNT(*) FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_CUST_AC_ALIAS_STRM) > 0 ) THEN 
        CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP AS SELECT  DISTINCT AC_SK,CUST_SK,data_src_id,spnsr_code,ac_id FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_NEW_ACCOUNT_ENROLLMENT_BATCH_VW;
        RETURN ''no data in enroment related to GFO . Hence cleaning enrolment stream data'';
      --END IF;
      ELSE 
      RETURN ''No streams have data - nothing triggered'';
    END IF;

END;

';


CREATE OR REPLACE PROCEDURE "WPA_PE_LOAD_BATCH_PROC"()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
DECLARE 
v_row_count NUMBER;
v_task_rec_count NUMBER := 0 ;
v_data_src_id NUMBER;
v_data_load_date DATE;
v_stream_id NUMBER;
v_load_dtl_id NUMBER;
v_aud_st_ts TIMESTAMP_NTZ(9);
   v_obj_name :=''WPA_PE_LOAD_BATCH_PROC'';
   v_loc number :=0;
   
BEGIN 
	v_loc :=1;
	INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS(
        LOAD_ID,
        LOAD_DTL_ID,
        DATA_SRC_ID,
        SRC_STRM_ID,
        DATA_LOAD_DATE,
        DATA_LOAD_FINISHED,
        UPD_TM,
        AUD_ST_TS,
        PE_DATA_LOAD_FINISHED,
        DOMAIN_NAME,
        LOAD_TYPE,
        UPD_BY,
        BATCH_START_TS,
        BATCH_END_TS
    ) (
        select
	    LOAD_ID,
            LOAD_DTL_ID,
            DATA_SRC_ID,
            SRC_STRM_ID,
            DATA_LOAD_DATE,
            DATA_LOAD_FINISHED,
            UPD_TM,
            AUD_ST_TS,
            ''INPROCESS'' AS PE_DATA_LOAD_FINISHED,
            ''HOLDINGS'',
            ''BATCH'',
            ''BATCH'',
             current_timestamp(),
             NULL
        FROM
            PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_SRC_STRM
        WHERE
             DATA_LOAD_FINISHED = ''COMPLETED''	  
            AND  LOAD_DTL_ID NOT IN 
	        (SELECT  LOAD_DTL_ID FROM  PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS  
              WHERE  DATA_LOAD_FINISHED = ''COMPLETED''
              AND LOAD_TYPE = ''BATCH'' AND DOMAIN_NAME =''HOLDINGS'') 		
    );
	
	v_row_count := 1;
	WHILE (v_row_count >= 1) DO 
		v_data_src_id := NULL;
		v_data_load_date := NULL;
		v_stream_id := NULL;
		
		SELECT
			DATA_SRC_ID,
			DATA_LOAD_DATE::DATE,
			SRC_STRM_ID,
			LOAD_DTL_ID,
			AUD_ST_TS 
		INTO :v_data_src_id,
			:v_data_load_date,
			:v_stream_id,
			:v_load_dtl_id,
			:v_aud_st_ts
		FROM
			PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS
	         where PE_DATA_LOAD_FINISHED = ''INPROCESS''
                 AND DATA_SRC_ID NOT IN (6,7,12,987)
                 AND LOAD_TYPE = ''BATCH''  AND DOMAIN_NAME =''HOLDINGS''		
         	ORDER BY LOAD_DTL_ID  LIMIT 1;
			
		IF (:v_data_src_id IS NULL) THEN 
		BREAK inner_loop;
		END IF;
		
        v_loc :=2;
		v_row_count := 0;
		
		select
			count(*) INTO :v_row_count
		From
			PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS where PE_DATA_LOAD_FINISHED = ''INPROCESS'' AND DOMAIN_NAME =''HOLDINGS'';
			
		ASYNC (CALL PROD_WPA_HOLDINGS_DB.CORE.WPA_LOAD_AC_POSITION_BATCH_PROC(:v_data_src_id, :v_data_load_date, :v_stream_id, :v_aud_st_ts));
		-----ASYNC (CALL PROD_WPA_HOLDINGS_DB.CORE.WPA_LOAD_PRA_PCT_BATCH_PROC(:v_data_load_date, :v_data_src_id, :v_stream_id));
		-----We need add GL transaction proc once GL transaction code is ready 	
		AWAIT ALL;
		
		CALL PROD_WPA_HOLDINGS_DB.CORE.WPA_DAILY_DATA_LOAD_STAUS_PROC(:v_data_load_date, :v_data_src_id, :v_stream_id);
		
		UPDATE
			PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS
		SET
			PE_DATA_LOAD_FINISHED = ''COMPLETED'',
                        BATCH_END_TS = current_timestamp()
		where
			LOAD_DTL_ID = :v_load_dtl_id
            AND LOAD_TYPE =''BATCH'' AND DOMAIN_NAME =''HOLDINGS'';
	END WHILE inner_loop;
			
	RETURN ''Success'';

EXCEPTION
	WHEN OTHER THEN LET errline := SQLCODE || '': '' || SQLERRM;
	INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,    
ERROR_TIMESTAMP,
ERROR_MSG,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (CURRENT_SESSION(),
		''Batch Load'',
        :v_obj_name ,
        NULL,		
        ''Error'',
        :v_loc,
        :v_row_count ,
current_timestamp(),
	:errline,	
		:v_obj_name ,
		:v_obj_name 				   
    ) ;
	RAISE;
END;
  ';
  
  
  
CREATE OR REPLACE PROCEDURE "WPA_LOAD_AC_POSITION_PROC"()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS ' 
DECLARE
     v_obj_name   VARCHAR := ''WPA_LOAD_AC_POSITION_PROC'';  
     v_process_type2  VARCHAR := ''POSN_REAMTIME_STRM'';
     v_process_type1  VARCHAR := ''POSN_SUM_REAMTIME_STRM'';
     v_session_id  VARCHAR := CURRENT_SESSION() ;
     v_domain_name VARCHAR :=''HOLDINGS'';
     v_daily_strm_realtm_load_dtl_id NUMBER;
     v_loc NUMBER := 0 ; 
     v_start_time  timestamp ;
     v_end_time  timestamp;
     v_exec_tm_sec NUMBER := 0 ;
     v_row_cnt NUMBER ;
     v_upd_by VARCHAR :=''REALTIME'' ;	
     v_strm_name VARCHAR;
     v_process_type VARCHAR;
     V_DATA_LOAD_DATE  DATE;
     v_tran_pos_cnt NUMBER;
	 
	 
BEGIN

    v_upd_by :=''REALTIME'';
	v_loc :=1;
	v_start_time :=current_timestamp();
	v_row_cnt :=0;

	SELECT  max(data_load_date) INTO :V_DATA_LOAD_DATE 
    FROM PROD_WPA_ACCOUNTS_DB.CORE.wpa_data_load_src_Strm 
    WHERE data_src_id IN (6,7,12) and data_load_finished = ''COMPLETED'';

    -------populate  positional data for Transaction-------

SELECT COUNT(*) INTO :v_tran_pos_cnt FROM  PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS
WHERE  DATA_SRC_ID IN (6,7,12,987)
AND PE_DATA_LOAD_FINISHED =''INPROCESS'' AND DOMAIN_NAME =''HOLDINGS'' ;

IF (:v_tran_pos_cnt > 0 ) THEN

INSERT INTO  PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL (
			domain_strm_data_src_id,
			data_load_date,
			sid,
			strm_name,
			strm_data,
			strm_status,
			data_src_id,
			src_strm_id,
			creat_by,
			upd_by
		)
	SELECT
		src.domain_strm_data_src_id,
		rec.DATA_LOAD_DATE,
		:v_session_id AS sid,
		src.strm_name,
		NULL AS strm_data,
		''INIT'' AS strm_status,
		rec.data_src_id,
		rec.SRC_STRM_ID,
		:v_obj_name AS creat_by,
		:v_obj_name AS upd_by
	FROM
		PROD_WPA_TRANSACTION_DB.CORE.WPA_DOMAIN_STRM_DATA_SRC src,
                PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS rec
	WHERE
		src.strm_name IN ( ''WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM'',''WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION'')
		AND src.data_src_id = rec.data_src_id
		AND NVL(src.src_strm_id, 0) = rec.SRC_STRM_ID
AND rec.DATA_SRC_ID IN (6,7,12,987)
AND rec.PE_DATA_LOAD_FINISHED =''INPROCESS'' 
AND  rec.DOMAIN_NAME=''HOLDINGS''
AND rec.LOAD_TYPE =''BATCH'' 
AND src.DOMAIN_NAME in (''HOLDINGS'');



CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_HOLDINGS_DB.CORE.WPA_REAL_POSN_STG AS
SELECT DISTINCT ac.AC_SK,
    ac.CUST_SK,
    ac.data_src_id,
    ac.ac_id,
    ac.spnsr_code,
    NVL(strm.VALN_AS_OF_DATE,AC.DATA_LOAD_DATE::DATE) VALN_AS_OF_DATE,
    VALN_RUN_TIME,
    VALN_FREQ_DCDE,
    VALN_APPR_FLAG
  FROM (SELECT AC_SK,CUST_SK,ALL_AC.DATA_SRC_ID,AC_ID,SPNSR_CODE,DATA_LOAD_DATE   FROM (SELECT
    DISTINCT ac.AC_SK,
    als.CUST_SK,
    ac.data_src_id,
    ac.ac_id,
    cus.spnsr_code
FROM
    PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac
    INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als ON ac.ac_sk = als.ac_sk
    INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus ON cus.cust_sk = als.cust_sk
    AND als.cust_sk = cus.cust_sk
    AND cus.cust_name is not null
WHERE
      ac.data_src_id in (6,7,12)) ALL_AC,
      (SELECT distinct DATA_LOAD_DATE,DATA_SRC_ID FROM 
  PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS PE
  where PE.PE_DATA_LOAD_FINISHED=''INPROCESS'' and PE.DATA_SRC_ID in (6,7,12)
AND PE.DOMAIN_NAME =''HOLDINGS''
) PE
where PE.DATA_SRC_ID=ALL_AC.DATA_SRC_ID) ac
  , PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM strm,
  where ac.ac_Sk              = strm.ac_Sk(+)
  AND strm.VALN_AS_OF_DATE(+) >= AC.DATA_LOAD_DATE
  AND strm.upd_tm  (+)        >= AC.DATA_LOAD_DATE
;

/* IT IS FOR TRAN LOGIC */
CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_temp as	
	 SELECT
		DISTINCT ac.ac_sk,
		ac.cust_sk,
		ac.data_src_id,
		ac.ac_id,
		ac.spnsr_code,
		npf_calendar_date calendar_date,    
		NVL( strm.valn_as_of_date, cal.npf_calendar_date) AS valn_as_of_date,
		NVL( strm.valn_run_time , cal.npf_calendar_date) AS valn_run_time,
		strm.valn_freq_dcde,
		strm.valn_appr_flag
	FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_REAL_POSN_STG ac
    INNER JOIN PROD_WPA_transaction_db.core.wpa_calendar_load cal
            ON  ac.valn_as_of_Date BETWEEN cal.market_open_date AND cal.npf_calendar_date
			      AND ac.data_src_id NOT IN (5, 10) 
    LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.npf_ac_posn_sum strm
		    ON strm.valn_as_of_Date BETWEEN cal.market_open_date AND cal.npf_calendar_date
			      AND ac.ac_sk = strm.ac_sk  
	WHERE  1 = 1 AND   strm.valn_as_of_date IS NULL 
	  QUALIFY 
		 row_number() OVER(PARTITION BY ac.cust_Sk ,ac.ac_sk, cal.npf_calendar_date ORDER BY ac.cust_sk,ac.ac_sk,strm.valn_as_of_Date desc, strm.valn_freq_dcde DESC, strm.valn_appr_flag DESC, strm.valn_run_time DESC ) = 1;

-- Delete Holiday prepopulated records
DELETE FROM PROD_WPA_HOLDINGS_DB.CORE.wpa_tran_ac_posn_valn_temp  
 WHERE  calendar_date > :V_DATA_LOAD_DATE
 AND calendar_date IN (
                       SELECT NPF_CALENDAR_DATE 
                       FROM PROD_WPA_COMMON_UTIL_DB.CORE.npf_calendar
                       WHERE NPF_CALENDAR_DATE BETWEEN :V_DATA_LOAD_DATE
                       AND DATEADD(''DAY'',7,:V_DATA_LOAD_DATE) 
                       AND DAYNAME(NPF_CALENDAR_DATE) NOT IN (''Sat'',''Sun'')
                       AND (IS_BANK_OPEN =''N'' OR IS_MARKET_OPEN=''N'') 
                       );
		       
v_loc :=5;
v_row_cnt :=0;
v_start_time :=current_timestamp();


/* IT IS FOR TRAN LOGIC */
  merge into PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_cal target using (
    select
	    tmp.calendar_date calendar_date,
		tmp.cust_sk,
        tmp.ac_sk,
		tmp.data_src_id,
		tmp.ac_id,
		tmp.spnsr_code,
		tmp.valn_as_of_date,
        tmp.valn_run_time,
        tmp.valn_freq_dcde,
		tmp.valn_appr_flag 
    from
        PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_temp tmp        
	ORDER BY calendar_date,valn_as_of_date,cust_sk,ac_Sk 
	) src on target.ac_sk = src.ac_sk
	AND target.cust_sk = src.cust_sk
	AND target.calendar_date = src.calendar_date
	AND target.data_src_id = src.data_src_id
WHEN MATCHED THEN
UPDATE
SET
    valn_as_of_date = src.valn_as_of_date,
	valn_run_time = src.valn_run_time,
	valn_freq_dcde  = src.valn_freq_dcde,
	valn_appr_flag  = src.valn_appr_flag,
	upd_tm = current_timestamp(),
	upd_by = :v_upd_by,
	 IS_UPD_FLG= ''Y''
WHEN NOT MATCHED THEN
INSERT
    (
		calendar_date,
		cust_sk,
		ac_sk,
		data_src_id,
		ac_id,
		spnsr_code,
		valn_as_of_date,
		valn_run_time,
		valn_freq_dcde,
		valn_appr_flag,
        creat_by,
		creat_tm,
        upd_by,
		upd_tm,
        is_upd_flg 
    )
values
    (
 		src.calendar_date,
		src.cust_sk,
		src.ac_sk,
		src.data_src_id,
		src.ac_id,
		src.spnsr_code,
		src.valn_as_of_date,
		src.valn_run_time,
		src.valn_freq_dcde,
		src.valn_appr_flag,
        :v_upd_by,
        current_timestamp(),
        :v_upd_by,
        current_timestamp(),
		''N''
    );

        
END IF; 

-- insert Aduit log 
SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type1 ,
        :v_obj_name ,
        NULL,	
        :v_upd_by||''- Process starts'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;


IF (SYSTEM$STREAM_HAS_DATA(''PROD_WPA_HOLDINGS_DB.CORE.WPA_POSITION_REALTIME_SUM_STRM''))  THEN  
 v_loc :=2;
v_row_cnt :=0;
v_start_time :=current_timestamp();

        CREATE OR REPLACE  TEMPORARY  TABLE  PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_DEL_TEMP as
        select * From PROD_WPA_HOLDINGS_DB.CORE.WPA_POSITION_STRM WHERE AC_SK in (SELECT DISTINCT AC.ac_SK FROM PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac ,
            PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als,
			PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus
            where ac.ac_sk = als.ac_sk and cus.cust_sk = als.cust_sk 
            AND cus.CUST_NAME IS NOT NULL);         
        
	delete from PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION where 
    (AC_SK,INSTR_ID,VALN_AS_OF_DATE) in (
	select AC_SK,INSTR_ID,VALN_AS_OF_DATE From 
    PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_DEL_TEMP WHERE   METADATA$ACTION=''DELETE'' and METADATA$ISUPDATE=''FALSE'');	

		INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_STREAM_DATA_HIST(
				PROC_NAME,
				STREAM_ACTION,
				AC_SK,
				INSTR_ID,
				VALN_AS_OF_DATE,
				DATA_SRC_ID
			)
		select
			''WPA_LOAD_AC_POSITION_PROC'',
			''DELETE'',
			posn.AC_SK,
			INSTR_ID,
			VALN_AS_OF_DATE,
			posn.DATA_SRC_ID
		from
			PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_DEL_TEMP posn,
            PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac ,
            PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als,
			PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus
            where posn.ac_sk = ac.ac_sk and ac.ac_sk = als.ac_sk and cus.cust_sk = als.cust_sk 
            AND cus.CUST_NAME IS NOT NULL
			AND METADATA$ACTION = ''DELETE''
			and METADATA$ISUPDATE = ''FALSE'';

		INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_STREAM_DATA_HIST(
				PROC_NAME,
				STREAM_ACTION,
				AC_SK,
				INSTR_ID,
				VALN_AS_OF_DATE,
				DATA_SRC_ID
			)
		select
			distinct ''WPA_LOAD_AC_POSITION_PROC'',
			''INSERT'',
			posn.AC_SK,
			INSTR_ID,
			VALN_AS_OF_DATE,
			posn.DATA_SRC_ID
		from
			PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_DEL_TEMP posn,
            PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac ,
            PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als,
			PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus
            where posn.ac_sk = ac.ac_sk and ac.ac_sk = als.ac_sk and cus.cust_sk = als.cust_sk 
            AND cus.CUST_NAME IS NOT NULL
			AND METADATA$ACTION = ''INSERT'';
	

INSERT INTO PROD_WPA_transaction_db.core.wpa_daily_strm_realtm_load_dtl
			  (
				domain_name , 
				strm_name ,
				strm_data ,
				process_type,
                                strm_status
			  )
		SELECT 
			  :v_domain_name,
			  ''WPA_POSITION_STRM'',
			  NULL,
			  :v_process_type2||''-''||:v_process_type1||''-''||''DELETE'',
                          ''COMPLETED''
		 FROM DUAL;

    -- insert Aduit log 
SELECT COUNT(*) 
INTO :v_row_cnt
FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_DEL_TEMP WHERE   METADATA$ACTION=''INSERT''; 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,	
        :v_upd_by||''- Delete INSTR_ID in Position'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;
    
END IF; 

v_loc :=3;
v_row_cnt :=0;
v_start_time :=current_timestamp();

CREATE OR REPLACE TEMPORARY  TABLE  PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_TEMP
AS 
select ac.* , ''DELETE'' as flag from PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM ac WHERE METADATA$ACTION=''DELETE'' and METADATA$ISUPDATE=''FALSE''
UNION ALL
select ac.* , ''INSERT'' as flag  from PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM ac  WHERE METADATA$ACTION=''INSERT'' 
UNION ALL 
SELECT  
ac.AC_SK,
ac.VALN_AS_OF_DATE,
ac.VALN_FREQ_DCDE,
ac.VALN_RUN_TIME,
ac.AC_ACCR_INC_BSE_AMT,
ac.AC_ACCR_EXP_BSE_AMT,
ac.AC_MV_BSE_AMT,
ac.AC_BAS_BSE_AMT,
ac.VALN_APPR_FLAG,
ac.AC_PRIN_CASH_AMT,
ac.AC_INC_CASH_AMT,
ac.AC_RESV_CASH_AMT,
ac.AC_PEND_CASH_AMT,
ac.CREAT_BY,
ac.CREAT_TM,
ac.UPD_BY,
ac.UPD_TM,
ac.AC_VERIF_IND_FLAG,
ac.AUD_TYPE,
ac.AUD_TIME,
ac.AUD_USER,
ac.AUD_COMMIT_ID,
ac.AUD_ST_TS,
AUD_SEQ_NUM,
ac.AUD_ACT_STRM ,
''0'' METADATA$ROW_ID,
''INSERT'' METADATA$ACTION,
''FALSE'' METADATA$ISUPDATE, 
''INSERT'' as flag  
from PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM ac where (AC_SK,VALN_AS_OF_DATE,VALN_RUN_TIME) in (SELECT AC_SK,VALN_AS_OF_DATE,VALN_RUN_TIME FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_POSITION_REALTIME_SUM_STRM)
and (AC_SK,VALN_AS_OF_DATE,VALN_RUN_TIME) NOT IN (SELECT AC_SK,VALN_AS_OF_DATE,VALN_RUN_TIME FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM); 

delete from PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL where (AC_SK,VALN_AS_OF_DATE) in 
(select AC_SK,VALN_AS_OF_DATE From PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_TEMP WHERE  flag = ''DELETE'');

delete from PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_cal where (AC_SK,VALN_AS_OF_DATE) in 
(select AC_SK,VALN_AS_OF_DATE From PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_TEMP WHERE  flag = ''DELETE'');

  
CREATE OR REPLACE TEMPORARY  TABLE  PROD_WPA_HOLDINGS_DB.CORE.WPA_REALTIME_POSN_SUM_TEMP as 
         SELECT  DISTINCT  
             strm.AC_SK,
             act.ac_id,
	     cus.CUST_SK,
             cus.spnsr_code,
             act.data_src_id,            
             strm.VALN_AS_OF_DATE,
             strm.VALN_RUN_TIME,
             strm.VALN_FREQ_DCDE,
             strm.valn_appr_flag
       FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_TEMP strm 
        INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT act
        ON  strm.ac_Sk = act.ac_sk
		INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als 
        ON act.ac_sk = als.ac_sk
		INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus 
        ON cus.cust_sk = als.cust_sk
		AND als.cust_sk = cus.cust_sk
		AND cus.cust_name is not null 
      WHERE   
	   strm.flag=''INSERT'';
  
	  
 CREATE OR REPLACE TEMPORARY  TABLE  PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM_TEMP as
SELECT    
             strm.AC_SK,
             strm.ac_id,
			 strm.CUST_SK,
             strm.spnsr_code,
             strm.data_src_id,
             cal.NPF_CALENDAR_DATE calendar_date,
             ac_sum.VALN_AS_OF_DATE,
             ac_sum.VALN_RUN_TIME,
             ac_sum.VALN_FREQ_DCDE,
             ac_sum.valn_appr_flag
       FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_REALTIME_POSN_SUM_TEMP strm 
       INNER JOIN PROD_WPA_TRANSACTION_DB.CORE.wpa_calendar_load cal 
	    ON  strm.VALN_AS_OF_DATE  BETWEEN  cal.market_open_date AND NPF_CALENDAR_DATE     
       INNER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM ac_Sum
        ON ac_sum.ac_Sk = strm.ac_sk        
        AND  ac_Sum.VALN_AS_OF_DATE  BETWEEN  cal.market_open_date AND NPF_CALENDAR_DATE 
        QUALIFY 
     row_number() OVER(PARTITION BY strm.CUST_SK,strm.ac_sk, cal.NPF_CALENDAR_DATE  ORDER BY strm.CUST_SK,strm.ac_sk,ac_Sum.valn_as_of_Date desc,ac_Sum.valn_freq_dcde DESC, ac_Sum.valn_appr_flag DESC, ac_Sum.valn_run_time DESC ) = 1
     ORDER BY  strm.VALN_AS_OF_DATE;

-- Delete prepopulated records
DELETE FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM_TEMP  
 WHERE  calendar_date >  current_date()
 AND calendar_date IN (
                       SELECT NPF_CALENDAR_DATE 
                       FROM PROD_WPA_COMMON_UTIL_DB.CORE.npf_calendar
                       WHERE NPF_CALENDAR_DATE BETWEEN current_date() 
                       AND LAST_DAY( current_date()) 
                       AND DAYNAME(NPF_CALENDAR_DATE) NOT IN (''Sat'',''Sun'')
                       AND (IS_BANK_OPEN =''N'' OR IS_MARKET_OPEN=''N'') 
                       );
		

INSERT INTO PROD_WPA_transaction_db.core.wpa_daily_strm_realtm_load_dtl
			  (
				domain_name , 
				strm_name ,
				strm_data ,
				process_type,
                                strm_status
			  )
		SELECT 
			  :v_domain_name,
			  ''WPA_AC_POSN_SUM_STRM'',
			  NULL,
			  :v_process_type2||''-''||:v_process_type1||''-''||''Process'',
                          ''INPROCESS''
		 FROM DUAL;

SELECT dtl1.daily_strm_realtm_load_dtl_id ,
			dtl1.strm_name,
			dtl1.process_type
	   INTO :v_daily_strm_realtm_load_dtl_id ,
			:v_strm_name,
			:v_process_type
	   FROM PROD_WPA_transaction_db.core.wpa_daily_strm_realtm_load_dtl dtl1
	  WHERE dtl1.strm_status = ''INPROCESS''
	    AND strm_name IN ( ''WPA_AC_POSN_SUM_STRM'')
	    AND domain_name = :v_domain_name
            AND SID = :v_session_id
	QUALIFY 
        ROW_NUMBER() OVER(PARTITION BY dtl1.strm_name, dtl1.strm_status ORDER BY dtl1.creat_tm ) = 1 ;

  -- insert Aduit log 
SELECT COUNT(*) 
INTO :v_row_cnt
FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM_TEMP ; 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,		
        :v_process_type1||''- Loaded POSN_SUM into TEMP TABLE'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

/* IT IS FOR TRAN LOGIC */
CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_temp as	 
	 SELECT
		DISTINCT ac_sk,
		cust_sk,
		data_src_id,
		ac_id,
		spnsr_code,
		calendar_date,    
		valn_as_of_date,
	        valn_run_time,
		valn_freq_dcde,
		valn_appr_flag
	FROM PROD_WPA_holdings_db.core.WPA_AC_POSN_SUM_STRM_TEMP ac
	order by valn_as_of_date ;

 v_loc :=4;
v_row_cnt :=0;
v_start_time :=current_timestamp();

  merge into PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL target using (
    select
	    tmp.calendar_date calendar_date,
		tmp.CUST_SK,
        tmp.spnsr_code,
        tmp.AC_SK,
        tmp.ac_id,
		tmp.DATA_SRC_ID,
		tmp.VALN_AS_OF_DATE,
        tmp.VALN_RUN_TIME,
        tmp.VALN_FREQ_DCDE,
	    tmp.VALN_APPR_FLAG
    from
        PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM_TEMP tmp        
        QUALIFY 
     row_number() OVER(PARTITION BY tmp.cust_Sk,tmp.ac_sk, tmp.calendar_date  ORDER BY tmp.cust_Sk,tmp.ac_sk,tmp.valn_as_of_date desc ,valn_freq_dcde DESC, valn_appr_flag DESC,           valn_run_time DESC ) = 1        
	ORDER BY calendar_date,valn_as_of_Date,cust_sk,ac_Sk 
) src on target.ac_sk = src.ac_sk
AND target.cust_sk = src.cust_sk
AND target.calendar_date = src.calendar_date
AND target.data_SRC_ID = src.data_SRC_ID


when matched then
update
set
 
	VALN_RUN_TIME = src.VALN_RUN_TIME,
	VALN_FREQ_DCDE  = src.VALN_FREQ_DCDE,
	VALN_APPR_FLAG  = src.VALN_APPR_FLAG,
	UPD_TM = current_timestamp(),
	UPD_BY = :v_upd_by
 
    when not matched then
insert
    (
			   
		CALENDAR_DATE,
		CUST_SK,
        SPNSR_CODE,
		AC_SK,
        AC_ID,
		DATA_SRC_ID,
		VALN_AS_OF_DATE,
		VALN_RUN_TIME,
		VALN_FREQ_DCDE,
		VALN_APPR_FLAG,
        CREAT_BY,
		CREAT_TM,
        UPD_BY,
		UPD_TM		
    )
values
    (
 		src.CALENDAR_DATE,
		src.CUST_SK,
        src.spnsr_code,
		src.AC_SK,
        src.ac_id,
		src.DATA_SRC_ID,
		src.VALN_AS_OF_DATE,
		src.VALN_RUN_TIME,
		src.VALN_FREQ_DCDE,
		src.VALN_APPR_FLAG,
        :v_upd_by,
        current_timestamp(),
        :v_upd_by,
        current_timestamp()
 
    );
 v_row_cnt :=SQLROWCOUNT;
 -- insert Aduit log 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type1 ,
        :v_obj_name ,
        NULL,		
        :v_process_type1||''- Loaded into Final table WPA_AC_POSN_VALN_CAL'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

/* IT IS FOR TRAN LOGIC */
  merge into PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_cal target using (
    select
	    tmp.calendar_date calendar_date,
		tmp.cust_sk,
        tmp.ac_sk,
		tmp.data_src_id,
		tmp.ac_id,
		tmp.spnsr_code,
		tmp.valn_as_of_date,
        tmp.valn_run_time,
        tmp.valn_freq_dcde,
		tmp.valn_appr_flag 
    from
        PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_temp tmp        
	ORDER BY calendar_date,valn_as_of_date,cust_sk,ac_Sk 
	) src on target.ac_sk = src.ac_sk
	AND target.cust_sk = src.cust_sk
	AND target.calendar_date = src.calendar_date
	AND target.data_src_id = src.data_src_id
WHEN MATCHED THEN
UPDATE
SET
    valn_as_of_date = src.valn_as_of_date,
	valn_run_time = src.valn_run_time,
	valn_freq_dcde  = src.valn_freq_dcde,
	valn_appr_flag  = src.valn_appr_flag,
	upd_tm = current_timestamp(),
	upd_by = :v_upd_by,
	 IS_UPD_FLG= ''Y''
WHEN NOT MATCHED THEN
INSERT
    (
		calendar_date,
		cust_sk,
		ac_sk,
		data_src_id,
		ac_id,
		spnsr_code,
		valn_as_of_date,
		valn_run_time,
		valn_freq_dcde,
		valn_appr_flag,
        creat_by,
		creat_tm,
        upd_by,
		upd_tm,
        is_upd_flg
        
		
    )
values
    (
 		src.calendar_date,
		src.cust_sk,
		src.ac_sk,
		src.data_src_id,
		src.ac_id,
		src.spnsr_code,
		src.valn_as_of_date,
		src.valn_run_time,
		src.valn_freq_dcde,
		src.valn_appr_flag,
        :v_upd_by,
        current_timestamp(),
        :v_upd_by,
        current_timestamp(),
		''N''
    );

     v_loc :=5;
v_row_cnt :=0;
v_start_time :=current_timestamp();
merge into PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION target using (
    select
        pos.AC_SK,
        tmp.ac_id,
		tmp.CUST_SK,
        tmp.spnsr_code,
        tmp.calendar_date calendar_date,
        pos.INSTR_ID,
        pos.VALN_AS_OF_DATE,
        pos.VALN_RUN_TIME,
        pos.VALN_FREQ_DCDE,
        pos.LDGR_ID,
        pos.CASH_DCDE,
        pos.DATA_SRC_ID,
        pos.ADJ_BAS_BSE_AMT,
        pos.ADJ_BAS_LCL_AMT,
        pos.MV_BSE_AMT,
        pos.MV_LCL_AMT,
        pos.MKT_PRC_LCL_AMT,
        pos.EXPS_PYBL_BSE_AMT,
        pos.EXPS_PYBL_LCL_AMT,
        pos.INC_RCVBL_BSE_AMT,
        pos.INC_RCVBL_LCL_AMT,
        pos.UNRL_MV_GNLS_AMT,
        pos.UNRL_TRANS_GNLS_AMT,
        pos.UNRL_TOT_GNLS_AMT,
        pos.CNTRY_DCDE,
        pos.CURR_DCDE,
        pos.SHR_HLD,
        pos.EXCH_RT_AMT,
        pos.AST_ISS_TYPE,
        pos.ANN_EST_INC_AMT,
        pos.ORIG_FACE_AMT,
        pos.ROR_COST_AMT,
        pos.ROR_MKT_AMT,
        pos.MV_TOT_FLAG,
        pos.GL_CHAR_AC_ID,
        pos.GL_AC_SEQ_NBR,
        pos.CREAT_BY,
        pos.CREAT_TM,
        pos.UPD_BY,
        pos.UPD_TM,
        pos.FINSRL_TYP,
        pos.MV_OVRD_FLG,
        pos.VERIF_IND_FLAG,
        pos.ACTV_TYPE_INDC,
        pos.PRC_DT,
        pos.SRC_UPD_TS,
        pos.position_sk,
        NULL deposit_id
        ,NULL cur_ldgr_bal_amt
        ,NULL cur_avail_bal_amt
        ,NULL close_ldgr_bal_amt
        ,NULL cur_rt_amt
        ,NULL apy_rt_amt
        ,NULL apy_rt_lst_per_amt
        ,NULL int_pd_ytd_amt
        ,NULL txw_ytd_amt        
        ,NULL AVAIL_CR_AMT
        ,NULL CR_LIM_AMT
        ,NULL COMMT_EXP_DATE
        ,NULL TOT_PMT_DUE_AMT
        ,NULL APR_RT_AMT
        ,NULL ESCROW_AMT
        ,NULL INT_ACCR_AMT
        ,NULL PMT_DUE_AMOUNT
        ,NULL PAYOFF_AMT 
        ,NULL PMT_DUE_DATE
        ,NULL MATUR_DATE
        ,NULL ORIG_INSTL_LOAN_AMT
        ,NULL PRIN_AMT
        ,NULL INT_AMT
        ,NULL PMI_AMT
        ,NULL REPRICE_DATE
        ,NULL NOT_PD_AMT 
		,NULL LOAN_NUM_ID
        ,NULL COMMT_NUM_ID
        ,NULL LIAB_AMT
        -- NVL(dep.deposit_id,hist.deposit_id) deposit_id,
        -- NVL(dep.cur_ldgr_bal_amt,hist.cur_ldgr_bal_amt) cur_ldgr_bal_amt,
        -- NVL(dep.cur_avail_bal_amt,hist.cur_avail_bal_amt) cur_avail_bal_amt,
        -- NVL(dep.close_ldgr_bal_amt,hist.close_ldgr_bal_amt) close_ldgr_bal_amt,
        -- NVL(dep.cur_rt_amt,hist.cur_rt_amt) cur_rt_amt,
        -- NVL(dep.apy_rt_amt,hist.apy_rt_amt) apy_rt_amt,
        -- NVL(dep.apy_rt_lst_per_amt,hist.apy_rt_lst_per_amt) apy_rt_lst_per_amt,
        -- NVL(dep.int_pd_ytd_amt,hist.int_pd_ytd_amt) int_pd_ytd_amt,
        -- NVL(dep.txw_ytd_amt,hist.txw_ytd_amt) txw_ytd_amt,
        -- ln.AVAIL_CR_AMT,
        -- ln.CR_LIM_AMT,
        -- ln.COMMT_EXP_DATE,
        -- ln.TOT_PMT_DUE_AMT,
        -- ln.APR_RT_AMT,
        -- ln.ESCROW_AMT,
        -- ln.INT_ACCR_AMT,
        -- ln.PMT_DUE_AMOUNT,
        -- ln.PAYOFF_AMT,
        -- ln.PMT_DUE_DATE,
        -- ln.MATUR_DATE, 
        -- ln.ORIG_INSTL_LOAN_AMT,
        -- ln.PRIN_AMT,
        -- ln.INT_AMT,
        -- ln.PMI_AMT,
        -- ln.REPRICE_DATE,
        -- ln.NOT_PD_AMT
    from
        PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM_TEMP tmp
        INNER JOIN  PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION_REALTIME_FINAL_VIEW pos
        ON tmp.ac_Sk = pos.ac_Sk		 
        AND tmp.valn_as_of_Date = pos.valn_as_of_Date
        AND tmp.valn_run_time = pos.valn_run_time
        AND tmp.VALN_FREQ_DCDE = pos.VALN_FREQ_DCDE
    --     LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT dep
    --     ON pos.ac_Sk = dep.ac_Sk		 
    --     AND pos.valn_as_of_Date = dep.valn_as_of_Date
    --     AND (dep.deposit_id=0 OR dep.deposit_id =pos.instr_id)
    --     AND tmp.data_src_id = 5
	-- AND pos.valn_as_of_Date  = :v_dep_data_load_date
	-- LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT_HIST hist
    --     ON 	pos.valn_as_of_Date = hist.valn_as_of_Date	 
    --     AND pos.ac_Sk = hist.ac_Sk
    --     AND (hist.deposit_id=0 OR hist.deposit_id =pos.instr_id)
    --     AND pos.data_src_id = 5
    --     AND pos.valn_as_of_Date <:v_dep_data_load_date
    --     LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_LOAN ln
    --     ON pos.ac_Sk = ln.ac_Sk		 
    --     AND pos.valn_as_of_Date = ln.valn_as_of_Date
    --     AND pos.instr_id =ln.instr_id
    --     AND tmp.data_src_id = 10    
) src on target.ac_sk = src.ac_sk
AND target.cust_sk = src.cust_sk
AND target.calendar_date = src.calendar_date
AND target.data_SRC_ID = src.data_SRC_ID
AND target.INSTR_ID = src.INSTR_ID
--AND NVL(target.curr_dcde,''NA'') = NVL(src.curr_dcde,''NA'')
AND target.cash_dcde = src.cash_dcde
AND NVL(target.gl_char_ac_id,-1) = NVL(src.gl_char_ac_id,-1)
AND NVL(target.GL_AC_SEQ_NBR,-1) = NVL(src.GL_AC_SEQ_NBR,-1)
AND target.AST_ISS_TYPE = src.AST_ISS_TYPE 
AND target.LDGR_ID = src.LDGR_ID

when matched then
update
set  
    VALN_AS_OF_DATE = src.VALN_AS_OF_DATE,
    VALN_RUN_TIME = src.VALN_RUN_TIME,
    VALN_FREQ_DCDE = src.VALN_FREQ_DCDE,
    ADJ_BAS_BSE_AMT = src.ADJ_BAS_BSE_AMT,
    ADJ_BAS_LCL_AMT = src.ADJ_BAS_LCL_AMT,
    MV_BSE_AMT = src.MV_BSE_AMT,
    MV_LCL_AMT = src.MV_LCL_AMT,
    MKT_PRC_LCL_AMT = src.MKT_PRC_LCL_AMT,
    EXPS_PYBL_BSE_AMT = src.EXPS_PYBL_BSE_AMT,
    EXPS_PYBL_LCL_AMT = src.EXPS_PYBL_LCL_AMT,
    INC_RCVBL_BSE_AMT = src.INC_RCVBL_BSE_AMT,
    INC_RCVBL_LCL_AMT = src.INC_RCVBL_LCL_AMT,
    UNRL_MV_GNLS_AMT = src.UNRL_MV_GNLS_AMT,
    UNRL_TRANS_GNLS_AMT = src.UNRL_TRANS_GNLS_AMT,
    UNRL_TOT_GNLS_AMT = src.UNRL_TOT_GNLS_AMT,
    CNTRY_DCDE = src.CNTRY_DCDE,
    SHR_HLD = src.SHR_HLD,
    EXCH_RT_AMT = src.EXCH_RT_AMT,
    ANN_EST_INC_AMT = src.ANN_EST_INC_AMT,
    ORIG_FACE_AMT = src.ORIG_FACE_AMT,
    ROR_COST_AMT = src.ROR_COST_AMT,
    ROR_MKT_AMT = src.ROR_MKT_AMT,
    MV_TOT_FLAG = src.MV_TOT_FLAG,  
    UPD_BY = :v_upd_by,
    UPD_TM = current_timestamp(),
    FINSRL_TYP = src.FINSRL_TYP,
    MV_OVRD_FLG = src.MV_OVRD_FLG,
    VERIF_IND_FLAG = src.VERIF_IND_FLAG,
    ACTV_TYPE_INDC = src.ACTV_TYPE_INDC,
    PRC_DT = src.PRC_DT,
    SRC_UPD_TS = src.SRC_UPD_TS,
      deposit_id =   src.deposit_id,
     cur_ldgr_bal_amt=   src.cur_ldgr_bal_amt,
        cur_avail_bal_amt = src.cur_avail_bal_amt,
        close_ldgr_bal_amt = src.close_ldgr_bal_amt,
        cur_rt_amt =src.cur_rt_amt,
        DPS_apy_rt_amt =src.apy_rt_amt ,
        DPS_apy_rt_lst_per_amt = src.apy_rt_lst_per_amt ,
        int_pd_ytd_amt =src.int_pd_ytd_amt ,
        txw_ytd_amt =  src.txw_ytd_amt,
        AVAIL_CR_AMT =src.AVAIL_CR_AMT ,
        CR_LIM_AMT = src.CR_LIM_AMT,
        COMMT_EXP_DATE = src.COMMT_EXP_DATE,
        TOT_PMT_DUE_AMT = src.TOT_PMT_DUE_AMT,
        LN_APR_RT_AMT = src.APR_RT_AMT,
        ESCROW_AMT =  src.ESCROW_AMT,
        INT_ACCR_AMT = src.INT_ACCR_AMT,
        PMT_DUE_AMOUNT =src.PMT_DUE_AMOUNT,
        PAYOFF_AMT = src.PAYOFF_AMT,
        PMT_DUE_DATE =src.PMT_DUE_DATE ,
        LN_MATUR_DATE = src.MATUR_DATE,
        ORIG_INSTL_LOAN_AMT =  src.ORIG_INSTL_LOAN_AMT,
        PRIN_AMT = src.PRIN_AMT,
        INT_AMT =  src.INT_AMT,
        PMI_AMT =src.PMI_AMT,
        REPRICE_DATE = src.REPRICE_DATE,
        NOT_PD_AMT = src.NOT_PD_AMT,
        position_sk = src.position_sk,
	    curr_dcde = src.curr_dcde

    when not matched then
insert
    (
        AC_SK,
        AC_ID,
		CUST_SK,
        SPNSR_CODE,
        calendar_date,        
        INSTR_ID,
        VALN_AS_OF_DATE,
        VALN_RUN_TIME,
        VALN_FREQ_DCDE,
        LDGR_ID,
        CASH_DCDE,
        DATA_SRC_ID,
        ADJ_BAS_BSE_AMT,
        ADJ_BAS_LCL_AMT,
        MV_BSE_AMT,
        MV_LCL_AMT,
        MKT_PRC_LCL_AMT,
        EXPS_PYBL_BSE_AMT,
        EXPS_PYBL_LCL_AMT,
        INC_RCVBL_BSE_AMT,
        INC_RCVBL_LCL_AMT,
        UNRL_MV_GNLS_AMT,
        UNRL_TRANS_GNLS_AMT,
        UNRL_TOT_GNLS_AMT,
        CNTRY_DCDE,
        CURR_DCDE,
        SHR_HLD,
        EXCH_RT_AMT,
        AST_ISS_TYPE,
        ANN_EST_INC_AMT,
        ORIG_FACE_AMT,
        ROR_COST_AMT,
        ROR_MKT_AMT,
        MV_TOT_FLAG,
        GL_CHAR_AC_ID,
        GL_AC_SEQ_NBR,
        CREAT_BY,
        CREAT_TM,
        UPD_BY,
        UPD_TM,
        FINSRL_TYP,
        MV_OVRD_FLG,
        VERIF_IND_FLAG,
        ACTV_TYPE_INDC,
        PRC_DT,
        SRC_UPD_TS,
        deposit_id,
        cur_ldgr_bal_amt,
        cur_avail_bal_amt,
        close_ldgr_bal_amt,
        cur_rt_amt,
        dps_apy_rt_amt,
        dps_apy_rt_lst_per_amt,
        int_pd_ytd_amt,
        txw_ytd_amt,
        AVAIL_CR_AMT,
        CR_LIM_AMT,
        COMMT_EXP_DATE,
        TOT_PMT_DUE_AMT,
        LN_APR_RT_AMT,
        ESCROW_AMT,
        INT_ACCR_AMT,
        PMT_DUE_AMOUNT,
        PAYOFF_AMT,
        PMT_DUE_DATE,
        LN_MATUR_DATE,
        ORIG_INSTL_LOAN_AMT,
        PRIN_AMT,
        INT_AMT,
        PMI_AMT,
        REPRICE_DATE,
        NOT_PD_AMT,
        position_sk
	   ,LOAN_NUM_ID
       ,COMMT_NUM_ID
       ,LIAB_AMT
    )
values
    (
        src.AC_SK,
        src.ac_id,
		src.CUST_SK,
        src.spnsr_code,
        src.calendar_date, 
        src.INSTR_ID,
        src.VALN_AS_OF_DATE,
        src.VALN_RUN_TIME,
        src.VALN_FREQ_DCDE,
        src.LDGR_ID,
        src.CASH_DCDE,
        src.DATA_SRC_ID,
        src.ADJ_BAS_BSE_AMT,
        src.ADJ_BAS_LCL_AMT,
        src.MV_BSE_AMT,
        src.MV_LCL_AMT,
        src.MKT_PRC_LCL_AMT,
        src.EXPS_PYBL_BSE_AMT,
        src.EXPS_PYBL_LCL_AMT,
        src.INC_RCVBL_BSE_AMT,
        src.INC_RCVBL_LCL_AMT,
        src.UNRL_MV_GNLS_AMT,
        src.UNRL_TRANS_GNLS_AMT,
        src.UNRL_TOT_GNLS_AMT,
        src.CNTRY_DCDE,
        src.CURR_DCDE,
        src.SHR_HLD,
        src.EXCH_RT_AMT,
        src.AST_ISS_TYPE,
        src.ANN_EST_INC_AMT,
        src.ORIG_FACE_AMT,
        src.ROR_COST_AMT,
        src.ROR_MKT_AMT,
        src.MV_TOT_FLAG,
        src.GL_CHAR_AC_ID,
        src.GL_AC_SEQ_NBR,
        :v_upd_by,
        current_timestamp(),
        :v_upd_by,
        current_timestamp(),
        src.FINSRL_TYP,
        src.MV_OVRD_FLG,
        src.VERIF_IND_FLAG,
        src.ACTV_TYPE_INDC,
        src.PRC_DT,
        src.SRC_UPD_TS,
        src.deposit_id,
        src.cur_ldgr_bal_amt,
        src.cur_avail_bal_amt,
        src.close_ldgr_bal_amt,
        src.cur_rt_amt,
        src.apy_rt_amt,
        src.apy_rt_lst_per_amt,
        src.int_pd_ytd_amt,
        src.txw_ytd_amt,
        src.AVAIL_CR_AMT,
        src.CR_LIM_AMT,
        src.COMMT_EXP_DATE,
        src.TOT_PMT_DUE_AMT,
        src.APR_RT_AMT,
        src.ESCROW_AMT,
        src.INT_ACCR_AMT,
        src.PMT_DUE_AMOUNT,
        src.PAYOFF_AMT,
        src.PMT_DUE_DATE,
        src.MATUR_DATE,
        src.ORIG_INSTL_LOAN_AMT,
        src.PRIN_AMT,
        src.INT_AMT,
        src.PMI_AMT,
        src.REPRICE_DATE,
        src.NOT_PD_AMT,
        src.position_sk
		,src.LOAN_NUM_ID
        ,src.COMMT_NUM_ID
        ,src.LIAB_AMT
    );

 v_row_cnt :=SQLROWCOUNT;     
 -- insert Aduit log 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,		
        :v_process_type2||''- Loaded into Final table WPA_AC_POSITION'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;
    
       v_loc :=6;
v_row_cnt :=0;
v_start_time :=current_timestamp();
 
  DELETE  FROM PROD_wpa_holdings_db.core.WPA_AC_POSITION P
WHERE NOT EXISTS  ( SELECT ''X'' FROM PROD_wpa_holdings_db.core.WPA_AC_POSN_SUM_STRM_TEMP S WHERE S.CALENDAR_DATE = P.CALENDAR_DATE  
and S.CUST_SK=P.CUST_SK  and S.AC_SK = P.AC_SK  and S.VALN_AS_OF_DATE = P.VALN_AS_OF_DATE and (S.VALN_RUN_TIME) = (P.VALN_RUN_TIME)  ) 
AND (AC_SK,VALN_AS_OF_DATE) IN
(SELECT AC_SK,VALN_AS_OF_DATE FROM PROD_wpa_holdings_db.core.WPA_AC_POSN_SUM_STRM_TEMP) ;

 v_row_cnt :=SQLROWCOUNT;  

    INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,	
        :v_process_type2||''- Deleted unmapped records from wpa_ac_position'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_start_time ,
		 0 ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;
    
IF (:v_tran_pos_cnt > 0 ) THEN 

    UPDATE PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL 
    SET strm_status = ''COMPLETED''
    WHERE data_src_id IN (6,7,12,987)
    AND  strm_status = ''INIT'';

     UPDATE  PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS
     SET  PE_DATA_LOAD_FINISHED=''COMPLETED'' ,
     Batch_end_ts = current_timestamp()
     WHERE PE_DATA_LOAD_FINISHED=''INPROCESS'' 
     AND DATA_SRC_ID IN (6,7,12,987)
     AND LOAD_TYPE  = ''BATCH''
     AND DOMAIN_NAME = ''HOLDINGS''; 

END IF;

v_row_cnt :=0;

    INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,	
        :v_process_type2||''- Process Ends'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_start_time ,
		 0 ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

UPDATE PROD_WPA_transaction_db.core.wpa_daily_strm_realtm_load_dtl
SET strm_status = ''COMPLETED'',
upd_by = :v_obj_name,
upd_tm = CURRENT_TIMESTAMP
WHERE daily_strm_realtm_load_dtl_id = :v_daily_strm_realtm_load_dtl_id ; 

		
	RETURN ''Success'';

EXCEPTION
  WHEN OTHER THEN
      LET errline := SQLCODE || '': '' || SQLERRM;
UPDATE PROD_WPA_transaction_db.core.wpa_daily_strm_realtm_load_dtl
SET strm_status = ''ERROR'',
upd_by = :v_obj_name,
upd_tm = CURRENT_TIMESTAMP
WHERE daily_strm_realtm_load_dtl_id = :v_daily_strm_realtm_load_dtl_id ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,    
ERROR_TIMESTAMP,
ERROR_MSG,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,		
        ''Error'',
        :v_loc,
        :v_row_cnt ,
current_timestamp(),
	:errline,	
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

END ;
';


PROC_DDL
CREATE OR REPLACE PROCEDURE "WPA_AC_ALS_POSN_LOAD"()
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
DECLARE 
	
	V_START_DATE DATE;
	V_END_DATE DATE;
	v_obj_name VARCHAR :=''WPA_AC_ALS_POSN_LOAD'';
	v_domain_name VARCHAR :=''HOLDINGS'';
	V_STRM_NAME VARCHAR :=''WPA_CUST_AC_ALIAS_STRM'';
	V_PROCESS_TYPE VARCHAR :=''WPA_ACCOUNT_ENRL'';
	v_upd_by VARCHAR :=''ACCOUNT_ENRL'';
	v_session_id VARCHAR := CURRENT_SESSION();
	v_loc NUMBER := 0;
	v_start_time timestamp;
	v_end_time timestamp;
	v_exec_tm_sec NUMBER := 0;
	v_row_cnt NUMBER;
	v_daily_strm_realtm_load_dtl_id NUMBER;
	v_is_running BOOLEAN := NULL;
	v_resultset RESULTSET;
    V_AC_SUM_CHECK_CNT NUMBER;
    V_POSN_CNT NUMBER;
	
BEGIN

	
	v_loc := 1;
	v_start_time := current_timestamp();
	v_row_cnt := 0;
	
	CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP AS
	SELECT
		DISTINCT AC_SK,
		CUST_SK,
		data_src_id,
		spnsr_code,
		ac_id
	FROM
		PROD_WPA_HOLDINGS_DB.CORE.WPA_NEW_ACCOUNT_ENROLLMENT_BATCH_VW AC
    UNION 
    SELECT
		DISTINCT AC_SK,
		CUST_SK,
		data_src_id,
		spnsr_code,
		ac_id
	FROM
		PROD_ANALYTICS_DB.WCA.WCA_TRAN_AC_SUM_MISSING_TRANSACTION_HIST_VW MAC;
	;
		 
	-- insert Aduit log
	SELECT
		COUNT(*) INTO :v_row_cnt
	FROM
		PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP;
    
    select count(*) INTO :V_AC_SUM_CHECK_CNT 
    FROM 
        PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM 
        WHERE AC_SK in
 (SELECT AC_SK FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP); 
		
	IF ( :v_row_cnt > 0  AND :V_AC_SUM_CHECK_CNT > 0) THEN
	
	INSERT INTO   PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_STREAM_DATA_HIST(
        PROC_NAME,
        STREAM_ACTION,
        AC_SK,
        DATA_SRC_ID,
        SPNSR_CODE
    )
	select
		''WPA_AC_ALS_POSN_LOAD'',
		''INSERT'',
		AC_SK,
		DATA_SRC_ID,
		SPNSR_CODE
	from
		PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP;
		
	INSERT INTO PROD_WPA_transaction_db.core.wpa_daily_strm_realtm_load_dtl (
			domain_name,
			strm_name,
			strm_data,
			process_type,
			strm_status
		)
	SELECT
		:v_domain_name,
	   ''WPA_CUST_AC_ALIAS_STRM'',
		NULL,
		:v_obj_name ||''-''||''Process'',
	   ''INPROCESS''
	FROM
		DUAL;
		
	SELECT
		dtl1.daily_strm_realtm_load_dtl_id,
		dtl1.strm_name,
		dtl1.process_type 
		INTO 
		:v_daily_strm_realtm_load_dtl_id,
		:v_strm_name,
		:v_process_type
	FROM
		PROD_WPA_transaction_db.core.wpa_daily_strm_realtm_load_dtl dtl1
	WHERE
		dtl1.strm_status =''INPROCESS''
		AND strm_name IN (''WPA_CUST_AC_ALIAS_STRM'')
		AND domain_name = :v_domain_name
		AND SID = :v_session_id QUALIFY ROW_NUMBER() OVER(
			PARTITION BY dtl1.strm_name,
			dtl1.strm_status
			ORDER BY
				dtl1.creat_tm
		) = 1;

	
	SELECT
	current_timestamp,
	DATEDIFF(''SECOND'', :v_start_time, current_timestamp) 
	INTO 
	:V_END_TIME,
	:v_exec_tm_sec;
	
	INSERT INTO
		PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG (
			SESSION_ID,
			PROCESS_TYPE,
			PROC_NAME,
			INPUT_DTL,
			PROCESS_STG,
			LOC_ID,
			REC_CNT,
			PROCESS_START_TM,
			PROCESS_END_TM,
			PROC_EXEC_TM_SEC,
			CREAT_BY,
			UPD_BY
		)
	VALUES
		(
			:v_session_id,
			:v_process_type,
			:v_obj_name,
			NULL,
			:v_upd_by ||''- Account mapping data pull and call Proc to process posn'',
			:v_loc,
			:v_row_cnt,
			:v_start_time,
			:v_end_time,
			:v_exec_tm_sec,
			:v_obj_name,
			:v_obj_name
		);
		
		v_resultset := (
			select
			start_date,
			CASE
				when end_date = current_date() then end_date
				else end_date -1
			END AS end_date
		from
			(
				SELECT
					-1 * (seq4()) as cnt,
					dateadd(''Year'', cnt, current_date()) end_date,
					dateadd(''Year'', -1, end_date) start_date
				FROM
					TABLE(GENERATOR(ROWCOUNT => 3))
				order by
					1 asc
			)
		);	
	
	FOR v_record IN v_resultset DO 

		V_START_DATE := v_record.start_date;
		V_END_DATE := v_record.end_date;
                
                SELECT COUNT(*) INTO :V_POSN_CNT FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP ac
                INNER JOIN  PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM strm    
                ON strm.ac_Sk = ac.ac_Sk 
                WHERE  strm.valn_as_of_date BETWEEN :V_START_DATE::date AND :V_END_DATE::date  ; 
		
	 IF (:V_POSN_CNT > 0) THEN
			
		call PROD_WPA_HOLDINGS_DB.CORE.WPA_LOAD_AC_POSITION_ONETIME_PROC(
			   ''ACCOUNT_ENRL'',
				:V_START_DATE,
				:V_END_DATE,
				NULL,
				NULL,
				NULL
			);
         END IF;
	 
	END FOR;
	
	UPDATE
		PROD_WPA_transaction_db.core.wpa_daily_strm_realtm_load_dtl
	SET
		strm_status =''COMPLETED'',
		upd_by = :v_obj_name,
		upd_tm = CURRENT_TIMESTAMP
	WHERE
		daily_strm_realtm_load_dtl_id = :v_daily_strm_realtm_load_dtl_id;	
		
	RETURN ''Success'';
  ELSE 
   RETURN ''No data processed'';
 END IF;
	
EXCEPTION
    WHEN OTHER THEN 
	LET errline := SQLCODE ||'':''|| SQLERRM;
	UPDATE
		PROD_WPA_transaction_db.core.wpa_daily_strm_realtm_load_dtl
	SET
		strm_status =''ERROR'',
		upd_by = :v_obj_name,
		upd_tm = CURRENT_TIMESTAMP
	WHERE
		daily_strm_realtm_load_dtl_id = :v_daily_strm_realtm_load_dtl_id;
		
	INSERT INTO
		PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG (
			SESSION_ID,
			PROCESS_TYPE,
			PROC_NAME,
			INPUT_DTL,
			PROCESS_STG,
			LOC_ID,
			REC_CNT,
			ERROR_TIMESTAMP,
			ERROR_MSG,
			CREAT_BY,
			UPD_BY
		)
	VALUES
		(
			:v_session_id,
			:v_process_type,
			:v_obj_name,
			NULL,
		   ''Error'',
			:v_loc,
			:v_row_cnt,
			current_timestamp(),
			:errline,
			:v_obj_name,
			:v_obj_name
		);

END;
';



CREATE OR REPLACE PROCEDURE "WPA_LOAD_AC_POSITION_BATCH_PROC"("P_DATA_SRC_ID" NUMBER(38,0), "P_DATA_LOAD_DATE" DATE, "P_STREAM_ID" NUMBER(38,0), "P_AUD_ST_TS" TIMESTAMP_NTZ(9))
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
DECLARE 
 
     v_obj_name   VARCHAR := ''WPA_LOAD_AC_POSITION_BATCH_PROC'';
     v_strm_name VARCHAR  := ''WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM'' ;
     v_strm_pos_name VARCHAR  := ''WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION'' ;
     v_Data_src_id NUMBER;
     v_demo_flag VARCHAR;
     v_upd_by VARCHAR;
     v_process_type2  VARCHAR := ''POSN_LOAD'';
     v_process_type1  VARCHAR := ''POSN_SUM_LOAD'';
     v_session_id  VARCHAR := CURRENT_SESSION() ;
     v_loc NUMBER := 0 ; 
     v_start_time  timestamp ;
     v_end_time  timestamp;
     v_exec_tm_sec NUMBER := 0 ;
     v_row_cnt NUMBER ;
     v_dep_data_load_date DATE;
     V_HOLDING_PE_MRG_ST string;
	 
BEGIN
	
	v_demo_flag := ''N'';
        v_upd_by := v_process_type1||''_''||:P_DATA_SRC_ID;
        v_session_id :=CURRENT_SESSION();
        
        v_loc :=1;
        v_start_time :=current_timestamp();
        v_row_cnt :=0;	
	
IF (:P_DATA_SRC_ID = 5) THEN 
    SELECT NVL(MAX(VALN_AS_OF_DATE),:P_DATA_LOAD_DATE) 
    INTO :v_dep_data_load_date 
    FROM PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT
    WHERE VALN_AS_OF_DATE >= :P_DATA_LOAD_DATE;
    ELSE
       v_dep_data_load_date := :P_DATA_LOAD_DATE;
END IF;
	
	SELECT DECODE(SUBSTR(:P_DATA_SRC_ID,1,2),98,''Y'',''N'') INTO :v_demo_flag
	 FROM DUAL;

	SELECT DECODE( LENGTH(:P_DATA_SRC_ID),3,SUBSTR(:P_DATA_SRC_ID,3),:P_DATA_SRC_ID)
	INTO :v_Data_src_id  FROM DUAL ;	

	INSERT INTO  PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL (
			domain_strm_data_src_id,
			data_load_date,
			sid,
			strm_name,
			strm_data,
			strm_status,
			data_src_id,
			src_strm_id,
			creat_by,
			upd_by
		)
	SELECT
		src.domain_strm_data_src_id,
		:P_DATA_LOAD_DATE,
		:v_session_id AS sid,
		:v_strm_name AS strm_name,
		NULL AS strm_data,
		''INIT'' AS strm_status,
		:P_DATA_SRC_ID,
		:P_STREAM_ID,
		:v_obj_name AS creat_by,
		:v_obj_name AS upd_by
	FROM
		PROD_WPA_TRANSACTION_DB.CORE.WPA_DOMAIN_STRM_DATA_SRC src
	WHERE
		src.strm_name = :v_strm_name
		AND src.data_src_id = :P_DATA_SRC_ID
		AND NVL(src.src_strm_id, 0) = :P_STREAM_ID;

-- insert Aduit log 
SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type1 ,
        :v_obj_name ,
        ''Input - Data_Src_id ,stream_id,data_load_Date''||''-''||:P_DATA_SRC_ID||''-''||:P_STREAM_ID||''-''||:P_DATA_LOAD_DATE,		
        :v_process_type1||''- Load starts'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

 v_loc :=2;
v_row_cnt :=0;
v_start_time :=current_timestamp();
 
IF (:P_DATA_SRC_ID <> 98 AND :P_STREAM_ID = 0) THEN 

	CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP as
	SELECT
		DISTINCT ac.AC_SK,
		als.CUST_SK,
		ac.data_src_id,
		ac.ac_id,
		cus.spnsr_code		
	FROM
		PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac
		INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als ON ac.ac_sk = als.ac_sk
		INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus ON cus.cust_sk = als.cust_sk
		AND als.cust_sk = cus.cust_sk
		AND cus.cust_name is not null
	WHERE
		(
			(:v_demo_flag = ''Y''
			AND cus.spnsr_code like ''DEMO%'')
			OR (:v_demo_flag = ''N''
			AND cus.spnsr_code NOT like ''DEMO%'')
		)
		AND ac.DATA_SRC_ID = :v_data_src_id;
		
END IF;

IF (:P_DATA_SRC_ID <> 98 AND :P_STREAM_ID <> 0) THEN 
CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP as
SELECT
    DISTINCT ac.AC_SK,
    als.CUST_SK,
    ac.data_src_id,    
   ac.ac_id,
   cus.spnsr_code
FROM
    PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac
    INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als ON ac.ac_sk = als.ac_sk
    INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus ON cus.cust_sk = als.cust_sk
    AND als.cust_sk = cus.cust_sk
    AND cus.cust_name is not null
    INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_STREAM_AC_LOAD strm ON strm.ac_sk = ac.ac_Sk    
    AND  :P_STREAM_ID = ( CASE WHEN strm.src_stream_id = 203 THEN 204 
			       WHEN strm.src_stream_id = 205 THEN 206 
			       ELSE strm.src_stream_id 
			   END )
    AND strm.stream_load_date = :P_DATA_LOAD_DATE::DATE
WHERE
    (
        (:v_demo_flag = ''Y''
        AND cus.spnsr_code like ''DEMO%'')
        OR (:v_demo_flag = ''N''
        AND cus.spnsr_code NOT like ''DEMO%'')
    )
    AND ac.DATA_SRC_ID = :v_data_src_id;
	
END IF;

IF (:P_DATA_SRC_ID = 98) THEN 

CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP as
SELECT
    DISTINCT ac.AC_SK,
    als.CUST_SK,
    ac.data_src_id,
   ac.ac_id,
  cus.spnsr_code
FROM
    PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac
    INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als ON ac.ac_sk = als.ac_sk
    INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus ON cus.cust_sk = als.cust_sk
    AND als.cust_sk = cus.cust_sk
    AND cus.cust_name is not null
WHERE
    (
       ( :v_demo_flag = ''Y''
        AND cus.spnsr_code like ''DEMO%'')
        OR (:v_demo_flag = ''N''
        AND cus.spnsr_code NOT like ''DEMO % '')
    ) ; 
	
END IF;


-- insert Aduit log 
SELECT COUNT(*) 
INTO :v_row_cnt
FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP ; 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type1 ,
        :v_obj_name ,
        NULL,		
        :v_process_type1||''- Loaded ACCOUNTs into TEMP TABLE'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

 v_loc :=3;
v_row_cnt :=0;
v_start_time :=current_timestamp();

CREATE OR REPLACE TEMPORARY  TABLE  PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_STG as
	 SELECT
		DISTINCT strm.AC_SK,
		ac.CUST_SK,
		ac.data_src_id,
		ac.ac_id,
		ac.spnsr_code,  
		strm.VALN_AS_OF_DATE,
		VALN_RUN_TIME,
		VALN_FREQ_DCDE,
		VALN_APPR_FLAG,
                strm.upd_tm
	FROM
		PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM strm
		INNER JOIN PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP ac
                ON ac.ac_Sk = strm.ac_Sk		
	WHERE
		strm.upd_tm >=:P_DATA_LOAD_DATE ; 

-- Fix position missing fix
-- Insert rows for (ac_sk, valn_as_of_date) present in NPF_POSITION (updated on/after :P_DATA_LOAD_DATE)
-- that were not picked up by the first WPA_AC_POSN_STG load because NPF_AC_POSN_SUM.upd_tm did not refresh.
INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_STG
WITH pos_data AS (
    SELECT DISTINCT pos.AC_SK, pos.VALN_AS_OF_DATE
    FROM PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION pos
    INNER JOIN PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP ac
        ON ac.ac_sk = pos.ac_sk
    WHERE pos.upd_tm >= :P_DATA_LOAD_DATE
      AND NOT EXISTS (
              SELECT 1
              FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_STG stg
              WHERE stg.AC_SK           = pos.AC_SK
                AND stg.VALN_AS_OF_DATE = pos.VALN_AS_OF_DATE
          )
)
SELECT DISTINCT
    strm.AC_SK,
    ac.CUST_SK,
    ac.data_src_id,
    ac.ac_id,
    ac.spnsr_code,
    strm.VALN_AS_OF_DATE,
    strm.VALN_RUN_TIME,
    strm.VALN_FREQ_DCDE,
    strm.VALN_APPR_FLAG,
    strm.upd_tm AS upd_tm
FROM pos_data pd 
INNER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM strm
    ON  strm.ac_sk           = pd.ac_sk
    AND strm.valn_as_of_date = pd.valn_as_of_date
INNER JOIN PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP ac
    ON ac.ac_sk = strm.ac_sk
;

 
CREATE OR REPLACE TEMPORARY  TABLE  PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_TEMP as
	SELECT  AC_SK,
		CUST_SK,
		data_src_id,
		ac_id,
		spnsr_code,
		calendar_date,    
		VALN_AS_OF_DATE,
		VALN_RUN_TIME,
		VALN_FREQ_DCDE,
		VALN_APPR_FLAG,
                upd_tm
         FROM  (
	SELECT
		DISTINCT strm.AC_SK,
		ac.CUST_SK,
		ac.data_src_id,
		ac.ac_id,
		ac.spnsr_code,
		NPF_CALENDAR_DATE calendar_date,    
		strm.VALN_AS_OF_DATE,
		strm.VALN_RUN_TIME,
		strm.VALN_FREQ_DCDE,
		strm.VALN_APPR_FLAG,
                strm.upd_tm
	FROM
		PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_STG ac
		INNER JOIN PROD_WPA_TRANSACTION_DB.CORE.wpa_calendar_load cal 
		ON  ac.data_src_id  in (5, 10)  
		AND  ac.VALN_AS_OF_DATE  BETWEEN  cal.BNK_OPEN_DATE AND NPF_CALENDAR_DATE
		INNER JOIN  PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM strm
                ON ac.ac_Sk = strm.ac_Sk
		AND  strm.VALN_AS_OF_DATE  BETWEEN  cal.BNK_OPEN_DATE AND NPF_CALENDAR_DATE
	  QUALIFY 
		 row_number() OVER(PARTITION BY ac.cust_sk ,strm.ac_sk, cal.NPF_CALENDAR_DATE ORDER BY ac.cust_Sk,strm.ac_Sk,strm.valn_as_of_Date desc, strm.valn_freq_dcde DESC, strm.valn_appr_flag DESC, strm.valn_run_time DESC ) = 1
	UNION ALL
    SELECT
		DISTINCT strm.AC_SK,
		ac.CUST_SK,
		ac.data_src_id,
		ac.ac_id,
		ac.spnsr_code,
		NPF_CALENDAR_DATE calendar_date,    
		strm.VALN_AS_OF_DATE,
		strm.VALN_RUN_TIME,
		strm.VALN_FREQ_DCDE,
		strm.VALN_APPR_FLAG,
                strm.upd_tm
	FROM
		PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_STG ac
		INNER JOIN PROD_WPA_TRANSACTION_DB.CORE.wpa_calendar_load cal 
		ON  ac.data_src_id not in (5, 10)  
		AND  ac.VALN_AS_OF_DATE  BETWEEN  cal.market_open_date AND NPF_CALENDAR_DATE
		INNER JOIN  PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM strm
                ON ac.ac_Sk = strm.ac_Sk
                AND strm.VALN_AS_OF_DATE BETWEEN  cal.BNK_OPEN_DATE AND NPF_CALENDAR_DATE		
	  QUALIFY 
		 row_number() OVER(PARTITION BY ac.cust_Sk ,strm.ac_sk, cal.NPF_CALENDAR_DATE ORDER BY ac.cust_sk,strm.ac_Sk,strm.valn_as_of_Date desc,strm.valn_freq_dcde DESC, strm.valn_appr_flag DESC, strm.valn_run_time DESC ) = 1
	  )  ORDER BY VALN_AS_OF_DATE desc	 
		 ;
-- Delete Holiday prepopulated records
DELETE FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_TEMP  
 WHERE  calendar_date >  :P_DATA_LOAD_DATE
 AND calendar_date IN (
                       SELECT NPF_CALENDAR_DATE 
                       FROM PROD_WPA_COMMON_UTIL_DB.CORE.npf_calendar
                       WHERE NPF_CALENDAR_DATE BETWEEN :P_DATA_LOAD_DATE 
                       AND DATEADD(''DAY'',7,:P_DATA_LOAD_DATE) 
                       AND DAYNAME(NPF_CALENDAR_DATE) NOT IN (''Sat'',''Sun'')
                       AND (IS_BANK_OPEN =''N'' OR IS_MARKET_OPEN=''N'') 
                       );

-- insert Aduit log 
SELECT COUNT(*) 
INTO :v_row_cnt
FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_TEMP ; 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type1 ,
        :v_obj_name ,
        NULL,		
        :v_process_type1||''- Loaded POSN_SUM into TEMP TABLE'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

 v_loc :=4;
v_row_cnt :=0;
v_start_time :=current_timestamp();
	  
  merge into PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL target using (
    select
	    tmp.calendar_date calendar_date,
		tmp.CUST_SK,
        tmp.AC_SK,
		tmp.DATA_SRC_ID,
		tmp.ac_id,
		tmp.spnsr_code,
		tmp.VALN_AS_OF_DATE,
        tmp.VALN_RUN_TIME,
        tmp.VALN_FREQ_DCDE,
		tmp.VALN_APPR_FLAG 
    from
        PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_TEMP tmp        
	ORDER BY calendar_date,valn_as_of_Date,cust_sk,ac_Sk 
) src on target.ac_sk = src.ac_sk
AND target.cust_sk = src.cust_sk
AND target.calendar_date = src.calendar_date
AND target.data_SRC_ID = src.data_SRC_ID

when matched then
update
set
  VALN_AS_OF_DATE = src.VALN_AS_OF_DATE,
	VALN_RUN_TIME = src.VALN_RUN_TIME,
	VALN_FREQ_DCDE  = src.VALN_FREQ_DCDE,
	VALN_APPR_FLAG  = src.VALN_APPR_FLAG,
	UPD_TM = current_timestamp(),
	UPD_BY = :v_upd_by
 
    when not matched then
insert
    (
			   
		CALENDAR_DATE,
		CUST_SK,
		AC_SK,
		DATA_SRC_ID,
		ac_id,
		spnsr_code,
		VALN_AS_OF_DATE,
		VALN_RUN_TIME,
		VALN_FREQ_DCDE,
		VALN_APPR_FLAG,
        CREAT_BY,
		CREAT_TM,
        UPD_BY,
		UPD_TM		
    )
values
    (
 		src.CALENDAR_DATE,
		src.CUST_SK,
		src.AC_SK,
		src.DATA_SRC_ID,
		src.ac_id,
		src.spnsr_code,
		src.VALN_AS_OF_DATE,
		src.VALN_RUN_TIME,
		src.VALN_FREQ_DCDE,
		src.VALN_APPR_FLAG,
        :v_upd_by,
        current_timestamp(),
        :v_upd_by,
        current_timestamp()
 
    );
     v_row_cnt :=SQLROWCOUNT;
-- insert Aduit log 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type1 ,
        :v_obj_name ,
        NULL,		
        :v_process_type1||''- Loaded into Final table WPA_AC_POSN_VALN_CAL'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

  -- Transaction logic include rows for all accounts 
CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_TRAN_STG
AS
SELECT  DISTINCT AC_SK,
    CUST_SK,
    data_src_id,
    ac_id,
    spnsr_code,
    VALN_AS_OF_DATE,
    VALN_RUN_TIME,
    VALN_FREQ_DCDE,
    VALN_APPR_FLAG FROM (
  SELECT ac.AC_SK,
    ac.CUST_SK,
    ac.data_src_id,
    ac.ac_id,
    ac.spnsr_code,
    NVL(strm.VALN_AS_OF_DATE,:P_DATA_LOAD_DATE::DATE) VALN_AS_OF_DATE,
    VALN_RUN_TIME,
    VALN_FREQ_DCDE,
    VALN_APPR_FLAG
  FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP ac
  LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM strm
  ON ac.ac_Sk              = strm.ac_Sk
  AND strm.VALN_AS_OF_DATE >= :P_DATA_LOAD_DATE
  AND strm.upd_tm          >= :P_DATA_LOAD_DATE
  UNION ALL
  SELECT DISTINCT ac.AC_SK,
    ac.CUST_SK,
    ac.data_src_id,
    ac.ac_id,
    ac.spnsr_code,
    strm.VALN_AS_OF_DATE,
    VALN_RUN_TIME,
    VALN_FREQ_DCDE,
    VALN_APPR_FLAG
  FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP ac
  INNER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM strm
  ON ac.ac_Sk                = strm.ac_Sk
  WHERE strm.VALN_AS_OF_DATE < :P_DATA_LOAD_DATE
  AND strm.upd_tm            >= :P_DATA_LOAD_DATE ) ;
  

/* IT IS FOR TRAN LOGIC */
CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_temp as
	 SELECT
		DISTINCT ac.ac_sk,
		ac.cust_sk,
		ac.data_src_id,
		ac.ac_id,
		ac.spnsr_code,
		npf_calendar_date calendar_date,    
		NVL( strm.valn_as_of_date, ac.valn_as_of_date) AS valn_as_of_date,
		NVL( strm.valn_run_time , ac.valn_as_of_date) AS valn_run_time,
		strm.valn_freq_dcde,
		strm.valn_appr_flag
	FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_TRAN_STG ac
       INNER JOIN PROD_WPA_transaction_db.core.wpa_calendar_load cal
            ON  ac.valn_as_of_Date BETWEEN cal.bnk_open_date AND cal.npf_calendar_date
			      AND ac.data_src_id IN (5, 10) 
    LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.npf_ac_posn_sum strm
		    ON strm.valn_as_of_Date BETWEEN cal.bnk_open_date AND cal.npf_calendar_date
			      AND ac.ac_sk = strm.ac_sk              
	WHERE  1 = 1
	  QUALIFY 
		 row_number() OVER(PARTITION BY ac.cust_sk,ac.ac_sk, cal.npf_calendar_date ORDER BY ac.cust_Sk ,ac.ac_sk,strm.valn_as_of_Date desc,strm.valn_freq_dcde DESC, strm.valn_appr_flag DESC, strm.valn_run_time DESC ) = 1
	UNION ALL
	 SELECT
		DISTINCT ac.ac_sk,
		ac.cust_sk,
		ac.data_src_id,
		ac.ac_id,
		ac.spnsr_code,
		npf_calendar_date calendar_date,    
		NVL( strm.valn_as_of_date, cal.npf_calendar_date) AS valn_as_of_date,
		NVL( strm.valn_run_time , cal.npf_calendar_date) AS valn_run_time,
		strm.valn_freq_dcde,
		strm.valn_appr_flag
	FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_TRAN_STG ac
    INNER JOIN PROD_WPA_transaction_db.core.wpa_calendar_load cal
            ON  ac.valn_as_of_Date BETWEEN cal.market_open_date AND cal.npf_calendar_date
			      AND ac.data_src_id NOT IN (5, 10) 
    LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.npf_ac_posn_sum strm
		    ON strm.valn_as_of_Date BETWEEN cal.market_open_date AND cal.npf_calendar_date
			      AND ac.ac_sk = strm.ac_sk  
	WHERE  1 = 1
	  QUALIFY 
		 row_number() OVER(PARTITION BY ac.cust_Sk ,ac.ac_sk, cal.npf_calendar_date ORDER BY ac.cust_sk,ac.ac_sk,strm.valn_as_of_Date desc, strm.valn_freq_dcde DESC, strm.valn_appr_flag DESC, strm.valn_run_time DESC ) = 1;

-- Delete Holiday prepopulated records
DELETE FROM PROD_WPA_HOLDINGS_DB.CORE.wpa_tran_ac_posn_valn_temp  
 WHERE  calendar_date > :P_DATA_LOAD_DATE
 AND calendar_date IN (
                       SELECT NPF_CALENDAR_DATE 
                       FROM PROD_WPA_COMMON_UTIL_DB.CORE.npf_calendar
                       WHERE NPF_CALENDAR_DATE BETWEEN :P_DATA_LOAD_DATE 
                       AND LAST_DAY(:P_DATA_LOAD_DATE) 
                       AND DAYNAME(NPF_CALENDAR_DATE) NOT IN (''Sat'',''Sun'')
                       AND (IS_BANK_OPEN =''N'' OR IS_MARKET_OPEN=''N'') 
                       );
		       
 v_loc :=5;
v_row_cnt :=0;
v_start_time :=current_timestamp();


/* IT IS FOR TRAN LOGIC */
  merge into PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_cal target using (
    select
	    tmp.calendar_date calendar_date,
		tmp.cust_sk,
        tmp.ac_sk,
		tmp.data_src_id,
		tmp.ac_id,
		tmp.spnsr_code,
		tmp.valn_as_of_date,
        tmp.valn_run_time,
        tmp.valn_freq_dcde,
		tmp.valn_appr_flag 
    from
        PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_temp tmp        
	ORDER BY calendar_date,valn_as_of_date,cust_sk,ac_Sk 
	) src on target.ac_sk = src.ac_sk
	AND target.cust_sk = src.cust_sk
	AND target.calendar_date = src.calendar_date
	AND target.data_src_id = src.data_src_id
WHEN MATCHED THEN
UPDATE
SET
    valn_as_of_date = src.valn_as_of_date,
	valn_run_time = src.valn_run_time,
	valn_freq_dcde  = src.valn_freq_dcde,
	valn_appr_flag  = src.valn_appr_flag,
	upd_tm = current_timestamp(),
	upd_by = :v_upd_by,
	 IS_UPD_FLG= ''Y''
WHEN NOT MATCHED THEN
INSERT
    (
		calendar_date,
		cust_sk,
		ac_sk,
		data_src_id,
		ac_id,
		spnsr_code,
		valn_as_of_date,
		valn_run_time,
		valn_freq_dcde,
		valn_appr_flag,
        creat_by,
		creat_tm,
        upd_by,
		upd_tm,
        is_upd_flg
        
		
    )
values
    (
 		src.calendar_date,
		src.cust_sk,
		src.ac_sk,
		src.data_src_id,
		src.ac_id,
		src.spnsr_code,
		src.valn_as_of_date,
		src.valn_run_time,
		src.valn_freq_dcde,
		src.valn_appr_flag,
        :v_upd_by,
        current_timestamp(),
        :v_upd_by,
        current_timestamp(),
		''N''
    );

update
		PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL
	set
		strm_status = ''COMPLETED''
	where
		DAILY_DATA_LOAD_DTL_ID =(
			select
				max(DAILY_DATA_LOAD_DTL_ID)
			from
				PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL
			where
				sid = :v_session_id
				and creat_by = :v_obj_name
				and strm_name = :v_strm_name
				and data_load_date = :P_DATA_LOAD_DATE
                and data_src_id = :P_DATA_SRC_ID
				and src_strm_id=  :P_STREAM_ID
		);

-- insert Aduit log 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type1 ,
        :v_obj_name ,
        NULL,		
        :v_process_type1||''- Load Ends'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

 v_loc :=6;
v_row_cnt :=0;
v_start_time :=current_timestamp();

INSERT INTO  PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL (
			domain_strm_data_src_id,
			data_load_date,
			sid,
			strm_name,
			strm_data,
			strm_status,
			data_src_id,
			src_strm_id,
			creat_by,
			upd_by
		)
	SELECT
		src.domain_strm_data_src_id,
		:P_DATA_LOAD_DATE,
		:v_session_id AS sid,
		:v_strm_pos_name AS strm_name,
		NULL AS strm_data,
		''INIT'' AS strm_status,
		:P_DATA_SRC_ID,
		:P_STREAM_ID,
		:v_obj_name AS creat_by,
		:v_obj_name AS upd_by
	FROM
		PROD_WPA_TRANSACTION_DB.CORE.WPA_DOMAIN_STRM_DATA_SRC src
	WHERE
		src.strm_name = :v_strm_pos_name
		AND src.data_src_id = :P_DATA_SRC_ID
		AND NVL(src.src_strm_id, 0) = :P_STREAM_ID;

  
-- insert Aduit log 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,		
        :v_process_type2||''- Load Starts'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;


v_loc :=7;
v_row_cnt :=0;
v_start_time :=current_timestamp();

----- Below query we build dynamic process in the Function to handle the multiple lookups 

-- merge into PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION target using (
--     select
--         pos.AC_SK,
-- 		tmp.CUST_SK,
-- 		tmp.spnsr_code,
-- 		tmp.ac_id,
--         tmp.calendar_date calendar_date,
--         pos.INSTR_ID,
--         pos.VALN_AS_OF_DATE,
--         pos.VALN_RUN_TIME,
--         pos.VALN_FREQ_DCDE,
--         pos.LDGR_ID,
--         pos.CASH_DCDE,
--         pos.DATA_SRC_ID,
--         pos.ADJ_BAS_BSE_AMT,
--         pos.ADJ_BAS_LCL_AMT,
--         pos.MV_BSE_AMT,
--         pos.MV_LCL_AMT,
--         pos.MKT_PRC_LCL_AMT,
--         pos.EXPS_PYBL_BSE_AMT,
--         pos.EXPS_PYBL_LCL_AMT,
--         pos.INC_RCVBL_BSE_AMT,
--         pos.INC_RCVBL_LCL_AMT,
--         pos.UNRL_MV_GNLS_AMT,
--         pos.UNRL_TRANS_GNLS_AMT,
--         pos.UNRL_TOT_GNLS_AMT,
--         pos.CNTRY_DCDE,
--         pos.CURR_DCDE,
--         pos.SHR_HLD,
--         pos.EXCH_RT_AMT,
--         pos.AST_ISS_TYPE,
--         pos.ANN_EST_INC_AMT,
--         pos.ORIG_FACE_AMT,
--         pos.ROR_COST_AMT,
--         pos.ROR_MKT_AMT,
--         pos.MV_TOT_FLAG,
--         pos.GL_CHAR_AC_ID,
--         pos.GL_AC_SEQ_NBR,
--         pos.CREAT_BY,
--         pos.CREAT_TM,
--         pos.UPD_BY,
--         pos.UPD_TM,
--         pos.FINSRL_TYP,
--         pos.MV_OVRD_FLG,
--         pos.VERIF_IND_FLAG,
--         pos.ACTV_TYPE_INDC,
--         pos.PRC_DT,
--         pos.SRC_UPD_TS,
--         NVL(dep.deposit_id,hist.deposit_id) deposit_id,
--         NVL(dep.cur_ldgr_bal_amt,hist.cur_ldgr_bal_amt) cur_ldgr_bal_amt,
--         NVL(dep.cur_avail_bal_amt,hist.cur_avail_bal_amt) cur_avail_bal_amt,
--         NVL(dep.close_ldgr_bal_amt,hist.close_ldgr_bal_amt) close_ldgr_bal_amt,
--         NVL(dep.cur_rt_amt,hist.cur_rt_amt) cur_rt_amt,
--         NVL(dep.apy_rt_amt,hist.apy_rt_amt) apy_rt_amt,
--         NVL(dep.apy_rt_lst_per_amt,hist.apy_rt_lst_per_amt) apy_rt_lst_per_amt,
--         NVL(dep.int_pd_ytd_amt,hist.int_pd_ytd_amt) int_pd_ytd_amt,
--         NVL(dep.txw_ytd_amt,hist.txw_ytd_amt) txw_ytd_amt,
--         ln.AVAIL_CR_AMT,
--         ln.CR_LIM_AMT,
--         ln.COMMT_EXP_DATE,
--         ln.TOT_PMT_DUE_AMT,
--         ln.APR_RT_AMT,
--         ln.ESCROW_AMT,
--         ln.INT_ACCR_AMT,
--         ln.PMT_DUE_AMOUNT,
--         ln.PAYOFF_AMT,
--         ln.PMT_DUE_DATE,
--         ln.MATUR_DATE, 
--         ln.ORIG_INSTL_LOAN_AMT,
--         ln.PRIN_AMT,
--         ln.INT_AMT,
--         ln.PMI_AMT,
--         ln.REPRICE_DATE,
--         ln.NOT_PD_AMT
--     from        
--         PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_TEMP tmp
--         INNER JOIN  PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION pos
--         ON tmp.valn_as_of_Date = pos.valn_as_of_Date 		 
--         AND tmp.ac_Sk = pos.ac_Sk
--         AND tmp.valn_run_time = pos.valn_run_time
--         AND tmp.VALN_FREQ_DCDE = pos.VALN_FREQ_DCDE
--         LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT dep
--         ON pos.valn_as_of_Date = dep.valn_as_of_Date		 
--         AND pos.ac_Sk = dep.ac_Sk
--         AND (dep.deposit_id=0 OR dep.deposit_id =pos.instr_id)
--         AND pos.data_src_id = 5
--         AND pos.valn_as_of_Date =:v_dep_data_load_date
--         LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT_HIST hist
--         ON 	pos.valn_as_of_Date = hist.valn_as_of_Date	 
--         AND pos.ac_Sk = hist.ac_Sk
--         AND (hist.deposit_id=0 OR hist.deposit_id =pos.instr_id)
--         AND pos.data_src_id = 5
--         AND pos.valn_as_of_Date <:v_dep_data_load_date        
--         LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_LOAN ln
--         ON pos.valn_as_of_Date = ln.valn_as_of_Date	 
--         AND pos.ac_Sk = ln.ac_Sk	
--         AND pos.instr_id =ln.instr_id
--         AND pos.data_src_id = 10  
-- ) src on target.ac_sk = src.ac_sk
-- AND target.cust_sk = src.cust_sk
-- AND target.calendar_date = src.calendar_date
-- AND target.data_SRC_ID = src.data_SRC_ID
-- AND target.INSTR_ID = src.INSTR_ID
-- AND target.curr_dcde = src.curr_dcde
-- AND target.cash_dcde = src.cash_dcde
-- AND NVL(target.gl_char_ac_id,-1) = NVL(src.gl_char_ac_id,-1)
-- AND NVL(target.GL_AC_SEQ_NBR,-1) = NVL(src.GL_AC_SEQ_NBR,-1)
-- AND target.AST_ISS_TYPE = src.AST_ISS_TYPE 
-- AND target.LDGR_ID = src.LDGR_ID

-- when matched then
-- update
-- set
--     VALN_AS_OF_DATE = src.VALN_AS_OF_DATE,
--     VALN_RUN_TIME = src.VALN_RUN_TIME,
--     VALN_FREQ_DCDE = src.VALN_FREQ_DCDE,
--     ADJ_BAS_BSE_AMT = src.ADJ_BAS_BSE_AMT,
--     ADJ_BAS_LCL_AMT = src.ADJ_BAS_LCL_AMT,
--     MV_BSE_AMT = src.MV_BSE_AMT,
--     MV_LCL_AMT = src.MV_LCL_AMT,
--     MKT_PRC_LCL_AMT = src.MKT_PRC_LCL_AMT,
--     EXPS_PYBL_BSE_AMT = src.EXPS_PYBL_BSE_AMT,
--     EXPS_PYBL_LCL_AMT = src.EXPS_PYBL_LCL_AMT,
--     INC_RCVBL_BSE_AMT = src.INC_RCVBL_BSE_AMT,
--     INC_RCVBL_LCL_AMT = src.INC_RCVBL_LCL_AMT,
--     UNRL_MV_GNLS_AMT = src.UNRL_MV_GNLS_AMT,
--     UNRL_TRANS_GNLS_AMT = src.UNRL_TRANS_GNLS_AMT,
--     UNRL_TOT_GNLS_AMT = src.UNRL_TOT_GNLS_AMT,
--     CNTRY_DCDE = src.CNTRY_DCDE,
--     SHR_HLD = src.SHR_HLD,
--     EXCH_RT_AMT = src.EXCH_RT_AMT,
--     ANN_EST_INC_AMT = src.ANN_EST_INC_AMT,
--     ORIG_FACE_AMT = src.ORIG_FACE_AMT,
--     ROR_COST_AMT = src.ROR_COST_AMT,
--     ROR_MKT_AMT = src.ROR_MKT_AMT,
--     MV_TOT_FLAG = src.MV_TOT_FLAG,
--     UPD_BY = :v_upd_by,
--     UPD_TM = current_timestamp(),
--     FINSRL_TYP = src.FINSRL_TYP,
--     MV_OVRD_FLG = src.MV_OVRD_FLG,
--     VERIF_IND_FLAG = src.VERIF_IND_FLAG,
--     ACTV_TYPE_INDC = src.ACTV_TYPE_INDC,
--     PRC_DT = src.PRC_DT,
--     SRC_UPD_TS = src.SRC_UPD_TS,
--       deposit_id =   src.deposit_id,
--      cur_ldgr_bal_amt=   src.cur_ldgr_bal_amt,
--         cur_avail_bal_amt = src.cur_avail_bal_amt,
--         close_ldgr_bal_amt = src.close_ldgr_bal_amt,
--         cur_rt_amt =src.cur_rt_amt,
--         DPS_apy_rt_amt =src.apy_rt_amt ,
--         DPS_apy_rt_lst_per_amt = src.apy_rt_lst_per_amt ,
--         int_pd_ytd_amt =src.int_pd_ytd_amt ,
--         txw_ytd_amt =  src.txw_ytd_amt,
--         AVAIL_CR_AMT =src.AVAIL_CR_AMT ,
--         CR_LIM_AMT = src.CR_LIM_AMT,
--         COMMT_EXP_DATE = src.COMMT_EXP_DATE,
--         TOT_PMT_DUE_AMT = src.TOT_PMT_DUE_AMT,
--         LN_APR_RT_AMT = src.APR_RT_AMT,
--         ESCROW_AMT =  src.ESCROW_AMT,
--         INT_ACCR_AMT = src.INT_ACCR_AMT,
--         PMT_DUE_AMOUNT =src.PMT_DUE_AMOUNT,
--         PAYOFF_AMT = src.PAYOFF_AMT,
--         PMT_DUE_DATE =src.PMT_DUE_DATE ,
--         LN_MATUR_DATE = src.MATUR_DATE,
--         ORIG_INSTL_LOAN_AMT =  src.ORIG_INSTL_LOAN_AMT,
--         PRIN_AMT = src.PRIN_AMT,
--         INT_AMT =  src.INT_AMT,
--         PMI_AMT =src.PMI_AMT,
--         REPRICE_DATE = src.REPRICE_DATE,
--         NOT_PD_AMT = src.NOT_PD_AMT

--     when not matched then
-- insert
--     (
--         AC_SK,
-- 		CUST_SK,
--         spnsr_code,
-- 		ac_id,
--         calendar_date,        
--         INSTR_ID,
--         VALN_AS_OF_DATE,
--         VALN_RUN_TIME,
--         VALN_FREQ_DCDE,
--         LDGR_ID,
--         CASH_DCDE,
--         DATA_SRC_ID,
--         ADJ_BAS_BSE_AMT,
--         ADJ_BAS_LCL_AMT,
--         MV_BSE_AMT,
--         MV_LCL_AMT,
--         MKT_PRC_LCL_AMT,
--         EXPS_PYBL_BSE_AMT,
--         EXPS_PYBL_LCL_AMT,
--         INC_RCVBL_BSE_AMT,
--         INC_RCVBL_LCL_AMT,
--         UNRL_MV_GNLS_AMT,
--         UNRL_TRANS_GNLS_AMT,
--         UNRL_TOT_GNLS_AMT,
--         CNTRY_DCDE,
--         CURR_DCDE,
--         SHR_HLD,
--         EXCH_RT_AMT,
--         AST_ISS_TYPE,
--         ANN_EST_INC_AMT,
--         ORIG_FACE_AMT,
--         ROR_COST_AMT,
--         ROR_MKT_AMT,
--         MV_TOT_FLAG,
--         GL_CHAR_AC_ID,
--         GL_AC_SEQ_NBR,
--         CREAT_BY,
--         CREAT_TM,
--         UPD_BY,
--         UPD_TM,
--         FINSRL_TYP,
--         MV_OVRD_FLG,
--         VERIF_IND_FLAG,
--         ACTV_TYPE_INDC,
--         PRC_DT,
--         SRC_UPD_TS,
--         deposit_id,
--         cur_ldgr_bal_amt,
--         cur_avail_bal_amt,
--         close_ldgr_bal_amt,
--         cur_rt_amt,
--         dps_apy_rt_amt,
--         dps_apy_rt_lst_per_amt,
--         int_pd_ytd_amt,
--         txw_ytd_amt,
--         AVAIL_CR_AMT,
--         CR_LIM_AMT,
--         COMMT_EXP_DATE,
--         TOT_PMT_DUE_AMT,
--         LN_APR_RT_AMT,
--         ESCROW_AMT,
--         INT_ACCR_AMT,
--         PMT_DUE_AMOUNT,
--         PAYOFF_AMT,
--         PMT_DUE_DATE,
--         LN_MATUR_DATE,
--         ORIG_INSTL_LOAN_AMT,
--         PRIN_AMT,
--         INT_AMT,
--         PMI_AMT,
--         REPRICE_DATE,
--         NOT_PD_AMT
--     )
-- values
--     (
--         src.AC_SK,
-- 		src.CUST_SK,
--         src.spnsr_code,
-- 		src.ac_id,
--         src.calendar_date, 
--         src.INSTR_ID,
--         src.VALN_AS_OF_DATE,
--         src.VALN_RUN_TIME,
--         src.VALN_FREQ_DCDE,
--         src.LDGR_ID,
--         src.CASH_DCDE,
--         src.DATA_SRC_ID,
--         src.ADJ_BAS_BSE_AMT,
--         src.ADJ_BAS_LCL_AMT,
--         src.MV_BSE_AMT,
--         src.MV_LCL_AMT,
--         src.MKT_PRC_LCL_AMT,
--         src.EXPS_PYBL_BSE_AMT,
--         src.EXPS_PYBL_LCL_AMT,
--         src.INC_RCVBL_BSE_AMT,
--         src.INC_RCVBL_LCL_AMT,
--         src.UNRL_MV_GNLS_AMT,
--         src.UNRL_TRANS_GNLS_AMT,
--         src.UNRL_TOT_GNLS_AMT,
--         src.CNTRY_DCDE,
--         src.CURR_DCDE,
--         src.SHR_HLD,
--         src.EXCH_RT_AMT,
--         src.AST_ISS_TYPE,
--         src.ANN_EST_INC_AMT,
--         src.ORIG_FACE_AMT,
--         src.ROR_COST_AMT,
--         src.ROR_MKT_AMT,
--         src.MV_TOT_FLAG,
--         src.GL_CHAR_AC_ID,
--         src.GL_AC_SEQ_NBR,
--         :v_upd_by,
--         current_timestamp(),
--         :v_upd_by,
--         current_timestamp(),
--         src.FINSRL_TYP,
--         src.MV_OVRD_FLG,
--         src.VERIF_IND_FLAG,
--         src.ACTV_TYPE_INDC,
--         src.PRC_DT,
--         src.SRC_UPD_TS,
--         src.deposit_id,
--         src.cur_ldgr_bal_amt,
--         src.cur_avail_bal_amt,
--         src.close_ldgr_bal_amt,
--         src.cur_rt_amt,
--         src.apy_rt_amt,
--         src.apy_rt_lst_per_amt,
--         src.int_pd_ytd_amt,
--         src.txw_ytd_amt,
--         src.AVAIL_CR_AMT,
--         src.CR_LIM_AMT,
--         src.COMMT_EXP_DATE,
--         src.TOT_PMT_DUE_AMT,
--         src.APR_RT_AMT,
--         src.ESCROW_AMT,
--         src.INT_ACCR_AMT,
--         src.PMT_DUE_AMOUNT,
--         src.PAYOFF_AMT,
--         src.PMT_DUE_DATE,
--         src.MATUR_DATE,
--         src.ORIG_INSTL_LOAN_AMT,
--         src.PRIN_AMT,
--         src.INT_AMT,
--         src.PMI_AMT,
--         src.REPRICE_DATE,
--         src.NOT_PD_AMT
--     );
v_loc :=9;
v_row_cnt :=0;
v_start_time :=current_timestamp();

DELETE FROM PROD_wpa_holdings_db.core.WPA_AC_POSITION P
USING (
    SELECT ac.calendar_date, vw.ac_sk, vw.valn_as_of_date, vw.instr_id
    FROM PROD_wpa_holdings_db.core.WPA_AC_POSN_VALN_TEMP ac
    INNER JOIN PROD_wpa_holdings_db.core.WPA_AC_POSN_DEL_VW vw
        ON ac.ac_sk = vw.ac_sk
       AND ac.valn_as_of_date = vw.valn_as_of_date
    WHERE vw.AUD_ST_TS >= :P_DATA_LOAD_DATE
    AND vw.data_src_id = :P_DATA_SRC_ID
) d
WHERE P.ac_sk           = d.ac_sk
  AND P.valn_as_of_date = d.valn_as_of_date
  AND P.instr_id        = d.instr_id
  AND P.calendar_date   = d.calendar_date;

v_row_cnt :=SQLROWCOUNT;

-- insert Aduit log 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,		
        :v_process_type2||''- Deleted records - WPA_AC_POSITION'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;


-- Here is Dynamic merge query build for position and it executes immediate based on data sources and load dates passed to this 

V_HOLDING_PE_MRG_ST := (CALL PROD_WPA_HOLDINGS_DB.CORE.WPA_HOLDING_PE_MERGE_FN_LOGIC(:P_DATA_SRC_ID,:v_dep_data_load_date,:v_upd_by));
EXECUTE IMMEDIATE :V_HOLDING_PE_MRG_ST; 

   v_row_cnt :=SQLROWCOUNT;
-- insert Aduit log 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,		
        :v_process_type2||''- Loaded into Final table WPA_AC_POSITION'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

v_loc :=8;
v_row_cnt :=0;
v_start_time :=current_timestamp();

DELETE  FROM PROD_wpa_holdings_db.core.WPA_AC_POSITION P
WHERE NOT EXISTS  ( SELECT ''X'' FROM PROD_wpa_holdings_db.core.WPA_AC_POSN_VALN_TEMP S WHERE S.CALENDAR_DATE = P.CALENDAR_DATE  
and S.CUST_SK=P.CUST_SK  and S.AC_SK = P.AC_SK  and S.VALN_AS_OF_DATE = P.VALN_AS_OF_DATE and (S.VALN_RUN_TIME) = (P.VALN_RUN_TIME)  ) 
AND (AC_SK,VALN_AS_OF_DATE) IN
(SELECT AC_SK,VALN_AS_OF_DATE FROM PROD_wpa_holdings_db.core.WPA_AC_POSN_VALN_TEMP) ;

v_row_cnt :=SQLROWCOUNT;

-- insert Aduit log 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,		
        :v_process_type2||''- Delete unmapped records - WPA_AC_POSITION'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;


v_loc :=10;
v_row_cnt :=0;
v_start_time :=current_timestamp();

	update
		PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL
	set
		strm_status = ''COMPLETED''
	where
		DAILY_DATA_LOAD_DTL_ID =(
			select
				max(DAILY_DATA_LOAD_DTL_ID)
			from
				PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL
			where
				sid = :v_session_id
				and creat_by = :v_obj_name
				and strm_name = :v_strm_pos_name
				and data_load_date = :P_DATA_LOAD_DATE
                and data_src_id = :P_DATA_SRC_ID
				and src_strm_id=  :P_STREAM_ID
		);

 -- insert Aduit log 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,		
        :v_process_type2||''- Load Ends'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

RETURN ''Success'';		 

EXCEPTION
  WHEN OTHER THEN
    LET errline := SQLCODE || '': '' || SQLERRM;
INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,    
ERROR_TIMESTAMP,
ERROR_MSG,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_process_type2 ,
        :v_obj_name ,
        NULL,		
        ''Error'',
        :v_loc,
        :v_row_cnt ,
current_timestamp(),
	:errline,	
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

  	
	UPDATE
		PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL
	set
		strm_status = ''ERROR''
	where
		DAILY_DATA_LOAD_DTL_ID =(
			select
				max(DAILY_DATA_LOAD_DTL_ID)
			from
				PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL
			where
				sid = :v_session_id
				and creat_by = :v_obj_name
				and strm_name = :v_strm_pos_name
				and data_load_date = :P_DATA_LOAD_DATE
                and data_src_id = :P_DATA_SRC_ID
				and src_strm_id=  :P_STREAM_ID
		);

    RAISE;
END ;
';



CREATE OR REPLACE PROCEDURE "WPA_DAILY_DATA_LOAD_STAUS_PROC"("P_DATA_LOAD_DATE" DATE, "P_DATA_SRC_ID" NUMBER(38,0), "P_STREAM_ID" NUMBER(38,0))
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
DECLARE 
	v_row_count NUMBER;
	v_entry_count  NUMBER;
	v_process_type  VARCHAR := ''DAILY_DATA_LOAD_STAUS'';     
	v_session_id  VARCHAR := CURRENT_SESSION() ;
	v_domain_name VARCHAR :=''HOLDINGS'';
	v_obj_name  VARCHAR :=''WPA_DAILY_DATA_LOAD_STAUS_PROC'';
	v_loc NUMBER := 0 ;  
	 
BEGIN 

v_entry_count := NULL;
v_row_count := NULL;

		SELECT COUNT(*) AS daily_data_load_confirm_flg
		  INTO :v_row_count
		  FROM (
				SELECT src.domain_strm_data_src_id AS src_domain_strm_data_src_id,
					   dtl.domain_strm_data_src_id AS dtl_domain_strm_data_src_id
				  FROM PROD_WPA_TRANSACTION_DB.CORE.WPA_DOMAIN_STRM_DATA_SRC src
					   LEFT OUTER JOIN PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL dtl
						 ON ( dtl.strm_status = ''COMPLETED'' 
							  AND dtl.data_load_date = :P_DATA_LOAD_DATE 
							  AND src.domain_strm_data_src_id = dtl.domain_strm_data_src_id
							  AND dtl.data_src_id = :P_DATA_SRC_ID
							  AND src.data_src_id = dtl.data_src_id 
							  AND NVL(src.src_strm_id, 0) = NVL(dtl.src_strm_id, 0)
							  AND NVL(dtl.src_strm_id, 0) = NVL(:P_STREAM_ID	, 0) 				  
							  )
				 WHERE src.data_src_id = :P_DATA_SRC_ID
				   AND NVL(src.src_strm_id, 0) = NVL(:P_STREAM_ID	, 0) 
				)
		 WHERE dtl_domain_strm_data_src_id IS NULL ;	

IF ( v_row_count = 0 ) THEN

	select
		count(*) INTO :v_entry_count
	From
		PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_DATA_LOAD_STAUS
	where
		DATA_LOAD_DATE = :P_DATA_LOAD_DATE
		AND DATA_SRC_ID = :P_DATA_SRC_ID
		AND NVL(SRC_STRM_ID,0) = NVL(:P_STREAM_ID,0) 
		AND IS_LOAD_COMPLETED = TRUE;
		
		IF (:v_entry_count = 0) THEN
			INSERT INTO
				PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_DATA_LOAD_STAUS(
					DATA_LOAD_DATE,
					DATA_SRC_ID,
					SRC_STRM_ID,
					IS_LOAD_COMPLETED
				)
			VALUES(
					:P_DATA_LOAD_DATE,
					:P_DATA_SRC_ID,
					:P_STREAM_ID,
					TRUE
				);
		END IF;
END IF;

RETURN ''SUCCESS'';

EXCEPTION
  WHEN OTHER THEN
    LET errline := SQLCODE || '': '' || SQLERRM;
 
	 INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG (
			SESSION_ID,
			PROCESS_TYPE,
			PROC_NAME,
			INPUT_DTL,
			PROCESS_STG,
			LOC_ID,
			REC_CNT,
			ERROR_TIMESTAMP,
			ERROR_MSG,
			CREAT_BY,
			UPD_BY
		)
	VALUES
		(
			:v_session_id,
			:v_process_type,
			:v_obj_name,
			NULL,
			''Error'',
			:v_loc,
			:v_row_count,
			current_timestamp(),
			:errline,
			:v_obj_name,
			:v_obj_name
		);
	
	RAISE;
     
END;
';


CREATE OR REPLACE PROCEDURE "WPA_HOLDING_PE_MERGE_FN_LOGIC"("P_DATA_SRC_ID" NUMBER(38,0), "P_DEP_DATA_LOAD_DATE" DATE, "P_UPD_BY" VARCHAR)
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
DECLARE
    HOLDING_PE_MRG_ST string;

BEGIN
    --------------------Building the dynamic merge based on SRC ID for the Position batch process
 
 HOLDING_PE_MRG_ST := ''
merge into PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION target using (
    select
        pos.AC_SK,
		tmp.CUST_SK,
		tmp.spnsr_code,
		tmp.ac_id,
        tmp.calendar_date calendar_date,
        pos.INSTR_ID,
        pos.VALN_AS_OF_DATE,
        pos.VALN_RUN_TIME,
        pos.VALN_FREQ_DCDE,
        pos.LDGR_ID,
        pos.CASH_DCDE,
        pos.DATA_SRC_ID,
        pos.ADJ_BAS_BSE_AMT,
        pos.ADJ_BAS_LCL_AMT,
        pos.MV_BSE_AMT,
        pos.MV_LCL_AMT,
        pos.MKT_PRC_LCL_AMT,
        pos.EXPS_PYBL_BSE_AMT,
        pos.EXPS_PYBL_LCL_AMT,
        pos.INC_RCVBL_BSE_AMT,
        pos.INC_RCVBL_LCL_AMT,
        pos.UNRL_MV_GNLS_AMT,
        pos.UNRL_TRANS_GNLS_AMT,
        pos.UNRL_TOT_GNLS_AMT,
        pos.CNTRY_DCDE,
        pos.CURR_DCDE,
        pos.SHR_HLD,
        pos.EXCH_RT_AMT,
        pos.AST_ISS_TYPE,
        pos.ANN_EST_INC_AMT,
        pos.ORIG_FACE_AMT,
        pos.ROR_COST_AMT,
        pos.ROR_MKT_AMT,
        pos.MV_TOT_FLAG,
        pos.GL_CHAR_AC_ID,
        pos.GL_AC_SEQ_NBR,
        pos.CREAT_BY,
        pos.CREAT_TM,
        pos.UPD_BY,
        pos.UPD_TM,
        pos.FINSRL_TYP,
        pos.MV_OVRD_FLG,
        pos.VERIF_IND_FLAG,
        pos.ACTV_TYPE_INDC,
        pos.PRC_DT,
        pos.SRC_UPD_TS,pos.POSITION_SK,
        '' || CASE         WHEN ((:P_DATA_SRC_ID = 5) or (:P_DATA_SRC_ID = 98)) then  
        '' NVL(dep.deposit_id,hist.deposit_id) deposit_id
        , NVL(dep.cur_ldgr_bal_amt,hist.cur_ldgr_bal_amt) cur_ldgr_bal_amt
        , NVL(dep.cur_avail_bal_amt,hist.cur_avail_bal_amt) cur_avail_bal_amt
        , NVL(dep.close_ldgr_bal_amt,hist.close_ldgr_bal_amt) close_ldgr_bal_amt
        , NVL(dep.cur_rt_amt,hist.cur_rt_amt) cur_rt_amt
        , NVL(dep.apy_rt_amt,hist.apy_rt_amt) apy_rt_amt
        , NVL(dep.apy_rt_lst_per_amt,hist.apy_rt_lst_per_amt) apy_rt_lst_per_amt
        , NVL(dep.int_pd_ytd_amt,hist.int_pd_ytd_amt) int_pd_ytd_amt
        , NVL(dep.txw_ytd_amt,hist.txw_ytd_amt) txw_ytd_amt        
        ''         
        ELSE  
        ''NULL deposit_id
        ,NULL cur_ldgr_bal_amt
        ,NULL cur_avail_bal_amt
        ,NULL close_ldgr_bal_amt
        ,NULL cur_rt_amt
        ,NULL apy_rt_amt
        ,NULL apy_rt_lst_per_amt
        ,NULL int_pd_ytd_amt
        ,NULL txw_ytd_amt        
        '' 
        END ||''
        ,'' || CASE         WHEN ((:P_DATA_SRC_ID = 10) or (:P_DATA_SRC_ID = 98)) then  
        '' ln.AVAIL_CR_AMT
        , ln.CR_LIM_AMT
        , ln.COMMT_EXP_DATE
        , ln.TOT_PMT_DUE_AMT
        , ln.APR_RT_AMT
        , ln.ESCROW_AMT
        , ln.INT_ACCR_AMT
        , ln.PMT_DUE_AMOUNT
        , ln.PAYOFF_AMT
        , ln.PMT_DUE_DATE
        , ln.MATUR_DATE
        , ln.ORIG_INSTL_LOAN_AMT
        , ln.PRIN_AMT
        , ln.INT_AMT
        , ln.PMI_AMT
        , ln.REPRICE_DATE
        , ln.NOT_PD_AMT
		, ln.LOAN_NUM_ID
        , ln.COMMT_NUM_ID
        , ln.LIAB_AMT
        ''         
        ELSE  
        ''NULL AVAIL_CR_AMT
        ,NULL CR_LIM_AMT
        ,NULL COMMT_EXP_DATE
        ,NULL TOT_PMT_DUE_AMT
        ,NULL APR_RT_AMT
        ,NULL ESCROW_AMT
        ,NULL INT_ACCR_AMT
        ,NULL PMT_DUE_AMOUNT
        ,NULL PAYOFF_AMT 
        ,NULL PMT_DUE_DATE
        ,NULL MATUR_DATE
        ,NULL ORIG_INSTL_LOAN_AMT
        ,NULL PRIN_AMT
        ,NULL INT_AMT
        ,NULL PMI_AMT
        ,NULL REPRICE_DATE
        ,NULL NOT_PD_AMT
		, NULL LOAN_NUM_ID
        , NULL COMMT_NUM_ID
        , NULL LIAB_AMT	
        '' 
        END ||''
                
    FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_TEMP tmp
  INNER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION pos
    ON tmp.valn_as_of_Date = pos.valn_as_of_Date
    AND tmp.ac_sk = pos.ac_sk
    AND tmp.valn_run_time = pos.valn_run_time
    AND tmp.VALN_FREQ_DCDE = pos.VALN_FREQ_DCDE
    AND pos.data_src_id = tmp.data_src_id
    AND (pos.upd_tm >=''''''||:P_DEP_DATA_LOAD_DATE||'''''' or tmp.upd_tm >=''''''||:P_DEP_DATA_LOAD_DATE||'''''')
  '' ||
  CASE
    WHEN (:P_DATA_SRC_ID = 5) THEN ''
      LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT dep
        ON pos.valn_as_of_Date = dep.valn_as_of_Date
        AND pos.ac_sk = dep.ac_sk
        AND (dep.deposit_id = 0 OR dep.deposit_id = pos.instr_id)
        AND pos.DATA_SRC_ID = 5
		AND pos.valn_as_of_Date =''''''||:P_DEP_DATA_LOAD_DATE||''''''
      LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT_HIST hist
        ON pos.valn_as_of_Date = hist.valn_as_of_Date
        AND pos.ac_sk = hist.ac_sk
        AND (hist.deposit_id = 0 OR hist.deposit_id = pos.instr_id)
        AND pos.DATA_SRC_ID = 5
		AND pos.valn_as_of_Date <''''''||:P_DEP_DATA_LOAD_DATE||''''''
    ''
    WHEN (:P_DATA_SRC_ID = 10) THEN ''
      LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_LOAN ln
        ON pos.valn_as_of_Date = ln.valn_as_of_Date
        AND pos.ac_sk = ln.ac_sk
        AND pos.instr_id = ln.instr_id
        AND pos.DATA_SRC_ID = 10
    ''
    WHEN (:P_DATA_SRC_ID = 98) THEN ''
      LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT dep
        ON pos.valn_as_of_Date = dep.valn_as_of_Date
        AND pos.ac_sk = dep.ac_sk
        AND (dep.deposit_id = 0 OR dep.deposit_id = pos.instr_id)
		AND pos.DATA_SRC_ID = 5
      LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT_HIST hist
        ON pos.valn_as_of_Date = hist.valn_as_of_Date
        AND pos.ac_sk = hist.ac_sk
        AND (hist.deposit_id = 0 OR hist.deposit_id = pos.instr_id)
		AND pos.DATA_SRC_ID = 5 
      LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_LOAN ln
        ON pos.valn_as_of_Date = ln.valn_as_of_Date
        AND pos.ac_sk = ln.ac_sk
        AND pos.instr_id = ln.instr_id
		AND pos.DATA_SRC_ID = 10
    ''
    ELSE '''' -- default: only POSITION and TEMP are joined
  END ||
'') src
ON target.ac_sk = src.ac_sk
  AND target.cust_sk = src.cust_sk
  AND target.calendar_date = src.calendar_date
  AND target.data_SRC_ID = src.data_SRC_ID
  AND target.INSTR_ID = src.instr_id
 -- AND NVL(target.curr_dcde,''''NA'''') = NVL(src.curr_dcde,''''NA'''')
  AND target.cash_dcde = src.cash_dcde
  AND NVL(target.gl_char_ac_id, -1) = NVL(src.gl_char_ac_id, -1)
  AND NVL(target.GL_AC_SEQ_NBR, -1) = NVL(src.GL_AC_SEQ_NBR, -1)
  AND target.AST_ISS_TYPE = src.AST_ISS_TYPE
  AND target.LDGR_ID = src.LDGR_ID

when matched then
update
set
    VALN_AS_OF_DATE = src.VALN_AS_OF_DATE,
    VALN_RUN_TIME = src.VALN_RUN_TIME,
    VALN_FREQ_DCDE = src.VALN_FREQ_DCDE,
    ADJ_BAS_BSE_AMT = src.ADJ_BAS_BSE_AMT,
    ADJ_BAS_LCL_AMT = src.ADJ_BAS_LCL_AMT,
    MV_BSE_AMT = src.MV_BSE_AMT,
    MV_LCL_AMT = src.MV_LCL_AMT,
    MKT_PRC_LCL_AMT = src.MKT_PRC_LCL_AMT,
    EXPS_PYBL_BSE_AMT = src.EXPS_PYBL_BSE_AMT,
    EXPS_PYBL_LCL_AMT = src.EXPS_PYBL_LCL_AMT,
    INC_RCVBL_BSE_AMT = src.INC_RCVBL_BSE_AMT,
    INC_RCVBL_LCL_AMT = src.INC_RCVBL_LCL_AMT,
    UNRL_MV_GNLS_AMT = src.UNRL_MV_GNLS_AMT,
    UNRL_TRANS_GNLS_AMT = src.UNRL_TRANS_GNLS_AMT,
    UNRL_TOT_GNLS_AMT = src.UNRL_TOT_GNLS_AMT,
    CNTRY_DCDE = src.CNTRY_DCDE,
    SHR_HLD = src.SHR_HLD,
    EXCH_RT_AMT = src.EXCH_RT_AMT,
    ANN_EST_INC_AMT = src.ANN_EST_INC_AMT,
    ORIG_FACE_AMT = src.ORIG_FACE_AMT,
    ROR_COST_AMT = src.ROR_COST_AMT,
    ROR_MKT_AMT = src.ROR_MKT_AMT,
    MV_TOT_FLAG = src.MV_TOT_FLAG,
    UPD_BY = ''''''||:P_UPD_BY||'''''',
    UPD_TM = current_timestamp(),
    FINSRL_TYP = src.FINSRL_TYP,
    MV_OVRD_FLG = src.MV_OVRD_FLG,
    VERIF_IND_FLAG = src.VERIF_IND_FLAG,
    ACTV_TYPE_INDC = src.ACTV_TYPE_INDC,
    PRC_DT = src.PRC_DT,
    SRC_UPD_TS = src.SRC_UPD_TS,
      deposit_id =   src.deposit_id,
     cur_ldgr_bal_amt=   src.cur_ldgr_bal_amt,
        cur_avail_bal_amt = src.cur_avail_bal_amt,
        close_ldgr_bal_amt = src.close_ldgr_bal_amt,
        cur_rt_amt =src.cur_rt_amt,
        DPS_apy_rt_amt =src.apy_rt_amt ,
        DPS_apy_rt_lst_per_amt = src.apy_rt_lst_per_amt ,
        int_pd_ytd_amt =src.int_pd_ytd_amt ,
        txw_ytd_amt =  src.txw_ytd_amt,
        AVAIL_CR_AMT =src.AVAIL_CR_AMT ,
        CR_LIM_AMT = src.CR_LIM_AMT,
        COMMT_EXP_DATE = src.COMMT_EXP_DATE,
        TOT_PMT_DUE_AMT = src.TOT_PMT_DUE_AMT,
        LN_APR_RT_AMT = src.APR_RT_AMT,
        ESCROW_AMT =  src.ESCROW_AMT,
        INT_ACCR_AMT = src.INT_ACCR_AMT,
        PMT_DUE_AMOUNT =src.PMT_DUE_AMOUNT,
        PAYOFF_AMT = src.PAYOFF_AMT,
        PMT_DUE_DATE =src.PMT_DUE_DATE ,
        LN_MATUR_DATE = src.MATUR_DATE,
        ORIG_INSTL_LOAN_AMT =  src.ORIG_INSTL_LOAN_AMT,
        PRIN_AMT = src.PRIN_AMT,
        INT_AMT =  src.INT_AMT,
        PMI_AMT =src.PMI_AMT,
        REPRICE_DATE = src.REPRICE_DATE,
        NOT_PD_AMT = src.NOT_PD_AMT,
        POSITION_SK=src.POSITION_SK
		,LOAN_NUM_ID=src.LOAN_NUM_ID
        ,COMMT_NUM_ID=src.COMMT_NUM_ID
        ,LIAB_AMT=src.LIAB_AMT
        ,curr_dcde =src.curr_dcde
    when not matched then
insert
    (
        AC_SK,
		CUST_SK,
        spnsr_code,
		ac_id,
        calendar_date,        
        INSTR_ID,
        VALN_AS_OF_DATE,
        VALN_RUN_TIME,
        VALN_FREQ_DCDE,
        LDGR_ID,
        CASH_DCDE,
        DATA_SRC_ID,
        ADJ_BAS_BSE_AMT,
        ADJ_BAS_LCL_AMT,
        MV_BSE_AMT,
        MV_LCL_AMT,
        MKT_PRC_LCL_AMT,
        EXPS_PYBL_BSE_AMT,
        EXPS_PYBL_LCL_AMT,
        INC_RCVBL_BSE_AMT,
        INC_RCVBL_LCL_AMT,
        UNRL_MV_GNLS_AMT,
        UNRL_TRANS_GNLS_AMT,
        UNRL_TOT_GNLS_AMT,
        CNTRY_DCDE,
        CURR_DCDE,
        SHR_HLD,
        EXCH_RT_AMT,
        AST_ISS_TYPE,
        ANN_EST_INC_AMT,
        ORIG_FACE_AMT,
        ROR_COST_AMT,
        ROR_MKT_AMT,
        MV_TOT_FLAG,
        GL_CHAR_AC_ID,
        GL_AC_SEQ_NBR,
        CREAT_BY,
        CREAT_TM,
        UPD_BY,
        UPD_TM,
        FINSRL_TYP,
        MV_OVRD_FLG,
        VERIF_IND_FLAG,
        ACTV_TYPE_INDC,
        PRC_DT,
        SRC_UPD_TS,
        deposit_id,
        cur_ldgr_bal_amt,
        cur_avail_bal_amt,
        close_ldgr_bal_amt,
        cur_rt_amt,
        dps_apy_rt_amt,
        dps_apy_rt_lst_per_amt,
        int_pd_ytd_amt,
        txw_ytd_amt,
        AVAIL_CR_AMT,
        CR_LIM_AMT,
        COMMT_EXP_DATE,
        TOT_PMT_DUE_AMT,
        LN_APR_RT_AMT,
        ESCROW_AMT,
        INT_ACCR_AMT,
        PMT_DUE_AMOUNT,
        PAYOFF_AMT,
        PMT_DUE_DATE,
        LN_MATUR_DATE,
        ORIG_INSTL_LOAN_AMT,
        PRIN_AMT,
        INT_AMT,
        PMI_AMT,
        REPRICE_DATE,
        NOT_PD_AMT,
        POSITION_SK
		,LOAN_NUM_ID
        ,COMMT_NUM_ID
        ,LIAB_AMT
    )
values
    (
        src.AC_SK,
		src.CUST_SK,
        src.spnsr_code,
		src.ac_id,
        src.calendar_date, 
        src.INSTR_ID,
        src.VALN_AS_OF_DATE,
        src.VALN_RUN_TIME,
        src.VALN_FREQ_DCDE,
        src.LDGR_ID,
        src.CASH_DCDE,
        src.DATA_SRC_ID,
        src.ADJ_BAS_BSE_AMT,
        src.ADJ_BAS_LCL_AMT,
        src.MV_BSE_AMT,
        src.MV_LCL_AMT,
        src.MKT_PRC_LCL_AMT,
        src.EXPS_PYBL_BSE_AMT,
        src.EXPS_PYBL_LCL_AMT,
        src.INC_RCVBL_BSE_AMT,
        src.INC_RCVBL_LCL_AMT,
        src.UNRL_MV_GNLS_AMT,
        src.UNRL_TRANS_GNLS_AMT,
        src.UNRL_TOT_GNLS_AMT,
        src.CNTRY_DCDE,
        src.CURR_DCDE,
        src.SHR_HLD,
        src.EXCH_RT_AMT,
        src.AST_ISS_TYPE,
        src.ANN_EST_INC_AMT,
        src.ORIG_FACE_AMT,
        src.ROR_COST_AMT,
        src.ROR_MKT_AMT,
        src.MV_TOT_FLAG,
        src.GL_CHAR_AC_ID,
        src.GL_AC_SEQ_NBR,
        ''''''||:P_UPD_BY||'''''' ,
        current_timestamp(),
        ''''''||:P_UPD_BY||'''''',
        current_timestamp(),
        src.FINSRL_TYP,
        src.MV_OVRD_FLG,
        src.VERIF_IND_FLAG,
        src.ACTV_TYPE_INDC,
        src.PRC_DT,
        src.SRC_UPD_TS,
        src.deposit_id,
        src.cur_ldgr_bal_amt,
        src.cur_avail_bal_amt,
        src.close_ldgr_bal_amt,
        src.cur_rt_amt,
        src.apy_rt_amt,
        src.apy_rt_lst_per_amt,
        src.int_pd_ytd_amt,
        src.txw_ytd_amt,
        src.AVAIL_CR_AMT,
        src.CR_LIM_AMT,
        src.COMMT_EXP_DATE,
        src.TOT_PMT_DUE_AMT,
        src.APR_RT_AMT,
        src.ESCROW_AMT,
        src.INT_ACCR_AMT,
        src.PMT_DUE_AMOUNT,
        src.PAYOFF_AMT,
        src.PMT_DUE_DATE,
        src.MATUR_DATE,
        src.ORIG_INSTL_LOAN_AMT,
        src.PRIN_AMT,
        src.INT_AMT,
        src.PMI_AMT,
        src.REPRICE_DATE,
        src.NOT_PD_AMT,
        src.POSITION_SK
		,src.LOAN_NUM_ID
        ,src.COMMT_NUM_ID
        ,src.LIAB_AMT
    );'';
    ---EXECUTE IMMEDIATE merge_sql;
	
    RETURN  HOLDING_PE_MRG_ST;
END;
';

CREATE OR REPLACE PROCEDURE "WPA_LOAD_AC_POSITION_ONETIME_PROC"("P_PROCESS_FLAG" VARCHAR, "P_START_DATE" DATE, "P_END_DATE" DATE, "P_DATA_SRC_ID" NUMBER(38,0) DEFAULT null, "P_CUST_SK" NUMBER(38,0) DEFAULT null, "P_AC_SK" NUMBER(38,0) DEFAULT null)
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS OWNER
AS '
DECLARE 

V_CNT NUMBER:=0;
v_obj_name   VARCHAR := ''WPA_LOAD_AC_POSITION_ONETIME_PROC'';
v_upd_by VARCHAR :=''ONETIME'';
v_process_type2  VARCHAR := ''POSN_LOAD'';
v_process_type1  VARCHAR := ''POSN_SUM_LOAD'';
v_session_id  VARCHAR := CURRENT_SESSION() ;
v_loc NUMBER := 0 ; 
v_start_time  timestamp ;
v_end_time  timestamp;
v_exec_tm_sec NUMBER := 0 ;
v_row_cnt NUMBER ;
v_dep_data_load_date DATE;
 
BEGIN
   v_session_id :=CURRENT_SESSION();
   v_loc :=1;
   v_start_time :=current_timestamp();
   v_row_cnt :=0;

IF (:P_PROCESS_FLAG <> ''ONETIME'') THEN
   SELECT COUNT(*) INTO :V_CNT FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP;
    v_upd_by :=:P_PROCESS_FLAG;
END IF;

SELECT  max(data_load_date) INTO :v_dep_data_load_date 
    FROM PROD_WPA_ACCOUNTS_DB.CORE.wpa_data_load_src_Strm 
    WHERE data_src_id = 5 and data_load_finished = ''COMPLETED'';

-- insert Aduit log 
SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
    PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_upd_by ,
        :v_obj_name ,
        ''Input - PROCESS_FLAG ,START_DATE,END_DATE,DATA_SRC_ID,CUST_SK,AC_SK''||''-''||:P_PROCESS_FLAG||''-''||:P_START_DATE||''-''||:P_END_DATE||''-''||:P_DATA_SRC_ID||''-''||:P_CUST_SK||''-''||:P_AC_SK,		
        :v_upd_by||''- Load starts'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;    
   v_loc :=2;
   v_start_time :=current_timestamp();
   v_row_cnt :=0;
   
IF (:V_CNT = 0) THEN
CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP as
	SELECT
		DISTINCT ac.AC_SK,
		als.CUST_SK,
		ac.data_src_id,
        cus.spnsr_code,
        ac.ac_id
	FROM
		PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac
		INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als ON ac.ac_sk = als.ac_sk
		INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus ON cus.cust_sk = als.cust_sk
		AND als.cust_sk = cus.cust_sk
		AND cus.cust_name is not null
	WHERE		
		(:P_CUST_SK IS NULL OR  cus.CUST_SK = :P_CUST_SK
                  AND
                 :P_DATA_SRC_ID IS NULL OR ac.DATA_SRC_ID = :P_DATA_SRC_ID
                  AND
                  :P_AC_SK IS NULL OR ac.ac_Sk = :P_AC_SK) ;
END IF;

-- insert Aduit log 
SELECT COUNT(*) 
INTO :v_row_cnt
FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP ; 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_upd_by ,
        :v_obj_name ,
        NULL,		
        :v_upd_by||''- Loaded ACCOUNTs into TEMP TABLE'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;    

   v_loc :=3;
   v_start_time :=current_timestamp();
   v_row_cnt :=0;
 
 CREATE OR REPLACE TEMPORARY  TABLE  PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM_TEMP as
 SELECT
    DISTINCT strm.AC_SK,
    ac.CUST_SK,
    ac.data_src_id,
    NPF_CALENDAR_DATE calendar_date,    
    strm.VALN_AS_OF_DATE,
    VALN_RUN_TIME,
    VALN_FREQ_DCDE,
    VALN_APPR_FLAG,
    ac.spnsr_code,
    ac.ac_id
FROM
    PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM strm    
    INNER JOIN PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP ac ON strm.ac_Sk = ac.ac_Sk    
    INNER JOIN PROD_WPA_TRANSACTION_DB.CORE.wpa_calendar_load cal 
    ON  ac.data_src_id in (5, 10)  
    AND  strm.valn_as_of_date  BETWEEN  cal.BNK_OPEN_DATE AND NPF_CALENDAR_DATE
WHERE
    cal.NPF_CALENDAR_DATE BETWEEN :P_START_DATE::date AND :P_END_DATE::date
  QUALIFY 
     row_number() OVER(PARTITION BY ac.CUST_SK,strm.ac_sk, cal.NPF_CALENDAR_DATE  ORDER BY ac.CUST_SK,strm.ac_sk,strm.valn_as_of_Date desc,valn_freq_dcde DESC, valn_appr_flag DESC, valn_run_time DESC ) = 1
UNION ALL
SELECT
    DISTINCT strm.AC_SK,
    ac.CUST_SK,
    ac.data_src_id,
    NPF_CALENDAR_DATE calendar_date,    
    strm.VALN_AS_OF_DATE,
    VALN_RUN_TIME,
    VALN_FREQ_DCDE,
    VALN_APPR_FLAG,
    ac.spnsr_code,
    ac.ac_id
FROM
    PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM strm
    INNER JOIN PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_TEMP ac ON strm.ac_Sk = ac.ac_Sk    
    INNER JOIN PROD_WPA_TRANSACTION_DB.CORE.wpa_calendar_load cal 
    ON  ac.data_src_id not in (5, 10)  
    AND  strm.valn_as_of_date  BETWEEN  cal.market_open_date AND NPF_CALENDAR_DATE
WHERE
    cal.NPF_CALENDAR_DATE BETWEEN :P_START_DATE::date AND :P_END_DATE::date
  QUALIFY 
     row_number() OVER(PARTITION BY ac.CUST_SK,strm.ac_sk, cal.NPF_CALENDAR_DATE  ORDER BY ac.CUST_SK,strm.ac_sk,strm.valn_as_of_date desc,valn_freq_dcde DESC, valn_appr_flag DESC, valn_run_time DESC ) = 1
 ;
    
 CREATE OR REPLACE TEMPORARY  TABLE  PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_TEMP as 
          SELECT  
             AC_SK,
	     CUST_SK,
             data_src_id,
             calendar_date,
             VALN_AS_OF_DATE,
             VALN_RUN_TIME,
             VALN_FREQ_DCDE,
	     valn_appr_flag,   
    spnsr_code,
    ac_id
             FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM_TEMP
             ORDER BY VALN_AS_OF_DATE ;

-- insert Aduit log 
SELECT COUNT(*) 
INTO :v_row_cnt
FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_SUM_STRM_TEMP ; 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_upd_by ,
        :v_obj_name ,
        NULL,		
        :v_upd_by||''- - Loaded POSN_SUM into TEMP TABLE'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

/* IT IS FOR TRAN LOGIC */
CREATE OR REPLACE TEMPORARY TABLE PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_temp as
	 SELECT
		DISTINCT ac.ac_sk,
		ac.cust_sk,
		ac.data_src_id,
		ac.ac_id,
		ac.spnsr_code,
		npf_calendar_date calendar_date,    
		NVL( strm.valn_as_of_date, cal.npf_calendar_date) AS valn_as_of_date,
		NVL( strm.valn_run_time , cal.npf_calendar_date) AS valn_run_time,
		valn_freq_dcde,
		valn_appr_flag
	FROM PROD_WPA_holdings_db.core.wpa_ac_temp ac
	     INNER JOIN PROD_WPA_transaction_db.core.wpa_calendar_load cal
            ON ( cal.npf_calendar_date BETWEEN :P_START_DATE::date AND :P_END_DATE::date 
			      AND ac.data_src_id IN (5, 10) )		 
		 LEFT OUTER JOIN PROD_WPA_holdings_db.core.npf_ac_posn_sum strm
		    ON (strm.valn_as_of_date between cal.bnk_open_date 
			      AND npf_calendar_date 
			      AND ac.ac_sk = strm.ac_sk)
	WHERE  1 = 1
	  QUALIFY 
		 row_number() OVER(PARTITION BY ac.CUST_SK,ac.ac_sk, cal.npf_calendar_date ORDER BY ac.CUST_SK,ac.ac_sk,strm.valn_as_of_Date desc, strm.valn_freq_dcde DESC, strm.valn_appr_flag DESC, strm.valn_run_time DESC ) = 1
	UNION ALL
	 SELECT
		DISTINCT ac.ac_sk,
		ac.cust_sk,
		ac.data_src_id,
		ac.ac_id,
		ac.spnsr_code,
		npf_calendar_date calendar_date,    
		NVL( strm.valn_as_of_date, cal.npf_calendar_date) AS valn_as_of_date,
		NVL( strm.valn_run_time , cal.npf_calendar_date) AS valn_run_time,
		valn_freq_dcde,
		valn_appr_flag
	FROM PROD_WPA_holdings_db.core.wpa_ac_temp ac
	     INNER JOIN PROD_WPA_transaction_db.core.wpa_calendar_load cal
            ON ( cal.npf_calendar_date BETWEEN :P_START_DATE::date AND :P_END_DATE::date 
			      AND ac.data_src_id  NOT IN (5, 10) )		 
		 LEFT OUTER JOIN PROD_WPA_holdings_db.core.npf_ac_posn_sum strm
		    ON (strm.valn_as_of_date between cal.market_open_date 
			      AND npf_calendar_date 
			      AND ac.ac_sk = strm.ac_sk)
	WHERE  1 = 1
	  QUALIFY 
		 row_number() OVER(PARTITION BY ac.CUST_SK,ac.ac_sk, cal.npf_calendar_date ORDER BY ac.CUST_SK,ac.ac_sk,strm.valn_as_of_Date desc, strm.valn_freq_dcde DESC, strm.valn_appr_flag DESC, strm.valn_run_time DESC ) = 1;
    
 v_loc :=4;
v_row_cnt :=0;
v_start_time :=current_timestamp();

  merge into PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL target using (
    select
	    tmp.calendar_date calendar_date,
		tmp.CUST_SK,
        tmp.AC_SK,
		tmp.DATA_SRC_ID,
		tmp.VALN_AS_OF_DATE,
        tmp.VALN_RUN_TIME,
        tmp.VALN_FREQ_DCDE,
		tmp.VALN_APPR_FLAG ,
        tmp.spnsr_code,
        tmp.ac_id
    from
        PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_TEMP tmp        
	ORDER BY calendar_date,valn_as_of_Date,cust_sk,ac_Sk 
) src on target.ac_sk = src.ac_sk
AND target.cust_sk = src.cust_sk
AND target.calendar_date = src.calendar_date
AND target.data_SRC_ID = src.data_SRC_ID

when matched then
update
set
  VALN_AS_OF_DATE = src.VALN_AS_OF_DATE,
	VALN_RUN_TIME = src.VALN_RUN_TIME,
	VALN_FREQ_DCDE  = src.VALN_FREQ_DCDE,
	VALN_APPR_FLAG  = src.VALN_APPR_FLAG,
	UPD_TM = current_timestamp(),
	UPD_BY = :v_upd_by 
    when not matched then
insert
    (			   
		CALENDAR_DATE,
		CUST_SK,
        SPNSR_CODE,
		AC_SK,
        AC_ID,
		DATA_SRC_ID,
		VALN_AS_OF_DATE,
		VALN_RUN_TIME,
		VALN_FREQ_DCDE,
		VALN_APPR_FLAG,
        CREAT_BY,
		CREAT_TM,
        UPD_BY,
		UPD_TM		
    )
values
    (
 		src.CALENDAR_DATE,
		src.CUST_SK,
        src.spnsr_code,
		src.AC_SK,
        src.ac_id,
		src.DATA_SRC_ID,
		src.VALN_AS_OF_DATE,
		src.VALN_RUN_TIME,
		src.VALN_FREQ_DCDE,
		src.VALN_APPR_FLAG,
        :v_upd_by,
        current_timestamp(),
        :v_upd_by,
        current_timestamp()
 
    );
 v_row_cnt :=SQLROWCOUNT;
    -- insert Aduit log 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;
INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_upd_by ,
        :v_obj_name ,
        NULL,		
        :v_upd_by||''- Loaded into Final table WPA_AC_POSN_VALN_CAL'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;

/* IT IS FOR TRAN LOGIC */
  merge into PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_cal target using (
    select
	    tmp.calendar_date calendar_date,
		tmp.cust_sk,
        tmp.ac_sk,
		tmp.data_src_id,
		tmp.ac_id,
		tmp.spnsr_code,
		tmp.valn_as_of_date,
        tmp.valn_run_time,
        tmp.valn_freq_dcde,
		tmp.valn_appr_flag 
    from
        PROD_WPA_holdings_db.core.wpa_tran_ac_posn_valn_temp tmp        
	ORDER BY calendar_date,valn_as_of_date,cust_sk,ac_Sk 
	) src on target.ac_sk = src.ac_sk
	AND target.cust_sk = src.cust_sk
	AND target.calendar_date = src.calendar_date
	AND target.data_src_id = src.data_src_id
WHEN MATCHED THEN
UPDATE
SET
    valn_as_of_date = src.valn_as_of_date,
	valn_run_time = src.valn_run_time,
	valn_freq_dcde  = src.valn_freq_dcde,
	valn_appr_flag  = src.valn_appr_flag,
	upd_tm = current_timestamp(),
	upd_by = :v_upd_by,
	 IS_UPD_FLG= ''Y''
WHEN NOT MATCHED THEN
INSERT
    (
		calendar_date,
		cust_sk,
		ac_sk,
		data_src_id,
		ac_id,
		spnsr_code,
		valn_as_of_date,
		valn_run_time,
		valn_freq_dcde,
		valn_appr_flag,
        creat_by,
		creat_tm,
        upd_by,
		upd_tm,
        is_upd_flg
        
		
    )
values
    (
 		src.calendar_date,
		src.cust_sk,
		src.ac_sk,
		src.data_src_id,
		src.ac_id,
		src.spnsr_code,
		src.valn_as_of_date,
		src.valn_run_time,
		src.valn_freq_dcde,
		src.valn_appr_flag,
        :v_upd_by,
        current_timestamp(),
        :v_upd_by,
        current_timestamp(),
		''N''
    );

     v_loc :=5;
v_row_cnt :=0;
v_start_time :=current_timestamp();
    
merge into PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION target using (
    select
          pos.AC_SK,
		tmp.CUST_SK,
		tmp.spnsr_code,
		tmp.ac_id,
        tmp.calendar_date calendar_date,
        pos.INSTR_ID,
        pos.VALN_AS_OF_DATE,
        pos.VALN_RUN_TIME,
        pos.VALN_FREQ_DCDE,
        pos.LDGR_ID,
        pos.CASH_DCDE,
        pos.DATA_SRC_ID,
        pos.ADJ_BAS_BSE_AMT,
        pos.ADJ_BAS_LCL_AMT,
        pos.MV_BSE_AMT,
        pos.MV_LCL_AMT,
        pos.MKT_PRC_LCL_AMT,
        pos.EXPS_PYBL_BSE_AMT,
        pos.EXPS_PYBL_LCL_AMT,
        pos.INC_RCVBL_BSE_AMT,
        pos.INC_RCVBL_LCL_AMT,
        pos.UNRL_MV_GNLS_AMT,
        pos.UNRL_TRANS_GNLS_AMT,
        pos.UNRL_TOT_GNLS_AMT,
        pos.CNTRY_DCDE,
        pos.CURR_DCDE,
        pos.SHR_HLD,
        pos.EXCH_RT_AMT,
        pos.AST_ISS_TYPE,
        pos.ANN_EST_INC_AMT,
        pos.ORIG_FACE_AMT,
        pos.ROR_COST_AMT,
        pos.ROR_MKT_AMT,
        pos.MV_TOT_FLAG,
        pos.GL_CHAR_AC_ID,
        pos.GL_AC_SEQ_NBR,
        pos.CREAT_BY,
        pos.CREAT_TM,
        pos.UPD_BY,
        pos.UPD_TM,
        pos.FINSRL_TYP,
        pos.MV_OVRD_FLG,
        pos.VERIF_IND_FLAG,
        pos.ACTV_TYPE_INDC,
        pos.PRC_DT,
        pos.SRC_UPD_TS,pos.POSITION_SK,
        NVL(dep.deposit_id,hist.deposit_id) deposit_id,
        NVL(dep.cur_ldgr_bal_amt,hist.cur_ldgr_bal_amt) cur_ldgr_bal_amt,
        NVL(dep.cur_avail_bal_amt,hist.cur_avail_bal_amt) cur_avail_bal_amt,
        NVL(dep.close_ldgr_bal_amt,hist.close_ldgr_bal_amt) close_ldgr_bal_amt,
        NVL(dep.cur_rt_amt,hist.cur_rt_amt) cur_rt_amt,
        NVL(dep.apy_rt_amt,hist.apy_rt_amt) apy_rt_amt,
        NVL(dep.apy_rt_lst_per_amt,hist.apy_rt_lst_per_amt) apy_rt_lst_per_amt,
        NVL(dep.int_pd_ytd_amt,hist.int_pd_ytd_amt) int_pd_ytd_amt,
        NVL(dep.txw_ytd_amt,hist.txw_ytd_amt) txw_ytd_amt,
        ln.AVAIL_CR_AMT,
        ln.CR_LIM_AMT,
        ln.COMMT_EXP_DATE,
        ln.TOT_PMT_DUE_AMT,
        ln.APR_RT_AMT,
        ln.ESCROW_AMT,
        ln.INT_ACCR_AMT,
        ln.PMT_DUE_AMOUNT,
        ln.PAYOFF_AMT,
        ln.PMT_DUE_DATE,
        ln.MATUR_DATE, 
        ln.ORIG_INSTL_LOAN_AMT,
        ln.PRIN_AMT,
        ln.INT_AMT,
        ln.PMI_AMT,
        ln.REPRICE_DATE,
        ln.NOT_PD_AMT
		,ln.LOAN_NUM_ID
        ,ln.COMMT_NUM_ID
        ,ln.LIAB_AMT
    from
        PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_TEMP tmp
        INNER JOIN  PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION pos
        ON  tmp.valn_as_of_Date = pos.valn_as_of_Date	
        AND pos.valn_as_of_Date BETWEEN :P_START_DATE::date AND :P_END_DATE::date 	 
        AND tmp.ac_Sk = pos.ac_Sk
        AND tmp.valn_run_time = pos.valn_run_time
        AND tmp.VALN_FREQ_DCDE = pos.VALN_FREQ_DCDE	
        LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT dep
        ON pos.valn_as_of_Date = dep.valn_as_of_Date		 
        AND  pos.ac_Sk = dep.ac_Sk
        AND (dep.deposit_id=0 OR dep.deposit_id =pos.instr_id)
        AND pos.data_src_id = 5
        AND pos.valn_as_of_Date =:v_dep_data_load_date
        LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT_HIST hist
        ON pos.valn_as_of_Date = hist.valn_as_of_Date		 
        AND pos.ac_Sk = hist.ac_Sk
        AND (hist.deposit_id=0 OR hist.deposit_id =pos.instr_id)
        AND pos.data_src_id = 5
        AND pos.valn_as_of_Date  < :v_dep_data_load_date        
        LEFT OUTER JOIN PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_LOAN ln
        ON pos.valn_as_of_Date = ln.valn_as_of_Date		 
        AND pos.ac_Sk = ln.ac_Sk
        AND pos.instr_id =ln.instr_id
        AND pos.data_src_id = 10      
) src on target.ac_sk = src.ac_sk
AND target.cust_sk = src.cust_sk
AND target.calendar_date = src.calendar_date
AND target.data_SRC_ID = src.data_SRC_ID
AND target.INSTR_ID = src.INSTR_ID
--AND NVL(target.curr_dcde,''NA'') = NVL(src.curr_dcde,''NA'')
AND target.cash_dcde = src.cash_dcde
AND NVL(target.gl_char_ac_id,-1) = NVL(src.gl_char_ac_id,-1)
AND NVL(target.GL_AC_SEQ_NBR,-1) = NVL(src.GL_AC_SEQ_NBR,-1)
AND target.AST_ISS_TYPE = src.AST_ISS_TYPE 
AND target.LDGR_ID = src.LDGR_ID

when matched then
update
set
    VALN_AS_OF_DATE = src.VALN_AS_OF_DATE,
    VALN_RUN_TIME = src.VALN_RUN_TIME,
    VALN_FREQ_DCDE = src.VALN_FREQ_DCDE,
    ADJ_BAS_BSE_AMT = src.ADJ_BAS_BSE_AMT,
    ADJ_BAS_LCL_AMT = src.ADJ_BAS_LCL_AMT,
    MV_BSE_AMT = src.MV_BSE_AMT,
    MV_LCL_AMT = src.MV_LCL_AMT,
    MKT_PRC_LCL_AMT = src.MKT_PRC_LCL_AMT,
    EXPS_PYBL_BSE_AMT = src.EXPS_PYBL_BSE_AMT,
    EXPS_PYBL_LCL_AMT = src.EXPS_PYBL_LCL_AMT,
    INC_RCVBL_BSE_AMT = src.INC_RCVBL_BSE_AMT,
    INC_RCVBL_LCL_AMT = src.INC_RCVBL_LCL_AMT,
    UNRL_MV_GNLS_AMT = src.UNRL_MV_GNLS_AMT,
    UNRL_TRANS_GNLS_AMT = src.UNRL_TRANS_GNLS_AMT,
    UNRL_TOT_GNLS_AMT = src.UNRL_TOT_GNLS_AMT,
    CNTRY_DCDE = src.CNTRY_DCDE,
    SHR_HLD = src.SHR_HLD,
    EXCH_RT_AMT = src.EXCH_RT_AMT,
    ANN_EST_INC_AMT = src.ANN_EST_INC_AMT,
    ORIG_FACE_AMT = src.ORIG_FACE_AMT,
    ROR_COST_AMT = src.ROR_COST_AMT,
    ROR_MKT_AMT = src.ROR_MKT_AMT,
    MV_TOT_FLAG = src.MV_TOT_FLAG,
    UPD_BY = :v_upd_by,
    UPD_TM = current_timestamp(),
    FINSRL_TYP = src.FINSRL_TYP,
    MV_OVRD_FLG = src.MV_OVRD_FLG,
    VERIF_IND_FLAG = src.VERIF_IND_FLAG,
    ACTV_TYPE_INDC = src.ACTV_TYPE_INDC,
    PRC_DT = src.PRC_DT,
    SRC_UPD_TS = src.SRC_UPD_TS,
      deposit_id =   src.deposit_id,
     cur_ldgr_bal_amt=   src.cur_ldgr_bal_amt,
        cur_avail_bal_amt = src.cur_avail_bal_amt,
        close_ldgr_bal_amt = src.close_ldgr_bal_amt,
        cur_rt_amt =src.cur_rt_amt,
        DPS_apy_rt_amt =src.apy_rt_amt ,
        DPS_apy_rt_lst_per_amt = src.apy_rt_lst_per_amt ,
        int_pd_ytd_amt =src.int_pd_ytd_amt ,
        txw_ytd_amt =  src.txw_ytd_amt,
        AVAIL_CR_AMT =src.AVAIL_CR_AMT ,
        CR_LIM_AMT = src.CR_LIM_AMT,
        COMMT_EXP_DATE = src.COMMT_EXP_DATE,
        TOT_PMT_DUE_AMT = src.TOT_PMT_DUE_AMT,
        LN_APR_RT_AMT = src.APR_RT_AMT,
        ESCROW_AMT =  src.ESCROW_AMT,
        INT_ACCR_AMT = src.INT_ACCR_AMT,
        PMT_DUE_AMOUNT =src.PMT_DUE_AMOUNT,
        PAYOFF_AMT = src.PAYOFF_AMT,
        PMT_DUE_DATE =src.PMT_DUE_DATE ,
        LN_MATUR_DATE = src.MATUR_DATE,
        ORIG_INSTL_LOAN_AMT =  src.ORIG_INSTL_LOAN_AMT,
        PRIN_AMT = src.PRIN_AMT,
        INT_AMT =  src.INT_AMT,
        PMI_AMT =src.PMI_AMT,
        REPRICE_DATE = src.REPRICE_DATE,
        NOT_PD_AMT = src.NOT_PD_AMT,
        POSITION_SK=src.POSITION_SK
	    ,LOAN_NUM_ID=src.LOAN_NUM_ID
        ,COMMT_NUM_ID=src.COMMT_NUM_ID
        ,LIAB_AMT=src.LIAB_AMT
        ,curr_dcde=src.curr_dcde
    when not matched then
insert
    (
        AC_SK,
        ac_id,
	CUST_SK,
        spnsr_code,
        calendar_date,        
        INSTR_ID,
        VALN_AS_OF_DATE,
        VALN_RUN_TIME,
        VALN_FREQ_DCDE,
        LDGR_ID,
        CASH_DCDE,
        DATA_SRC_ID,
        ADJ_BAS_BSE_AMT,
        ADJ_BAS_LCL_AMT,
        MV_BSE_AMT,
        MV_LCL_AMT,
        MKT_PRC_LCL_AMT,
        EXPS_PYBL_BSE_AMT,
        EXPS_PYBL_LCL_AMT,
        INC_RCVBL_BSE_AMT,
        INC_RCVBL_LCL_AMT,
        UNRL_MV_GNLS_AMT,
        UNRL_TRANS_GNLS_AMT,
        UNRL_TOT_GNLS_AMT,
        CNTRY_DCDE,
        CURR_DCDE,
        SHR_HLD,
        EXCH_RT_AMT,
        AST_ISS_TYPE,
        ANN_EST_INC_AMT,
        ORIG_FACE_AMT,
        ROR_COST_AMT,
        ROR_MKT_AMT,
        MV_TOT_FLAG,
        GL_CHAR_AC_ID,
        GL_AC_SEQ_NBR,
        CREAT_BY,
        CREAT_TM,
        UPD_BY,
        UPD_TM,
        FINSRL_TYP,
        MV_OVRD_FLG,
        VERIF_IND_FLAG,
        ACTV_TYPE_INDC,
        PRC_DT,
        SRC_UPD_TS,
        deposit_id,
        cur_ldgr_bal_amt,
        cur_avail_bal_amt,
        close_ldgr_bal_amt,
        cur_rt_amt,
        dps_apy_rt_amt,
        dps_apy_rt_lst_per_amt,
        int_pd_ytd_amt,
        txw_ytd_amt,
        AVAIL_CR_AMT,
        CR_LIM_AMT,
        COMMT_EXP_DATE,
        TOT_PMT_DUE_AMT,
        LN_APR_RT_AMT,
        ESCROW_AMT,
        INT_ACCR_AMT,
        PMT_DUE_AMOUNT,
        PAYOFF_AMT,
        PMT_DUE_DATE,
        LN_MATUR_DATE,
        ORIG_INSTL_LOAN_AMT,
        PRIN_AMT,
        INT_AMT,
        PMI_AMT,
        REPRICE_DATE,
        NOT_PD_AMT,
        POSITION_SK
		,LOAN_NUM_ID
        ,COMMT_NUM_ID
        ,LIAB_AMT
    )
values
    (
        src.AC_SK,
        src.ac_id,
		src.CUST_SK,
        src.spnsr_code,
        src.calendar_date, 
        src.INSTR_ID,
        src.VALN_AS_OF_DATE,
        src.VALN_RUN_TIME,
        src.VALN_FREQ_DCDE,
        src.LDGR_ID,
        src.CASH_DCDE,
        src.DATA_SRC_ID,
        src.ADJ_BAS_BSE_AMT,
        src.ADJ_BAS_LCL_AMT,
        src.MV_BSE_AMT,
        src.MV_LCL_AMT,
        src.MKT_PRC_LCL_AMT,
        src.EXPS_PYBL_BSE_AMT,
        src.EXPS_PYBL_LCL_AMT,
        src.INC_RCVBL_BSE_AMT,
        src.INC_RCVBL_LCL_AMT,
        src.UNRL_MV_GNLS_AMT,
        src.UNRL_TRANS_GNLS_AMT,
        src.UNRL_TOT_GNLS_AMT,
        src.CNTRY_DCDE,
        src.CURR_DCDE,
        src.SHR_HLD,
        src.EXCH_RT_AMT,
        src.AST_ISS_TYPE,
        src.ANN_EST_INC_AMT,
        src.ORIG_FACE_AMT,
        src.ROR_COST_AMT,
        src.ROR_MKT_AMT,
        src.MV_TOT_FLAG,
        src.GL_CHAR_AC_ID,
        src.GL_AC_SEQ_NBR,
        :v_upd_by,
        current_timestamp(),
        :v_upd_by,
        current_timestamp(),
        src.FINSRL_TYP,
        src.MV_OVRD_FLG,
        src.VERIF_IND_FLAG,
        src.ACTV_TYPE_INDC,
        src.PRC_DT,
        src.SRC_UPD_TS,
        src.deposit_id,
        src.cur_ldgr_bal_amt,
        src.cur_avail_bal_amt,
        src.close_ldgr_bal_amt,
        src.cur_rt_amt,
        src.apy_rt_amt,
        src.apy_rt_lst_per_amt,
        src.int_pd_ytd_amt,
        src.txw_ytd_amt,
        src.AVAIL_CR_AMT,
        src.CR_LIM_AMT,
        src.COMMT_EXP_DATE,
        src.TOT_PMT_DUE_AMT,
        src.APR_RT_AMT,
        src.ESCROW_AMT,
        src.INT_ACCR_AMT,
        src.PMT_DUE_AMOUNT,
        src.PAYOFF_AMT,
        src.PMT_DUE_DATE,
        src.MATUR_DATE,
        src.ORIG_INSTL_LOAN_AMT,
        src.PRIN_AMT,
        src.INT_AMT,
        src.PMI_AMT,
        src.REPRICE_DATE,
        src.NOT_PD_AMT,
        src.POSITION_SK
		,src.LOAN_NUM_ID
        ,src.COMMT_NUM_ID
        ,src.LIAB_AMT
    );

 v_row_cnt :=SQLROWCOUNT;
 -- insert Aduit log 

SELECT current_timestamp ,
       DATEDIFF(''SECOND'', :v_start_time, current_timestamp )
  INTO :V_END_TIME, :v_exec_tm_sec ;

INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_upd_by ,
        :v_obj_name ,
        NULL,		
        :v_upd_by||''- Loaded into Final table WPA_AC_POSITION'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_end_time,
		:v_exec_tm_sec ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ; 
v_loc :=6;
v_row_cnt :=0;
v_start_time :=current_timestamp();
    INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,
    PROCESS_START_TM ,
    PROCESS_END_TM  , 
    PROC_EXEC_TM_SEC ,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_upd_by ,
        :v_obj_name ,
        NULL,		
        :v_upd_by||''- Load Ends'',
        :v_loc,
        :v_row_cnt ,
		:v_start_time ,
        :v_start_time,
		0 ,
		:v_obj_name ,
		:v_obj_name 				   
    ) ;
 -- DATA Cleanup
 
RETURN ''Success'';		 

EXCEPTION
  WHEN OTHER THEN
    LET errline := SQLCODE || '': '' || SQLERRM;
	
	INSERT INTO PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG
(
    SESSION_ID ,
    PROCESS_TYPE ,    
	PROC_NAME ,
    INPUT_DTL ,
    PROCESS_STG ,
    LOC_ID,
    REC_CNT  ,    
ERROR_TIMESTAMP,
ERROR_MSG,	
    CREAT_BY ,
	UPD_BY 
	)
VALUES (:v_session_id,
		:v_upd_by ,
        :v_obj_name ,
        NULL,		
        ''Error'',
        :v_loc,
        :v_row_cnt ,
current_timestamp(),
	:errline,	
		:v_obj_name ,
		:v_obj_name 				   
    ) ;
	
	IF (:P_PROCESS_FLAG = ''ONLINE'') THEN
	DELETE FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_TASK_RUNNING_STATUS;
	END IF;
	
    RAISE;
END ;
';


create or replace view PROD_WPA_HOLDINGS_DB.CORE.WCA_WPA_DATA_LOAD_END_OF_MARKER_VW(
	LOAD_ID,
	LOAD_DTL_ID,
	DATA_SRC_ID,
	SRC_STRM_ID,
	DATA_LOAD_DATE,
	DATA_LOAD_FINISHED,
	CREAT_TM,
	UPD_BY,
	UPD_TM,
	ANCHOR_STATUS,
	AUD_TYPE,
	AUD_TIME,
	AUD_USER,
	AUD_COMMIT_ID,
	AUD_ST_TS,
	AUD_SEQ_NUM,
	AUD_ACT_STRM,
	CR_ST_TS,
	UPD_ST_TS
) as
SELECT * FROM (WITH SRC AS (SELECT
           CASE WHEN SORT_NBR LIKE '20%' THEN to_number(SORT_NBR) ELSE 0 END AS DATA_STREAM_ID,
          to_number(DCDE_DESC) AC_SK,
           to_number(SPLIT_PART(DCDE_CODE, '_', 1)) AS DATA_SRC_ID,
           DCDE_TYPE, DCDE_CODE
       FROM PROD_WPA_COMMON_UTIL_DB.CORE.NPF_DECODE
       WHERE DCDE_TYPE = 'SF_DATA_SRC_AC_MAPPING'
        --AND   REGEXP_LIKE(SPLIT_PART(DCDE_CODE, '::', 1), '^[0-9]+$')
        )
SELECT DISTINCT D_LOAD.*
FROM PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM SUM,
    PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION POS,
    --PROD_WPA_HOLDINGS_DB.CORE.NPF_POSN_LOT POS_LOT,
   ---PROD_WPA_HOLDINGS_DB.CORE.NPF_POSN_SUB_LOT POS_SUB_LOT,
    SRC,
    PROD_WPA_HOLDINGS_DB.CORE.WPA_IIDR_DATA_LOAD_SRC_STRM D_LOAD
WHERE
    SUM.AC_SK=POS.AC_SK and 
    SUM.VALN_AS_OF_DATE=POS.VALN_AS_OF_DATE
    --and POS.POSITION_SK=POS_LOT.POSITION_SK
    --and POS.POSITION_SK=POS_SUB_LOT.POSITION_SK
   --AND SUM.AC_SK = 8236215
  AND SRC.AC_SK = SUM.AC_SK and SRC.AC_SK=POS.AC_SK 
--AND SUM.CREAT_TM >= DATEADD(DAY, -1, CURRENT_DATE) 
--AND POS.CREAT_TM >= DATEADD(DAY, -1, CURRENT_DATE) 
   --AND D_LOAD.DATA_LOAD_DATE = '2025-06-26'
   AND D_LOAD.DATA_LOAD_FINISHED = 'COMPLETED'
   AND POS.VALN_AS_OF_DATE = D_LOAD.DATA_LOAD_DATE
   AND SUM.VALN_AS_OF_DATE = D_LOAD.DATA_LOAD_DATE
   AND SRC.DATA_STREAM_ID = D_LOAD.SRC_STRM_ID
   AND SRC.DATA_SRC_ID = D_LOAD.DATA_SRC_ID
   --and src.DATA_SRC_ID in (2)
   --and src.DCDE_TYPE = 'SF_DATA_SRC_AC_MAPPING'
   AND D_LOAD.SRC_STRM_ID = SRC.DATA_STREAM_ID (+)
      AND  D_LOAD.DATA_SRC_ID = SRC.DATA_SRC_ID (+)
);


create or replace view PROD_WPA_HOLDINGS_DB.CORE.WPA_NEW_ACCOUNT_ENROLLMENT_BATCH_VW(
	CUST_SK,
	AC_SK,
	AC_ALIAS,
	CREAT_BY,
	CREAT_TM,
	UPD_BY,
	UPD_TM,
	UPD_AC_DESC,
	AUD_TYPE,
	AUD_TIME,
	AUD_USER,
	AUD_COMMIT_ID,
	AUD_ST_TS,
	AUD_SEQ_NUM,
	AUD_ACT_STRM,
	METADATA$ACTION,
	METADATA$ISUPDATE,
	METADATA$ROW_ID,
	SPNSR_CODE,
	DATA_SRC_ID,
	AC_ID,
	CR_ST_TS,
	UPD_ST_TS
) as 
SELECT  Y.CUST_SK,
 Y.AC_SK,
 Y.AC_ALIAS,
 Y.CREAT_BY,
 Y.CREAT_TM,
 Y.UPD_BY,
 Y.UPD_TM,
 Y.UPD_AC_DESC,
 Y.AUD_TYPE,
 Y.AUD_TIME,
 Y.AUD_USER,
 Y.AUD_COMMIT_ID,
 Y.AUD_ST_TS,
 Y.AUD_SEQ_NUM,
 Y.AUD_ACT_STRM,
 Y.METADATA$ACTION,
 Y.METADATA$ISUPDATE,
 Y.METADATA$ROW_ID,
 SPNSR_CODE,
 DATA_SRC_ID,
 AC_ID,
 Y.CR_ST_TS,
 Y.UPD_ST_TS FROM 
( SELECT ALS.*,cus.spnsr_code,AC.DATA_SRC_ID,ac.ac_id  FROM     PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als
        INNER JOIN  PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT AC ON ac.ac_sk = als.ac_sk
  INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus ON cus.cust_sk = als.cust_sk
  AND als.cust_sk = cus.cust_sk
  AND cus.cust_name is not null
       and TO_DATE(ALS.CREAT_TM) >= DATEADD(DAY, -3, CURRENT_DATE) 
        and   als.UPD_BY not LIKE 'CHG0%' 
UNION 
select ALS.*,cus.spnsr_code,AC.DATA_SRC_ID,ac.ac_id from PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als
        INNER JOIN  PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT AC ON ac.ac_sk = als.ac_sk
  INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus ON cus.cust_sk = als.cust_sk
  AND als.cust_sk = cus.cust_sk
  AND cus.cust_name is not null
        and TO_DATE(ALS.UPD_TM) >= DATEADD(DAY, -3, CURRENT_DATE)
and  als.UPD_BY LIKE 'CHG0%' ) X
,PROD_WPA_HOLDINGS_DB.CORE.WPA_CUST_AC_ALIAS_STRM Y
where X.AC_SK=Y.AC_SK and X.CUST_SK=Y.CUST_SK and METADATA$ACTION='INSERT';


create or replace stream WPA_PE_DATA_LOAD_SRC_STRM on table WPA_DATA_LOAD_SRC_STRM;
create or replace stream WPA_POSITION_STRM on view WPA_POSITION_VW;
create or replace stream WPA_AC_POSN_SUM_STRM on view WPA_POSN_SUM_VW;
create or replace stream WPA_CUST_AC_ALIAS_STRM on table NPF_CUST_AC_ALIAS;
create or replace stream WPA_POSITION_REALTIME_SUM_STRM on view WPA_POSITION_REALTIME_SUM_VW;

create or replace view PROD_WPA_HOLDINGS_DB.CORE.WPA_POSITION_REALTIME_SUM_VW(
	POSITION_SK,
	AC_SK,
	INSTR_ID,
	VALN_AS_OF_DATE,
	VALN_RUN_TIME,
	VALN_FREQ_DCDE,
	LDGR_ID,
	CASH_DCDE,
	DATA_SRC_ID,
	ADJ_BAS_BSE_AMT,
	ADJ_BAS_LCL_AMT,
	MV_BSE_AMT,
	MV_LCL_AMT,
	MKT_PRC_LCL_AMT,
	EXPS_PYBL_BSE_AMT,
	EXPS_PYBL_LCL_AMT,
	INC_RCVBL_BSE_AMT,
	INC_RCVBL_LCL_AMT,
	UNRL_MV_GNLS_AMT,
	UNRL_TRANS_GNLS_AMT,
	UNRL_TOT_GNLS_AMT,
	CNTRY_DCDE,
	CURR_DCDE,
	SHR_HLD,
	EXCH_RT_AMT,
	AST_ISS_TYPE,
	ANN_EST_INC_AMT,
	ORIG_FACE_AMT,
	ROR_COST_AMT,
	ROR_MKT_AMT,
	MV_TOT_FLAG,
	GL_CHAR_AC_ID,
	GL_AC_SEQ_NBR,
	CREAT_BY,
	CREAT_TM,
	UPD_BY,
	UPD_TM,
	FINSRL_TYP,
	MV_OVRD_FLG,
	VERIF_IND_FLAG,
	ACTV_TYPE_INDC,
	PRC_DT,
	SRC_UPD_TS,
	AUD_TYPE,
	AUD_TIME,
	AUD_USER,
	AUD_COMMIT_ID,
	AUD_ST_TS,
	AUD_SEQ_NUM,
	AUD_ACT_STRM
) as 
SELECT posn.* FROM PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION posn ,
PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac , PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als,
					   PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus
                 where  posn.AC_SK=AC.AC_SK and ac.ac_sk = als.ac_sk and cus.cust_sk = als.cust_sk 
                   AND cus.CUST_NAME IS NOT NULL
and posn.DATA_SRC_ID IN (7,6,12) and posn.DATA_SRC_ID=AC.DATA_SRC_ID
AND valn_as_of_date > DATEADD(YEAR, -3, CURRENT_DATE) 
;
create or replace TABLE PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS (
	CUST_SK NUMBER(8,0) NOT NULL,
	AC_SK NUMBER(8,0) NOT NULL,
	AC_ALIAS VARCHAR(50) WITH TAG (#UNKNOWN_TAG='#UNKNOWN_VALUE'),
	CREAT_BY VARCHAR(30) NOT NULL,
	CREAT_TM TIMESTAMP_NTZ(9) NOT NULL,
	UPD_BY VARCHAR(30) NOT NULL,
	UPD_TM TIMESTAMP_NTZ(9) NOT NULL,
	UPD_AC_DESC VARCHAR(100) WITH TAG (#UNKNOWN_TAG='#UNKNOWN_VALUE'),
	AUD_TYPE VARCHAR(10),
	AUD_TIME TIMESTAMP_NTZ(9),
	AUD_USER VARCHAR(20),
	AUD_COMMIT_ID NUMBER(38,0),
	AUD_ST_TS TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP(),
	AUD_SEQ_NUM NUMBER(38,0),
	AUD_ACT_STRM BOOLEAN,
	CR_ST_TS TIMESTAMP_NTZ(9),
	UPD_ST_TS TIMESTAMP_NTZ(9),
	primary key (AC_SK, CUST_SK)
);
create or replace view PROD_WPA_HOLDINGS_DB.CORE.WPA_POSN_SUM_VW(
	AC_SK,
	VALN_AS_OF_DATE,
	VALN_FREQ_DCDE,
	VALN_RUN_TIME,
	AC_ACCR_INC_BSE_AMT,
	AC_ACCR_EXP_BSE_AMT,
	AC_MV_BSE_AMT,
	AC_BAS_BSE_AMT,
	VALN_APPR_FLAG,
	AC_PRIN_CASH_AMT,
	AC_INC_CASH_AMT,
	AC_RESV_CASH_AMT,
	AC_PEND_CASH_AMT,
	CREAT_BY,
	CREAT_TM,
	UPD_BY,
	UPD_TM,
	AC_VERIF_IND_FLAG,
	AUD_TYPE,
	AUD_TIME,
	AUD_USER,
	AUD_COMMIT_ID,
	AUD_ST_TS,
	AUD_SEQ_NUM,
	AUD_ACT_STRM
) as SELECT posn.AC_SK,
	posn.VALN_AS_OF_DATE,
	posn.VALN_FREQ_DCDE,
	posn.VALN_RUN_TIME,
	posn.AC_ACCR_INC_BSE_AMT,
	posn.AC_ACCR_EXP_BSE_AMT,
	posn.AC_MV_BSE_AMT,
	posn.AC_BAS_BSE_AMT,
	posn.VALN_APPR_FLAG,
	posn.AC_PRIN_CASH_AMT,
	posn.AC_INC_CASH_AMT,
	posn.AC_RESV_CASH_AMT,
	posn.AC_PEND_CASH_AMT,
	posn.CREAT_BY,
	posn.CREAT_TM,
	posn.UPD_BY,
	posn.UPD_TM,
	posn.AC_VERIF_IND_FLAG,
	posn.AUD_TYPE,
	posn.AUD_TIME,
	posn.AUD_USER,
	posn.AUD_COMMIT_ID,
	posn.AUD_ST_TS,
	posn.AUD_SEQ_NUM,
	posn.AUD_ACT_STRM FROM PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM posn
INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT  ac
ON posn.ac_sk =ac.ac_Sk  
WHERE DATA_SRC_ID IN (7,6,12) 
AND valn_as_of_date > DATEADD(YEAR, -3, CURRENT_DATE);
create or replace TABLE PROD_WPA_HOLDINGS_DB.CORE.WPA_IIDR_DATA_LOAD_SRC_STRM (
	LOAD_ID NUMBER(38,0) NOT NULL,
	LOAD_DTL_ID NUMBER(38,0) NOT NULL,
	DATA_SRC_ID NUMBER(38,0),
	SRC_STRM_ID NUMBER(38,0),
	DATA_LOAD_DATE DATE,
	DATA_LOAD_FINISHED VARCHAR(50),
	CREAT_TM TIMESTAMP_NTZ(6),
	UPD_BY VARCHAR(50),
	UPD_TM TIMESTAMP_NTZ(6),
	ANCHOR_STATUS VARCHAR(50),
	AUD_TYPE VARCHAR(10),
	AUD_TIME TIMESTAMP_NTZ(9),
	AUD_USER VARCHAR(20),
	AUD_COMMIT_ID NUMBER(38,0),
	AUD_ST_TS TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP(),
	AUD_SEQ_NUM NUMBER(38,0),
	AUD_ACT_STRM BOOLEAN,
	CR_ST_TS TIMESTAMP_NTZ(9),
	UPD_ST_TS TIMESTAMP_NTZ(9),
	primary key (LOAD_ID, LOAD_DTL_ID)
);

create or replace TABLE PROD_WPA_ACCOUNTS_DB.CORE.WPA_DATA_LOAD_SRC_STRM (
	LOAD_ID NUMBER(38,0) NOT NULL,
	LOAD_DTL_ID NUMBER(38,0) NOT NULL,
	DATA_SRC_ID NUMBER(38,0),
	SRC_STRM_ID NUMBER(38,0),
	DATA_LOAD_DATE DATE,
	DATA_LOAD_FINISHED VARCHAR(50),
	CREAT_TM TIMESTAMP_NTZ(6),
	UPD_BY VARCHAR(50),
	UPD_TM TIMESTAMP_NTZ(6),
	ANCHOR_STATUS VARCHAR(50),
	AUD_TYPE VARCHAR(10),
	AUD_TIME TIMESTAMP_NTZ(9),
	AUD_USER VARCHAR(20),
	AUD_COMMIT_ID NUMBER(38,0),
	AUD_ST_TS TIMESTAMP_NTZ(9) DEFAULT CURRENT_TIMESTAMP(),
	AUD_SEQ_NUM NUMBER(38,0),
	AUD_ACT_STRM BOOLEAN,
	CR_ST_TS TIMESTAMP_NTZ(9),
	UPD_ST_TS TIMESTAMP_NTZ(9),
	primary key (LOAD_ID, LOAD_DTL_ID)
);

create or replace view PROD_WPA_HOLDINGS_DB.CORE.WPA_POSITION_VW(
	POSITION_SK,
	AC_SK,
	INSTR_ID,
	VALN_AS_OF_DATE,
	VALN_RUN_TIME,
	VALN_FREQ_DCDE,
	LDGR_ID,
	CASH_DCDE,
	DATA_SRC_ID,
	ADJ_BAS_BSE_AMT,
	ADJ_BAS_LCL_AMT,
	MV_BSE_AMT,
	MV_LCL_AMT,
	MKT_PRC_LCL_AMT,
	EXPS_PYBL_BSE_AMT,
	EXPS_PYBL_LCL_AMT,
	INC_RCVBL_BSE_AMT,
	INC_RCVBL_LCL_AMT,
	UNRL_MV_GNLS_AMT,
	UNRL_TRANS_GNLS_AMT,
	UNRL_TOT_GNLS_AMT,
	CNTRY_DCDE,
	CURR_DCDE,
	SHR_HLD,
	EXCH_RT_AMT,
	AST_ISS_TYPE,
	ANN_EST_INC_AMT,
	ORIG_FACE_AMT,
	ROR_COST_AMT,
	ROR_MKT_AMT,
	MV_TOT_FLAG,
	GL_CHAR_AC_ID,
	GL_AC_SEQ_NBR,
	CREAT_BY,
	CREAT_TM,
	UPD_BY,
	UPD_TM,
	FINSRL_TYP,
	MV_OVRD_FLG,
	VERIF_IND_FLAG,
	ACTV_TYPE_INDC,
	PRC_DT,
	SRC_UPD_TS,
	AUD_TYPE,
	AUD_TIME,
	AUD_USER,
	AUD_COMMIT_ID,
	AUD_ST_TS,
	AUD_SEQ_NUM,
	AUD_ACT_STRM
) as 
SELECT POSITION_SK,
	AC_SK,
	INSTR_ID,
	VALN_AS_OF_DATE,
	VALN_RUN_TIME,
	VALN_FREQ_DCDE,
	LDGR_ID,
	CASH_DCDE,
	DATA_SRC_ID,
	ADJ_BAS_BSE_AMT,
	ADJ_BAS_LCL_AMT,
	MV_BSE_AMT,
	MV_LCL_AMT,
	MKT_PRC_LCL_AMT,
	EXPS_PYBL_BSE_AMT,
	EXPS_PYBL_LCL_AMT,
	INC_RCVBL_BSE_AMT,
	INC_RCVBL_LCL_AMT,
	UNRL_MV_GNLS_AMT,
	UNRL_TRANS_GNLS_AMT,
	UNRL_TOT_GNLS_AMT,
	CNTRY_DCDE,
	CURR_DCDE,
	SHR_HLD,
	EXCH_RT_AMT,
	AST_ISS_TYPE,
	ANN_EST_INC_AMT,
	ORIG_FACE_AMT,
	ROR_COST_AMT,
	ROR_MKT_AMT,
	MV_TOT_FLAG,
	GL_CHAR_AC_ID,
	GL_AC_SEQ_NBR,
	CREAT_BY,
	CREAT_TM,
	UPD_BY,
	UPD_TM,
	FINSRL_TYP,
	MV_OVRD_FLG,
	VERIF_IND_FLAG,
	ACTV_TYPE_INDC,
	PRC_DT,
	SRC_UPD_TS,
	AUD_TYPE,
	AUD_TIME,
	AUD_USER,
	AUD_COMMIT_ID,
	AUD_ST_TS,
	AUD_SEQ_NUM,
	AUD_ACT_STRM
    FROM PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION WHERE DATA_SRC_ID IN (7,6,12)
AND valn_as_of_date > DATEADD(YEAR, -3, CURRENT_DATE);


create or replace view PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_DEL_VW(
	POSITION_SK,
	AC_SK,
	DATA_SRC_ID,
	INSTR_ID,
	VALN_AS_OF_DATE,
	VALN_RUN_TIME,
	VALN_FREQ_DCDE,
	CREAT_BY,
	CREAT_TM,
	UPD_BY,
	UPD_TM,
	AUD_TYPE,
	AUD_TIME,
	AUD_USER,
	AUD_COMMIT_ID,
	AUD_ST_TS,
	AUD_SEQ_NUM,
	AUD_ACT_STRM,
	ROWNO
) as
SELECT *
    FROM
      (SELECT aud.POSITION_SK,
        aud.AC_SK,
        aud.DATA_SRC_ID,
        aud.INSTR_ID,
        aud.VALN_AS_OF_DATE,
        aud.VALN_RUN_TIME,
        aud.VALN_FREQ_DCDE,        
        aud.CREAT_BY,
        aud.CREAT_TM,
        aud.UPD_BY,
        aud.UPD_TM,
        aud.AUD_TYPE,
        aud.AUD_TIME,
        aud.AUD_USER,
        aud.AUD_COMMIT_ID,
        aud.AUD_ST_TS,
        aud.AUD_SEQ_NUM,
        aud.AUD_ACT_STRM,
        ROW_NUMBER() OVER (PARTITION BY aud.POSITION_SK ORDER BY aud.AUD_TIME DESC, aud.AUD_SEQ_NUM DESC) rowno
      FROM PROD_NPF_DB.CDC_DIRECT.NPF_POSITION_AUD_DEL_STRM aud
      -- exclude records that still exist in the current NPF_POSITION table (i.e. not truly deleted)
      WHERE aud.aud_type = 'DL'
        AND aud.DATA_SRC_ID NOT IN (6, 7, 12)
        AND aud.valn_as_of_date > DATEADD(YEAR, -3, CURRENT_DATE)
        AND aud.AC_SK IN (
              SELECT ac.AC_SK
              FROM PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac
              INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als
                  ON als.ac_sk = ac.ac_sk
              INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus
                  ON cus.cust_sk = als.cust_sk
                 AND cus.CUST_NAME IS NOT NULL
              WHERE ac.DATA_SRC_ID NOT IN (6, 7, 12)
            )
        AND NOT EXISTS (
              SELECT 1
              FROM PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION p
              WHERE p.POSITION_SK = aud.POSITION_SK
               AND p.DATA_SRC_ID NOT IN (6, 7, 12)
               AND p.valn_as_of_date > DATEADD(YEAR, -3, CURRENT_DATE)
            )
      QUALIFY rowno = 1
      );
	  
create or replace view PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION_REALTIME_FINAL_VIEW(
	POSITION_SK,
	AC_SK,
	INSTR_ID,
	VALN_AS_OF_DATE,
	VALN_RUN_TIME,
	VALN_FREQ_DCDE,
	LDGR_ID,
	CASH_DCDE,
	DATA_SRC_ID,
	ADJ_BAS_BSE_AMT,
	ADJ_BAS_LCL_AMT,
	MV_BSE_AMT,
	MV_LCL_AMT,
	MKT_PRC_LCL_AMT,
	EXPS_PYBL_BSE_AMT,
	EXPS_PYBL_LCL_AMT,
	INC_RCVBL_BSE_AMT,
	INC_RCVBL_LCL_AMT,
	UNRL_MV_GNLS_AMT,
	UNRL_TRANS_GNLS_AMT,
	UNRL_TOT_GNLS_AMT,
	CNTRY_DCDE,
	CURR_DCDE,
	SHR_HLD,
	EXCH_RT_AMT,
	AST_ISS_TYPE,
	ANN_EST_INC_AMT,
	ORIG_FACE_AMT,
	ROR_COST_AMT,
	ROR_MKT_AMT,
	MV_TOT_FLAG,
	GL_CHAR_AC_ID,
	GL_AC_SEQ_NBR,
	CREAT_BY,
	CREAT_TM,
	UPD_BY,
	UPD_TM,
	FINSRL_TYP,
	MV_OVRD_FLG,
	VERIF_IND_FLAG,
	ACTV_TYPE_INDC,
	PRC_DT,
	SRC_UPD_TS,
	AUD_TYPE,
	AUD_TIME,
	AUD_USER,
	AUD_COMMIT_ID,
	AUD_ST_TS,
	AUD_SEQ_NUM,
	AUD_ACT_STRM
) as

with  FINAL_TGT_DAT as (select 
POSITION_SK,AC_SK,INSTR_ID,VALN_AS_OF_DATE,VALN_RUN_TIME,VALN_FREQ_DCDE,LDGR_ID,CASH_DCDE,DATA_SRC_ID,ADJ_BAS_BSE_AMT,ADJ_BAS_LCL_AMT,MV_BSE_AMT,MV_LCL_AMT,MKT_PRC_LCL_AMT,EXPS_PYBL_BSE_AMT,EXPS_PYBL_LCL_AMT,INC_RCVBL_BSE_AMT,INC_RCVBL_LCL_AMT,UNRL_MV_GNLS_AMT,UNRL_TRANS_GNLS_AMT,UNRL_TOT_GNLS_AMT,CNTRY_DCDE,CURR_DCDE,SHR_HLD,EXCH_RT_AMT,AST_ISS_TYPE,ANN_EST_INC_AMT,ORIG_FACE_AMT,ROR_COST_AMT,ROR_MKT_AMT,MV_TOT_FLAG,GL_CHAR_AC_ID,GL_AC_SEQ_NBR,CREAT_BY,CREAT_TM,UPD_BY,UPD_TM,FINSRL_TYP,MV_OVRD_FLG,VERIF_IND_FLAG,ACTV_TYPE_INDC,PRC_DT,SRC_UPD_TS,AUD_TYPE,AUD_TIME,AUD_USER,AUD_COMMIT_ID,AUD_ST_TS,AUD_SEQ_NUM,AUD_ACT_STRM
from PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION d
WHERE not EXISTS (SELECT 
POSITION_SK,AC_SK,INSTR_ID,VALN_AS_OF_DATE,VALN_RUN_TIME,VALN_FREQ_DCDE,LDGR_ID,CASH_DCDE,DATA_SRC_ID,ADJ_BAS_BSE_AMT,ADJ_BAS_LCL_AMT,MV_BSE_AMT,MV_LCL_AMT,MKT_PRC_LCL_AMT,EXPS_PYBL_BSE_AMT,EXPS_PYBL_LCL_AMT,INC_RCVBL_BSE_AMT,INC_RCVBL_LCL_AMT,UNRL_MV_GNLS_AMT,UNRL_TRANS_GNLS_AMT,UNRL_TOT_GNLS_AMT,CNTRY_DCDE,CURR_DCDE,SHR_HLD,EXCH_RT_AMT,AST_ISS_TYPE,ANN_EST_INC_AMT,ORIG_FACE_AMT,ROR_COST_AMT,ROR_MKT_AMT,MV_TOT_FLAG,GL_CHAR_AC_ID,GL_AC_SEQ_NBR,CREAT_BY,CREAT_TM,UPD_BY,UPD_TM,FINSRL_TYP,MV_OVRD_FLG,VERIF_IND_FLAG,ACTV_TYPE_INDC,PRC_DT,SRC_UPD_TS,AUD_TYPE,AUD_TIME,AUD_USER,AUD_COMMIT_ID,AUD_ST_TS,AUD_SEQ_NUM,AUD_ACT_STRM
FROM PROD_NPF_DB.CDC_DIRECT.NPF_POSITION_AUD_REALTIME_STRM e
WHERE e.POSITION_SK= d.POSITION_SK) and DATA_SRC_ID in (6,7,12)  AND valn_as_of_date > DATEADD(YEAR, -3, CURRENT_DATE)
and AC_SK IN (SELECT ac.AC_SK FROM PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac ,
                       PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als,
					   PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus
                 where  ac.ac_sk = als.ac_sk and cus.cust_sk = als.cust_sk 
                   AND cus.CUST_NAME IS NOT NULL
and  DATA_SRC_ID IN (7,6,12)) ) ,


union_query as ((select  
POSITION_SK,AC_SK,INSTR_ID,VALN_AS_OF_DATE,VALN_RUN_TIME,VALN_FREQ_DCDE,LDGR_ID,CASH_DCDE,DATA_SRC_ID,ADJ_BAS_BSE_AMT,ADJ_BAS_LCL_AMT,MV_BSE_AMT,MV_LCL_AMT,MKT_PRC_LCL_AMT,EXPS_PYBL_BSE_AMT,EXPS_PYBL_LCL_AMT,INC_RCVBL_BSE_AMT,INC_RCVBL_LCL_AMT,UNRL_MV_GNLS_AMT,UNRL_TRANS_GNLS_AMT,UNRL_TOT_GNLS_AMT,CNTRY_DCDE,CURR_DCDE,SHR_HLD,EXCH_RT_AMT,AST_ISS_TYPE,ANN_EST_INC_AMT,ORIG_FACE_AMT,ROR_COST_AMT,ROR_MKT_AMT,MV_TOT_FLAG,GL_CHAR_AC_ID,GL_AC_SEQ_NBR,CREAT_BY,CREAT_TM,UPD_BY,UPD_TM,FINSRL_TYP,MV_OVRD_FLG,VERIF_IND_FLAG,ACTV_TYPE_INDC,PRC_DT,SRC_UPD_TS,AUD_TYPE,AUD_TIME,AUD_USER,AUD_COMMIT_ID,AUD_ST_TS,AUD_SEQ_NUM,AUD_ACT_STRM

from 
(
select * from (
select 
POSITION_SK,AC_SK,INSTR_ID,VALN_AS_OF_DATE,VALN_RUN_TIME,VALN_FREQ_DCDE,LDGR_ID,CASH_DCDE,DATA_SRC_ID,ADJ_BAS_BSE_AMT,ADJ_BAS_LCL_AMT,MV_BSE_AMT,MV_LCL_AMT,MKT_PRC_LCL_AMT,EXPS_PYBL_BSE_AMT,EXPS_PYBL_LCL_AMT,INC_RCVBL_BSE_AMT,INC_RCVBL_LCL_AMT,UNRL_MV_GNLS_AMT,UNRL_TRANS_GNLS_AMT,UNRL_TOT_GNLS_AMT,CNTRY_DCDE,CURR_DCDE,SHR_HLD,EXCH_RT_AMT,AST_ISS_TYPE,ANN_EST_INC_AMT,ORIG_FACE_AMT,ROR_COST_AMT,ROR_MKT_AMT,MV_TOT_FLAG,GL_CHAR_AC_ID,GL_AC_SEQ_NBR,CREAT_BY,CREAT_TM,UPD_BY,UPD_TM,FINSRL_TYP,MV_OVRD_FLG,VERIF_IND_FLAG,ACTV_TYPE_INDC,PRC_DT,SRC_UPD_TS,AUD_TYPE,AUD_TIME,AUD_USER,AUD_COMMIT_ID,AUD_ST_TS,AUD_SEQ_NUM,AUD_ACT_STRM,
ROW_NUMBER() OVER (PARTITION BY POSITION_SK ORDER BY  AUD_TIME desc,AUD_SEQ_NUM desc ) rowno
FROM  
PROD_NPF_DB.CDC_DIRECT.NPF_POSITION_AUD_REALTIME_STRM 
QUALIFY rowno = 1 AND aud_type NOT IN ('DL','RS')  and DATA_SRC_ID in (6,7,12) AND valn_as_of_date > DATEADD(YEAR, -3, CURRENT_DATE)
and AC_SK IN (SELECT ac.AC_SK FROM PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac ,
                       PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als,
					   PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus
                 where  ac.ac_sk = als.ac_sk and cus.cust_sk = als.cust_sk 
                   AND cus.CUST_NAME IS NOT NULL
and  DATA_SRC_ID IN (7,6,12))
)
)
)

union all 

select 
* 
from  FINAL_TGT_DAT)


select 
POSITION_SK,AC_SK,INSTR_ID,VALN_AS_OF_DATE,VALN_RUN_TIME,VALN_FREQ_DCDE,LDGR_ID,CASH_DCDE,DATA_SRC_ID,ADJ_BAS_BSE_AMT,ADJ_BAS_LCL_AMT,MV_BSE_AMT,MV_LCL_AMT,MKT_PRC_LCL_AMT,EXPS_PYBL_BSE_AMT,EXPS_PYBL_LCL_AMT,INC_RCVBL_BSE_AMT,INC_RCVBL_LCL_AMT,UNRL_MV_GNLS_AMT,UNRL_TRANS_GNLS_AMT,UNRL_TOT_GNLS_AMT,CNTRY_DCDE,CURR_DCDE,SHR_HLD,EXCH_RT_AMT,AST_ISS_TYPE,ANN_EST_INC_AMT,ORIG_FACE_AMT,ROR_COST_AMT,ROR_MKT_AMT,MV_TOT_FLAG,GL_CHAR_AC_ID,GL_AC_SEQ_NBR,CREAT_BY,CREAT_TM,UPD_BY,UPD_TM,FINSRL_TYP,MV_OVRD_FLG,VERIF_IND_FLAG,ACTV_TYPE_INDC,PRC_DT,SRC_UPD_TS,AUD_TYPE,AUD_TIME,AUD_USER,AUD_COMMIT_ID,AUD_ST_TS,AUD_SEQ_NUM,AUD_ACT_STRM
from union_query;

create or replace view PROD_ANALYTICS_DB.WCA.WCA_TRAN_AC_SUM_MISSING_TRANSACTION_HIST_VW(
	SPNSR_CODE,
	AC_ID,
	DATA_SRC_ID,
	CUST_SK,
	AC_SK,
	AC_ALIAS,
	CREAT_BY,
	CREAT_TM,
	UPD_BY,
	UPD_TM,
	UPD_AC_DESC,
	AUD_TYPE,
	AUD_TIME,
	AUD_USER,
	AUD_COMMIT_ID,
	AUD_ST_TS,
	AUD_SEQ_NUM,
	AUD_ACT_STRM
) as
WITH 
holiday_460 AS (
  SELECT 
    CASE 
      WHEN DTD_HOLIDAY_NM IS NOT NULL THEN DTD_LST_BSNS_DT 
      ELSE DTD_DAY_DT 
    END AS ref_date
  FROM PROD_ANALYTICS_DB.WPA.WCA_MDW_D_DATE_HOLIDAYS_VW_NPF
  WHERE DTD_DAY_DT = CURRENT_DATE - 460
),
holiday_1 AS (
  SELECT 
    CASE 
      WHEN DTD_HOLIDAY_NM IS NOT NULL THEN DTD_LST_BSNS_DT 
      ELSE DTD_DAY_DT 
    END AS ref_date
  FROM PROD_ANALYTICS_DB.WPA.WCA_MDW_D_DATE_HOLIDAYS_VW_NPF
  WHERE DTD_DAY_DT = CURRENT_DATE - 1
),
holiday_360 AS (
  SELECT 
    CASE 
      WHEN DTD_HOLIDAY_NM IS NOT NULL THEN DTD_LST_BSNS_DT 
      ELSE DTD_DAY_DT 
    END AS ref_date
  FROM PROD_ANALYTICS_DB.WPA.WCA_MDW_D_DATE_HOLIDAYS_VW_NPF
  WHERE DTD_DAY_DT = CURRENT_DATE - 360
)
 
SELECT 
  cus.SPNSR_CODE,
  ac.AC_ID,AC.DATA_SRC_ID,
   als.CUST_SK,
 als.AC_SK,
 als.AC_ALIAS,
 als.CREAT_BY,
 als.CREAT_TM,
 als.UPD_BY,
 als.UPD_TM,
 als.UPD_AC_DESC,
 als.AUD_TYPE,
 als.AUD_TIME,
 als.AUD_USER,
 als.AUD_COMMIT_ID,
 als.AUD_ST_TS,
 als.AUD_SEQ_NUM,
 als.AUD_ACT_STRM
FROM PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als
JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac 
  ON ac.ac_sk = als.ac_sk
JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus 
  ON cus.cust_sk = als.cust_sk
WHERE 
  cus.cust_name IS NOT NULL
  AND als.CREAT_TM >= (SELECT ref_date FROM holiday_460)
  -- AND (als.AC_SK,CUS.SPNSR_CODE) NOT IN (
  --   SELECT distinct AC_SK ,SPNSR_CODE
  --   FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_STREAM_DATA_HIST where  SPNSR_CODE is not null
  -- )
  AND (als.AC_SK,CUS.SPNSR_CODE) IN (
    SELECT AC_SK,SPNSR_CODE 
    FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL
    WHERE CALENDAR_DATE = (SELECT ref_date FROM holiday_1)
  )
  AND (als.AC_SK,SPNSR_CODE) NOT IN (
    SELECT DISTINCT AC_SK ,SPNSR_CODE
    FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL
    WHERE CALENDAR_DATE = (SELECT ref_date FROM holiday_460)
  )
  AND (als.AC_SK,SPNSR_CODE) IN (
    SELECT DISTINCT AC_SK, SPNSR_CODE
    FROM PROD_WPA_TRANSACTION_DB.CORE.WPA_PE_TRAN
    WHERE TRAN_PROC_TIME >= (SELECT ref_date FROM holiday_360)
  );
  
  
  
  create or replace TABLE PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL (
	CALENDAR_DATE TIMESTAMP_NTZ(9) NOT NULL,
	SPNSR_CODE VARCHAR(32),
	CUST_SK NUMBER(8,0) NOT NULL,
	AC_SK NUMBER(8,0) NOT NULL,
	AC_ID VARCHAR(20) NOT NULL,
	DATA_SRC_ID NUMBER(8,0),
	VALN_AS_OF_DATE TIMESTAMP_NTZ(9) NOT NULL,
	VALN_RUN_TIME TIMESTAMP_NTZ(9),
	VALN_FREQ_DCDE VARCHAR(1),
	VALN_APPR_FLAG VARCHAR(1),
	CREAT_TM TIMESTAMP_NTZ(9),
	CREAT_BY VARCHAR(250),
	UPD_TM TIMESTAMP_NTZ(9),
	UPD_BY VARCHAR(250)
);


create or replace TABLE PROD_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL cluster by (CALENDAR_DATE,SPNSR_CODE)(
	CALENDAR_DATE TIMESTAMP_NTZ(9) NOT NULL,
	SPNSR_CODE VARCHAR(32),
	CUST_SK NUMBER(8,0) NOT NULL,
	AC_SK NUMBER(8,0) NOT NULL,
	AC_ID VARCHAR(20) NOT NULL,
	DATA_SRC_ID NUMBER(8,0),
	VALN_AS_OF_DATE TIMESTAMP_NTZ(9) NOT NULL,
	VALN_RUN_TIME TIMESTAMP_NTZ(9),
	VALN_FREQ_DCDE VARCHAR(1),
	VALN_APPR_FLAG VARCHAR(1),
	IS_UPD_FLG VARCHAR(1),
	CREAT_TM TIMESTAMP_NTZ(9),
	CREAT_BY VARCHAR(250),
	UPD_TM TIMESTAMP_NTZ(9),
	UPD_BY VARCHAR(250)
);