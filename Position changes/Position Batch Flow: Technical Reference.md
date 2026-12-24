# Position Batch Flow: Technical Reference

## Purpose and source of truth

This reference explains the procedures, views, streams, and important tables in the Position flow. The canonical SQL DDL remains in [Position Batch flow.sql](Position%20Batch%20flow.sql). This document summarizes that supplied DDL; it does not replace the deployed definitions. Confirm deployed object definitions before changing production behavior.

The flow has three processing routes:

1. Batch position load, routed through `WPA_PE_LOAD_BATCH_PROC` and `WPA_LOAD_AC_POSITION_BATCH_PROC`.
2. Realtime position load, routed through `WPA_LOAD_AC_POSITION_PROC`.
3. New-account enrollment, routed through `WPA_AC_ALS_POSN_LOAD` and then `WPA_LOAD_AC_POSITION_ONETIME_PROC`.

## Entry point and routing

### `WPA_POSN_EXEC_CONTROLLER_TASK`

A Snowflake task calls `WPA_POSN_EXEC_CONTROLLER`. Its `WHEN` condition is true when any of these are true:

- `WPA_PE_DATA_LOAD_SRC_STRM` has data.
- Both `WPA_POSITION_STRM` and `WPA_AC_POSN_SUM_STRM` have data.
- `WPA_CUST_AC_ALIAS_STRM` has data.

`TARGET_COMPLETION_INTERVAL = '60 MINUTES'` is the task's target completion interval; it is not a request to execute the stored procedure manually. Do not call the controller or its processing procedures just to inspect their DDL.

### `WPA_POSN_EXEC_CONTROLLER`

The controller evaluates routes in this priority order:

1. **Batch:** Count distinct completed `(DATA_SRC_ID, SRC_STRM_ID, DATA_LOAD_DATE)` groups in `WPA_PE_DATA_LOAD_SRC_STRM`. Count matching rows in `WCA_WPA_DATA_LOAD_END_OF_MARKER_VW`. If the batch count is greater than zero and equals the end-marker count, call `WPA_PE_LOAD_BATCH_PROC`.
2. **Realtime:** If batch is not eligible, require data in `WPA_POSITION_STRM` and a positive row count in `WPA_AC_POSN_SUM_STRM`. Before calling realtime, recheck batch eligibility. If it is now eligible, give batch priority; otherwise call `WPA_LOAD_AC_POSITION_PROC`.
3. **Account enrollment:** If neither prior route returns, a positive count from `WPA_NEW_ACCOUNT_ENROLLMENT_BATCH_VW` calls `WPA_AC_ALS_POSN_LOAD`.
4. **Alias-stream fallback:** If the enrollment view is empty but `WPA_CUST_AC_ALIAS_STRM` has rows, create `WPA_AC_TEMP` from the enrollment view and return a message saying the stream is being cleaned.
5. **No work:** Otherwise return `No streams have data - nothing triggered`.

The actual predicates and ordering are in the SQL master. In particular, a completed batch stream by itself does not guarantee that the batch route passes the end-marker count check.

## Procedure inventory

| Procedure | Role and notable behavior |
|---|---|
| `WPA_POSN_EXEC_CONTROLLER` | Chooses batch, realtime, enrollment, fallback, or no-op route. |
| `WPA_PE_LOAD_BATCH_PROC` | Copies eligible completed batch records into `WPA_PE_DATA_LOAD_STATUS` as `INPROCESS`; selects work in `LOAD_DTL_ID` order; asynchronously calls the batch position procedure and awaits it; calls the daily-load status procedure; marks the selected status row completed. Its selection excludes data source IDs `6, 7, 12, 987`. |
| `WPA_LOAD_AC_POSITION_BATCH_PROC(P_DATA_SRC_ID, P_DATA_LOAD_DATE, P_STREAM_ID, P_AUD_ST_TS)` | Builds the account and position staging sets; loads regular and transaction valuation calendars; loads positions through the dynamic merge function; logs stages and marks stream details complete/error. The shown body accepts `P_AUD_ST_TS` but does not reference it. |
| `WPA_HOLDING_PE_MERGE_FN_LOGIC(P_DATA_SRC_ID, P_DEP_DATA_LOAD_DATE, P_UPD_BY)` | Returns dynamic `MERGE` SQL for `WPA_AC_POSITION`. Lookup joins vary by source: deposits for 5, loans for 10, both for 98, and no deposit/loan lookup for other IDs. |
| `WPA_LOAD_AC_POSITION_PROC()` | Realtime route for source IDs 6, 7, and 12; also contains logic for in-process batch status IDs 6, 7, 12, and 987. It builds realtime valuation calendars and merges position rows from `NPF_POSITION_REALTIME_FINAL_VIEW`. |
| `WPA_AC_ALS_POSN_LOAD()` | Builds the account list from recent enrollment and missing-transaction views, then calls the one-time loader for up to three yearly date windows where account position summaries exist. |
| `WPA_LOAD_AC_POSITION_ONETIME_PROC(P_PROCESS_FLAG, P_START_DATE, P_END_DATE, P_DATA_SRC_ID, P_CUST_SK, P_AC_SK)` | Builds calendar valuation rows for the supplied date range, merges both valuation-calendar targets, and merges position details. The enrollment caller passes `ACCOUNT_ENRL`, date bounds, and NULL filters. |
| `WPA_DAILY_DATA_LOAD_STAUS_PROC(P_DATA_LOAD_DATE, P_DATA_SRC_ID, P_STREAM_ID)` | Confirms all configured batch stream-detail rows are complete; if so, inserts a completed row in `WPA_DAILY_DATA_LOAD_STAUS` unless one already exists. |

## View inventory

| View | Used by | Meaning in this flow |
|---|---|---|
| `WCA_WPA_DATA_LOAD_END_OF_MARKER_VW` | Controller | Finds completed load rows in `WPA_IIDR_DATA_LOAD_SRC_STRM` that align to position and account-position-summary dates and a source/stream mapping from `NPF_DECODE`. It gates batch eligibility. |
| `WPA_NEW_ACCOUNT_ENROLLMENT_BATCH_VW` | Controller and enrollment procedure | Joins recent customer-account alias changes to `WPA_CUST_AC_ALIAS_STRM`, account, and customer. It exposes insert stream rows for named customers and distinguishes ordinary creates from `CHG0%` updates using a three-day window. |
| `WPA_POSITION_VW` | `WPA_POSITION_STRM` | Selects position rows for data sources 6, 7, and 12 with valuation dates in the last three years. |
| `WPA_POSN_SUM_VW` | `WPA_AC_POSN_SUM_STRM` | Selects account-position summary rows for data sources 6, 7, and 12 with valuation dates in the last three years. |
| `WPA_POSITION_REALTIME_SUM_VW` | `WPA_POSITION_REALTIME_SUM_STRM` | Selects recent position rows for 6, 7, and 12 that have a named customer-account mapping. |
| `WPA_AC_POSN_DEL_VW` | Batch position loader | Finds the latest true-deleted position audit rows (`AUD_TYPE = 'DL'`) for non-realtime sources, limited to recent valuation dates and mapped named customers, excluding position keys still present in `NPF_POSITION`. |
| `NPF_POSITION_REALTIME_FINAL_VIEW` | Realtime position loader | Combines current position rows not superseded by realtime audit rows with the latest non-delete/non-reset realtime audit version for each position key. It is limited to recent valuation dates and mapped named customers for sources 6, 7, and 12. |
| `WCA_TRAN_AC_SUM_MISSING_TRANSACTION_HIST_VW` | Enrollment procedure | Supplies accounts with recent position-summary transaction activity that are missing from the transaction valuation calendar for the historical comparison date. |

## Stream inventory and sources

The supplied stream statements are unqualified, so the exact database/schema used at creation depends on the session context. Their intended source objects are:

| Stream | Declared source | Flow use |
|---|---|---|
| `WPA_PE_DATA_LOAD_SRC_STRM` | Table `WPA_DATA_LOAD_SRC_STRM` | Task trigger, batch candidate lookup and batch status intake. The task/procedure references are qualified in `PROD_WPA_HOLDINGS_DB.CORE`; the provided table DDL for the similarly named `WPA_DATA_LOAD_SRC_STRM` is in `PROD_WPA_ACCOUNTS_DB.CORE`. Confirm the deployed stream's source with `GET_DDL('STREAM', ...)`. |
| `WPA_POSITION_STRM` | View `WPA_POSITION_VW` | Task trigger and realtime position delete/insert change handling. |
| `WPA_AC_POSN_SUM_STRM` | View `WPA_POSN_SUM_VW` | Task trigger, realtime eligibility/count, and summary change processing. |
| `WPA_CUST_AC_ALIAS_STRM` | Table `NPF_CUST_AC_ALIAS` | Task trigger and enrollment view/fallback. |
| `WPA_POSITION_REALTIME_SUM_STRM` | View `WPA_POSITION_REALTIME_SUM_VW` | Supplemental realtime position-summary keys and an inner realtime-procedure condition. |

`WPA_IIDR_DATA_LOAD_SRC_STRM` is shown as a table, not a stream, and is read by the end-of-marker view. Do not confuse it with `WPA_PE_DATA_LOAD_SRC_STRM`.

## Batch route details

### Intake and selection

`WPA_PE_LOAD_BATCH_PROC` inserts completed load records not already marked completed in `WPA_PE_DATA_LOAD_STATUS`. It then selects the oldest in-process record by `LOAD_DTL_ID`, excluding IDs 6, 7, 12, and 987. For each selected row it calls the batch position loader asynchronously, waits for completion, calls `WPA_DAILY_DATA_LOAD_STAUS_PROC`, and marks that status row complete.

### Position summary and calendar staging

`WPA_LOAD_AC_POSITION_BATCH_PROC` selects account/customer mappings according to source ID, stream ID, and demo-source rules. It stages summary rows updated on or after the load date. Its supplemental insert looks for valuation keys present in recently updated `NPF_POSITION` but absent from the first staging load, then joins those keys back to `NPF_AC_POSN_SUM`.

The regular valuation calendar takes `NPF_CALENDAR_DATE` from `wpa_calendar_load`. For source IDs 5 and 10, the valuation window begins at `BNK_OPEN_DATE`; for other sources, the account staging join uses `MARKET_OPEN_DATE`. In that other-source branch, the subsequent summary join uses `BNK_OPEN_DATE`, which differs from the first join. The procedure removes certain future weekday holidays from the temporary calendar, using a seven-day horizon.

The transaction valuation calendar is built from all selected accounts and relevant summary rows. It uses a left join so a valuation date can fall back to the staged account valuation date (sources 5/10) or the calendar date (other sources). Its holiday cleanup runs through the end of the load month.

### Position detail and cleanup

The dynamic merge function uses `WPA_AC_POSN_VALN_TEMP` joined to `NPF_POSITION`, requiring matching account, valuation date, runtime, frequency, and data source, and requiring either position or summary update time to meet the supplied dependency date. It adds deposit or loan details based on source ID and merges on the target position dimensions.

Before that merge, the procedure deletes target positions identified as true deleted audit records by `WPA_AC_POSN_DEL_VW`. Afterward it removes target position rows for staged account/valuation-date combinations that no longer have a matching calendar/customer/account/valuation-date/runtime row.

The regular and transaction valuation calendar merges match on account, customer, calendar date, and data source. The transaction target also sets `IS_UPD_FLG` to `Y` on update and `N` on insert.

## Realtime route details

The controller requires position-stream data and summary-stream rows. `WPA_LOAD_AC_POSITION_PROC` first checks for in-process status rows for IDs 6, 7, 12, or 987 and stages transaction-calendar rows for those when present. Its main position path is conditional on `WPA_POSITION_REALTIME_SUM_STRM` having data.

It handles position stream deletes by removing matching position target rows and records stream changes in `WPA_PE_STREAM_DATA_HIST`. It combines delete/insert summary-stream rows with summary rows whose keys appear in the realtime position-summary stream but are absent from the summary stream. Deleted summary keys are removed from both valuation-calendar targets.

For inserts, it joins account/customer details, expands summary valuations across `wpa_calendar_load`, selects one best valuation per customer/account/calendar date, removes prepopulated future weekday holidays, then merges both valuation-calendar targets. It joins those calendar rows to `NPF_POSITION_REALTIME_FINAL_VIEW` and merges position details into `WPA_AC_POSITION`; a subsequent delete removes unmapped rows for the affected account/valuation keys.

The realtime DDL excerpt contains a suspicious `..., NPF_AC_POSN_SUM strm, where` sequence in the `WPA_REAL_POSN_STG` query. If that text is verbatim from the deployed definition, it appears syntactically invalid; verify the deployed procedure or original source before relying on that excerpt.

## Account-enrollment route details

The enrollment view returns recent alias inserts/updates for customers with non-null names. `WPA_AC_ALS_POSN_LOAD` unions those rows with the missing-transaction-history view, checks that the account set is nonempty and that at least one account has an `NPF_AC_POSN_SUM` row, then prepares three adjacent yearly windows covering approximately the preceding three years through today. It invokes the one-time procedure for a window only when position-summary rows exist in that window.

The one-time procedure reuses `WPA_AC_TEMP` when the caller supplied it; for an empty temp table it builds an account list using optional source/customer/account filters. It builds regular and transaction valuation calendar rows for the specified date range, merges both calendars, and loads matching position detail for the range.

## Final targets and source tables

These are the three final business-data targets written by the position flow. The calendar tables contain the selected account valuation for each calendar date; the position table contains the instrument-level detail.

| Final target | Main source data and how it is used |
|---|---|
| `PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_VALN_CAL` | `NPF_AC_POSN_SUM` valuations, account/customer mapping, and `wpa_calendar_load.NPF_CALENDAR_DATE`. The process chooses the best available valuation per account/customer/calendar date. |
| `PROD_WPA_HOLDINGS_DB.CORE.WPA_TRAN_AC_POSN_VALN_CAL` | The same summary and calendar inputs, with transaction-specific fallback valuation dates when no summary valuation is found. |
| `PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION` | Detailed rows from `NPF_POSITION` (or `NPF_POSITION_REALTIME_FINAL_VIEW` in realtime), joined to the staged calendar/account rows. Deposit and loan lookup columns come from the deposit/history and loan tables when applicable. |

### Business source tables

| Source table | Use in the flow |
|---|---|
| `PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_POSN_SUM` | Account-level valuation history; feeds both calendar targets and identifies valuation keys for position loading. |
| `PROD_WPA_HOLDINGS_DB.CORE.NPF_POSITION` | Instrument-level position data; primary batch and one-time detail source, and current-row input to realtime position views. |
| `PROD_WPA_ACCOUNTS_DB.CORE.NPF_ACCOUNT` | Account ID and data-source mapping. |
| `PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUST_AC_ALIAS` | Account-to-customer mapping and alias change source for enrollment. |
| `PROD_WPA_ACCOUNTS_DB.CORE.NPF_CUSTOMER` | Customer mapping and named-customer eligibility. |
| `PROD_WPA_ACCOUNTS_DB.CORE.NPF_STREAM_AC_LOAD` | Stream-specific account selection in the batch path. |
| `PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT` | Current deposit detail lookup for source 5 (and the combined source 98 path). |
| `PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_DEPOSIT_HIST` | Historical deposit detail lookup for source 5 (and source 98). |
| `PROD_WPA_HOLDINGS_DB.CORE.NPF_AC_LOAN` | Loan detail lookup for source 10 (and source 98). |
| `PROD_WPA_TRANSACTION_DB.CORE.wpa_calendar_load` | Calendar dates and bank/market open-date boundaries used to expand valuations. |
| `PROD_WPA_COMMON_UTIL_DB.CORE.npf_calendar` | Open-day and holiday flags used to remove prepopulated holiday calendar rows. |
| `PROD_WPA_COMMON_UTIL_DB.CORE.NPF_DECODE` | Source-to-stream mapping used by the end-of-marker view. |
| `PROD_WPA_TRANSACTION_DB.CORE.WPA_PE_TRAN` | Recent transaction evidence used by the missing-transaction-history view for enrollment. |

### Stream, audit, and view inputs

The procedures often read stream-backed views rather than the base table directly. Their underlying source lineage supplied in the DDL is:

| Flow input | Underlying source |
|---|---|
| `WPA_PE_DATA_LOAD_SRC_STRM` | Declared as a stream on `WPA_DATA_LOAD_SRC_STRM`; the supplied table DDL is for `PROD_WPA_ACCOUNTS_DB.CORE.WPA_DATA_LOAD_SRC_STRM`, while procedure references use a holdings-database stream. Verify the deployed stream source. |
| `WPA_POSITION_STRM` | Stream on `WPA_POSITION_VW`, which selects recent `NPF_POSITION` rows for data sources 6, 7, and 12. |
| `WPA_AC_POSN_SUM_STRM` | Stream on `WPA_POSN_SUM_VW`, which selects recent `NPF_AC_POSN_SUM` rows joined to `NPF_ACCOUNT`. |
| `WPA_CUST_AC_ALIAS_STRM` | Stream on `NPF_CUST_AC_ALIAS`; the enrollment view also joins `NPF_ACCOUNT` and `NPF_CUSTOMER`. |
| `WPA_POSITION_REALTIME_SUM_STRM` | Stream on `WPA_POSITION_REALTIME_SUM_VW`, which joins `NPF_POSITION`, `NPF_ACCOUNT`, `NPF_CUST_AC_ALIAS`, and `NPF_CUSTOMER`. |
| `WPA_AC_POSN_DEL_VW` | Reads `PROD_NPF_DB.CDC_DIRECT.NPF_POSITION_AUD_DEL_STRM` and checks surviving keys in `NPF_POSITION`. |
| `NPF_POSITION_REALTIME_FINAL_VIEW` | Combines current `NPF_POSITION` rows with the latest applicable rows from `PROD_NPF_DB.CDC_DIRECT.NPF_POSITION_AUD_REALTIME_STRM`. |
| `WCA_WPA_DATA_LOAD_END_OF_MARKER_VW` | Reads `WPA_IIDR_DATA_LOAD_SRC_STRM`, `NPF_AC_POSN_SUM`, `NPF_POSITION`, and `NPF_DECODE`. |
| `WPA_NEW_ACCOUNT_ENROLLMENT_BATCH_VW` | Reads `NPF_CUST_AC_ALIAS`, `NPF_ACCOUNT`, `NPF_CUSTOMER`, and `WPA_CUST_AC_ALIAS_STRM`. |
| `WCA_TRAN_AC_SUM_MISSING_TRANSACTION_HIST_VW` | Reads account, alias, customer, valuation-calendar targets, and recent `WPA_PE_TRAN` rows. |

### Operational and audit write targets

These tables are also modified, but they are control, status, or audit outputs rather than the three final position data targets.

| Object | Role |
|---|---|
| `PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_STATUS` | Batch process state (`INPROCESS`/`COMPLETED`) and timing. |
| `PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_BATCH_LOAD_DTL` | Per-source/stream batch completion/error state. |
| `PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_DATA_LOAD_STAUS` | Daily completion marker after configured batch stream rows are complete. |
| `PROD_WPA_TRANSACTION_DB.CORE.WPA_DAILY_STRM_REALTM_LOAD_DTL` | Realtime stream process status; the supplied SQL spells the object `...REALTM...`. |
| `PROD_WPA_HOLDINGS_DB.CORE.WPA_PROC_EXECUTION_LOG` | Stage timing, counts, and errors. |
| `PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_STREAM_DATA_HIST` | Realtime position stream change history. |

## Items to verify before changing or operating the flow

1. **Load-source stream lineage:** The task and batch procedure read `PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_SRC_STRM`, but the supplied unqualified stream DDL says `ON TABLE WPA_DATA_LOAD_SRC_STRM`, and the provided table DDL for that name is in `PROD_WPA_ACCOUNTS_DB.CORE`. Confirm the deployed stream's fully qualified source.
2. **End-marker lineage:** `WCA_WPA_DATA_LOAD_END_OF_MARKER_VW` reads `PROD_WPA_HOLDINGS_DB.CORE.WPA_IIDR_DATA_LOAD_SRC_STRM`; verify how its rows correspond to rows in the batch input stream. Its count is compared to a distinct-group count, so differences in row cardinality can affect routing.
3. **Realtime IDs in batch handling:** `WPA_PE_LOAD_BATCH_PROC` excludes IDs 6, 7, 12, and 987, while `WPA_LOAD_AC_POSITION_PROC` has logic to handle those IDs only when it is called. Confirm which component is responsible for those in-process batch rows when the controller selects the batch route.
4. **Batch recheck predicate:** The controller's second batch recheck counts all rows in `WPA_PE_DATA_LOAD_SRC_STRM`, not distinct completed groups, while the end-marker count is based on completed rows. Confirm that this is intentional.
5. **Alias fallback consumption:** The fallback creates a temporary table from `WPA_NEW_ACCOUNT_ENROLLMENT_BATCH_VW`, which was counted as empty. The shown statements do not visibly perform a DML operation that consumes/advances `WPA_CUST_AC_ALIAS_STRM`; verify whether another mechanism handles the intended cleanup.
6. **Realtime procedure text:** Verify the suspicious comma before `WHERE` in the supplied realtime staging query against the deployed DDL.
7. **One-time account filters:** The account-selection `WHERE` clause combines `OR` and `AND` without grouping. Confirm the intended optional-filter logic and SQL operator precedence.
8. **Calendar boundary consistency:** In the batch regular calendar's non-5/10 branch, one join uses `MARKET_OPEN_DATE` while its summary lookup uses `BNK_OPEN_DATE`. Confirm the intended window.

## Retrieval commands

Use read-only metadata commands to confirm definitions; do not invoke the processing procedures to inspect them.

```sql
SELECT GET_DDL('TASK', 'PROD_WPA_HOLDINGS_DB.CORE.WPA_POSN_EXEC_CONTROLLER_TASK');
SELECT GET_DDL('PROCEDURE', 'PROD_WPA_HOLDINGS_DB.CORE.WPA_POSN_EXEC_CONTROLLER()');
SELECT GET_DDL('STREAM', 'PROD_WPA_HOLDINGS_DB.CORE.WPA_PE_DATA_LOAD_SRC_STRM');
SELECT GET_DDL('VIEW', 'PROD_WPA_HOLDINGS_DB.CORE.WPA_AC_POSN_DEL_VW');
```
