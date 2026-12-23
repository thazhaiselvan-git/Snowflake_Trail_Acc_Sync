# Oracle → Snowflake Migration – Complete Interview Guide
### Approach · Follow-up Questions & Answers · Migration Validation Framework

> **Interview one-liner:** *"Assess first. Bulk-load history through Parquet in cloud storage, keep it synced with CDC, convert PL/SQL with SnowConvert, run both systems in parallel with automated reconciliation, and cut over wave by wave with a rollback plan."*

---

## PART 1 – MIGRATION APPROACH (7 PHASES)

```
 1.Assess → 2.Design → 3.Bulk history → 4.CDC sync → 5.Code convert → 6.Validate → 7.Parallel run & cutover
                                                                          ▲
                                         validation runs after every phase, not just at the end
```

### Phase 1 – Assess & Plan
- Inventory: schemas, tables, sizes, row counts, PL/SQL packages/procs/functions, triggers, views, materialized views, sequences, synonyms, DB links, scheduler jobs, and the ETL/BI tools that depend on Oracle.
- Usage analysis (AWR, `DBA_HIST_SQLSTAT`, audit logs) → drop unused objects (often 20–30%).
- Complexity scoring (simple, medium, complex) → effort estimate.
- **Waves by subject area** (e.g., Wave 1: reference + Finance; Wave 2: Sales…).
- Agree SLAs, downtime tolerance, success criteria, and sign-off owners with the client.
- **Tool:** SnowConvert (Snowflake's free migration tool) for the assessment report and code conversion.

### Phase 2 – Target Design
- Databases/schemas per environment, naming standards, RBAC, warehouse strategy (`WH_MIGRATION_LOAD`, `WH_ETL`, `WH_BI`).
- **Lift-and-shift first, then optimise or re-model** in phase 2 (lower risk).
- **Data type mapping:**

| Oracle | Snowflake | Watch out |
| --- | --- | --- |
| `NUMBER(p,s)` | `NUMBER(p,s)` | – |
| `NUMBER` (no precision) | `NUMBER(38,s)` / `FLOAT` | Profile the max scale first |
| `VARCHAR2`/`NVARCHAR2`/`CHAR` | `VARCHAR` | `CHAR` is padded in Oracle; trim when comparing |
| `DATE` | `TIMESTAMP_NTZ` | Oracle DATE **includes time**; mapping to DATE loses it |
| `TIMESTAMP WITH TIME ZONE` | `TIMESTAMP_TZ` | Session time zone settings |
| `CLOB` | `VARCHAR` (up to 128 MB) | Very large CLOBs |
| `BLOB`/`RAW` | `BINARY` or files in a stage | Size limits |
| `XMLTYPE` | `VARIANT` (`PARSE_XML`) | – |
| `ROWID` | none | Rewrite logic that depends on it |

- Remove indexes, partitions, tablespaces, hints and stats jobs. Add clustering only on multi-TB tables with clear filter patterns.

### Phase 3 – Historical (Bulk) Data Migration
```
Oracle ─(parallel extract by partition/date)─► Parquet (100–250 MB, compressed)
       ─► S3 / ADLS / GCS ─► External stage ─► COPY INTO (temporarily larger WH) ─► RAW/Target
```
- Extract with Data Pump/SQL*Plus spool, Spark JDBC, AWS DMS full load, or an ELT tool.
- Huge volumes with a weak network: AWS Snowball or Azure Data Box.
- Record a **control/audit table** per extract: table, partition, rows extracted, file count, checksum, extract time.

### Phase 4 – Incremental Sync (CDC) until Cutover
- Tools: Oracle GoldenGate, Fivetran / HVR, Qlik Replicate, AWS DMS, Striim, Snowflake Openflow (Oracle connector).
- Log-based (redo/archive logs, LogMiner/XStream), so the load on the source is low.
- Land in raw CDC tables (op type I/U/D, SCN/timestamp) → Streams + Tasks / Dynamic Tables → `MERGE` into the target, ordered by SCN.
- Handle deletes (hard `DELETE`, or soft delete with `IS_DELETED`).

### Phase 5 – Code Conversion
- **SnowConvert:** DDL, views and PL/SQL → Snowflake SQL / Snowflake Scripting (typically 80–90% automated).
- Manual rework:

| Oracle | Snowflake |
| --- | --- |
| Packages | Group of procedures (schema per package) or Snowpark |
| Cursor loops / row-by-row | Set-based SQL (rewrite, don't translate) |
| Triggers | Streams + Tasks |
| `DBMS_SCHEDULER` / cron | Tasks / Airflow / ADF |
| `ROWNUM` | `ROW_NUMBER()` / `LIMIT` / `QUALIFY` |
| `NVL`, `DECODE`, `CONNECT BY`, `MERGE` | Supported natively |
| Sequences | Sequences (unique, **not gap-free**) |
| DB links | Data sharing / ingestion pipelines |
| Global temporary tables | Temporary / transient tables |
| `''` treated as NULL | `''` ≠ NULL in Snowflake → use `NULLIF(col,'')` |

- Repoint ETL (Informatica, ODI, etc.) or modernise to dbt + Snowpark; repoint BI connections.

### Phase 6 – Validation (detail in Part 3)

### Phase 7 – Parallel Run, Cutover, Decommission
- Run both systems in parallel for 2–4 business cycles (include month-end/quarter-end).
- Cutover runbook: freeze changes → final CDC catch-up → final validation → repoint BI/apps → smoke test → business sign-off.
- **Rollback:** Oracle kept read-only for an agreed period; BI connections switchable.
- Post-migration: optimise warehouses, resource monitors, clustering, cost review → decommission Oracle.

---

## PART 2 – FOLLOW-UP QUESTIONS & ANSWERS

### Strategy & Planning
**Q1. Lift-and-shift or re-architect?**
Lift-and-shift first for speed and low risk, and to give the business a 1:1 comparison point. Re-model in phase 2, once the data is trusted. Exception: obvious anti-patterns (cursor loops, row-by-row ETL) should be rewritten during migration, because translating them performs badly in Snowflake.

**Q2. Big-bang or phased cutover?**
Phased (by subject area/wave) for large estates: smaller blast radius, learnings carry into later waves. Big-bang only for small, tightly coupled systems. Downside of phased: interim hybrid state, with some reports reading from both systems.

**Q3. How do you estimate effort?**
SnowConvert assessment + inventory → objects × complexity weight (simple 0.5 day, medium 2 days, complex 5+ days) + data volume/transfer time + testing (often 30–40% of effort) + contingency of 15–20%.

**Q4. How do you prioritise what to migrate first?**
Low-dependency, high-value, low-complexity subject areas first (quick win, builds trust). Shared reference data/conformed dimensions early, since everything depends on them.

### Data Movement
**Q5. How do you migrate 50 TB with minimal downtime?**
Bulk history load in parallel (partitioned extracts → Parquet → `COPY`), with CDC started **before** the bulk extract (capture the SCN) so changes during the load aren't lost. Then continuous CDC until cutover. The downtime window only covers the final CDC catch-up and validation: minutes to hours.

**Q6. How do you make sure no changes are lost between bulk load and CDC start?**
Take the bulk extract as of a consistent **SCN** (`AS OF SCN` / flashback query) and start CDC from that same SCN. Overlap is fine if the CDC apply is idempotent (`MERGE` on primary key, ordered by SCN).

**Q7. CSV or Parquet for extracts?**
Parquet: typed, compressed, columnar, no delimiter/quote/newline problems, and supports `MATCH_BY_COLUMN_NAME`. CSV only if tooling forces it; then use a rare delimiter, `FIELD_OPTIONALLY_ENCLOSED_BY`, and explicit `NULL_IF`.

**Q8. How do you handle tables without a primary key during CDC?**
Define a logical key with the business. Otherwise use full-row hash comparison, or periodic full refresh for small tables. GoldenGate needs supplemental logging on all columns for keyless tables.

**Q9. How do you handle LOBs?**
CLOB → VARCHAR (≤128 MB). BLOBs (documents/images) → files in a stage + directory table, with the path stored in the table. Validate with length and hash comparisons.

**Q10. Which CDC tool would you pick?**
Depends on licence and skills: GoldenGate if the client already owns it; Fivetran/HVR for managed, low-ops; AWS DMS for AWS-native, low cost; Openflow to stay Snowflake-native. Criteria: latency, Oracle version/RAC support, DDL change handling, cost, operational ownership.

### Code & Behaviour Differences
**Q11. Biggest functional gotchas Oracle → Snowflake?**
- Empty string vs NULL (Oracle `''` IS NULL; Snowflake not).
- `DATE` includes time in Oracle.
- Default sort order of NULLs and collation/case sensitivity in comparisons.
- Implicit type conversions Oracle allows silently.
- Rounding/precision for unbounded `NUMBER`.
- Sequences: Snowflake doesn't guarantee gap-free or strictly ordered values.
- Transactions: Snowflake auto-commits DDL; procedures handle exceptions differently.
- Hints, indexes and `ROWID` have no equivalent.

**Q12. How do you convert a PL/SQL package with 50 procedures?**
SnowConvert first → review its EWI (conversion issue) report → refactor shared package variables into parameters or config tables → rewrite cursor loops as set-based SQL → unit test each procedure against Oracle outputs with the same inputs.

**Q13. How do you replace Oracle triggers?**
Audit triggers → Streams (change tracking) + Tasks writing audit tables, or Snowflake Access History. Validation triggers → constraints in the pipeline/dbt tests. Derived-column triggers → compute in the transformation layer.

**Q14. Performance was tuned with indexes in Oracle – what now?**
Rely on micro-partition pruning (load data in date order). Add clustering keys for large tables, Search Optimization for point lookups, materialized views/Dynamic Tables for heavy aggregates, and right-size and isolate warehouses. Baseline the top 50 critical queries before and after.

### Security & Governance
**Q15. How do you migrate Oracle security?**
Don't copy users 1:1. Map Oracle roles to an RBAC design (access roles + functional roles), with SSO via SCIM from Azure AD/Okta. Oracle VPD → row access policies; Oracle Data Redaction → masking policies. Encrypted in transit (TLS) and at rest (default). PrivateLink if required.

**Q16. Data is PII/regulated – what extra steps?**
Classify and tag PII columns, apply masking before users get access, encrypt extract files (S3 SSE-KMS), lock the staging bucket down and clean it after load, keep an audit trail of every extract/load, and agree data residency (region).

### Validation & Testing
**Q17. How do you prove the migration is correct?** → see Part 3 (multi-level reconciliation).

**Q18. Who signs off?**
Technical sign-off (reconciliation reports all green) + business sign-off (UAT on key reports and KPIs). Define acceptance thresholds up front, e.g., 100% row match, 0 variance on financial amounts, ≤0.01% on floats.

**Q19. Reconciliation shows a mismatch – how do you debug?**
Narrow it down top-down: table count → partition/date counts → aggregates per date → row hash per key bucket → individual keys (`MINUS` both ways) → column-level diff. Usual causes: date/time zones, trimming, NULL vs `''`, precision, duplicates from CDC replays, records filtered during extract.

### Cutover & Operations
**Q20. What is in your cutover runbook?**
Go/no-go criteria, freeze window, ordered steps with owners and timings, final CDC lag = 0 check, final reconciliation, repoint connections, smoke tests, comms plan, rollback triggers and steps, hypercare period (2–4 weeks).

**Q21. When would you roll back?**
Critical reconciliation failures, P1 performance issues on critical reports, or a failed business smoke test that can't be fixed within the window. Oracle stays read-only and BI can repoint quickly.

**Q22. How do you control cost during migration?**
Dedicated migration warehouse with auto-suspend + resource monitor; scale up only for bulk loads; transient tables for staging; delete staged files after loading; monitor `WAREHOUSE_METERING_HISTORY`.

**Q23. Biggest risks you have seen in migrations?**
Underestimated testing, hidden dependencies (DB links, cron scripts, Excel macros hitting Oracle), behaviour differences (NULL/''/dates), poor communication with business users, and no rollback plan.

---

## PART 3 – MIGRATION VALIDATION FRAMEWORK

### 3.1 Validation levels (do them in this order)

| Level | What | How | Pass criteria |
| --- | --- | --- | --- |
| L0 Object | Tables/views/procs exist, columns, data types | Compare `ALL_TAB_COLUMNS` vs `INFORMATION_SCHEMA.COLUMNS` | 100% objects & columns mapped |
| L1 Volume | Row counts | Per table, per partition/date | Exact match |
| L2 Aggregate | SUM/MIN/MAX/COUNT DISTINCT/NULL counts on key columns | Per table per date slice | Exact (tolerance for FLOAT) |
| L3 Row/Hash | Row-level content | Hash per row or per key bucket, `MINUS` | 0 mismatched rows |
| L4 Data quality | PK uniqueness, NOT NULL, referential integrity | dbt tests / DMFs | 0 violations |
| L5 Business/Report | KPIs and reports | Same report on both systems | Signed off by business |
| L6 Performance | Critical query and ETL SLA | Baseline vs Snowflake | ≤ Oracle runtime / within SLA |
| L7 Incremental | CDC correctness, lag | Compare after each sync window | Lag within SLA, counts match |

### 3.2 Control table – store all results (automated, auditable)
```sql
CREATE TABLE IF NOT EXISTS mig_audit.validation_results (
  run_id          STRING,
  table_name      STRING,
  check_type      STRING,     -- ROW_COUNT, SUM_AMOUNT, HASH, PK_DUP, ...
  slice_key       STRING,     -- e.g. a date or 'ALL'
  source_value    STRING,     -- from Oracle
  target_value    STRING,     -- from Snowflake
  status          STRING,     -- PASS / FAIL
  run_ts          TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);
```
Source (Oracle) metrics are extracted by the same framework (a Python/Snowpark job or the ETL tool) and loaded into `mig_audit.source_metrics`. The comparison then happens inside Snowflake.

### 3.3 L0 – Schema validation
```sql
-- Oracle
SELECT table_name, column_name, data_type, data_precision, data_scale, nullable
FROM all_tab_columns WHERE owner = 'SALES' ORDER BY table_name, column_id;

-- Snowflake
SELECT table_name, column_name, data_type, numeric_precision, numeric_scale, is_nullable
FROM sales_db.information_schema.columns
WHERE table_schema = 'SALES' ORDER BY table_name, ordinal_position;
-- Load the Oracle output into mig_audit.src_columns and FULL OUTER JOIN to find missing or mismatched columns.
```

### 3.4 L1 – Row counts (overall + per slice)
```sql
-- Oracle
SELECT TRUNC(order_date) AS slice, COUNT(*) AS cnt FROM sales.orders GROUP BY TRUNC(order_date);

-- Snowflake
SELECT order_date::DATE AS slice, COUNT(*) AS cnt FROM sales.orders GROUP BY 1;

-- Compare inside Snowflake
SELECT COALESCE(s.slice, t.slice) AS slice, s.cnt AS src_cnt, t.cnt AS tgt_cnt,
       IFF(s.cnt = t.cnt, 'PASS', 'FAIL') AS status
FROM mig_audit.src_orders_counts s
FULL OUTER JOIN (SELECT order_date::DATE AS slice, COUNT(*) AS cnt
                 FROM sales.orders GROUP BY 1) t
  ON s.slice = t.slice
WHERE s.cnt IS DISTINCT FROM t.cnt;          -- show only mismatches
```

### 3.5 L2 – Aggregate / column profile checks
```sql
SELECT order_date::DATE                 AS slice,
       COUNT(*)                         AS row_cnt,
       COUNT(DISTINCT order_id)         AS distinct_ids,
       SUM(amount)                      AS sum_amount,
       MIN(amount)                      AS min_amount,
       MAX(amount)                      AS max_amount,
       SUM(IFF(customer_id IS NULL,1,0)) AS null_customer,
       MIN(updated_ts)                  AS min_ts,
       MAX(updated_ts)                  AS max_ts,
       SUM(LENGTH(status))              AS sum_len_status   -- catches trimming/padding issues
FROM sales.orders
GROUP BY 1;
-- Run the equivalent query in Oracle (SUM(CASE WHEN ... ), LENGTH, TRUNC(date))
-- and compare slice by slice.
```

### 3.6 L3 – Row-level hash comparison
Build a **canonical string** per row identically on both sides: same column order, trimmed, NULLs replaced with a token, dates in a fixed format, numbers with fixed scale. Then hash it.

**Will the hash match between Oracle and Snowflake?** Yes, **if the input string is byte-identical** and both sides use the same standard algorithm. MD5 and SHA are standards, so the same bytes always give the same hash.

| Oracle | Snowflake | Match? |
| --- | --- | --- |
| `STANDARD_HASH(x,'MD5')` | `MD5(x)` | Yes (align case: Oracle returns RAW / upper-case hex) |
| `STANDARD_HASH(x,'SHA256')` | `SHA2(x,256)` | Yes |
| `STANDARD_HASH(x,'SHA1')` | `SHA1(x)` | Yes |
| `ORA_HASH(x)` | `HASH(x)` | **No**: vendor-specific |
| none | `HASH_AGG(...)` | **No**: Snowflake-to-Snowflake only |

**Normalisation rules (why hashes usually don't match at first):**
1. **Empty string vs NULL:** Oracle `''` IS NULL, so `NVL('', '~')` gives `~`. Snowflake keeps `''`, so use `COALESCE(NULLIF(TRIM(col),''),'~')`.
2. **Dates/timestamps:** Oracle `DATE` has a time part. Format explicitly (`YYYY-MM-DD HH24:MI:SS`, add `.FF6` for timestamps) and convert to UTC first.
3. **Numbers:** `12.5` vs `12.50` vs `1.25E1` are different strings. Use a fixed format mask or the same `NUMBER(p,s)`. Don't hash FLOAT; compare with a tolerance.
4. **CHAR padding:** `TRIM` on both sides.
5. **Character set:** `STANDARD_HASH` hashes the bytes in the database character set. If Oracle isn't `AL32UTF8`, accented or non-English characters differ; use `CONVERT(col,'AL32UTF8')`.
6. **Column order + separator:** identical order, and a separator that can't appear in the data (`|`).
7. **NULL in concatenation:** Snowflake `CONCAT_WS` returns NULL if any argument is NULL; Oracle `||` ignores NULLs. Wrapping every column in `COALESCE`/`NVL` removes the difference.
8. **Hex case:** compare in lower case (`LOWER(RAWTOHEX(...))` in Oracle).

```sql
-- Snowflake: row hash
SELECT order_id,
       MD5(CONCAT_WS('|',
           COALESCE(NULLIF(TRIM(customer_id), ''), '~'),
           COALESCE(TO_CHAR(amount, 'FM999999999990.00'), '~'),
           COALESCE(TO_CHAR(order_date, 'YYYY-MM-DD HH24:MI:SS'), '~'),
           COALESCE(NULLIF(TRIM(status), ''), '~'))) AS row_hash
FROM sales.orders;

-- Oracle equivalent (12c+):
-- SELECT order_id,
--        LOWER(RAWTOHEX(STANDARD_HASH(
--              NVL(TRIM(customer_id),'~')                         || '|' ||
--              NVL(TO_CHAR(amount,'FM999999999990.00'),'~')       || '|' ||
--              NVL(TO_CHAR(order_date,'YYYY-MM-DD HH24:MI:SS'),'~') || '|' ||
--              NVL(TRIM(status),'~'), 'MD5'))) AS row_hash
-- FROM sales.orders;
--   (If the DB charset isn't AL32UTF8, wrap the concatenated string in CONVERT(...,'AL32UTF8').)

-- Sanity check: both must return 900150983cd24fb0d6963f7d28e17f72
-- Snowflake: SELECT MD5('abc');
-- Oracle   : SELECT LOWER(RAWTOHEX(STANDARD_HASH('abc','MD5'))) FROM dual;
```

**Tip:** On a sample of ~100 rows, first compare the **canonical strings** themselves (before hashing). Once those match, run the hash comparison on the full table.

Load the Oracle hashes into `mig_audit.src_orders_hash`, then:
```sql
-- Missing in target / extra in target / changed
SELECT COALESCE(s.order_id, t.order_id) AS order_id,
       CASE WHEN t.order_id IS NULL THEN 'MISSING_IN_TARGET'
            WHEN s.order_id IS NULL THEN 'EXTRA_IN_TARGET'
            ELSE 'DATA_MISMATCH' END AS issue
FROM mig_audit.src_orders_hash s
FULL OUTER JOIN tgt_orders_hash t ON s.order_id = t.order_id
WHERE s.row_hash IS DISTINCT FROM t.row_hash;
```

**Scaling to billions of rows – bucket hashing:**
Compare one fingerprint per bucket first, and drill into rows only for failing buckets. The logic must be **portable** (run identically in Oracle), so avoid `HASH()`/`HASH_AGG`.
```sql
-- Snowflake
SELECT MOD(order_id, 1000)                                          AS bucket,
       COUNT(*)                                                     AS cnt,
       SUM(TO_NUMBER(SUBSTR(row_hash, 1, 8), 'XXXXXXXX'))           AS bucket_fingerprint
FROM tgt_orders_hash
GROUP BY 1;

-- Oracle (same logic)
-- SELECT MOD(order_id, 1000) AS bucket,
--        COUNT(*)            AS cnt,
--        SUM(TO_NUMBER(SUBSTR(row_hash, 1, 8), 'XXXXXXXX')) AS bucket_fingerprint
-- FROM src_orders_hash
-- GROUP BY MOD(order_id, 1000);
-- For non-numeric keys, bucket by a date column or by SUBSTR(row_hash,1,2) instead of MOD.
```
- Matching buckets are done. For failing buckets, compare row hashes for that bucket only.
- `HASH_AGG(*)` is still great for **Snowflake ↔ Snowflake** checks (RAW vs CURATED, before vs after a reload).

**Snowflake → Snowflake checks** (e.g., RAW vs CURATED, or before vs after re-processing):
```sql
SELECT * FROM raw.orders MINUS SELECT * FROM curated.orders;   -- and the reverse
SELECT HASH_AGG(*) FROM raw.orders;  -- compare with HASH_AGG(*) FROM curated.orders (whole-table fingerprint)
```

### 3.7 L4 – Data quality / integrity
```sql
-- PK duplicates (Snowflake does not enforce PKs)
SELECT order_id, COUNT(*) FROM sales.orders GROUP BY 1 HAVING COUNT(*) > 1;

-- Orphan foreign keys
SELECT COUNT(*) AS orphans
FROM sales.order_lines l
LEFT JOIN sales.orders o ON l.order_id = o.order_id
WHERE o.order_id IS NULL;

-- Mandatory columns
SELECT COUNT_IF(customer_id IS NULL) AS null_customers FROM sales.orders;

-- Ongoing monitoring with Data Metric Functions after go-live
ALTER TABLE sales.orders SET DATA_METRIC_SCHEDULE = 'USING CRON 0 6 * * * UTC';
ALTER TABLE sales.orders ADD DATA METRIC FUNCTION SNOWFLAKE.CORE.DUPLICATE_COUNT ON (order_id);
ALTER TABLE sales.orders ADD DATA METRIC FUNCTION SNOWFLAKE.CORE.NULL_COUNT ON (customer_id);
```

### 3.8 L5 – Business / report validation
- Pick the top 20–50 business-critical reports and KPIs (revenue by month, active customers, outstanding balances).
- Run them against Oracle and Snowflake for the same period and compare totals.
- Business users execute UAT scripts and sign off. Track defects to closure.

### 3.9 L6 – Performance validation
```sql
-- Snowflake: capture runtimes of the critical workload
SELECT query_tag, COUNT(*) AS runs,
       AVG(total_elapsed_time)/1000 AS avg_sec,
       MAX(total_elapsed_time)/1000 AS max_sec,
       SUM(bytes_spilled_to_remote_storage) AS remote_spill
FROM snowflake.account_usage.query_history
WHERE query_tag LIKE 'MIG_PERF_%'
  AND start_time >= DATEADD(day, -7, CURRENT_TIMESTAMP())
GROUP BY 1;
-- Set ALTER SESSION SET QUERY_TAG = 'MIG_PERF_<report>' when running baselines.
```
Compare with the Oracle AWR baseline. Check ETL end-to-end batch time against the SLA.

### 3.10 L7 – CDC / incremental validation
- Lag: `MAX(source_commit_ts)` in target vs current time, which must be within the SLA.
- Daily: counts and sums per table for "changed today" slices on both sides.
- Delete propagation: count of rows deleted in source = rows deleted or soft-deleted in target.
- Apply idempotency: replaying the same CDC batch must not change the counts.

### 3.11 Automating it (what an architect proposes)
```
Config table (table_name, pk_cols, compare_cols, slice_col, checks_enabled)
     │
     ▼
Snowpark/Python validation job
   ├─ runs metric SQL on Oracle (via JDBC/oracledb) → loads to mig_audit.source_metrics
   ├─ runs the same metrics on Snowflake
   ├─ compares → mig_audit.validation_results (PASS/FAIL)
   └─ alerts on FAIL (email/Slack); dashboard for daily status
Scheduled with Tasks/Airflow after every bulk load and every CDC window.
```
- Reusable across all 3,000 tables, because new tables are just config rows.
- Off-the-shelf options to mention: Snowflake's data validation tooling for migrations (part of the SnowConvert ecosystem), data-diff style tools, Great Expectations, dbt tests (`dbt_utils.equal_rowcount`, `audit_helper.compare_relations`).

### 3.12 Common mismatch causes (and fixes)
| Symptom | Likely cause | Fix |
| --- | --- | --- |
| Counts differ slightly on date slices | Time zone / Oracle DATE time part | Map to `TIMESTAMP_NTZ`; align session `TIMEZONE` |
| Hash mismatch on text | Trailing spaces (CHAR padding), encoding | `TRIM`, UTF-8 conversion |
| NULL counts differ | Oracle `''` = NULL | `NULLIF(col,'')` during load |
| SUM differs in decimals | FLOAT vs NUMBER, rounding | Use fixed `NUMBER(p,s)` |
| Target has more rows | CDC duplicates / replay | `MERGE` on PK, dedupe with `QUALIFY` |
| Target has fewer rows | Extract filter, `ON_ERROR=CONTINUE` skipped rows | Check `COPY_HISTORY`, `VALIDATE()`, error tables |

---

## PART 4 – 60-SECOND ANSWER (say this first, then go deep)
> "I'd run it in seven phases. First, an **assessment** with SnowConvert and usage analysis to cut unused objects and plan waves. Then a **target design** covering RBAC, warehouses and data type mapping, especially Oracle DATE to TIMESTAMP. For data, a **bulk history load** of partitioned Parquet extracts through cloud storage with `COPY`, taken at a fixed SCN, and **CDC** from that SCN with GoldenGate, Fivetran/HVR or Openflow until cutover. **Code** is converted with SnowConvert, and cursor logic is rewritten set-based. **Validation** is automated and multi-level: schema, row counts, aggregates, row-level hashes, data quality, business reports and performance, with every result stored in an audit table. Finally a **parallel run** across month-end, a wave-wise **cutover** with a rollback plan, hypercare, then optimisation and decommissioning Oracle."
