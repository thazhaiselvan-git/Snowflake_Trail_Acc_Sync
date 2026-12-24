Agreed Requirement
Change only CALENDAR_DATE from TIMESTAMP_NTZ(9) NOT NULL to DATE NOT NULL.

Do not change:

Any other column data type
Any other NOT NULL constraint
Column order
Existing business data

----------------------------
---On below tables
Impacted Tables
DEV_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL

CALENDAR_DATE becomes DATE NOT NULL
Cluster key: (CALENDAR_DATE, SPNSR_CODE)
DEV_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL

CALENDAR_DATE becomes DATE NOT NULL
IS_UPD_FLG remains unchanged
Cluster key: (CALENDAR_DATE, SPNSR_CODE)
DEV_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION

CALENDAR_DATE becomes DATE NOT NULL
Column remains at ordinal position 5
Cluster key: (SPNSR_CODE, CALENDAR_DATE, CUST_SK, POSITION_SK)
-------------------------------------
Deployment Approach
The current V2 Liquibase script uses:

Suspend controller task.
Create release-purpose backup clones:
WPA_AC_POSN_VALN_CAL_CALDATE_CHG
WPA_TRAN_AC_POSN_VALN_CAL_CALDATE_CHG
WPA_AC_POSITION_CALDATE_CHG
Create new tables.
Convert only CALENDAR_DATE using:

Restore original NOT NULL constraints for the calendar tables.
Swap each new table into the original table name.
Recreate both affected streams.
Resume the controller task.
The current deployment file is CALENDAR_DATE_to_DATE_Liquibase_Deployment_CTAS_V2.sql.

-------------------------------------
Stream Impact
Two direct streams are affected:

DEV_WPA_TRANSACTION_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL_PE_STRM
DEV_WPA_ASSET_DB.CORE.WPA_AC_POSITION_STRM
-----------------------
Before deployment:

Pause their consumers.
Confirm both streams have no pending records.
Keep consumers paused during swaps and stream recreation.
-----------------------
View Impact
The supplied impacted views directly use the changed tables:

PE_BATCH_COMPLETION_VALIDATION
WCA_TRAN_AC_SUM_MISSING_TRANSACTION_HIST_VW
WCA_MDW_VALN_MGR_MV_NPF
WCA_MDW_F_HLDNGS_VW_NPF
WCA_WPA_MDW_F_TRANSACTION_PERIODIC_VW_NPF
Their logic is expected to remain valid because they compare dates or already use TO_DATE.

A separate DEV-only file was created:

CALENDAR_DATE_CAST_REMOVAL_TEST_VIEWS_DEV.sql
It contains copies of three views using the original view names in DEV, with only redundant TO_DATE calls around CALENDAR_DATE removed. PROD views are unchanged.
-----------------------------------------------
Dynamic Table Impact
DEV_WPA_ASSET_DB.CORE.WPA_ASSET_DYN reads WPA_AC_POSITION, but it uses INSTR_ID, not CALENDAR_DATE.

Therefore:

No dynamic-table DDL change is required.
No recreation should be required solely for this date-type change.
Validate that it refreshes successfully after the table swap.
------------------------
Validation Files
CALENDAR_DATE_to_DATE_Liquibase_PreChecks_V2.sql

Checks tables exist.
Checks no prior backup or _NEW tables remain.
Checks all three source dates are midnight-only.
Checks the controller task is idle.
Checks both streams are empty.
CALENDAR_DATE_to_DATE_Liquibase_PostChecks_V2.sql

Checks CALENDAR_DATE is DATE NOT NULL.
Checks column position.
Checks cluster keys.
Checks IS_UPD_FLG.
Compares row counts and metadata.
Checks non-calendar columns retain their original definitions.
Remaining Operational Checks
Before production approval:

Confirm actual DEV stream sources using SHOW STREAMS.
Confirm stream consumers are paused.
Confirm dynamic-table refresh succeeds.
Query all dependent views after deployment.
Compare grants and ownership before and after the swap.
Run post-checks before allowing normal processing to continue.
-----------------------------------