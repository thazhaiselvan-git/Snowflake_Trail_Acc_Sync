-- DEV view definitions using the original object names to compare CAST removal after CALENDAR_DATE becomes DATE.
-- Source definitions: Impacted Views  stream and dynamic tables.sql.
-- Running this file replaces the matching DEV views; PROD views are not replaced.
-- Only TO_DATE wrappers directly around CALENDAR_DATE (or MAX(CALENDAR_DATE)) were removed.
-- TO_CHAR calls and casts of other columns are intentionally unchanged.
CREATE OR REPLACE VIEW DEV_ANALYTICS_DB.WPA.WCA_MDW_F_HLDNGS_VW_NPF(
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
CALENDAR_DATE AMF_WP_RPTNG_AS_OF_DT,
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

from DEV_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION POS






left outer join  DEV_ANALYTICS_DB.WPA.WCA_WPA_MDW_D_AST_CTG_VW_NPF AST
on  AST. ACX_RPTG_TYPE = 'WLT'
AND AST.ACX_ISS_TYPE   = POS.AST_ISS_TYPE;

CREATE OR REPLACE VIEW DEV_ANALYTICS_DB.WPA.WCA_MDW_VALN_MGR_MV_NPF(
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
        MAX(CALENDAR_DATE) AS max_dt
    FROM DEV_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL
    GROUP BY SPNSR_CODE, DATA_SRC_ID
)
SELECT
    aa.SPNSR_CODE AS VME_SPNSR_CD,
    aa.CALENDAR_DATE AS VME_NPF_DATA_LOADED_DT,
    CASE
        WHEN aa.CALENDAR_DATE = md.max_dt - 1 THEN 'LAST AVAILABLE DATE'
        ELSE TO_CHAR(aa.CALENDAR_DATE + 1, 'YYYY-MM-DD')
    END AS VME_NPF_DL_SDT,
    CASE
        WHEN aa.CALENDAR_DATE = md.max_dt THEN 'LAST AVAILABLE DATE'
        ELSE TO_CHAR(aa.CALENDAR_DATE, 'YYYY-MM-DD')
    END AS VME_NPF_DL_EDT,
    aa.AC_SK AS VME_AC_SK,
    aa.CUST_SK AS VME_CUST_SK,
    aa.VALN_AS_OF_DATE AS VME_VALN_AS_OF_DATE_DT,
    aa.VALN_RUN_TIME AS VME_VALN_RUN_TIME_DT,
    aa.VALN_FREQ_DCDE AS VME_VALN_FREQ_CD,
    aa.DATA_SRC_ID AS VME_DATA_SRC_ID,
    aa.VALN_APPR_FLAG AS VME_VALN_APPR_FLG,
    md.max_dt
FROM DEV_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL aa
JOIN max_dates md
    ON aa.SPNSR_CODE = md.VME_SPNSR_CD
    AND aa.DATA_SRC_ID = md.VME_DATA_SRC_ID
    );

CREATE OR REPLACE VIEW DEV_ANALYTICS_DB.WPA.WCA_WPA_MDW_F_TRANSACTION_PERIODIC_VW_NPF(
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
     DEV_WPA_TRANSACTION_DB.CORE.WPA_CALENDAR_LOAD DT
WHERE NPF_CALENDAR_DATE >= ADD_MONTHS(CURRENT_DATE(),-48)
AND NPF_CALENDAR_DATE <= CURRENT_DATE()
)
,



INPUT_PARAM
AS
(
SELECT
       BEG_DT_QRY.NPF_CALENDAR_DATE     START_DT
      ,POSN_SUM_END.CALENDAR_DATE END_DT
      ,POSN_SUM.SPNSR_CODE              SPNSR_CD
      ,POSN_SUM.CUST_SK                 CUST_SK
      ,POSN_SUM.AC_SK                   AC_SK
      ,POSN_SUM.AC_ID                   AC_ID
      ,'P'                              REPORTING_TYPE



       ,CASE
          WHEN TO_DATE(POSN_SUM.VALN_AS_OF_DATE) = TO_DATE(POSN_SUM_END.VALN_AS_OF_DATE)
          THEN TO_DATE(POSN_SUM.VALN_AS_OF_DATE) - 1
          ELSE POSN_SUM.CALENDAR_DATE
        END                            START_DATE

       ,POSN_SUM_END.CALENDAR_DATE     END_DATE
       ,POSN_SUM_END.VALN_RUN_TIME     END_VALN_RUN_TIME

FROM
      BEG_DT_QRY
     ,DEV_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM
     ,DEV_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM_END

WHERE 1=1
AND POSN_SUM.CALENDAR_DATE      = BEG_DT_QRY.NPF_CALENDAR_DATE - 1

AND POSN_SUM.CUST_SK            = POSN_SUM_END.CUST_SK
AND POSN_SUM.AC_SK              = POSN_SUM_END.AC_SK
AND POSN_SUM.SPNSR_CODE         = POSN_SUM_END.SPNSR_CODE
AND POSN_SUM.DATA_SRC_ID        = POSN_SUM_END.DATA_SRC_ID
AND POSN_SUM.CALENDAR_DATE <= POSN_SUM_END.CALENDAR_DATE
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
      DEV_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM_START
ON
    POSN_SUM_START.CUST_SK       = INPUT_PARAM.CUST_SK
AND POSN_SUM_START.AC_SK         = INPUT_PARAM.AC_SK
AND POSN_SUM_START.CALENDAR_DATE = INPUT_PARAM.START_DATE
AND POSN_SUM_START.SPNSR_CODE    = INPUT_PARAM.SPNSR_CD



INNER JOIN
       DEV_WPA_TRANSACTION_DB.CORE.WPA_PE_TRAN TRAN
ON
    INPUT_PARAM.CUST_SK       = TRAN.CUST_SK
AND INPUT_PARAM.AC_SK         = TRAN.AC_SK
AND INPUT_PARAM.SPNSR_CD      = TRAN.SPNSR_CODE

AND POSN_SUM_START.CUST_SK    = TRAN.CUST_SK
AND POSN_SUM_START.AC_SK      = TRAN.AC_SK
AND POSN_SUM_START.SPNSR_CODE = TRAN.SPNSR_CODE


LEFT OUTER JOIN
     DEV_WPA_HOLDINGS_DB.CORE.NPF_AC_PND_CASH    CASH_P
ON
    CASH_P.TRANSACTION_SK = TRAN.TRANSACTION_SK
AND TRAN.VALN_FREQ_DCDE_FLG = 'PP'

AND CASH_P.AC_SK            =  TRAN.AC_SK
AND CASH_P.AC_SK            =  INPUT_PARAM.AC_SK
AND CASH_P.VALN_FREQ_DCDE   = 'P'
AND DATE_TRUNC( 'DAY',  CASH_P.VALN_RUN_TIME)  = DATE_TRUNC( 'DAY',  INPUT_PARAM.END_VALN_RUN_TIME)
AND DATE_TRUNC( 'DAY',  CASH_P.VALN_AS_OF_DATE)= DATE_TRUNC( 'DAY',  INPUT_PARAM.END_DT)

WHERE  1 = 1
AND POSN_SUM_START.CALENDAR_DATE = INPUT_PARAM.START_DATE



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
     DEV_WPA_TRANSACTION_DB.CORE.WPA_CALENDAR_LOAD DT
WHERE NPF_CALENDAR_DATE >= ADD_MONTHS(CURRENT_DATE(),-48)
AND NPF_CALENDAR_DATE <= CURRENT_DATE()
)
,



INPUT_PARAM
AS
(
SELECT
       BEG_DT_QRY.NPF_CALENDAR_DATE     START_DT
      ,POSN_SUM_END.CALENDAR_DATE END_DT
      ,POSN_SUM.SPNSR_CODE              SPNSR_CD
      ,POSN_SUM.CUST_SK                 CUST_SK
      ,POSN_SUM.AC_SK                   AC_SK
      ,POSN_SUM.AC_ID                   AC_ID
      ,'I'                              REPORTING_TYPE



       ,CASE
          WHEN TO_DATE(POSN_SUM.VALN_AS_OF_DATE) = TO_DATE(POSN_SUM_END.VALN_AS_OF_DATE)
          THEN TO_DATE(POSN_SUM.VALN_AS_OF_DATE) - 1
          ELSE POSN_SUM.CALENDAR_DATE
        END                            START_DATE

       ,POSN_SUM_END.CALENDAR_DATE END_DATE
       ,POSN_SUM_END.VALN_RUN_TIME     END_VALN_RUN_TIME

FROM
      BEG_DT_QRY
     ,DEV_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM
     ,DEV_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM_END

WHERE 1=1
AND POSN_SUM.CALENDAR_DATE = BEG_DT_QRY.NPF_CALENDAR_DATE - 1

AND POSN_SUM.CUST_SK            = POSN_SUM_END.CUST_SK
AND POSN_SUM.AC_SK              = POSN_SUM_END.AC_SK
AND POSN_SUM.SPNSR_CODE         = POSN_SUM_END.SPNSR_CODE
AND POSN_SUM.DATA_SRC_ID        = POSN_SUM_END.DATA_SRC_ID
AND POSN_SUM.CALENDAR_DATE <= POSN_SUM_END.CALENDAR_DATE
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
      DEV_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL POSN_SUM_START
ON
    POSN_SUM_START.CUST_SK       = INPUT_PARAM.CUST_SK
AND POSN_SUM_START.AC_SK         = INPUT_PARAM.AC_SK
AND POSN_SUM_START.CALENDAR_DATE = INPUT_PARAM.START_DATE
AND POSN_SUM_START.SPNSR_CODE    = INPUT_PARAM.SPNSR_CD



INNER JOIN
       DEV_WPA_TRANSACTION_DB.CORE.WPA_PE_TRAN TRAN
ON
    INPUT_PARAM.CUST_SK       = TRAN.CUST_SK
AND INPUT_PARAM.AC_SK         = TRAN.AC_SK
AND INPUT_PARAM.SPNSR_CD      = TRAN.SPNSR_CODE

AND POSN_SUM_START.CUST_SK    = TRAN.CUST_SK
AND POSN_SUM_START.AC_SK      = TRAN.AC_SK
AND POSN_SUM_START.SPNSR_CODE = TRAN.SPNSR_CODE





LEFT OUTER JOIN
      DEV_WPA_HOLDINGS_DB.CORE.NPF_AC_PND_CASH CASH_I
ON
    CASH_I.TRANSACTION_SK   = TRAN.TRANSACTION_SK
AND TRAN.VALN_FREQ_DCDE_FLG = 'II'

AND CASH_I.AC_SK            = TRAN.AC_SK
AND CASH_I.AC_SK            = INPUT_PARAM.AC_SK
AND CASH_I.VALN_FREQ_DCDE   = 'I'
AND CASH_I.VALN_RUN_TIME    = INPUT_PARAM.END_VALN_RUN_TIME
AND DATE_TRUNC( 'DAY',  CASH_I.VALN_AS_OF_DATE) = DATE_TRUNC( 'DAY', INPUT_PARAM.END_DT)

WHERE  1 = 1
AND POSN_SUM_START.CALENDAR_DATE = INPUT_PARAM.START_DATE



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
