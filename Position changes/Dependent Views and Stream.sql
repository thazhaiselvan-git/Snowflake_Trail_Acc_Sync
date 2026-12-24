SELECT *
FROM (
    SELECT 'VIEW' AS OBJECT_TYPE,
           'PROD_ANALYTICS_DB.WCA.PE_BATCH_COMPLETION_VALIDATION' AS OBJECT_NAME,
           GET_DDL('VIEW', 'PROD_ANALYTICS_DB.WCA.PE_BATCH_COMPLETION_VALIDATION', TRUE) AS DDL
    UNION ALL
    SELECT 'VIEW',
           'PROD_ANALYTICS_DB.WPA.WCA_MDW_F_HLDNGS_VW_NPF',
           GET_DDL('VIEW', 'PROD_ANALYTICS_DB.WPA.WCA_MDW_F_HLDNGS_VW_NPF', TRUE)
    UNION ALL
    SELECT 'STREAM',
           'PROD_WPA_ASSET_DB.CORE.WPA_AC_POSITION_STRM',
           GET_DDL('STREAM', 'PROD_WPA_ASSET_DB.CORE.WPA_AC_POSITION_STRM', TRUE)
    UNION ALL
    SELECT 'DYNAMIC_TABLE',
           'PROD_WPA_ASSET_DB.CORE.WPA_ASSET_DYN',
           GET_DDL('DYNAMIC_TABLE', 'PROD_WPA_ASSET_DB.CORE.WPA_ASSET_DYN', TRUE)
    UNION ALL
    SELECT 'VIEW',
           'PROD_ANALYTICS_DB.WCA.WCA_TRAN_AC_SUM_MISSING_TRANSACTION_HIST_VW',
           GET_DDL('VIEW', 'PROD_ANALYTICS_DB.WCA.WCA_TRAN_AC_SUM_MISSING_TRANSACTION_HIST_VW', TRUE)
    UNION ALL
  SELECT 'VIEW',
         'PROD_ANALYTICS_DB.WPA.WCA_MDW_VALN_MGR_MV_NPF',
         GET_DDL('VIEW', 'PROD_ANALYTICS_DB.WPA.WCA_MDW_VALN_MGR_MV_NPF', TRUE)--
  UNION ALL
    SELECT 'VIEW',
           'PROD_ANALYTICS_DB.WPA.WCA_WPA_MDW_F_TRANSACTION_PERIODIC_VW_NPF',
           GET_DDL('VIEW', 'PROD_ANALYTICS_DB.WPA.WCA_WPA_MDW_F_TRANSACTION_PERIODIC_VW_NPF', TRUE)
    UNION ALL
    ---SELECT 'VIEW',
    ---       'PROD_ANALYTICS_DB.WPA.WCA_WPA_MDW_F_TRANSACTION_PERIODIC_VW_NPF_V2',
    ---       GET_DDL('VIEW', 'PROD_ANALYTICS_DB.WPA.WCA_WPA_MDW_F_TRANSACTION_PERIODIC_VW_NPF_V2', TRUE)
    ---UNION ALL
    SELECT 'STREAM',
           'PROD_WPA_TRANSACTION_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL_PE_STRM',
           GET_DDL('STREAM', 'PROD_WPA_TRANSACTION_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL_PE_STRM', TRUE)
)
ORDER BY OBJECT_TYPE, OBJECT_NAME;


DDL
create or replace dynamic table PROD_WPA_ASSET_DB.CORE.WPA_ASSET_DYN(
	INSTR_ID,
	ISS_TYPE,
	ISIN_ID,
	CUSIP_ID,
	SEDOL_ID,
	FM_SEC_ID,
	TNT_SEC_ID,
	ST_INCRP_DCDE,
	MATUR_DATE,
	TOT_SHR_OUTST_AMT,
	AST_SHORT_DESC,
	AST_LONG_DESC,
	MOODY_QUAL_DCDE,
	SP_QUAL_DCDE,
	CALL_PRC_AMT,
	CALL_DATE,
	TKR_SYM_ID,
	ORIG_ISS_DATE,
	ORIG_ISS_AMT,
	CNTRY_QUOTE_DCDE,
	CNTRY_RISK_DCDE,
	DENOM_CURR_DCDE,
	PRC_CURR_DCDE,
	INC_RT_AMT,
	DUR_TO_MATUR_AMT,
	PYBL_DATE,
	REC_DATE,
	EX_DIV_DATE,
	BETA_PRED_RT_AMT,
	BETA_PRED_LCL_RT_AMT,
	BETA_PRED_WRLD_RT_AMT,
	ROR_DV_RT_AMT,
	MKT_CAP_AMT,
	MKT_CAP_CURR_DCDE,
	PE_RATIO_AMT,
	EPS_AMT,
	EPS_12_MO_AMT,
	EPS_5YR_GROW_AMT,
	CNTRY_INCRP_DCDE,
	CINS_ID,
	PVT_PLC_ID,
	ISSR_DESC,
	PYMT_FREQ_DCDE,
	PYDN_FCTR_RT_AMT,
	ROR_MATUR_RT_AMT,
	GICS_IND_GRP_DCDE,
	GICS_IND_CLASS_DCDE,
	GICS_SUB_IND_DCDE,
	EPS_CURR_DCDE,
	ADR_FACTOR_AMT,
	ADR_RELAT_SEDOL_ID,
	ADR_RELAT_CUSIP_ID,
	ADR_RELAT_ISIN_ID,
	SHRS_OUTST_AMT,
	TOT_ISS_AMT,
	CONSD_CONST_RT_AMT,
	DEBT_TO_CAP_RT_AMT,
	DEBT_TO_EQTY_RT_AMT,
	DIV_5YR_GROW_RT_AMT,
	PRC_TO_SALE_RT_AMT,
	PRC_TO_CASH_FLOW_RT_AMT,
	PRC_TO_BV_RT_AMT,
	ROE_RT_AMT,
	ROC_RT_AMT,
	ROA_RT_AMT,
	PRIM_TRD_EXCH_DCDE,
	RTRS_CDE,
	POOL_ID,
	FRST_CPN_DATE,
	PRE_REFND_DATE,
	PCR_AST_ID,
	BKRG_AST_ID,
	DATA_SRC_ID,
	MAN_AGGR_AST_ID,
	ACTV_STAT_TYPE,
	PRTNR_STMT_DATE,
	PRTNR_VALN_RCVD_DATE,
	LOC_COMMT_AMT,
	VINTAGE_YR,
	FUND_TYPE,
	STRK_PRC_AMT,
	MKT_CAP_GRP_DCDE,
	LOC_FUND_AMT,
	AMT_ELIG_INDC,
	YLD_TO_MATUR_AMT,
	YRS_TO_MATUR_AMT,
	PIT_SWEEP_FLAG,
	MMF_NAV_IND,
	REGION_RISK_CURR_DESC,
	GICS_ECON_SECTR_DCDE_DESC,
	GICS_IND_CLASS_DCDE_DESC,
	GICS_IND_GRP_DCDE_DESC,
	GICS_SUB_IND_DCDE_DESC,
	CNTRY_RISK_DCDE_DESC,
	CNTRY_INCRP_DCDE_DESC,
	CNTRY_QUOTE_DCDE_DESC,
	DENOM_CURR_DCDE_DESC,
	PYMT_FREQ_DCDE_DESC,
	ST_INCRP_DCDE_DESC,
	AST_SHORT_LONG_DESC_FLG,
	AST_LNG_DESCRIPTION,
	GICS_ECON_SECTR_DCDE,
	MKT_CAP_CURR_DCDE_DESC,
	PRC_CURR_DCDE_DESC,
	EPS_CURR_DCDE_DESC,
	MOODY_QUAL_DCDE_DESC,
	PRIM_TRD_EXCH_DCDE_DESC,
	SP_QUAL_DCDE_DESC
) target_lag = '3 minutes' refresh_mode = INCREMENTAL initialize = ON_SCHEDULE warehouse = PROD_WPA_DYNAMICTABLE_VWH
 as
WITH INSTR_IDS AS (
    SELECT DISTINCT INSTR_ID FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION
    UNION 
    SELECT DISTINCT INSTR_ID FROM PROD_WPA_TRANSACTION_DB.CORE.WPA_TRANSACTION
)
SELECT
    ast.instr_id,
    ast.iss_type,
    ast.isin_id,
    ast.cusip_id,
    ast.sedol_id,
    ast.fm_sec_id,
    ast.tnt_sec_id,
    ast.st_incrp_dcde,
    ast.matur_date,
    ast.tot_shr_outst_amt,
    ast.ast_short_desc,
    ast.ast_long_desc,
    ast.moody_qual_dcde,
    ast.sp_qual_dcde,
    ast.call_prc_amt,
    ast.call_date,
    ast.tkr_sym_id,
    ast.orig_iss_date,
    ast.orig_iss_amt,
    ast.cntry_quote_dcde,
    ast.cntry_risk_dcde,
    ast.denom_curr_dcde,
    ast.prc_curr_dcde,
    ast.inc_rt_amt,
    ast.dur_to_matur_amt,
    ast.pybl_date,
    ast.rec_date,
    ast.ex_div_date,
    ast.beta_pred_rt_amt,
    ast.beta_pred_lcl_rt_amt,
    ast.beta_pred_wrld_rt_amt,
    ast.ror_dv_rt_amt,
    ast.mkt_cap_amt,
    ast.mkt_cap_curr_dcde,
    ast.pe_ratio_amt,
    ast.eps_amt,
    ast.eps_12_mo_amt,
    ast.eps_5yr_grow_amt,
    ast.cntry_incrp_dcde,
    ast.cins_id,
    ast.pvt_plc_id,
    ast.issr_desc,
    ast.pymt_freq_dcde,
    ast.pydn_fctr_rt_amt,
    ast.ror_matur_rt_amt,
    ast.gics_ind_grp_dcde,
    ast.gics_ind_class_dcde,
    ast.gics_sub_ind_dcde,
    ast.eps_curr_dcde,
    ast.adr_factor_amt,
    ast.adr_relat_sedol_id,
    ast.adr_relat_cusip_id,
    ast.adr_relat_isin_id,
    ast.shrs_outst_amt,
    ast.tot_iss_amt,
    ast.consd_const_rt_amt,
    ast.debt_to_cap_rt_amt,
    ast.debt_to_eqty_rt_amt,
    ast.div_5yr_grow_rt_amt,
    ast.prc_to_sale_rt_amt,
    ast.prc_to_cash_flow_rt_amt,
    ast.prc_to_bv_rt_amt,
    ast.roe_rt_amt,
    ast.roc_rt_amt,
    ast.roa_rt_amt,
    ast.prim_trd_exch_dcde,
    ast.rtrs_cde,
    ast.pool_id,
    ast.frst_cpn_date,
    ast.pre_refnd_date,
    ast.pcr_ast_id,
    ast.bkrg_ast_id,
    ast.data_src_id,
    ast.man_aggr_ast_id,
    ast.actv_stat_type,
    ast.prtnr_stmt_date,
    ast.prtnr_valn_rcvd_date,
    ast.loc_commt_amt,
    ast.vintage_yr,
    ast.fund_type,
    ast.strk_prc_amt,
    ast.mkt_cap_grp_dcde,
    ast.loc_fund_amt,
    ast.amt_elig_indc,
    ast.yld_to_matur_amt,
    ast.yrs_to_matur_amt,
    ast.pit_sweep_flag,
    ast.mmf_nav_ind,
    region.code_desc                              AS region_risk_curr_desc,
    NVL(gise.code_desc, 'Miscellaneous')          AS gics_econ_sectr_dcde_desc,
    NVL(gicls.code_desc, 'Miscellaneous')         AS gics_ind_class_dcde_desc,
    NVL(giind.code_desc, 'Miscellaneous')         AS gics_ind_grp_dcde_desc,
    NVL(gicsub.code_desc, 'Miscellaneous')        AS gics_sub_ind_dcde_desc,
    NVL(cd.code_desc, 'Unknown')                  AS cntry_risk_dcde_desc,
    NVL(incrp.code_desc, 'Unknown')               AS cntry_incrp_dcde_desc,
    NVL(quote.code_desc, 'Unknown')               AS cntry_quote_dcde_desc,
    NVL(curr.code_desc, 'Unknown')                AS denom_curr_dcde_desc,
    pmt.code_desc                                 AS pymt_freq_dcde_desc,
    NVL(st.code_desc, 'Unknown')                  AS st_incrp_dcde_desc,
    CASE
        WHEN ((ast.iss_type IN ('DPSTACK','DPSTCD','DPSTCHK','DPSTICK','DPSTMMD','DPSTSAV') AND ast.data_src_id = 5)
           OR (ast.iss_type IN ('LOANINL','LOANMOL') AND ast.data_src_id = 10))
        THEN 'N'
        ELSE 'Y'
    END                                           AS ast_short_long_desc_flg,
    REGEXP_REPLACE(ast.ast_long_desc, ' ', ' ')   AS ast_lng_description,
    ast.gics_econ_sectr_dcde                      AS gics_econ_sectr_dcde,
    mkt.code_desc                                 AS mkt_cap_curr_dcde_desc,
    lcl.code_desc                                 AS prc_curr_dcde_desc,
    eps.code_desc                                 AS eps_curr_dcde_desc,
    moody.code_desc                               AS moody_qual_dcde_desc,
    ex.code_desc                                  AS prim_trd_exch_dcde_desc,
    sp.code_desc                                  AS sp_qual_dcde_desc
FROM PROD_wpa_asset_db.core.npf_asset ast
JOIN INSTR_IDS I
    ON ast.INSTR_ID = I.INSTR_ID
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw cd
    ON cd.code = ast.cntry_risk_dcde        AND cd.catg     = 'CNTRY'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw quote
    ON quote.code = ast.cntry_quote_dcde    AND quote.catg  = 'CNTRY'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw incrp
    ON incrp.code = ast.cntry_incrp_dcde    AND incrp.catg  = 'CNTRY'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw st
    ON st.code = ast.st_incrp_dcde          AND st.catg     = 'STATE'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw curr
    ON curr.code = ast.denom_curr_dcde      AND curr.catg   = 'CURR'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw mkt
    ON mkt.code = ast.mkt_cap_curr_dcde     AND mkt.catg    = 'CURR'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw lcl
    ON lcl.code = ast.prc_curr_dcde         AND lcl.catg    = 'CURR'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw eps
    ON eps.code = ast.eps_curr_dcde         AND eps.catg    = 'CURR'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw gise
    ON UPPER(TRIM(gise.code::VARCHAR)) = UPPER(TRIM(ast.gics_econ_sectr_dcde::VARCHAR))
   AND gise.catg = 'GICSECTR'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw giind
    ON giind.code = ast.gics_ind_grp_dcde   AND giind.catg  = 'GICSINDGRP'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw gicls
    ON UPPER(TRIM(gicls.code::VARCHAR)) = UPPER(TRIM(ast.gics_ind_class_dcde::VARCHAR))
   AND gicls.catg = 'GICSINDCLS'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw gicsub
    ON gicsub.code = ast.gics_sub_ind_dcde  AND gicsub.catg = 'GICSSUBIND'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw pmt
    ON pmt.code = ast.pymt_freq_dcde        AND pmt.catg    = 'PMTFREQ'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw moody
    ON moody.code = ast.moody_qual_dcde     AND moody.catg  = 'MOODY'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw ex
    ON ex.code = ast.prim_trd_exch_dcde     AND ex.catg     = 'EXCHANGE'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw sp
    ON sp.code = ast.sp_qual_dcde           AND sp.catg     = 'SP'
LEFT JOIN PROD_WPA_REPORT_DB.core.wpa_code_desc_vw region
    ON region.code = ast.cntry_risk_dcde    AND region.catg = 'REGION';
create or replace stream PROD_WPA_ASSET_DB.CORE.WPA_AC_POSITION_STRM on table WPA_AC_POSITION;
create or replace stream PROD_WPA_TRANSACTION_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL_PE_STRM on table WPA_TRAN_AC_POSN_VALN_CAL;
create or replace view PROD_ANALYTICS_DB.WCA.PE_BATCH_COMPLETION_VALIDATION(
	TABLE_VALIDATION,
	DATA_LOAD_DATE,
	SOURCE_ID,
	WPA_COUNT,
	NPF_COUNT,
	STATUS
) as 
(
WITH 

RUN_DAY AS (
SELECT DTD_DAY_DT,DTD_DAY_ABBR FROM PROD_ANCHOR_ANALYTICS.MDW.WCA_MDW_D_DATE  WHERE DTD_DAY_DT=(select MAX(DATA_LOAD_DATE) from  PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS WHERE DOMAIN_NAME='HOLDINGS' AND PE_DATA_LOAD_FINISHED='COMPLETED')
),
-----------------------Position Sum-------------------
WPA_POS_SUM_DATA as 
(select data_src_id,count(distinct ac_Sk) as WPA_POSN_VAL_CAL		
from PROD_WPA_HOLDINGS_DB.CORE.wpa_ac_posn_valn_cal 			
where  CALENDAR_DATE = (select MAX(DATA_LOAD_DATE) from  PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS WHERE DOMAIN_NAME='HOLDINGS' AND PE_DATA_LOAD_FINISHED='COMPLETED')
--and SPNSR_CODE='MRAMR'
--and data_src_id=2
group by data_src_id 			
order by data_src_id  ),

NPF_POS_SUM_DATA AS
(select ac.data_src_id ,count(distinct sums.ac_sk)	as NPF_POSN_SUM		
from PROD_WPA_HOLDINGS_DB.CORE.npf_ac_posn_Sum sums			
INNER JOIN  (SELECT			
		DISTINCT ac.AC_SK	,ac.data_src_id
	FROM		
		PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac	
		INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als ON ac.ac_sk = als.ac_sk	
		INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus ON cus.cust_sk = als.cust_sk	
		AND als.cust_sk = cus.cust_sk	
		AND cus.cust_name is not null	
        --and CUS.SPNSR_CODE='MRAMR'
) ac 			
ON ac.ac_sk = sums.ac_Sk 			
AND valn_as_of_Date = (select MAX(DATA_LOAD_DATE) from  PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS WHERE DOMAIN_NAME='HOLDINGS' AND PE_DATA_LOAD_FINISHED='COMPLETED')
--and data_src_id=2
group by ac.data_src_id 
ORDER BY 1	),
--------------------------------Position-----------------------------
WPA_POS_DATA as 
(select data_src_id,count(distinct ac_Sk)   as POS_COUNT			
from PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION 			
where  CALENDAR_DATE >= (select MAX(DATA_LOAD_DATE) from  PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS WHERE DOMAIN_NAME='HOLDINGS' AND PE_DATA_LOAD_FINISHED='COMPLETED')
--and SPNSR_CODE='MRAMR'
group by data_src_id 			
order by data_src_id    ),

NPF_POS_DATA AS
(select ac.data_src_id ,count(distinct pos.ac_sk)	as NPF_POS_COUNT		
from PROD_WPA_HOLDINGS_DB.CORE.npf_position pos			
INNER JOIN  (SELECT			
		DISTINCT ac.AC_SK	,ac.data_src_id
	FROM		
		PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT ac	
		INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS als ON ac.ac_sk = als.ac_sk	
		INNER JOIN PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER cus ON cus.cust_sk = als.cust_sk	
		AND als.cust_sk = cus.cust_sk	
		AND cus.cust_name is not null	
        --and CUS.SPNSR_CODE='MRAMR'
) ac 			
ON ac.ac_sk = pos.ac_Sk 			
AND valn_as_of_Date = (select MAX(DATA_LOAD_DATE) from  PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS WHERE DOMAIN_NAME='HOLDINGS' AND PE_DATA_LOAD_FINISHED='COMPLETED')		
group by ac.data_src_id 
ORDER BY 1	),

POS_SUM_RESULT as (SELECT
   COALESCE(s.data_src_id, t.data_src_id) AS SOURCE_ID,
   COALESCE(s.WPA_POSN_VAL_CAL, 0) AS WPA_COUNT,
   COALESCE(t.NPF_POSN_SUM, 0) AS NPF_COUNT,
   CASE
     WHEN s.WPA_POSN_VAL_CAL = t.NPF_POSN_SUM THEN 'PASS'
     ELSE 'FAIL'
   END AS STATUS
 FROM 
 WPA_POS_SUM_DATA s
 FULL OUTER JOIN NPF_POS_SUM_DATA t
  ON s.data_src_id = t.data_src_id
),
POSITION_RESULT as (SELECT
   COALESCE(s.data_src_id, t.data_src_id) AS SOURCE_ID,
   COALESCE(s.POS_COUNT, 0) AS WPA_COUNT,
   COALESCE(t.NPF_POS_COUNT, 0) AS NPF_COUNT,
   CASE
     WHEN s.POS_COUNT >= t.NPF_POS_COUNT THEN 'PASS'
     ELSE 'FAIL'
   END AS STATUS
 FROM WPA_POS_DATA s
 FULL OUTER JOIN NPF_POS_DATA t ON s.data_src_id = t.data_src_id
),
FINAL_RESULT as (
SELECT 'POSITION_SUM' as Table_validation , DTD_DAY_DT as DATA_LOAD_DATE ,R.* FROM POS_SUM_RESULT R JOIN RUN_DAY D ON 1=1
WHERE 
(d.DTD_DAY_ABBR NOT IN ('Sat','Sun'))
OR 
(d.DTD_DAY_ABBR IN ('Sat','Sun')
AND R.SOURCE_ID IN (8,15)
)
UNION ALL
SELECT 'Position' as Table_validation , DTD_DAY_DT as DATA_LOAD_DATE ,R.* FROM POSITION_RESULT R JOIN RUN_DAY D ON 1=1
WHERE 
(d.DTD_DAY_ABBR NOT IN ('Sat','Sun'))
OR 
(d.DTD_DAY_ABBR IN ('Sat','Sun')
AND R.SOURCE_ID IN (8,15)
))

SELECT * FROM FINAL_RESULT ORDER BY Table_validation,SOURCE_ID)
;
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
create or replace view PROD_ANALYTICS_DB.WPA.WCA_MDW_F_HLDNGS_VW_NPF(
	AMF_SPNSR_CD,
	AMF_INSTR_ID,
	AMF_AC_ID,
	AMF_HLDNGS_F_SID,
	AMF_CLNT_ACCNTS_SID,
	AMF_ASSET_SID,
	AMF_CRNCY_SID,
	AMF_SRC_SYSTM_SID,
	AMF_WP_RPTNG_AS_OF_SID,
	AMF_VALN_AS_OF_SID,
	AMF_AC_SK,
	AMF_CUST_SK,
	AMF_LDGR_ID,
	AMF_WP_RPTNG_AS_OF_DT,
	AMF_VALN_AS_OF_DATE_DT,
	AMF_VALN_RUN_DT,
	AMF_AST_ISS_TYPE,
	AMF_SHR_AMT,
	AMF_NPF_ORIG_FACE_AMT,
	AMF_ADJ_BAS_BSE_AMT,
	AMF_ADJ_BAS_LCL_AMT,
	AMF_ANN_EST_INC_AMT,
	AMF_CB_BSE_WITH_ACCR_AMT,
	AMF_CB_LCL_WITH_ACCR_AMT,
	AMF_EXCH_RT_AMT,
	AMF_EXPS_PYBL_BSE_AMT,
	AMF_EXPS_PYBL_LCL_AMT,
	AMF_INC_RCVBL_BSE_AMT,
	AMF_INC_RCVBL_LCL_AMT,
	AMF_LOC_COMMT_AMT,
	AMF_MKT_PRC_LCL_AMT,
	AMF_MV_BSE_AMT,
	AMF_BSE_ACCR_AMT,
	AMF_MV_BSE_ACCR_AMT,
	AMF_LCL_ACCR_AMT,
	AMF_MV_LCL_ACCR_AMT,
	AMF_MV_LCL_AMT,
	AMF_PRV_MNTH_INC_RCVBL_BAS_AMT,
	AMF_PRV_MNTH_INC_RCVBL_LCL_AMT,
	AMF_PRV_MNTH_MV_BAS_AMT,
	AMF_PRV_MNTH_MV_BAS_LCL_AMT,
	AMF_PRV_MV_BAS_AMT,
	AMF_PRV_MV_INC_RCVBL_BAS_AMT,
	AMF_PRV_MV_INC_RCVBL_LCL_AMT,
	AMF_PRV_MV_LCL_AMT,
	AMF_ROR_COST_AMT,
	AMF_ROR_MKT_AMT,
	AMF_UNRL_MV_GNLS_AMT,
	AMF_UNRL_TOT_GNLS_AMT,
	AMF_UNRL_TRANS_GNLS_AMT,
	AMF_PREV_DAY_MV_BSE_AMT,
	AMF_INC_CASH_BAL_AMT,
	AMF_PRIN_CASH_BAL_AMT,
	AMF_RESV_CASH_BAL_AMT,
	AMF_WTD_MV_BSE_AMT,
	AMF_MTD_MV_BSE_AMT,
	AMF_QTD_MV_BSE_AMT,
	AMF_YTD_MV_BSE_AMT,
	AMF_NPF_DPS_CUR_LDGR_BAL_AMT,
	AMF_NPF_DPS_CUR_AVAL_BAL_AMT,
	AMF_NPF_DPS_CLS_LDGR_BAL_AMT,
	AMF_NPF_DPS_INT_PAID_YTD_AMT,
	AMF_NPF_DPS_TAX_HLD_YTD_AMT,
	AMF_NPF_DPS_BEG_MTH_BAL_AMT,
	AMF_NPF_LN_ORIG_INSTL_AMT,
	AMF_NPF_LN_PMT_DUE_AMT,
	AMF_NPF_LN_PMT_DUE_DT,
	AMF_NPF_LN_PAYOFF_AMT,
	AMF_NPF_LN_ESCROW_AMT,
	AMF_NPF_LN_PRINC_INT_AMT,
	AMF_NPF_LN_CR_LIM_AMT,
	AMF_NPF_LN_AVAIL_CR_AMT,
	AMF_NPF_LN_COMMT_EXP_DT,
	AMF_NPF_LN_INT_ACCR_AMT,
	AMF_NPF_LN_REPRICE_DT,
	AMF_NPF_LN_NOT_PD_AMT,
	AMF_NPF_LN_PMI_AMT,
	AMF_NPF_LN_PRIN_AMT,
	AMF_NPF_LN_INT_AMT,
	AMF_NPF_LN_LIAB_AMT,
	AMF_NPF_LN_MATUR_DT,
	AMF_NPF_LN_TOT_PMT_DUE_AMT,
	AMF_NPF_DPS_APR_RT_PCT,
	AMF_NPF_DPS_APY_RT_PCT,
	AMF_NPF_DPS_LST_PER_APY_PCT,
	AMF_NPF_LN_APR_RT_PCT,
	AMF_SET_ID,
	AMF_CRT_BY,
	AMF_CRT_DT,
	AMF_MOD_BY,
	AMF_MOD_DT,
	AMF_DSPLY_FLG,
	CASH_DCDE,
	CNTRY_DCDE,
	CURR_DCDE,
	MV_TOT_FLAG,
	GL_CHAR_AC_ID,
	GL_AC_SEQ_NBR,
	FINSRL_TYP,
	MV_OVRD_FLG,
	VERIF_IND_FLAG,
	ACTV_TYPE_INDC,
	PRC_DT,
	SRC_UPD_TS,
	POSITION_SK,
	ACX_SUP_CATG_DESC,
	ACX_SUB_CATG_DESC,
	LOAN_NUM_ID,
	COMMT_NUM_ID,
	LIAB_AMT,
	JOIN_CASH_DCDE,
	JOIN_AMF_AST_ISS_TYPE,
	JOIN_GL_CHAR_AC_ID,
	JOIN_GL_AC_SEQ_NBR,
	ASSET_CATGRY_SID
) as
select
SPNSR_CODE AMF_SPNSR_CD,
INSTR_ID AMF_INSTR_ID,
AC_ID AMF_AC_ID,
TO_NUMBER(null) AMF_HLDNGS_F_SID,
ABS(HASH(CUST_SK||AC_SK))  AMF_CLNT_ACCNTS_SID,
ABS(HASH(INSTR_ID)) AMF_ASSET_SID,
ABS(HASH(CURR_DCDE)) AMF_CRNCY_SID,
DATA_SRC_ID AMF_SRC_SYSTM_SID,
TO_NUMBER(TO_CHAR(CALENDAR_DATE,'YYYYMMDD')) AMF_WP_RPTNG_AS_OF_SID,
TO_NUMBER(TO_CHAR(VALN_AS_OF_DATE,'YYYYMMDD')) AMF_VALN_AS_OF_SID,
AC_SK AMF_AC_SK,
CUST_SK AMF_CUST_SK,
LDGR_ID AMF_LDGR_ID,
TO_DATE(CALENDAR_DATE) AMF_WP_RPTNG_AS_OF_DT,
TO_DATE(SUBSTR(VALN_AS_OF_DATE,1,10)) AMF_VALN_AS_OF_DATE_DT,
TO_DATE(SUBSTR(VALN_RUN_TIME,1,10)) AMF_VALN_RUN_DT,
AST_ISS_TYPE AMF_AST_ISS_TYPE,
SHR_HLD AMF_SHR_AMT,
ORIG_FACE_AMT AMF_NPF_ORIG_FACE_AMT,
ADJ_BAS_BSE_AMT AMF_ADJ_BAS_BSE_AMT,
ADJ_BAS_LCL_AMT AMF_ADJ_BAS_LCL_AMT,
ANN_EST_INC_AMT AMF_ANN_EST_INC_AMT,
(NVL(ADJ_BAS_BSE_AMT,0)+NVL(INC_RCVBL_BSE_AMT,0)+NVL(EXPS_PYBL_BSE_AMT,0)) AMF_CB_BSE_WITH_ACCR_AMT ,
(NVL(ADJ_BAS_LCL_AMT,0)+NVL(INC_RCVBL_BSE_AMT,0)+NVL(EXPS_PYBL_LCL_AMT,0))  AMF_CB_LCL_WITH_ACCR_AMT,
EXCH_RT_AMT AMF_EXCH_RT_AMT,
EXPS_PYBL_BSE_AMT AMF_EXPS_PYBL_BSE_AMT,
EXPS_PYBL_LCL_AMT AMF_EXPS_PYBL_LCL_AMT,
INC_RCVBL_BSE_AMT AMF_INC_RCVBL_BSE_AMT,
INC_RCVBL_LCL_AMT  AMF_INC_RCVBL_LCL_AMT,
0 AMF_LOC_COMMT_AMT,
MKT_PRC_LCL_AMT  AMF_MKT_PRC_LCL_AMT,
MV_BSE_AMT   AMF_MV_BSE_AMT ,
NVL(INC_RCVBL_BSE_AMT, 0) + NVL(EXPS_PYBL_BSE_AMT, 0) AMF_BSE_ACCR_AMT,
NVL(MV_BSE_AMT, 0) + NVL(INC_RCVBL_BSE_AMT, 0) + NVL(EXPS_PYBL_BSE_AMT, 0)     AMF_MV_BSE_ACCR_AMT,
NVL(INC_RCVBL_LCL_AMT, 0) + NVL(EXPS_PYBL_LCL_AMT, 0) AMF_LCL_ACCR_AMT,
NVL(MV_LCL_AMT, 0) + NVL(INC_RCVBL_LCL_AMT, 0) + NVL(EXPS_PYBL_LCL_AMT, 0)  AMF_MV_LCL_ACCR_AMT,
MV_LCL_AMT AMF_MV_LCL_AMT,
0 AMF_PRV_MNTH_INC_RCVBL_BAS_AMT,
0 AMF_PRV_MNTH_INC_RCVBL_LCL_AMT,
0 AMF_PRV_MNTH_MV_BAS_AMT,
0 AMF_PRV_MNTH_MV_BAS_LCL_AMT,
0 AMF_PRV_MV_BAS_AMT,
0 AMF_PRV_MV_INC_RCVBL_BAS_AMT,
0 AMF_PRV_MV_INC_RCVBL_LCL_AMT,
0 AMF_PRV_MV_LCL_AMT,
ROR_COST_AMT AMF_ROR_COST_AMT,
ROR_MKT_AMT AMF_ROR_MKT_AMT,
UNRL_MV_GNLS_AMT AMF_UNRL_MV_GNLS_AMT,
UNRL_TOT_GNLS_AMT AMF_UNRL_TOT_GNLS_AMT,
UNRL_TRANS_GNLS_AMT AMF_UNRL_TRANS_GNLS_AMT,
0 AMF_PREV_DAY_MV_BSE_AMT,
CASE WHEN ((UPPER(ACX_SUB_CATG_DESC)=UPPER('Funds - Short Term Investment')  or UPPER(ACX_SUB_CATG_DESC)=UPPER('Cash') or UPPER(ACX_SUB_CATG_DESC)= UPPER('Invested Cash'))
and UPPER(ACX_SUP_CATG_DESC) =UPPER('Cash and Cash Equivalents')
and  UPPER(CASH_DCDE) = 'I'
)
THEN  mv_bse_amt ELSE 0 END AMF_INC_CASH_BAL_AMT
,CASE WHEN ((UPPER(ACX_SUB_CATG_DESC)=UPPER('Funds - Short Term Investment')  or UPPER(ACX_SUB_CATG_DESC)=UPPER('Cash') or UPPER(ACX_SUB_CATG_DESC)= UPPER('Invested Cash'))
and UPPER(ACX_SUP_CATG_DESC) =UPPER('Cash and Cash Equivalents')
and  UPPER(CASH_DCDE) = 'P' )
THEN mv_bse_amt ELSE 0 END AMF_PRIN_CASH_BAL_AMT
,CASE WHEN ((UPPER(ACX_SUB_CATG_DESC)=UPPER('Funds - Short Term Investment')  or UPPER(ACX_SUB_CATG_DESC)=UPPER('Cash') or UPPER(ACX_SUB_CATG_DESC)= UPPER('Invested Cash'))
and UPPER(ACX_SUP_CATG_DESC) = UPPER('Cash and Cash Equivalents')
and  UPPER(CASH_DCDE) = 'R' )
THEN mv_bse_amt ELSE 0 END AMF_RESV_CASH_BAL_AMT,
0 AMF_WTD_MV_BSE_AMT,
0 AMF_MTD_MV_BSE_AMT,
0 AMF_QTD_MV_BSE_AMT,
0 AMF_YTD_MV_BSE_AMT,
CUR_LDGR_BAL_AMT AMF_NPF_DPS_CUR_LDGR_BAL_AMT,
CUR_AVAIL_BAL_AMT AMF_NPF_DPS_CUR_AVAL_BAL_AMT,
CLOSE_LDGR_BAL_AMT AMF_NPF_DPS_CLS_LDGR_BAL_AMT,
INT_PD_YTD_AMT AMF_NPF_DPS_INT_PAID_YTD_AMT,
TXW_YTD_AMT AMF_NPF_DPS_TAX_HLD_YTD_AMT,
0 AMF_NPF_DPS_BEG_MTH_BAL_AMT,
ORIG_INSTL_LOAN_AMT AMF_NPF_LN_ORIG_INSTL_AMT,
PMT_DUE_AMOUNT AMF_NPF_LN_PMT_DUE_AMT,
PMT_DUE_DATE AMF_NPF_LN_PMT_DUE_DT,
PAYOFF_AMT AMF_NPF_LN_PAYOFF_AMT,
ESCROW_AMT AMF_NPF_LN_ESCROW_AMT,
PRIN_AMT AMF_NPF_LN_PRINC_INT_AMT,
CR_LIM_AMT AMF_NPF_LN_CR_LIM_AMT,
AVAIL_CR_AMT AMF_NPF_LN_AVAIL_CR_AMT,
COMMT_EXP_DATE AMF_NPF_LN_COMMT_EXP_DT,
int_accr_amt AMF_NPF_LN_INT_ACCR_AMT,
REPRICE_DATE AMF_NPF_LN_REPRICE_DT,
NOT_PD_AMT AMF_NPF_LN_NOT_PD_AMT,
PMI_AMT AMF_NPF_LN_PMI_AMT,
PRIN_AMT AMF_NPF_LN_PRIN_AMT,
INT_AMT AMF_NPF_LN_INT_AMT,
0 AMF_NPF_LN_LIAB_AMT,
LN_MATUR_DATE AMF_NPF_LN_MATUR_DT,
PMT_DUE_AMOUNT AMF_NPF_LN_TOT_PMT_DUE_AMT,
0 AMF_NPF_DPS_APR_RT_PCT,
DPS_APY_RT_AMT AMF_NPF_DPS_APY_RT_PCT,
DPS_APY_RT_LST_PER_AMT AMF_NPF_DPS_LST_PER_APY_PCT,
LN_APR_RT_AMT AMF_NPF_LN_APR_RT_PCT,
1 AMF_SET_ID,
UPD_BY AMF_CRT_BY,
CREAT_TM AMF_CRT_DT,
UPD_BY AMF_MOD_BY,
UPD_TM AMF_MOD_DT,
'Y' AMF_DSPLY_FLG,
CASH_DCDE,
CNTRY_DCDE,
CURR_DCDE,
MV_TOT_FLAG,
GL_CHAR_AC_ID,
GL_AC_SEQ_NBR,
FINSRL_TYP,
MV_OVRD_FLG,
VERIF_IND_FLAG,
ACTV_TYPE_INDC,
PRC_DT,
SRC_UPD_TS,
TO_NUMBER(POSITION_SK) POSITION_SK,
ACX_SUP_CATG_DESC,
ACX_SUB_CATG_DESC
,LOAN_NUM_ID
,COMMT_NUM_ID
 ,LIAB_AMT
      
      
      
      ,NVL(CASH_DCDE    ,'X')      JOIN_CASH_DCDE
      ,NVL(AST_ISS_TYPE ,'X')      JOIN_AMF_AST_ISS_TYPE
      ,NVL(GL_CHAR_AC_ID,0)        JOIN_GL_CHAR_AC_ID
      ,NVL(GL_AC_SEQ_NBR,0)        JOIN_GL_AC_SEQ_NBR
      ,ABS(HASH(AST_ISS_TYPE)) ASSET_CATGRY_SID

from PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION POS






left outer join  PROD_ANALYTICS_DB.WPA.WCA_WPA_MDW_D_AST_CTG_VW_NPF AST
on  AST. ACX_RPTG_TYPE = 'WLT'
AND AST.ACX_ISS_TYPE   = POS.AST_ISS_TYPE;
create or replace view PROD_ANALYTICS_DB.WPA.WCA_MDW_VALN_MGR_MV_NPF(
	VME_SPNSR_CD,
	VME_NPF_DATA_LOADED_DT,
	VME_NPF_DL_SDT,
	VME_NPF_DL_EDT,
	VME_AC_SK,
	VME_CUST_SK,
	VME_VALN_AS_OF_DATE_DT,
	VME_VALN_RUN_TIME_DT,
	VME_VALN_FREQ_CD,
	VME_DATA_SRC_ID,
	VME_VALN_APPR_FLG,
	MAX_DT
) as 
    SELECT 
    VME_SPNSR_CD,
	VME_NPF_DATA_LOADED_DT,
	VME_NPF_DL_SDT,
	VME_NPF_DL_EDT,
	VME_AC_SK,
	VME_CUST_SK,
	VME_VALN_AS_OF_DATE_DT,
	VME_VALN_RUN_TIME_DT,
	VME_VALN_FREQ_CD,
	VME_DATA_SRC_ID,
	VME_VALN_APPR_FLG,
	MAX_DT
    FROM (
    WITH max_dates AS (
    SELECT
        SPNSR_CODE AS VME_SPNSR_CD,
        DATA_SRC_ID AS VME_DATA_SRC_ID,
        TO_DATE(MAX(CALENDAR_DATE)) AS max_dt
    FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL
    GROUP BY SPNSR_CODE, DATA_SRC_ID
)
SELECT
    aa.SPNSR_CODE AS VME_SPNSR_CD,
    TO_DATE(aa.CALENDAR_DATE) AS VME_NPF_DATA_LOADED_DT,
    CASE
        WHEN TO_DATE(aa.CALENDAR_DATE) = md.max_dt - 1 THEN 'LAST AVAILABLE DATE'
        ELSE TO_CHAR(TO_DATE(aa.CALENDAR_DATE) + 1, 'YYYY-MM-DD')
    END AS VME_NPF_DL_SDT,
    CASE
        WHEN TO_DATE(aa.CALENDAR_DATE) = md.max_dt THEN 'LAST AVAILABLE DATE'
        ELSE TO_CHAR(TO_DATE(aa.CALENDAR_DATE), 'YYYY-MM-DD')
    END AS VME_NPF_DL_EDT,
    aa.AC_SK AS VME_AC_SK,
    aa.CUST_SK AS VME_CUST_SK,
    aa.VALN_AS_OF_DATE AS VME_VALN_AS_OF_DATE_DT,
    aa.VALN_RUN_TIME AS VME_VALN_RUN_TIME_DT,
    aa.VALN_FREQ_DCDE AS VME_VALN_FREQ_CD,
    aa.DATA_SRC_ID AS VME_DATA_SRC_ID,
    aa.VALN_APPR_FLAG AS VME_VALN_APPR_FLG,
    md.max_dt
FROM PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL aa
JOIN max_dates md
    ON aa.SPNSR_CODE = md.VME_SPNSR_CD
    AND aa.DATA_SRC_ID = md.VME_DATA_SRC_ID
    );
create or replace view PROD_ANALYTICS_DB.WPA.WCA_WPA_MDW_F_TRANSACTION_PERIODIC_VW_NPF(
	TMF_START_DT,
	TMF_START_VALN_RUN_TIME,
	TMF_END_DT,
	TMF_END_VALN_RUN_TIME,
	TMF_REPORTING_TYPE,
	TMF_SPNSR_CD,
	TMF_AC_ID,
	TMF_TRNSCTN_F_SID,
	TMF_TRNSCTN_DFNTN_SID,
	TMF_CLNT_ACCNTS_SID,
	TMF_ASSET_SID,
	TMF_CRNCY_SID,
	TMF_SRC_SYSTM_SID,
	TMF_RPT_INCL_DATE_TIME_TRD_SID,
	TMF_TRAN_ID,
	TMF_SRC_TRN_SK,
	TMF_TRN_SEQ_ID,
	TMF_TRAN_SRC_FL,
	TMF_EV_CD,
	TMF_AC_SK,
	TMF_CUST_SK,
	TMF_TRAN_LONG_DESC,
	TMF_RPT_INCL_DATE_TIME_TRD_DT,
	TMF_TRAN_PROC_TS,
	TMF_VALN_AS_OF_DATE_DT,
	TMF_VALN_RUN_TIME_DT,
	TMF_VALN_FREQ_CD,
	TMF_REVG_ENTR_DATE_TIME_DT,
	TMF_REVD_ENTR_DATE_TIME_DT,
	TMF_TRAN_SETTLE_DATE_DT,
	TMF_REVL_DATE_TIME_DT,
	TMF_WP_SHR_HLD_NBR,
	TMF_NPF_GR_CASH_LCL_AMT,
	TMF_NPF_GR_CASH_BSE_AMT,
	TMF_NPF_NET_CASH_LCL_AMT,
	TMF_NPF_BAS_LCL_AMT,
	TMF_NPF_BAS_BSE_AMT,
	TMF_NPF_ACCR_INC_LCL_AMT,
	TMF_NPF_ACCR_INC_BSE_AMT,
	TMF_NPF_ORIG_FACE_AMT,
	TMF_NPF_WASH_ADJ_AMT,
	TMF_NPF_FED_TX_WITHLD_LCL_AMT,
	TMF_NPF_FED_TX_WITHLD_BSE_AMT,
	TMF_NPF_ST_TX_WITHLD_LCL_AMT,
	TMF_NPF_ST_TX_WITHLD_BSE_AMT,
	TMF_NPF_NRA_TX_WITHLD_LCL_AMT,
	TMF_NPF_NRA_TX_WITHLD_BSE_AMT,
	TMF_NPF_NET_NFS_CASH_LCL_AMT,
	TMF_NPF_NET_NFS_CASH_BSE_AMT,
	TMF_WP_ADJ_AMT,
	TMF_WP_LNG_TOT_GNLS_BSE_AMT,
	TMF_WP_SHR_AMT,
	TMF_WP_SHRT_TOT_GNLS_BSE_AMT,
	TMF_WP_COST_BSE_CURR,
	TMF_WP_MV_GNLS_BSE_AMT,
	TMF_WP_TRNSL_GNLS_BSE_AMT,
	TMF_WP_TOT_GN_BSE_AMT,
	TMF_WP_TOT_LS_BSE_AMT,
	TMF_WP_TRAN_BSE_INC_AMT,
	TMF_WP_TRAN_BSE_PRIN_AMT,
	TMF_WP_COST_LCL_CURR,
	TMF_WP_MV_GNLS_LCL_AMT,
	TMF_WP_TRNSL_GNLS_LCL_AMT,
	TMF_WP_TOT_GN_LCL_AMT,
	TMF_WP_TOT_LS_LCL_AMT,
	TMF_WP_TRAN_LCL_INC_AMT,
	TMF_WP_TRAN_LCL_PRIN_AMT,
	TMF_WP_TOT_GNLS_BSE_AMT,
	TMF_WP_TRAN_BSE_AMT,
	TMF_WP_TRAN_LCL_AMT,
	TMF_WP_NET_CASH_BSE_AMT,
	TMF_CRT_BY,
	TMF_CRT_DT,
	TMF_MOD_BY,
	TMF_MOD_DT,
	TMF_SET_ID,
	TMF_INSTR_ID,
	TMF_NPF_DPS_CASH_IN_AMT,
	TMF_NPF_DPS_CASH_OUT_AMT,
	TMF_TRD_PRC_LCL_AMT,
	TMF_TRD_PRC_BSE_AMT,
	TMF_REVL_TYPE_DCDE,
	TMF_FX_REC_TYPE,
	TMF_CNTRT_SET_DATE_TIME,
	TMF_ACTL_SET_DATE_TIME,
	TMF_TOT_TRAN_AMT_BSE,
	TMF_TOT_TRAN_AMT_LCL,
	TMF_TOT_END_BAL_BSE,
	TMF_ASST_LIAB_TYPE,
	TMF_CINS_ID,
	TMF_EXEC_BKR_ID,
	TMF_EXEC_BKR_DESC,
	TMF_RECOG_DATE_TIME,
	TMF_STATUS,
	TMF_PMM_TRAN_SK,
	TMF_PERIODIC_FL,
	CASH_DCDE,
	TMF_TRAN_SRC_APP,
	TMF_TRAN_SRC_APP_DESC,
	TMF_MDC_TRAN_SK,
	ASSET_CATGRY_SID
) as

SELECT *
FROM
(



WITH



BEG_DT_QRY
AS
(
SELECT TO_DATE(NPF_CALENDAR_DATE) AS NPF_CALENDAR_DATE
FROM
     PROD_WPA_TRANSACTION_DB.CORE.WPA_CALENDAR_LOAD DT
WHERE NPF_CALENDAR_DATE >= ADD_MONTHS(CURRENT_DATE(),-48)
AND NPF_CALENDAR_DATE <= CURRENT_DATE()
)
,



INPUT_PARAM
AS
(
SELECT
       BEG_DT_QRY.NPF_CALENDAR_DATE     START_DT
      ,TO_DATE(POSN_SUM_END.CALENDAR_DATE) END_DT
      ,POSN_SUM.SPNSR_CODE              SPNSR_CD
      ,POSN_SUM.CUST_SK                 CUST_SK
      ,POSN_SUM.AC_SK                   AC_SK
      ,POSN_SUM.AC_ID                   AC_ID
      ,'P'                              REPORTING_TYPE



       ,CASE
          WHEN TO_DATE(POSN_SUM.VALN_AS_OF_DATE) = TO_DATE(POSN_SUM_END.VALN_AS_OF_DATE)
          THEN TO_DATE(POSN_SUM.VALN_AS_OF_DATE) - 1
          ELSE TO_DATE(POSN_SUM.CALENDAR_DATE)
        END                            START_DATE

       ,TO_DATE(POSN_SUM_END.CALENDAR_DATE)     END_DATE
       ,POSN_SUM_END.VALN_RUN_TIME     END_VALN_RUN_TIME

FROM
      BEG_DT_QRY
     ,PROD_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM
     ,PROD_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM_END

WHERE 1=1
AND TO_DATE(POSN_SUM.CALENDAR_DATE)      = BEG_DT_QRY.NPF_CALENDAR_DATE - 1

AND POSN_SUM.CUST_SK            = POSN_SUM_END.CUST_SK
AND POSN_SUM.AC_SK              = POSN_SUM_END.AC_SK
AND POSN_SUM.SPNSR_CODE         = POSN_SUM_END.SPNSR_CODE
AND POSN_SUM.DATA_SRC_ID        = POSN_SUM_END.DATA_SRC_ID
AND TO_DATE(POSN_SUM.CALENDAR_DATE) <= TO_DATE(POSN_SUM_END.CALENDAR_DATE)
)



SELECT
       DISTINCT

       TO_DATE(INPUT_PARAM.START_DT)                                                  TMF_START_DT
      ,POSN_SUM_START.VALN_RUN_TIME                                                   TMF_START_VALN_RUN_TIME
      ,TO_DATE(INPUT_PARAM.END_DT)                                                    TMF_END_DT
      ,INPUT_PARAM.END_VALN_RUN_TIME                                                  TMF_END_VALN_RUN_TIME
      ,INPUT_PARAM.REPORTING_TYPE                                                     TMF_REPORTING_TYPE
      ,INPUT_PARAM.SPNSR_CD                                                           TMF_SPNSR_CD
      ,INPUT_PARAM.AC_ID                                                              TMF_AC_ID



      ,TO_NUMBER(NULL)                                                                TMF_TRNSCTN_F_SID
      ,TO_NUMBER(ABS(HASH(TRAN.TRAN_CODE||TO_NUMBER(TRAN.DATA_SRC_ID))))              TMF_TRNSCTN_DFNTN_SID
      ,ABS(HASH(TRAN.CUST_SK||TRAN.AC_SK))                                            TMF_CLNT_ACCNTS_SID
      ,ABS(HASH(TRAN.INSTR_ID))                                                       TMF_ASSET_SID
      ,ABS(HASH(TRAN.CURR_DCDE))                                                      TMF_CRNCY_SID
      ,TRAN.DATA_SRC_ID                                                               TMF_SRC_SYSTM_SID
      ,TO_NUMBER(TO_CHAR(TO_DATE(SUBSTR(TRAN.RPT_INCL_DATE_TIME,1,10)),'YYYYMMDD'))   TMF_RPT_INCL_DATE_TIME_TRD_SID

      ,TRAN.TRAN_ID                                                                   TMF_TRAN_ID
      ,TRAN.TRANSACTION_SK                                                            TMF_SRC_TRN_SK
      ,TRAN.SEQ_NUM                                                                   TMF_TRN_SEQ_ID
      ,TRAN.TRN_SRC_FLAG                                                              TMF_TRAN_SRC_FL
      ,TRAN.EV_DCDE                                                                   TMF_EV_CD
      ,TRAN.AC_SK                                                                     TMF_AC_SK
      ,TRAN.CUST_SK                                                                   TMF_CUST_SK
      ,TRAN.TRAN_LONG_DESC                                                            TMF_TRAN_LONG_DESC
      ,TO_DATE((SUBSTR(TRAN.RPT_INCL_DATE_TIME,1,10)))                                TMF_RPT_INCL_DATE_TIME_TRD_DT
      ,TRAN.TRAN_PROC_TIME                                                            TMF_TRAN_PROC_TS
      ,TO_DATE(NULL)                                                                  TMF_VALN_AS_OF_DATE_DT
      ,TO_DATE(NULL)                                                                  TMF_VALN_RUN_TIME_DT
      ,TRAN.VALN_FREQ_DCDE_FLG                                                        TMF_VALN_FREQ_CD
      ,TRAN.REVG_ENTR_DATE_TIME                                                       TMF_REVG_ENTR_DATE_TIME_DT
      ,TRAN.REVD_ENTR_DATE_TIME                                                       TMF_REVD_ENTR_DATE_TIME_DT
      ,TO_DATE((SUBSTR(TRAN.CNTRT_SET_DATE_TIME,1,10)))                               TMF_TRAN_SETTLE_DATE_DT
      ,TRAN.REVL_DATE_TIME                                                            TMF_REVL_DATE_TIME_DT
      ,TRAN.SHR_AMT                                                                   TMF_WP_SHR_HLD_NBR
      ,TRAN.GR_CASH_LCL_AMT                                                           TMF_NPF_GR_CASH_LCL_AMT
      ,TRAN.GR_CASH_BSE_AMT                                                           TMF_NPF_GR_CASH_BSE_AMT
      ,TRAN.NET_CASH_LCL_AMT                                                          TMF_NPF_NET_CASH_LCL_AMT
      ,TRAN.BAS_LCL_AMT                                                               TMF_NPF_BAS_LCL_AMT
      ,TRAN.BAS_BSE_AMT                                                               TMF_NPF_BAS_BSE_AMT
      ,TRAN.ACCR_INC_LCL_AMT                                                          TMF_NPF_ACCR_INC_LCL_AMT
      ,TRAN.ACCR_INC_BSE_AMT                                                          TMF_NPF_ACCR_INC_BSE_AMT
      ,TRAN.ORIG_FACE_AMT                                                             TMF_NPF_ORIG_FACE_AMT
      ,TRAN.WASH_ADJ_AMT                                                              TMF_NPF_WASH_ADJ_AMT
      ,TRAN.FED_TX_WITHLD_LCL_AMT                                                     TMF_NPF_FED_TX_WITHLD_LCL_AMT
      ,TRAN.FED_TX_WITHLD_BSE_AMT                                                     TMF_NPF_FED_TX_WITHLD_BSE_AMT
      ,TRAN.ST_TX_WITHLD_LCL_AMT                                                      TMF_NPF_ST_TX_WITHLD_LCL_AMT
      ,TRAN.ST_TX_WITHLD_BSE_AMT                                                      TMF_NPF_ST_TX_WITHLD_BSE_AMT
      ,TRAN.NRA_TX_WITHLD_LCL_AMT                                                     TMF_NPF_NRA_TX_WITHLD_LCL_AMT
      ,TRAN.NRA_TX_WITHLD_BSE_AMT                                                     TMF_NPF_NRA_TX_WITHLD_BSE_AMT
      ,TRAN.NET_NFS_CASH_LCL_AMT                                                      TMF_NPF_NET_NFS_CASH_LCL_AMT
      ,TO_NUMBER(NULL)                                                                TMF_NPF_NET_NFS_CASH_BSE_AMT
      ,TRAN.WASH_ADJ_AMT                                                              TMF_WP_ADJ_AMT
      ,TRAN.LONG_TOT_GNLS_BSE_AMT                                                     TMF_WP_LNG_TOT_GNLS_BSE_AMT
      ,TRAN.SHR_AMT                                                                   TMF_WP_SHR_AMT
      ,TRAN.SHORT_TOT_GNLS_BSE_AMT                                                    TMF_WP_SHRT_TOT_GNLS_BSE_AMT
      ,TRAN.BAS_BSE_AMT                                                               TMF_WP_COST_BSE_CURR
      ,TRAN.MV_GNLS_BSE_AMT                                                           TMF_WP_MV_GNLS_BSE_AMT
      ,TRAN.TRNSL_GNLS_BSE_AMT                                                        TMF_WP_TRNSL_GNLS_BSE_AMT
      ,TRAN.TOT_GN_BSE_AMT                                                            TMF_WP_TOT_GN_BSE_AMT
      ,TRAN.TOT_LS_BSE_AMT                                                            TMF_WP_TOT_LS_BSE_AMT
      ,TRAN.INC_TRAN_AMT_BSE                                                          TMF_WP_TRAN_BSE_INC_AMT
      ,TRAN.PRIN_TRAN_AMT_BSE                                                         TMF_WP_TRAN_BSE_PRIN_AMT
      ,TRAN.BAS_LCL_AMT                                                               TMF_WP_COST_LCL_CURR
      ,(NVL(TRAN.MV_GNLS_BSE_AMT,0) * NVL(TRAN.EXCH_RT,0))                            TMF_WP_MV_GNLS_LCL_AMT
      ,TO_NUMBER(NULL)                                                                TMF_WP_TRNSL_GNLS_LCL_AMT
      ,TO_NUMBER(NULL)                                                                TMF_WP_TOT_GN_LCL_AMT
      ,TO_NUMBER(NULL)                                                                TMF_WP_TOT_LS_LCL_AMT
      ,TRAN.INC_TRAN_AMT_LCL                                                          TMF_WP_TRAN_LCL_INC_AMT
      ,TRAN.PRIN_TRAN_AMT_LCL                                                         TMF_WP_TRAN_LCL_PRIN_AMT
      ,TRAN.TOT_GNLS_BSE_AMT                                                          TMF_WP_TOT_GNLS_BSE_AMT
      ,TRAN.PURCH_SALE_BSE_AMT                                                        TMF_WP_TRAN_BSE_AMT
      ,TRAN.BAS_LCL_AMT                                                               TMF_WP_TRAN_LCL_AMT
      ,TRAN.NET_CASH_BSE_AMT                                                          TMF_WP_NET_CASH_BSE_AMT
      ,'ELT'                                                                          TMF_CRT_BY
      ,TO_DATE(NULL)                                                                  TMF_CRT_DT
      ,'ELT'                                                                          TMF_MOD_BY
      ,TO_DATE(NULL)                                                                  TMF_MOD_DT
      ,1                                                                              TMF_SET_ID

      ,TRAN.INSTR_ID                                                                  TMF_INSTR_ID
      ,TO_NUMBER(NULL)                                                                TMF_NPF_DPS_CASH_IN_AMT
      ,TO_NUMBER(NULL)                                                                TMF_NPF_DPS_CASH_OUT_AMT

      ,TRAN.TRD_PRC_LCL_AMT                                                           TMF_TRD_PRC_LCL_AMT
      ,TO_NUMBER(NULL)                                                                TMF_TRD_PRC_BSE_AMT
      ,TRAN.REVL_TYPE_DCDE                                                            TMF_REVL_TYPE_DCDE
      ,TRAN.FX_REC_TYPE                                                               TMF_FX_REC_TYPE





      ,TRAN.CNTRT_SET_DATE_TIME                                                       TMF_CNTRT_SET_DATE_TIME
      ,TRAN.ACTL_SET_DATE_TIME                                                        TMF_ACTL_SET_DATE_TIME
      ,TRAN.TOT_TRAN_AMT_BSE                                                          TMF_TOT_TRAN_AMT_BSE
      ,TRAN.TOT_TRAN_AMT_LCL                                                          TMF_TOT_TRAN_AMT_LCL
      ,TRAN.TOT_END_BAL_BSE                                                           TMF_TOT_END_BAL_BSE




      ,TRAN.ASST_LIAB_TYPE                                                            TMF_ASST_LIAB_TYPE



      ,TRAN.CINS_ID                                                                   TMF_CINS_ID





      ,TRAN.EXEC_BKR_ID                                                               TMF_EXEC_BKR_ID
      ,TRAN.EXEC_BKR_DESC                                                             TMF_EXEC_BKR_DESC
      ,TRAN.RECOG_DATE_TIME                                                           TMF_RECOG_DATE_TIME





,TO_CHAR(NULL) TMF_STATUS







      ,CASE
          WHEN SRC_APP = 'PMM' THEN SRC_TRAN_SK
          ELSE                      TO_CHAR(NULL)
        END  TMF_PMM_TRAN_SK





       ,TO_CHAR(NULL) TMF_PERIODIC_FL



       ,CASH_DCDE
       ,SRC_APP TMF_TRAN_SRC_APP
       ,CASE
          WHEN SRC_APP = 'MDC' THEN 'Mobile Deposit Capture'
          WHEN SRC_APP = 'PMM' THEN 'Money Movement'
          WHEN SRC_APP = 'NPF' THEN 'Northern Personal Financial Services'
          ELSE                      'Unknown'
        END TMF_TRAN_SRC_APP_DESC
      ,CASE
          WHEN SRC_APP = 'MDC' THEN TRAN.TRANSACTION_SK
          ELSE                      TO_NUMBER(NULL)
        END  TMF_MDC_TRAN_SK, ABS(HASH(AST_ISS_TYPE)) ASSET_CATGRY_SID
FROM
      INPUT_PARAM



INNER JOIN
      PROD_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM_START
ON
    POSN_SUM_START.CUST_SK       = INPUT_PARAM.CUST_SK
AND POSN_SUM_START.AC_SK         = INPUT_PARAM.AC_SK
AND TO_DATE(POSN_SUM_START.CALENDAR_DATE) = INPUT_PARAM.START_DATE
AND POSN_SUM_START.SPNSR_CODE    = INPUT_PARAM.SPNSR_CD



INNER JOIN
       PROD_WPA_TRANSACTION_DB.CORE.WPA_PE_TRAN TRAN
ON
    INPUT_PARAM.CUST_SK       = TRAN.CUST_SK
AND INPUT_PARAM.AC_SK         = TRAN.AC_SK
AND INPUT_PARAM.SPNSR_CD      = TRAN.SPNSR_CODE

AND POSN_SUM_START.CUST_SK    = TRAN.CUST_SK
AND POSN_SUM_START.AC_SK      = TRAN.AC_SK
AND POSN_SUM_START.SPNSR_CODE = TRAN.SPNSR_CODE


LEFT OUTER JOIN
     PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_PND_CASH    CASH_P
ON
    CASH_P.TRANSACTION_SK = TRAN.TRANSACTION_SK
AND TRAN.VALN_FREQ_DCDE_FLG = 'PP'

AND CASH_P.AC_SK            =  TRAN.AC_SK
AND CASH_P.AC_SK            =  INPUT_PARAM.AC_SK
AND CASH_P.VALN_FREQ_DCDE   = 'P'
AND DATE_TRUNC( 'DAY',  CASH_P.VALN_RUN_TIME)  = DATE_TRUNC( 'DAY',  INPUT_PARAM.END_VALN_RUN_TIME)
AND DATE_TRUNC( 'DAY',  CASH_P.VALN_AS_OF_DATE)= DATE_TRUNC( 'DAY',  INPUT_PARAM.END_DT)

WHERE  1 = 1
AND TO_DATE(POSN_SUM_START.CALENDAR_DATE) = INPUT_PARAM.START_DATE



AND TRAN.VALN_FREQ_DCDE_FLG IN ('P','IP','PP')

AND
    (
     (
      (    TRAN.VALN_FREQ_DCDE_FLG IN ( 'PP')
       AND CASH_P.TRANSACTION_SK IS NOT NULL
      )
     )
OR
     (
          TRAN.VALN_FREQ_DCDE_FLG IN ( 'P', 'IP')
      AND
         (
           (
                TRAN.DATA_SRC_ID = 1
            AND TRAN.TRN_SRC_FLAG = 'N'
            AND
                (
                 (
                      DATE_TRUNC( 'DAY', TO_DATE(TRAN.RPT_INCL_DATE_TIME,'YYYY-MM-DD HH.MI.SS AM'))  > POSN_SUM_START.VALN_AS_OF_DATE
                  AND DATE_TRUNC( 'DAY', TO_DATE(TRAN.RPT_INCL_DATE_TIME,'YYYY-MM-DD HH.MI.SS AM')) <= INPUT_PARAM.END_DT
                  AND DATE_TRUNC( 'DAY', TRAN.TRAN_PROC_TIME)                                       <= INPUT_PARAM.END_VALN_RUN_TIME
                  AND TRAN.EV_DCDE <> '00095'
                 )
                 OR
                 (
                      DATE_TRUNC( 'DAY', TO_DATE(TRAN.RPT_INCL_DATE_TIME,'YYYY-MM-DD HH.MI.SS AM')) <= POSN_SUM_START.VALN_AS_OF_DATE
                  AND DATE_TRUNC( 'DAY', TRAN.TRAN_PROC_TIME)                                        > POSN_SUM_START.VALN_RUN_TIME
                  AND DATE_TRUNC( 'DAY', TRAN.TRAN_PROC_TIME)                                       <= INPUT_PARAM.END_VALN_RUN_TIME
                 )
                )
            AND
                (
                 (    TRAN.EV_DCDE <> '00095'
                  AND TRAN.REVG_ENTR_DATE_TIME IS NULL
                 )

                 OR DATE_TRUNC( 'DAY', TRAN.REVD_ENTR_DATE_TIME) <= POSN_SUM_START.VALN_RUN_TIME
                 OR DATE_TRUNC( 'DAY', TRAN.REVG_ENTR_DATE_TIME) >  INPUT_PARAM.END_VALN_RUN_TIME
                )
           )

         OR
           (
            (
                TRAN.DATA_SRC_ID <> 1
             OR
                (
                     TRAN.DATA_SRC_ID  = 1
                 AND TRAN.TRN_SRC_FLAG = 'Y'
                )
            )

            AND DATE_TRUNC( 'DAY', TO_DATE(TRAN.RPT_INCL_DATE_TIME,'YYYY-MM-DD HH.MI.SS AM') ) >  POSN_SUM_START.VALN_AS_OF_DATE
            AND DATE_TRUNC( 'DAY', TO_DATE(TRAN.RPT_INCL_DATE_TIME,'YYYY-MM-DD HH.MI.SS AM')) <=  INPUT_PARAM.END_DT
            AND
                (
                    TRAN.REVL_DATE_TIME IS NULL
            OR
                 (
                     DATE_TRUNC( 'DAY', TRAN.REVL_DATE_TIME) <= POSN_SUM_START.VALN_AS_OF_DATE
                  OR DATE_TRUNC( 'DAY',  TRAN.REVL_DATE_TIME) > INPUT_PARAM.END_DT
                 )
                )
           )
         )
     )
    )
) PERIODIC_VW




UNION ALL




SELECT *
FROM
(
WITH



BEG_DT_QRY
AS
(
SELECT TO_DATE(NPF_CALENDAR_DATE) AS NPF_CALENDAR_DATE
FROM
     PROD_WPA_TRANSACTION_DB.CORE.WPA_CALENDAR_LOAD DT
WHERE NPF_CALENDAR_DATE >= ADD_MONTHS(CURRENT_DATE(),-48)
AND NPF_CALENDAR_DATE <= CURRENT_DATE()
)
,



INPUT_PARAM
AS
(
SELECT
       BEG_DT_QRY.NPF_CALENDAR_DATE     START_DT
      ,TO_DATE(POSN_SUM_END.CALENDAR_DATE) END_DT
      ,POSN_SUM.SPNSR_CODE              SPNSR_CD
      ,POSN_SUM.CUST_SK                 CUST_SK
      ,POSN_SUM.AC_SK                   AC_SK
      ,POSN_SUM.AC_ID                   AC_ID
      ,'I'                              REPORTING_TYPE



       ,CASE
          WHEN TO_DATE(POSN_SUM.VALN_AS_OF_DATE) = TO_DATE(POSN_SUM_END.VALN_AS_OF_DATE)
          THEN TO_DATE(POSN_SUM.VALN_AS_OF_DATE) - 1
          ELSE TO_DATE(POSN_SUM.CALENDAR_DATE)
        END                            START_DATE

       ,TO_DATE(POSN_SUM_END.CALENDAR_DATE) END_DATE
       ,POSN_SUM_END.VALN_RUN_TIME     END_VALN_RUN_TIME

FROM
      BEG_DT_QRY
     ,PROD_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM
     ,PROD_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM_END

WHERE 1=1
AND TO_DATE(POSN_SUM.CALENDAR_DATE) = BEG_DT_QRY.NPF_CALENDAR_DATE - 1

AND POSN_SUM.CUST_SK            = POSN_SUM_END.CUST_SK
AND POSN_SUM.AC_SK              = POSN_SUM_END.AC_SK
AND POSN_SUM.SPNSR_CODE         = POSN_SUM_END.SPNSR_CODE
AND POSN_SUM.DATA_SRC_ID        = POSN_SUM_END.DATA_SRC_ID
AND TO_DATE(POSN_SUM.CALENDAR_DATE) <= POSN_SUM_END.CALENDAR_DATE
)



SELECT
       DISTINCT

       TO_DATE(INPUT_PARAM.START_DT)                                                  TMF_START_DT
      ,POSN_SUM_START.VALN_RUN_TIME                                                   TMF_START_VALN_RUN_TIME
      ,TO_DATE(INPUT_PARAM.END_DT)                                                    TMF_END_DT
      ,INPUT_PARAM.END_VALN_RUN_TIME                                                  TMF_END_VALN_RUN_TIME
      ,INPUT_PARAM.REPORTING_TYPE                                                     TMF_REPORTING_TYPE
      ,INPUT_PARAM.SPNSR_CD                                                           TMF_SPNSR_CD
      ,INPUT_PARAM.AC_ID                                                              TMF_AC_ID



      ,TO_NUMBER(NULL)                                                                TMF_TRNSCTN_F_SID
      ,TO_NUMBER(ABS(HASH(TRAN.TRAN_CODE||TO_NUMBER(TRAN.DATA_SRC_ID))))              TMF_TRNSCTN_DFNTN_SID
      ,ABS(HASH(TRAN.CUST_SK||TRAN.AC_SK))                                            TMF_CLNT_ACCNTS_SID
      ,ABS(HASH(TRAN.INSTR_ID))                                                       TMF_ASSET_SID
      ,ABS(HASH(TRAN.CURR_DCDE))                                                      TMF_CRNCY_SID
      ,TRAN.DATA_SRC_ID                                                               TMF_SRC_SYSTM_SID
      ,TO_NUMBER(TO_CHAR(TO_DATE(SUBSTR(TRAN.RPT_INCL_DATE_TIME,1,10)),'YYYYMMDD'))   TMF_RPT_INCL_DATE_TIME_TRD_SID

      ,TRAN.TRAN_ID                                                                   TMF_TRAN_ID
      ,TRAN.TRANSACTION_SK                                                            TMF_SRC_TRN_SK
      ,TRAN.SEQ_NUM                                                                   TMF_TRN_SEQ_ID
      ,TRAN.TRN_SRC_FLAG                                                              TMF_TRAN_SRC_FL
      ,TRAN.EV_DCDE                                                                   TMF_EV_CD
      ,TRAN.AC_SK                                                                     TMF_AC_SK
      ,TRAN.CUST_SK                                                                   TMF_CUST_SK
      ,TRAN.TRAN_LONG_DESC                                                            TMF_TRAN_LONG_DESC
      ,TO_DATE((SUBSTR(TRAN.RPT_INCL_DATE_TIME,1,10)))                                TMF_RPT_INCL_DATE_TIME_TRD_DT
      ,TRAN.TRAN_PROC_TIME                                                            TMF_TRAN_PROC_TS
      ,TO_DATE(NULL)                                                                  TMF_VALN_AS_OF_DATE_DT
      ,TO_DATE(NULL)                                                                  TMF_VALN_RUN_TIME_DT
      ,TRAN.VALN_FREQ_DCDE_FLG                                                        TMF_VALN_FREQ_CD
      ,TRAN.REVG_ENTR_DATE_TIME                                                       TMF_REVG_ENTR_DATE_TIME_DT
      ,TRAN.REVD_ENTR_DATE_TIME                                                       TMF_REVD_ENTR_DATE_TIME_DT
      ,TO_DATE((SUBSTR(TRAN.CNTRT_SET_DATE_TIME,1,10)))                               TMF_TRAN_SETTLE_DATE_DT
      ,TRAN.REVL_DATE_TIME                                                            TMF_REVL_DATE_TIME_DT
      ,TRAN.SHR_AMT                                                                   TMF_WP_SHR_HLD_NBR
      ,TRAN.GR_CASH_LCL_AMT                                                           TMF_NPF_GR_CASH_LCL_AMT
      ,TRAN.GR_CASH_BSE_AMT                                                           TMF_NPF_GR_CASH_BSE_AMT
      ,TRAN.NET_CASH_LCL_AMT                                                          TMF_NPF_NET_CASH_LCL_AMT
      ,TRAN.BAS_LCL_AMT                                                               TMF_NPF_BAS_LCL_AMT
      ,TRAN.BAS_BSE_AMT                                                               TMF_NPF_BAS_BSE_AMT
      ,TRAN.ACCR_INC_LCL_AMT                                                          TMF_NPF_ACCR_INC_LCL_AMT
      ,TRAN.ACCR_INC_BSE_AMT                                                          TMF_NPF_ACCR_INC_BSE_AMT
      ,TRAN.ORIG_FACE_AMT                                                             TMF_NPF_ORIG_FACE_AMT
      ,TRAN.WASH_ADJ_AMT                                                              TMF_NPF_WASH_ADJ_AMT
      ,TRAN.FED_TX_WITHLD_LCL_AMT                                                     TMF_NPF_FED_TX_WITHLD_LCL_AMT
      ,TRAN.FED_TX_WITHLD_BSE_AMT                                                     TMF_NPF_FED_TX_WITHLD_BSE_AMT
      ,TRAN.ST_TX_WITHLD_LCL_AMT                                                      TMF_NPF_ST_TX_WITHLD_LCL_AMT
      ,TRAN.ST_TX_WITHLD_BSE_AMT                                                      TMF_NPF_ST_TX_WITHLD_BSE_AMT
      ,TRAN.NRA_TX_WITHLD_LCL_AMT                                                     TMF_NPF_NRA_TX_WITHLD_LCL_AMT
      ,TRAN.NRA_TX_WITHLD_BSE_AMT                                                     TMF_NPF_NRA_TX_WITHLD_BSE_AMT
      ,TRAN.NET_NFS_CASH_LCL_AMT                                                      TMF_NPF_NET_NFS_CASH_LCL_AMT
      ,TO_NUMBER(NULL)                                                                TMF_NPF_NET_NFS_CASH_BSE_AMT
      ,TRAN.WASH_ADJ_AMT                                                              TMF_WP_ADJ_AMT
      ,TRAN.LONG_TOT_GNLS_BSE_AMT                                                     TMF_WP_LNG_TOT_GNLS_BSE_AMT
      ,TRAN.SHR_AMT                                                                   TMF_WP_SHR_AMT
      ,TRAN.SHORT_TOT_GNLS_BSE_AMT                                                    TMF_WP_SHRT_TOT_GNLS_BSE_AMT
      ,TRAN.BAS_BSE_AMT                                                               TMF_WP_COST_BSE_CURR
      ,TRAN.MV_GNLS_BSE_AMT                                                           TMF_WP_MV_GNLS_BSE_AMT
      ,TRAN.TRNSL_GNLS_BSE_AMT                                                        TMF_WP_TRNSL_GNLS_BSE_AMT
      ,TRAN.TOT_GN_BSE_AMT                                                            TMF_WP_TOT_GN_BSE_AMT
      ,TRAN.TOT_LS_BSE_AMT                                                            TMF_WP_TOT_LS_BSE_AMT
      ,TRAN.INC_TRAN_AMT_BSE                                                          TMF_WP_TRAN_BSE_INC_AMT
      ,TRAN.PRIN_TRAN_AMT_BSE                                                         TMF_WP_TRAN_BSE_PRIN_AMT
      ,TRAN.BAS_LCL_AMT                                                               TMF_WP_COST_LCL_CURR
      ,(NVL(TRAN.MV_GNLS_BSE_AMT,0) * NVL(TRAN.EXCH_RT,0))                            TMF_WP_MV_GNLS_LCL_AMT
      ,TO_NUMBER(NULL)                                                                TMF_WP_TRNSL_GNLS_LCL_AMT
      ,TO_NUMBER(NULL)                                                                TMF_WP_TOT_GN_LCL_AMT
      ,TO_NUMBER(NULL)                                                                TMF_WP_TOT_LS_LCL_AMT
      ,TRAN.INC_TRAN_AMT_LCL                                                          TMF_WP_TRAN_LCL_INC_AMT
      ,TRAN.PRIN_TRAN_AMT_LCL                                                         TMF_WP_TRAN_LCL_PRIN_AMT
      ,TRAN.TOT_GNLS_BSE_AMT                                                          TMF_WP_TOT_GNLS_BSE_AMT
      ,TRAN.PURCH_SALE_BSE_AMT                                                        TMF_WP_TRAN_BSE_AMT
      ,TRAN.BAS_LCL_AMT                                                               TMF_WP_TRAN_LCL_AMT
      ,TRAN.NET_CASH_BSE_AMT                                                          TMF_WP_NET_CASH_BSE_AMT
      ,'ELT'                                                                          TMF_CRT_BY
      ,TO_DATE(NULL)                                                                  TMF_CRT_DT
      ,'ELT'                                                                          TMF_MOD_BY
      ,TO_DATE(NULL)                                                                  TMF_MOD_DT
      ,1                                                                              TMF_SET_ID

      ,TRAN.INSTR_ID                                                                  TMF_INSTR_ID
      ,TO_NUMBER(NULL)                                                                TMF_NPF_DPS_CASH_IN_AMT
      ,TO_NUMBER(NULL)                                                                TMF_NPF_DPS_CASH_OUT_AMT

      ,TRAN.TRD_PRC_LCL_AMT                                                           TMF_TRD_PRC_LCL_AMT
      ,TO_NUMBER(NULL)                                                                TMF_TRD_PRC_BSE_AMT
      ,TRAN.REVL_TYPE_DCDE                                                            TMF_REVL_TYPE_DCDE
      ,TRAN.FX_REC_TYPE                                                               TMF_FX_REC_TYPE





      ,TRAN.CNTRT_SET_DATE_TIME                                                       TMF_CNTRT_SET_DATE_TIME
      ,TRAN.ACTL_SET_DATE_TIME                                                        TMF_ACTL_SET_DATE_TIME
      ,TRAN.TOT_TRAN_AMT_BSE                                                          TMF_TOT_TRAN_AMT_BSE
      ,TRAN.TOT_TRAN_AMT_LCL                                                          TMF_TOT_TRAN_AMT_LCL
      ,TRAN.TOT_END_BAL_BSE                                                           TMF_TOT_END_BAL_BSE




      ,TRAN.ASST_LIAB_TYPE                                                            TMF_ASST_LIAB_TYPE



      ,TRAN.CINS_ID                                                                   TMF_CINS_ID





      ,TRAN.EXEC_BKR_ID                                                               TMF_EXEC_BKR_ID
      ,TRAN.EXEC_BKR_DESC                                                             TMF_EXEC_BKR_DESC
      ,TRAN.RECOG_DATE_TIME                                                           TMF_RECOG_DATE_TIME





,TO_CHAR(NULL) TMF_STATUS







      ,CASE
          WHEN SRC_APP = 'PMM' THEN SRC_TRAN_SK
          ELSE                      TO_CHAR(NULL)
        END  TMF_PMM_TRAN_SK





       ,TO_CHAR(NULL) TMF_PERIODIC_FL



       ,CASH_DCDE
       ,SRC_APP TMF_TRAN_SRC_APP
       ,CASE
          WHEN SRC_APP = 'MDC' THEN 'Mobile Deposit Capture'
          WHEN SRC_APP = 'PMM' THEN 'Money Movement'
          WHEN SRC_APP = 'NPF' THEN 'Northern Personal Financial Services'
          ELSE                      'Unknown'
        END TMF_TRAN_SRC_APP_DESC
      ,CASE
          WHEN SRC_APP = 'MDC' THEN TRAN.TRANSACTION_SK
          ELSE                      TO_NUMBER(NULL)
        END  TMF_MDC_TRAN_SK, ABS(HASH(AST_ISS_TYPE)) ASSET_CATGRY_SID
FROM
      INPUT_PARAM



INNER JOIN
      PROD_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM_START
ON
    POSN_SUM_START.CUST_SK       = INPUT_PARAM.CUST_SK
AND POSN_SUM_START.AC_SK         = INPUT_PARAM.AC_SK
AND TO_DATE(POSN_SUM_START.CALENDAR_DATE) = INPUT_PARAM.START_DATE
AND POSN_SUM_START.SPNSR_CODE    = INPUT_PARAM.SPNSR_CD



INNER JOIN
       PROD_WPA_TRANSACTION_DB.CORE.WPA_PE_TRAN TRAN
ON
    INPUT_PARAM.CUST_SK       = TRAN.CUST_SK
AND INPUT_PARAM.AC_SK         = TRAN.AC_SK
AND INPUT_PARAM.SPNSR_CD      = TRAN.SPNSR_CODE

AND POSN_SUM_START.CUST_SK    = TRAN.CUST_SK
AND POSN_SUM_START.AC_SK      = TRAN.AC_SK
AND POSN_SUM_START.SPNSR_CODE = TRAN.SPNSR_CODE





LEFT OUTER JOIN
      PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_PND_CASH CASH_I
ON
    CASH_I.TRANSACTION_SK   = TRAN.TRANSACTION_SK
AND TRAN.VALN_FREQ_DCDE_FLG = 'II'

AND CASH_I.AC_SK            = TRAN.AC_SK
AND CASH_I.AC_SK            = INPUT_PARAM.AC_SK
AND CASH_I.VALN_FREQ_DCDE   = 'I'
AND CASH_I.VALN_RUN_TIME    = INPUT_PARAM.END_VALN_RUN_TIME
AND DATE_TRUNC( 'DAY',  CASH_I.VALN_AS_OF_DATE) = DATE_TRUNC( 'DAY', INPUT_PARAM.END_DT)

WHERE  1 = 1
AND TO_DATE(POSN_SUM_START.CALENDAR_DATE) = INPUT_PARAM.START_DATE



AND TRAN.VALN_FREQ_DCDE_FLG IN ('I','IP','II')

AND
    (
     (
          DATE_TRUNC( 'DAY', TRAN.TRAN_PROC_TIME) >  POSN_SUM_START.VALN_AS_OF_DATE
      AND DATE_TRUNC( 'DAY', TRAN.TRAN_PROC_TIME) <= input_param.end_date

      AND TRAN.VALN_FREQ_DCDE_FLG  IN ( 'I','IP')
     )
     OR
     (
          TRAN.VALN_FREQ_DCDE_FLG IN ( 'II')
      AND CASH_I.TRANSACTION_SK IS NOT NULL
     )
    )



) DAILY_VW;
