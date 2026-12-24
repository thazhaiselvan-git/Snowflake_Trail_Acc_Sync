# CSTM Asset Schema Category: Session Knowledge Base

Consolidated record of the design, logic, decisions, validation approach and open items for
`WPA_CSTM_ASSET_SCHEMA_CATG` (Oracle `npf_common_pkg.npf_asst_typ_mgr` 6-arg + 11-arg and `NPF_CUST_SCHEMA_RULE_EVALUATION_PKG.RULE_EVALUATION`
rebuilt on Snowflake). Self-contained: usable from any account. Keep it together with the SQL files listed in §12.

**Status (Dec 2026):** data **signed off by testers and the BA**, including the rule-code and NPF-description changes.
Load = **10-minute schedule** + **immediate trigger on 4 config tables** + **single MERGE** (insert / update / delete).

**V8 (Dec 2026, CAS request, after sign-off):** standard `CNTRY_RISK_CODE` / `CNTRY_RISK_DESC` + custom `CSTM_CNTRY_RISK_CODE` / `CSTM_CNTRY_RISK_DESC` added to the view, table and MERGE (output only; see §4a).
Code is ready, **not yet deployed / retested**; planned for the post-moratorium release.

---

## 1. Goal and final decision

- Replace the Oracle procedure logic and the old Snowflake stored procedure + streams load with a simpler, reviewable Snowflake design.
- **Final approach: View + MERGE procedure + 2 serverless tasks**, deployed with Liquibase.
  The dynamic-table approach was built and validated, then dropped (`Drop Dynamic Tables Liquibase.sql`).
- Oracle parity was proven on 25 hand-picked cases across all 7 Oracle branches, plus an independent validation script.
  On top of that, two business-requested changes were added and signed off (§4).

## 2. Objects (`<ENV>_WPA_ASSET_DB.CORE`)

| Object | Type | Purpose |
|---|---|---|
| `WPA_CSTM_ASSET_SCHEMA_CATG_VW` | View | All business logic (signed-off Rule Codes version) |
| `WPA_CSTM_ASSET_SCHEMA_CATG_TBL` | Table | Physical result read by consumers (+ `LOAD_TS`). V8: `CREATE OR REPLACE ... COPY GRANTS` with the 2 country columns |
| `WPA_CSTM_ASSET_SCHEMA_CATG_LOAD_SP` | SQL procedure | Consume 4 trigger streams → single MERGE (insert / update / delete) |
| `WPA_CSTM_ASSET_SCHEMA_CATG_TSK` | Serverless task | `SCHEDULE = '10 MINUTES'` (positions, transactions, assets) |
| `WPA_CSTM_ASSET_SCHEMA_CATG_RULE_TSK` | Serverless triggered task | `WHEN SYSTEM$STREAM_HAS_DATA` on any of the 4 streams |
| `NPF_CSTM_RULE_MSTR_CATG_STRM`, `NPF_CSTM_RULE_COND_CATG_STRM`, `NPF_CSTM_SCHEMA_CATG_STRM`, `NPF_CUST_CSTM_SCHEMA_CATG_STRM` | Streams | Trigger only; data is always re-read from the base tables |
| `WPA_CSTM_ASSET_SCHEMA_CATG_STRM_SINK` | **Temporary** table (session) | Created inside the procedure; used only to consume the streams |

Sources:
- `NPF_CUST_CSTM_SCHEMA`
- `WPA_AC_POSITION` (`<ENV>_WPA_HOLDINGS_DB.CORE`)
- `WPA_TRANSACTION` (`<ENV>_WPA_TRANSACTION_DB.CORE`)
- `NPF_ASSET`
- `NPF_ASSET_CATG`
- `NPF_DECODE` (`<ENV>_WPA_COMMON_UTIL_DB.CORE`)
- `NPF_CSTM_SCHEMA`
- `NPF_CSTM_RULE_MSTR`
- `NPF_CSTM_RULE_COND`

ENV prefix: `DEV_` in the Liquibase file, `UAT2_` in the reference files.

## 3. Grain (which rows exist)

**One row per `SCHEMA_ID × CUST_SK × INSTR_ID × ISS_TYPE`**, with `RPTG_TYPE = 'WLT'`.
- Customer schemas: every (`CUST_SK`, `SCHEMA_ID`) in `NPF_CUST_CSTM_SCHEMA`.
- × the customer's (instrument, issue type) from **positions on any date** and **all transactions**, de-duplicated with `UNION`.
  - The issue type comes from the source row (`AST_ISS_TYPE`), **not** from `NPF_ASSET`.
  - Sean confirmed that different issue types must **not** be combined. The CAS page combining them is a page-side issue.
  - A blank issue type is treated as NULL: the row is kept and gets the default category.
  - A "latest date only" filter was rejected because it misses instruments (cust 104265: about 6,104 held; 399,775 in the old cross-join bug).
- The instrument must exist in `NPF_ASSET`; otherwise there is no row.
- The scan is limited to customers that have a custom schema (`cust_scope`).

### Same SCHEMA_ID + CUST_SK + INSTR_ID, different ISS_TYPE: where the logic splits

| CTE | Uses ISS_TYPE? | Effect |
|---|---|---|
| `cust_instr` | Yes, from the position or transaction row | 2 issue types → 2 rows (the split starts here) |
| `asset_std` | Yes, `NPF_ASSET_CATG` on `WLT` + `ISS_TYPE` | **Main difference:** each issue type gets its own standard category |
| `combo` / `rule_eval` / `rule_pick` | Indirectly | Different standard descriptions can match different rules, or none |
| `cstm_row` | **No**, keyed on SCHEMA_ID + INSTR_ID | A custom row applies equally to all issue types |
| MERGE | Yes, 4-key match with `EQUAL_NULL(ISS_TYPE)` | Each issue-type row is inserted, updated or deleted on its own |

Effect on the columns:
- **Path 1 (custom row):** the `CSTM_*` columns are identical across issue types, and only the standard columns differ.
- **Path 2 (rules):** the `CSTM_*` columns can differ by issue type.

Validated example (schema 6892, cust 300079, instr `CbpfBuNT90`, no custom row):
- **EQUIETF** (05 Equities / 50 Funds - Equities ETF): the rule matched, giving `284-C` / `285-C`, TRADITIONAL GROWTH / CANADIAN EQUITIES.
- **FIXEDETF** (10 Fixed Income / 51 Funds - Fixed Income ETF): no rule matched, giving `10-S` / `10-51-S` and the standard descriptions.

## 4. Column logic: signed off (deployed)

First question per row: **is there an active custom row in `NPF_CSTM_SCHEMA` for (`SCHEMA_ID`, `INSTR_ID`)?** It must have `RPTG_TYPE='WLT'` and `END_DT IS NULL`; if more than one is active, the latest `START_DT` is used.
- YES → **Path 1, custom row.** Rules are not evaluated.
- NO → **Path 2, rules or standard.**

"Standard" = `NPF_ASSET_CATG` lookup on the row's issue type (`RPTG_TYPE='WLT'`). If no mapping row exists, the defaults are 30 'Other Assets' / 20 'Miscellaneous'. Defaults apply only when the row is missing, not when it holds NULL values.

| Column | Path 1: custom row | Path 2: rule matched | Path 2: no rule |
|---|---|---|---|
| `SUPCATG_CODE` / `SUBCATG_CODE` | standard | standard | standard |
| `SUPCATG_DESC` / `SUBCATG_DESC` | **standard NPF desc** | **standard NPF desc** | standard desc |
| `CSTM_SUPCATG_CODE` | custom sup + `-C`, else NPF sup + `-S` | **rule sup code + `-C`**, else std sup + `-S` | std sup + `-S` |
| `CSTM_SUBCATG_CODE` (**V5 format** `<cstm sup>-<sub>-C/S`) | `<cstm sup>-` + custom sub + `-C`, else `<cstm sup>-` + NPF sub part + `-S` | `<cstm sup>-` + **rule sub code + `-C`**, else std sup-sub + `-S` | std sup-sub + `-S` |
| `CSTM_SUPCATG_DESC` / `CSTM_SUBCATG_DESC` | custom desc (as-is, even NULL) | rule desc (last → first → standard) | standard desc |
| `SCHEMA_DESC` | `NPF_CUST_CSTM_SCHEMA.SCHEMA_DESC` | same | same |
| `CNTRY_RISK_CODE` (V8) | `NPF_ASSET.CNTRY_RISK_DCDE` | same | same |
| `CNTRY_RISK_DESC` (V8) | `NPF_DECODE` desc (`DCDE_TYPE='CNTRY'`), NULL if not found | same | same |
| `CSTM_CNTRY_RISK_CODE` (V8) | `CSTM_CNTRY_RISK_DCDE`, else `NPF_CNTRY_RISK_DCDE`, else `CNTRY_RISK_CODE` (plain code, **no -C/-S**) | `CNTRY_RISK_CODE` | `CNTRY_RISK_CODE` |
| `RULE_SK` (V8, VARCHAR) | NULL | all matching rules, comma-separated in `RULE_SK` order (e.g. `284,300`) | NULL |
| `CSTM_TYPE` (V8) | `MANUAL` | `RULE` | `DEFAULT` |
| `CSTM_CNTRY_RISK_DESC` (V8) | desc of the chosen code: CSTM desc (blank -> decode of CSTM code), else (NPF code) CSTM desc if not NULL, else `NPF_DECODE` desc of NPF code; no custom country -> `CNTRY_RISK_DESC` | `CNTRY_RISK_DESC` | `CNTRY_RISK_DESC` |
| `LOAD_TS` | when the row was last inserted or changed | same | same |

The Path 1 code matrix comes from Oracle's 4-branch IF; each code is decided independently:

| Custom SUP / SUB code | CSTM_SUPCATG_CODE | CSTM_SUBCATG_CODE |
|---|---|---|
| present / present | `<cstm sup>-C` | `<cstm sub>-C` |
| NULL / present | `<npf sup>-S` | `<cstm sub>-C` |
| present / NULL | `<cstm sup>-C` | `<npf sub>-S` |
| NULL / NULL | `<npf sup>-S` | `<npf sub>-S` |

`<npf ..>` = the `NPF_SUPCATG_CODE` / `NPF_SUBCATG_CODE` stored on the custom row.

### Signed-off changes vs Oracle (business request, approved by testers + BA)

1. **Rule codes.** The CAS page needs the custom codes.
   - `rule_eval` carries `RULE_CSTM_SUPCATG_CODE` / `_SUBCATG_CODE`; `rule_pick` adds `r1_*_code` / `rn_*_code` (first and last matching rule).
   - Each code is taken from **the same rule that supplied the description**, using the same logic for sup and sub:
     - `WHEN rn_sup IS NOT NULL AND rn_sup_code IS NOT NULL THEN rn_sup_code || '-C'`
     - `WHEN rn_sup IS NULL AND r1_sup IS NOT NULL AND r1_sup_code IS NOT NULL THEN r1_sup_code || '-C'`
     - otherwise standard `-S`.
2. **V5 sub-code format (team request, confirmed by the business).** `CSTM_SUBCATG_CODE` is always `<CSTM_SUPCATG_CODE without -C/-S>-<bare sub code>-<C/S of the sub part>`. `CSTM_SUPCATG_CODE` is unchanged.
   - Examples: `10-S` + `624-C` → `10-624-C`; `623-C` + `25-05-S` → `623-05-S`; `437-C` → `437-438-C`; standard `10-100-S` unchanged; no sup code → `0-05-S`.
   - The suffix follows the sub part only (`623-05-S` stays `-S` although the sup is custom).
   - SQL: the `out` CTE returns `cstm_sub_part`; custom-row NPF sub `25-05` → `SPLIT_PART(npf_subcatg_code,'-',-1)`; the final SELECT builds `NVL(NULLIF(REGEXP_REPLACE(cstm_supcatg_code,'-[CS]$',''),''),'0') || '-' || cstm_sub_part`.
   - Liquibase: view changeset `WPA_CSTM_ASSET_SCHEMA_CATG_VW-VIEW_APPROACH_V5`. Check: `WHERE cstm_subcatg_code NOT RLIKE '^[^-]+-[^-]+-[CS]$'` returns 0 rows.
   - Oracle never returned rule codes (it overwrote descriptions only).
3. **NPF description fix.** `SUPCATG_DESC` / `SUBCATG_DESC` always hold the **standard** NPF description (`std_sup_desc` / `std_sub_desc`). The custom or rule value goes only to `CSTM_*_DESC`.
   - The final SELECT uses `out.supcatg_desc AS cstm_supcatg_desc`, qualified because the output alias has the same name.
   - In Oracle the single description pair was overwritten, so `SUPCATG_DESC` equalled `CSTM_SUPCATG_DESC`.

### 4a. V8: Country of risk columns (CAS request, Dec 2026)

- Requested by the CAS Snowflake query rewrite after sign-off. Not in Oracle's output.
- `asset_std` already computed `cntry_desc` for rule evaluation; V8 also carries `a.cntry_risk_dcde AS cntry_risk_code`.
  Both pass through `calls` → `out` → final SELECT (`cntry_desc` is output as `CNTRY_RISK_DESC`). Added as the **last two columns** after `SCHEMA_DESC`.
- **No impact on other logic:** `combo` selects an explicit column list, so rule evaluation still groups on the same 3 values;
  Path 1 / Path 2, codes, descriptions and grain are unchanged. Country is per instrument, so no new rows.
- **Custom country (team request):** `CSTM_CNTRY_RISK_CODE` / `CSTM_CNTRY_RISK_DESC` from the same active custom row as SUP/SUB
  (`cstm_row`: WLT, `END_DT IS NULL`, latest `START_DT`). Based on Oracle `get_cstm_cntry_risk_desc`, which `npf_asst_typ_mgr` never called.
  - Code (plain, **no -C/-S suffix**, user decision): `CSTM_CNTRY_RISK_DCDE`; if NULL, the row's `NPF_CNTRY_RISK_DCDE` (seen often in UAT);
    if both NULL, or no custom row, `NPF_ASSET.CNTRY_RISK_DCDE`. No code anywhere -> NULL.
  - Desc follows the chosen code (user decision, simpler approach): CSTM code -> `CSTM_CNTRY_RISK_DESC` (blank -> `NPF_DECODE` desc of the CSTM code);
    NPF code -> `CSTM_CNTRY_RISK_DESC` if not NULL, else `NPF_DECODE` desc of `NPF_CNTRY_RISK_DCDE` (extra `LEFT JOIN NPF_DECODE dc` in `calls`); neither -> existing standard desc.
  - Rules do **not** change the country (`RULE_CSTM_CNTRY_RISK_*` unused), and rules still test the standard country desc.
  - Custom row only, no rule country (default, question skipped). Confirm with the BA.
- **RULE_SK + CSTM_TYPE (tester request):** `rule_pick` adds `LISTAGG(rule_sk, ',') WITHIN GROUP (ORDER BY rule_sk) AS rule_sk_list`
  (all matching rules; values come from the last, falling back per column to the first, so middle rules in a 3+ list match but do not supply values). `CSTM_TYPE`: custom row -> `MANUAL`, rule matched -> `RULE`,
  else `DEFAULT`. `RULE_SK` only on `RULE` rows. A matching rule with no desc/code would count as `RULE`; none exist in UAT today.
- Refresh: `NPF_ASSET` / `NPF_DECODE` changes are picked up by the 10-minute task; `NPF_CSTM_SCHEMA` changes trigger immediately (existing stream).
- Deployment (user decision): **`CREATE OR REPLACE TABLE`, not `ALTER`**. Data is dropped once; the next `LOAD_SP` run reloads it
  (all inserts, every `LOAD_TS` reset). Run `CALL ..._LOAD_SP()` right after the deploy to avoid an empty-table window.
- Liquibase: **all 14 changesets renamed to `..._VIEW_APPROACH_V8`** (user decision), so Liquibase runs every one again on the next deploy:
  tasks suspended first (SUSPEND changesets moved to the top), then view + table recreated, TRUNCATE (harmless, table is new), streams `CREATE IF NOT EXISTS` (offsets kept), procedure, tasks recreated / resumed.
  Later deploys keep the data unless the table changeset ID changes again. The UAT2 reference file is a plain script: re-running it drops the data.
- Pre-V8 copies of both SQL files: sandbox `/root/work/kb/backup_v5/` (not in the workspace).

### 4b. V8: Final column order (view = table)

`SCHEMA_ID, SCHEMA_DESC, CUST_SK, INSTR_ID, RPTG_TYPE, ISS_TYPE` (keys + grain) →
`CSTM_TYPE, RULE_SK` (classification) →
`SUPCATG_CODE, SUPCATG_DESC, SUBCATG_CODE, SUBCATG_DESC` (standard category) →
`CSTM_SUPCATG_CODE, CSTM_SUPCATG_DESC, CSTM_SUBCATG_CODE, CSTM_SUBCATG_DESC` (custom category) →
`CNTRY_RISK_CODE, CNTRY_RISK_DESC` (standard country) → `CSTM_CNTRY_RISK_CODE, CSTM_CNTRY_RISK_DESC` (custom country) → `LOAD_TS`.

- View final SELECT, table DDL and MERGE (source, change check, UPDATE, INSERT) all follow this order.
- View and table share the same order, so `SELECT * EXCLUDE load_ts ... EXCEPT` checks still work.
- Consumers reading the table by column position (not by name) must be checked.

### Oracle source references
- `Asset Type Manager - Oracle.sql`, lines 221–301: the custom path (4-branch IF).
- Lines 341–350: the rule path (`RULE_EVALUATION` is called; in Oracle only the descriptions are overwritten).
- `Rule Evaluation Oracle.sql`:
  - lines 8–10: OUT parameters are descriptions only;
  - line 37: condition count;
  - lines 43–66: condition evaluation and the match test;
  - lines 70–76: rule descriptions are captured;
  - lines 96–97: `COALESCE(desc_2, desc_1, standard)`.

## 5. Rule evaluation detail (Path 2)

- Only active rules (`RULE_STAT = 'A'`) of the schema are used, ordered by `RULE_SK`.
- Conditions are in `NPF_CSTM_RULE_COND`:
  - **Field:** `CSTM_SUPCATG_DESC` | `CSTM_SUBCATG_DESC` | `CSTM_CNTRY_RISK_DESC`, compared against the **standard** values.
  - **Operator:** `EQUAL` | `NOTEQUAL` vs `RULE_FLD_VALUE`.
  - Country = `NPF_ASSET.CNTRY_RISK_DCDE` → `NPF_DECODE` (`DCDE_TYPE='CNTRY'`) description. Not found → NULL.
- Per rule (Oracle variables → our columns):
  - `has_OR` → `has_or`: TRUE if **any** condition has `LOGICAL_OPER = 'OR'` (Oracle lines 60–62).
  - `v_cond_cnt` → `n_cond`: number of conditions (line 37 / 64).
  - `v_cnt` → `n_true`: number of conditions that are true (lines 43–57).
- **Match** (Oracle line 66): `(has_or AND n_true > 0) OR (NOT has_or AND n_true = n_cond)`.
  - A rule with **zero** conditions matches (0 = 0).
  - A NULL input or value means the condition is false (never counted).
- **Result:** with 1 match, that rule is used. With more than 1, the **last** match (highest `RULE_SK`, `MAX_BY`) wins, falling back per column to the first (`MIN_BY`), then standard. With no match, the standard values are used. Codes follow their description (§4).
- **Snowflake optimisation:** rules are evaluated once per distinct (std sup desc, std sub desc, country desc) combo (`CROSS JOIN combo`), not per instrument. The result is identical because rules can only see those three values. The join back uses `NVL(desc,'#NULL#')` keys.

## 6. Oracle → Snowflake semantic rules (P1–P11)

| # | Rule |
|---|---|
| P1 | Defaults only when the `NPF_ASSET_CATG` row is missing: `IFF(ac.iss_type IS NULL, default, col)` |
| P2 | Oracle `''` = NULL → `NULLIF(col,'')` |
| P3 | Oracle `CONCAT(NULL,'x')='x'` → `NVL(col,'') \|\| '-S'` |
| P4 | NULL comparisons never match |
| P5 | Any OR condition → OR rule, else AND |
| P6 | Zero-condition active rule matches → `LEFT JOIN` to conditions |
| P7 | 1 match → that rule; >1 → last (`MAX_BY`), per column last → first (`MIN_BY`) → standard |
| P8 | Custom path uses custom descriptions as-is (even NULL); `-C`/`-S` codes |
| P9 | More than one active custom row → latest `START_DT` (`QUALIFY`, 0 cases today) |
| P10 | `p_cust_sk` is not used by the procedure; the customer only decides which rows exist |
| P11 | **Changed (signed off):** rule codes are output as `<rule code>-C` (Oracle did not). `SUPCATG/SUBCATG_DESC` stay standard |
| P12 | **Added (V8):** `CNTRY_RISK_CODE` / `CNTRY_RISK_DESC` + `CSTM_CNTRY_RISK_CODE` / `CSTM_CNTRY_RISK_DESC` output columns (Oracle `npf_asst_typ_mgr` did not return them) |

Null-safe join keys: `NVL(desc,'#NULL#')` for rule-combo joins, and `EQUAL_NULL(iss_type, …)` for the issue-type key.

## 7. Scheduling requirements (signed off)

- Changes to `NPF_CSTM_RULE_MSTR`, `NPF_CSTM_RULE_COND`, `NPF_CSTM_SCHEMA` and `NPF_CUST_CSTM_SCHEMA` must appear **immediately**, so a stream on each table feeds the triggered task.
- All other data may lag up to **10 minutes**. Positions and transactions arrive continuously (real-time batches), so they are picked up by the scheduled task, not by streams.

Approaches considered:

| # | Approach | Result |
|---|---|---|
| 1 | Rule streams + 3-minute schedule | Earlier version; replaced |
| 2 | **Config-table streams (4) + 10-minute schedule** | **Chosen and implemented** |
| 3 | Streams on all tables + one triggered task | Rejected: the continuous position/transaction feed would run it almost constantly (cost) |
| 4 | Stream on the view | Not possible: streams on views allow only projections, filters, inner/cross joins and UNION ALL. The view uses UNION, LEFT JOIN, GROUP BY, aggregates and QUALIFY |

## 8. Load mechanism

Procedure `..._LOAD_SP` (`LANGUAGE SQL`, `EXECUTE AS CALLER`; `COMMENT` placed **before** `EXECUTE AS CALLER`, otherwise it fails to compile):

0. **Consume the 4 streams first**, in their own committed transaction:
   - `CREATE OR REPLACE TEMPORARY TABLE ..._STRM_SINK (rule_sk NUMBER)`;
   - `BEGIN TRANSACTION`;
   - 4 × `INSERT INTO sink SELECT <col> FROM <stream> WHERE 1 = 0`;
   - `COMMIT`.
   - Consuming the streams **before** the snapshot means a change made during the load stays in the stream and triggers the next run.
   - No permanent sink table is needed.
1. **Single MERGE**. It reads the view directly; there is no temp stage table any more (review comment 1).

```sql
MERGE INTO ..._TBL t
USING (
    SELECT IFF(v.schema_id IS NULL, x.schema_id, v.schema_id) AS schema_id,   -- same for cust_sk, instr_id, iss_type
           ..., v.<14 value columns>,   -- V8: + cntry_risk_code/desc, cstm_cntry_risk_code/desc
           (v.schema_id IS NULL) AS is_delete
    FROM ..._VW v
    FULL OUTER JOIN ..._TBL x
      ON x.schema_id = v.schema_id AND x.cust_sk = v.cust_sk AND x.instr_id = v.instr_id
     AND EQUAL_NULL(x.iss_type, v.iss_type)
) s
   ON t.schema_id = s.schema_id AND t.cust_sk = s.cust_sk AND t.instr_id = s.instr_id
  AND EQUAL_NULL(t.iss_type, s.iss_type)
WHEN MATCHED AND s.is_delete THEN DELETE
WHEN MATCHED AND (t.col IS DISTINCT FROM s.col OR ...)  -- all 14 value columns, NULL-safe
     THEN UPDATE SET ..., load_ts = CURRENT_TIMESTAMP()
WHEN NOT MATCHED AND NOT s.is_delete THEN INSERT (...) VALUES (..., CURRENT_TIMESTAMP());
```

How the MERGE behaves:
- **Delete (review comment 3):** Snowflake MERGE has no `WHEN NOT MATCHED BY SOURCE`. The FULL OUTER JOIN flags target-only keys as `is_delete`; this is the community workaround.
  - All **4 key columns** are used. `IFF` takes the key from the table side when the view side is NULL, because ISS_TYPE itself can be NULL.
- **Update:** only when a value changed. `IS DISTINCT FROM` is already NULL-safe (review comment 2), so untouched rows keep their `LOAD_TS`.
- **Atomic:** it is one statement. The counts come from `RESULT_SCAN(LAST_QUERY_ID())`, using the columns `"number of rows inserted"`, `"number of rows updated"` and `"number of rows deleted"`.
- **Return value:** `inserted: n, updated: n, deleted: n`.
- **On error:** `ROLLBACK` (a no-op unless step 0 left a transaction open) + `RAISE`.
- **Performance:** it should be the same as or faster than stage + MERGE + DELETE (one join, no temp-table write). Compare in the query profile.

Tasks (both serverless, both `AS CALL ..._LOAD_SP()`):

| Setting | `..._TSK` | `..._RULE_TSK` |
|---|---|---|
| Trigger | `SCHEDULE = '10 MINUTES'` | `WHEN SYSTEM$STREAM_HAS_DATA(...)` on the 4 streams, combined with OR |
| `USER_TASK_MANAGED_INITIAL_WAREHOUSE_SIZE` | `'SMALL'` | `'SMALL'` |
| `TARGET_COMPLETION_INTERVAL` | `'10 MINUTES'` | `'10 MINUTES'` |
| `SUSPEND_TASK_AFTER_NUM_FAILURES` | 3 | 3 |
| `USER_TASK_TIMEOUT_MS` | 21600000 | 21600000 |

- The owner role needs `EXECUTE MANAGED TASK`.
- **Why two tasks:** a task has *either* a schedule *or* a stream condition, so meeting both requirements needs two tasks calling one procedure.
- **Pre-requisite:** `CHANGE_TRACKING = TRUE` on the 4 config tables.

## 9. Scenarios and operational behaviour

| Scenario | Outcome |
|---|---|
| Rule / custom row / customer-schema change while idle | Triggered task fires within about 1 minute |
| Config change **during** a load (after step 0) | It stays in the stream, so the triggered task runs right after. Never missed |
| Config change before step 0 of a scheduled run | Consumed by that run and included in its snapshot |
| Both tasks at once | A task never overlaps itself (`ALLOW_OVERLAPPING_EXECUTION` default FALSE). When the two tasks overlap, the second MERGE waits for the first to commit (lock). Readers are never blocked (READ COMMITTED) |
| Position / transaction / asset change | Picked up by the 10-minute task (≤ 10 min) |
| Load fails after step 0 | Rollback, table unchanged; the next 10-minute run recomputes everything (≤ 10 min delay) |
| Persistent error | Task suspends after 3 failures; visible in `TASK_HISTORY`; the table keeps its last good state |
| Redeploy (Liquibase) | `CREATE STREAM IF NOT EXISTS` keeps the offsets; `CREATE TABLE IF NOT EXISTS` keeps the data |
| Stream staleness | Every run (scheduled or triggered) consumes all 4 streams, so the offsets keep moving. They can only go stale if both tasks stay suspended for longer than retention plus the extension (14 days by default). Fix: `CREATE OR REPLACE STREAM` ×4, `CALL LOAD_SP()`, resume the tasks. Monitor `SHOW STREAMS` (`stale`, `stale_after`) |

Snowflake docs:
- [Transactions](https://docs.snowflake.com/en/sql-reference/transactions) ("Resource locking", "Lock timeout parameters", "Deadlocks"):
  - UPDATE, DELETE and MERGE hold locks that prevent parallel UPDATE, DELETE and MERGE.
  - Locks are released on COMMIT or ROLLBACK.
  - `LOCK_TIMEOUT` default is 43200 seconds.
  - Deadlocks are detected and a victim is chosen. A deadlock is unlikely here because there is a single table and the same lock order.
- Other references:
  - [MERGE](https://docs.snowflake.com/en/sql-reference/sql/merge);
  - [CREATE TASK](https://docs.snowflake.com/en/sql-reference/sql/create-task);
  - [Triggered tasks](https://docs.snowflake.com/en/user-guide/tasks-triggered);
  - [Streams on views](https://docs.snowflake.com/en/user-guide/streams-intro#streams-on-views);
  - community article "Workaround for WHEN NOT MATCHED BY SOURCE THEN DELETE".

## 10. Validation and monitoring

- **Validation script:** `Validation - CSTM Asset Schema Catg DY.sql` (independent Oracle re-implementation, per row and scenario).
- **Test pack for one schema** (e.g. 6892), with no table creation:
  - Run the T4 comparison query once, then `SET T4_QID = LAST_QUERY_ID();`.
  - T5–T8 read `TABLE(RESULT_SCAN($T4_QID))`: summary by scenario, mismatches, one instrument, samples.
  - Scenarios: `P1-CUSTOM`, `P2-RULE(1)`, `P2-RULE(N)`, `P2-STANDARD`.
- **Section 4 checks in the Rule Codes file:** rule-code rows, NPF description equals `NPF_ASSET_CATG`, grain check.
- **MERGE test (DEV):**
  1. `CALL ..._LOAD_SP()`; check the inserted / updated / deleted counts.
  2. End a custom row or change a rule; check that the triggered task runs.
  3. Table `EXCEPT` view, and view `EXCEPT` table: both must return 0 rows.
  4. Compare the timing with the old procedure.
- **Trace queries:** source vs target for one instrument (descriptions and codes, `source_used`, `exp_*` vs `tgt_*`). To explain a rule match, check `NPF_CSTM_SCHEMA` (custom row), then the active `NPF_CSTM_RULE_MSTR` + `NPF_CSTM_RULE_COND` for the schema.
- **Multi-issue-type check:** instruments whose issue types map to different categories (`COUNT(DISTINCT HASH(...)) > 1`).
- **Performance and credits:**
  - `INFORMATION_SCHEMA.TASK_HISTORY` (state, duration, skipped, `return_value`).
  - `SERVERLESS_TASK_HISTORY` (`credits_used`).
  - Step breakdown via `ACCOUNT_USAGE.QUERY_HISTORY` joined on the task's `session_id`.
  - Overlap check between the two tasks.
- **Excel tip:** import `INSTR_ID` / codes as **Text**. Otherwise `2.53E+10` and `05` → `5` cause false mismatches.

## 11. Validated examples (UAT2)

| Schema / Instrument | Path | Result |
|---|---|---|
| 10391 / 29148790000 | Custom row (code 01, Clone) | `01-C`, `25-05-S`, CSTM desc Clone / Partnerships ✓ |
| 10391 / 59222950000 | Custom row (code 02, Testing) | `02-C`, `25-05-S`, CSTM desc Testing / Partnerships ✓ |
| 10391 / 74289530000 | Custom row (no custom code, NPF 80) | `80-S`, `25-05-S`, CSTM desc All Other / Partnerships ✓ |
| 10391 / 25292480001 | No custom row, rule 225 inactive | `90-S`, `90-10-S`, standard ✓ |
| 6892 / CbpfBuNT90 EQUIETF | Rule matched | `284-C` / `284-285-C` (V5; was `285-C`), TRADITIONAL GROWTH / CANADIAN EQUITIES ✓ |
| 9811 / 81251200000 PRAFIC | Custom row (custom sub 624) | `10-S` / `10-624-C` (V5) ✓ confirmed |
| 9811 / 76599800000 MASTLTD | Custom row (custom sup 623) | `623-C` / `623-05-S` (V5) ✓ confirmed |
| 6892 / CbpfBuNT90 FIXEDETF | No rule matched | `10-S` / `10-51-S`, standard ✓ |

- **Rule 225 (code 425):** `RULE_STAT = 'I'`, so it was not applied (schema 10391 was later deleted). The instruments that had custom rows use Path 1 regardless.
- **`LOAD_TS`:** unchanged on untouched rows, which confirms the delta MERGE.

## 12. Files (folder `CSTM Asset schema/`)

| File | Content |
|---|---|
| `View Based Approach Liquibase Deployment.sql` | **Deployment** (DEV_ prefix): view V8 (Rule Codes + V5 sub code + country of risk), table (CREATE OR REPLACE, V8), truncate, 4 streams, single-MERGE procedure, suspend / create / resume of the 2 tasks |
| `CSTM Asset Schema Catg - View + Task (Rule Codes).sql` | **Reference** (UAT2_): same logic as Liquibase (incl. V8 standard + custom country columns) + section 4 checks |
| `CSTM Asset Schema Catg - View + Task.sql` | **Outdated:** older Oracle-exact view, 3-min schedule, 2 streams, stage + MERGE + DELETE |
| `CSTM Asset Schema Catg - View + Task (Asset Issue Type).sql` | Not used: single-issue-type `_AI` variant (issue type from NPF_ASSET) |
| `Drop Dynamic Tables Liquibase.sql` | Drops the 5 dynamic tables. **Was missing from the workspace; regenerate if needed** (final DT, then RULE_PICK, CSTM_ROW, ASSET_STD, CUST_INSTR, each `DROP DYNAMIC TABLE IF EXISTS`) |
| `CSTM Asset Schema Catg DT - Oracle Parity.sql` | Dynamic-table version (reference, dropped) |
| `Validation - CSTM Asset Schema Catg DY.sql`, `UAT2 Validation - …` | Validation scripts |
| `Proposal - CSTM Asset Schema Catg View Approach.html` | Proposal for leads (updated: 10 min, 4 streams, single MERGE, rule codes) |
| `CSTM Asset Schema Catg - Logic Flow.html` | Colour flow of the logic (updated: rule codes, NPF desc, latest load flow) |
| `Review Guide - CSTM Asset Schema Catg.md` | Why each join and function is used (written before the single MERGE) |
| `Oracle_Asset_Type_Manager_Logic.md`, `WPA_CSTM_ASSET_SCHEMA_CATG_Load_Flow.md`, `..._Data_Model.md` | Oracle logic, old load flow, data model |
| `Asset Type Manager - Oracle.sql`, `Rule Evaluation Oracle.sql`, `NPF COMMON PKG.sql`, `Procedures DDL.sql`, `Table DDL.sql` | Source code and DDL references |

## 13. Open items

1. Confirm that `WPA_TRANSACTION.AST_ISS_TYPE` is the column name.
2. Enable `CHANGE_TRACKING` on `NPF_CSTM_SCHEMA` and `NPF_CUST_CSTM_SCHEMA` (rule tables already done) before deploying the streams.
3. DEV test of the single MERGE: CALL, both EXCEPT checks = 0, timing vs the old procedure.
4. Blank position issue types: keep the defaults, or fall back to `NPF_ASSET.ISS_TYPE`?
5. After a week: review run time, skipped runs and credits; confirm the stream `stale_after` moves forward.
6. Bring the old `View + Task.sql`, the Review Guide and the test pack in line with the signed-off version (optional).
7. **V8:** confirm the data type of `NPF_ASSET.CNTRY_RISK_DCDE` (table column is `VARCHAR`).
7b. **V8 (checked Dec 2026):** no active UAT rule lacks all desc/code columns, so a matching rule with no values does not occur today; kept as `RULE`. Re-check if such a rule is ever created.
7a. **V8:** BA to confirm: no country from rules; and whether `NPF_CNTRY_RISK_DCDE` on the custom row can differ from `NPF_ASSET.CNTRY_RISK_DCDE`.
8. **V8:** compile + deploy in DEV, `CALL LOAD_SP()`, both `EXCEPT` checks = 0, existing columns identical to pre-V8,
   spot-check the country columns vs `NPF_ASSET` / `NPF_DECODE`; tester / BA retest; release after the moratorium.

## 14. Workspace notes (for working from another account)

- Workspace `USER$.PUBLIC."Snowflake_Trail_Acc_Sync"`, folder `/CSTM Asset schema/`.
- Upload: `cortex ws cp "<file>" 'USER$.PUBLIC."Snowflake_Trail_Acc_Sync":/CSTM Asset schema/'`. Download: same command with `./` as the target.
- The trial account (jt14986) cannot see the DEV/UAT2 databases. Run project SQL in the company account.
