/*******************************************************************************
  ROBUST FILE INGESTION PATTERNS IN SNOWFLAKE
   1. INFER_SCHEMA            – detect columns from files
   2. ENABLE_SCHEMA_EVOLUTION – handle schema drift automatically
   3. COPY ON_ERROR handling  + VALIDATE() + error (quarantine) table
   4. Idempotency             – load metadata, COPY_HISTORY, audit/control table
   5. Putting it together     – reusable stored procedure

  Replace stage, database and warehouse names with your own.
  Order of statements = order you would run them.
*******************************************************************************/

USE ROLE SYSADMIN;
CREATE DATABASE IF NOT EXISTS ingest_demo;
CREATE SCHEMA  IF NOT EXISTS ingest_demo.raw;
CREATE SCHEMA  IF NOT EXISTS ingest_demo.audit;
USE SCHEMA ingest_demo.raw;


/*=============================================================================
  0. FILE FORMATS AND STAGE
=============================================================================*/
CREATE OR REPLACE FILE FORMAT ff_parquet
  TYPE = PARQUET
  USE_VECTORIZED_SCANNER = TRUE;            -- faster Parquet scanning
-- CSV with headers: do NOT set SKIP_HEADER together with PARSE_HEADER = TRUE.

CREATE OR REPLACE FILE FORMAT ff_csv_header
  TYPE = CSV
  PARSE_HEADER = TRUE                       -- needed for INFER_SCHEMA + MATCH_BY_COLUMN_NAME on CSV
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  NULL_IF = ('', 'NULL', 'null')
  EMPTY_FIELD_AS_NULL = TRUE
  ERROR_ON_COLUMN_COUNT_MISMATCH = FALSE;   -- needed for schema evolution on CSV

CREATE OR REPLACE FILE FORMAT ff_json TYPE = JSON STRIP_OUTER_ARRAY = TRUE;

-- Internal stage for practice (PUT files from SnowSQL / Snowsight upload).
-- For S3: URL = 's3://bucket/path/' STORAGE_INTEGRATION = s3_int
CREATE OR REPLACE STAGE stg_landing DIRECTORY = (ENABLE = TRUE);
-- Folder convention: @stg_landing/customers/, @stg_landing/orders/ ...


/*=============================================================================
  1. INFER_SCHEMA – DETECT THE SCHEMA FROM FILES
=============================================================================*/

-- 1a. See detected columns (name, type, nullable, expression, source files)
SELECT *
FROM TABLE(
  INFER_SCHEMA(
    LOCATION    => '@stg_landing/customers/',
    FILE_FORMAT => 'ff_csv_header',
    IGNORE_CASE => TRUE,          -- column names upper-cased, case-insensitive match
    MAX_FILE_COUNT => 10          -- sample only a few files for speed
  )
);

-- 1b. Create the table directly from the detected schema
CREATE OR REPLACE TABLE customers
  USING TEMPLATE (
    SELECT ARRAY_AGG(OBJECT_CONSTRUCT('COLUMN_NAME', column_name,
                                      'TYPE', type,
                                      'NULLABLE', nullable))
           WITHIN GROUP (ORDER BY order_id)
    FROM TABLE(INFER_SCHEMA(
      LOCATION    => '@stg_landing/customers/',
      FILE_FORMAT => 'ff_csv_header',
      IGNORE_CASE => TRUE))
  );
-- ORDER BY order_id keeps the column order identical to the file.

-- 1c. Generate DDL text for review/source control (better practice in prod
--     than creating tables blindly)
SELECT 'CREATE TABLE customers (' ||
       LISTAGG(column_name || ' ' || type, ', ') WITHIN GROUP (ORDER BY order_id) ||
       ');' AS ddl
FROM TABLE(INFER_SCHEMA(LOCATION => '@stg_landing/customers/',
                        FILE_FORMAT => 'ff_csv_header', IGNORE_CASE => TRUE));

-- 1d. Parquet works the same (schema is inside the file; no header option needed)
SELECT * FROM TABLE(INFER_SCHEMA(LOCATION => '@stg_landing/orders/',
                                 FILE_FORMAT => 'ff_parquet'));

/* Notes:
   - Supported for Parquet, Avro, ORC, JSON, CSV (CSV needs PARSE_HEADER = TRUE).
   - Types are inferred from samples. Review them: e.g. IDs with leading zeros
     may be inferred as NUMBER; force them to VARCHAR if needed.
   - The result is a starting point; for curated tables keep the DDL in Git.     */


/*=============================================================================
  2. ENABLE_SCHEMA_EVOLUTION – HANDLE SCHEMA DRIFT
  Scenario: source adds a new column "loyalty_tier", or stops sending a NOT NULL column.
=============================================================================*/

ALTER TABLE customers SET ENABLE_SCHEMA_EVOLUTION = TRUE;
-- (or CREATE TABLE ... ENABLE_SCHEMA_EVOLUTION = TRUE USING TEMPLATE (...))

-- The loading role must own the table, or have the EVOLVE SCHEMA privilege on it
-- (EVOLVE SCHEMA also requires ENABLE_SCHEMA_EVOLUTION = TRUE).
GRANT EVOLVE SCHEMA ON TABLE customers TO ROLE loader_role;   -- if loader isn't the owner

-- Load: MATCH_BY_COLUMN_NAME is REQUIRED for schema evolution
COPY INTO customers
FROM @stg_landing/customers/
FILE_FORMAT = (FORMAT_NAME = 'ff_csv_header')
MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
ON_ERROR = ABORT_STATEMENT;

/* What schema evolution does:
   - NEW column in the file      → column added to the table automatically
   - Column MISSING from a file  → NOT NULL constraint dropped; value loads as NULL
   - It does NOT: rename columns, drop columns, or change data types
     (type changes still fail → handle via VARIANT landing or a controlled ALTER)
   - There are limits on how many columns one COPY can add; very large drifts fail
     (see docs "Table schema evolution").                                         */

-- Audit what changed: SchemaEvolutionRecord is stored per column
SELECT column_name, data_type, schema_evolution_record
FROM ingest_demo.information_schema.columns
WHERE table_schema = 'RAW' AND table_name = 'CUSTOMERS'
  AND schema_evolution_record IS NOT NULL;
-- Shows evolutionType (ADD_COLUMN / DROP_NOT_NULL), evolutionMode, file name, trigger query id.

-- Alert idea: a scheduled task compares column counts vs a "contract" table and notifies
-- the team when new columns appear (drift accepted automatically, but humans are informed).

/* Alternative drift strategy: land everything as VARIANT (JSON/Parquet) in RAW,
   and shape it in the curated layer. Raw never breaks; curated changes are deliberate.

   CREATE TABLE raw_orders_v (v VARIANT, file_name STRING, load_ts TIMESTAMP_LTZ);
   COPY INTO raw_orders_v (v, file_name, load_ts)
   FROM (SELECT $1, METADATA$FILENAME, CURRENT_TIMESTAMP() FROM @stg_landing/orders/)
   FILE_FORMAT = (FORMAT_NAME = 'ff_parquet');                                     */


/*=============================================================================
  3. COPY ON_ERROR HANDLING + VALIDATE() + ERROR TABLE
=============================================================================*/

/* ON_ERROR options:
   ABORT_STATEMENT   default for bulk COPY: whole load fails on the first error
   CONTINUE          load good rows, skip bad rows
   SKIP_FILE         skip the whole file if it has any error (default for Snowpipe)
   SKIP_FILE_<n>     skip file if errors >= n           e.g. SKIP_FILE_10
   'SKIP_FILE_<n>%'  skip file if error % >= n          e.g. 'SKIP_FILE_5%'

   Choosing:
   - Financial / all-or-nothing data     → ABORT_STATEMENT or SKIP_FILE
   - Large noisy feeds (clickstream)     → CONTINUE + capture errors
   - Mixed                               → 'SKIP_FILE_5%' (tolerate a little, reject bad files) */

-- 3a. Dry-run before loading (no data loaded)
--     VALIDATION_MODE is rejected together with MATCH_BY_COLUMN_NAME and with
--     transforming COPYs (FROM (SELECT ...)), so dry-run with a positional,
--     headerless-style load into a table whose columns are in file order.
CREATE OR REPLACE FILE FORMAT ff_csv_skip_header
  TYPE = CSV SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"' NULL_IF = ('', 'NULL');

COPY INTO customers
FROM @stg_landing/customers/
FILE_FORMAT = (FORMAT_NAME = 'ff_csv_skip_header')
VALIDATION_MODE = RETURN_ERRORS;         -- or RETURN_10_ROWS / RETURN_ALL_ERRORS
-- For MATCH_BY_COLUMN_NAME loads, skip the dry-run: load with ON_ERROR = CONTINUE
-- (or into a staging table) and inspect VALIDATE() output instead (3c–3d).

-- 3b. Error (quarantine) table
CREATE TABLE IF NOT EXISTS ingest_demo.audit.load_errors (
  target_table     STRING,
  copy_query_id    STRING,
  file_name        STRING,
  line_number      NUMBER,
  column_name      STRING,
  error_message    STRING,
  error_code       NUMBER,
  error_category   STRING,
  rejected_record  STRING,
  captured_ts      TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

-- 3c. Load with CONTINUE
COPY INTO customers
FROM @stg_landing/customers/
FILE_FORMAT = (FORMAT_NAME = 'ff_csv_header')
MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
ON_ERROR = CONTINUE;

-- COPY output per file: FILE, STATUS (LOADED / PARTIALLY_LOADED / LOAD_FAILED),
-- ROWS_PARSED, ROWS_LOADED, ERRORS_SEEN, FIRST_ERROR, FIRST_ERROR_LINE ...
SET copy_qid = LAST_QUERY_ID();

-- 3d. Capture every rejected row for that COPY into the error table
INSERT INTO ingest_demo.audit.load_errors
  (target_table, copy_query_id, file_name, line_number, column_name,
   error_message, error_code, error_category, rejected_record)
SELECT 'RAW.CUSTOMERS', $copy_qid, file, line, column_name,
       error, code, category, rejected_record
FROM TABLE(VALIDATE(customers, JOB_ID => $copy_qid));
-- JOB_ID => '_last' = last COPY in this session into that table.
-- VALIDATE returns errors only for COPY without transformation; for transform COPYs,
-- use COPY_HISTORY (first_error) or the "load-as-text then TRY_ cast" pattern below.

-- 3e. Pattern for COPY with transformations: load everything as strings, then TRY_ casts
CREATE TABLE IF NOT EXISTS stg_orders_text (
  order_id STRING, order_date STRING, amount STRING,
  file_name STRING, file_row NUMBER, load_ts TIMESTAMP_LTZ);

COPY INTO stg_orders_text
FROM (SELECT $1, $2, $3, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER, CURRENT_TIMESTAMP()
      FROM @stg_landing/orders_csv/)
FILE_FORMAT = (TYPE = CSV SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"');

CREATE TABLE IF NOT EXISTS orders (order_id STRING, order_date DATE, amount NUMBER(12,2),
                                   file_name STRING, load_ts TIMESTAMP_LTZ);

-- good rows → target
INSERT INTO orders
SELECT order_id, TRY_TO_DATE(order_date), TRY_TO_DECIMAL(amount, 12, 2), file_name, load_ts
FROM stg_orders_text
WHERE TRY_TO_DATE(order_date) IS NOT NULL AND TRY_TO_DECIMAL(amount, 12, 2) IS NOT NULL;

-- bad rows → error table with a reason (business-rule errors, not just parse errors)
INSERT INTO ingest_demo.audit.load_errors (target_table, file_name, line_number, error_message, rejected_record)
SELECT 'RAW.ORDERS', file_name, file_row,
       CASE WHEN TRY_TO_DATE(order_date) IS NULL THEN 'Invalid order_date'
            ELSE 'Invalid amount' END,
       OBJECT_CONSTRUCT('order_id', order_id, 'order_date', order_date, 'amount', amount)::STRING
FROM stg_orders_text
WHERE TRY_TO_DATE(order_date) IS NULL OR TRY_TO_DECIMAL(amount, 12, 2) IS NULL;

-- 3f. Monitor loads across all sessions
SELECT file_name, status, row_count, row_parsed, error_count, first_error_message, last_load_time
FROM TABLE(ingest_demo.information_schema.COPY_HISTORY(
       TABLE_NAME => 'RAW.CUSTOMERS',
       START_TIME => DATEADD(hour, -24, CURRENT_TIMESTAMP())))
WHERE status <> 'Loaded';
-- Long-term (365 days, ~2h latency): SNOWFLAKE.ACCOUNT_USAGE.COPY_HISTORY


/*=============================================================================
  4. IDEMPOTENCY – SAFE TO RE-RUN, NO DUPLICATES
=============================================================================*/

/* 4a. Built-in: load metadata
   - Snowflake records every file loaded into a table (name + ETag/checksum) for 64 days
     (Snowpipe: 14 days).
   - Re-running the same COPY skips files already loaded → status "LOAD_SKIPPED / already loaded".
   - A file with the same name but CHANGED content (new ETag) IS loaded again.            */

COPY INTO customers FROM @stg_landing/customers/
FILE_FORMAT = (FORMAT_NAME = 'ff_csv_header') MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE;
-- Run it twice: the second run returns "Copy executed with 0 files processed."

/* Dangerous / special options:
   FORCE = TRUE                → reloads ALL files even if already loaded (creates duplicates!)
                                  Use only for a deliberate reload after TRUNCATE.
   LOAD_UNCERTAIN_FILES = TRUE → loads files whose status is unknown (older than 64 days,
                                  or LAST_MODIFIED older than 64 days); risk of duplicates.
   PURGE = TRUE                → deletes files from stage after a successful load
                                  (or move them to an /archive/ path from your orchestrator).  */

-- 4b. Your own control table (beyond 64 days, across tables, and for audit)
CREATE TABLE IF NOT EXISTS ingest_demo.audit.file_load_log (
  target_table   STRING,
  file_name      STRING,
  file_md5       STRING,          -- content fingerprint from directory table
  file_size      NUMBER,
  rows_loaded    NUMBER,
  errors_seen    NUMBER,
  status         STRING,
  copy_query_id  STRING,
  loaded_ts      TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP(),
  CONSTRAINT pk_file_load_log PRIMARY KEY (target_table, file_name, file_md5)  -- informational
);

-- Find NEW files only (not yet logged), using the stage's directory table
ALTER STAGE stg_landing REFRESH;
SELECT d.relative_path, d.md5, d.size
FROM DIRECTORY(@stg_landing) d
LEFT JOIN ingest_demo.audit.file_load_log l
  ON  l.target_table = 'RAW.CUSTOMERS'
  AND l.file_name    = d.relative_path
  AND l.file_md5     = d.md5
WHERE d.relative_path LIKE 'customers/%'
  AND l.file_name IS NULL;

-- Log the result of a COPY from its output (RESULT_SCAN of the COPY query)
COPY INTO customers FROM @stg_landing/customers/
FILE_FORMAT = (FORMAT_NAME = 'ff_csv_header') MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE
ON_ERROR = CONTINUE;
SET copy_qid = LAST_QUERY_ID();

INSERT INTO ingest_demo.audit.file_load_log
  (target_table, file_name, file_md5, file_size, rows_loaded, errors_seen, status, copy_query_id)
SELECT 'RAW.CUSTOMERS', r."file", d.md5, d.size, r."rows_loaded", r."errors_seen", r."status", $copy_qid
FROM TABLE(RESULT_SCAN($copy_qid)) r
LEFT JOIN DIRECTORY(@stg_landing) d
  ON r."file" LIKE '%' || d.relative_path;
-- (if a COPY loads 0 files, the output is a single status row, so filter on r."file" IS NOT NULL)

-- 4c. Row-level idempotency: MERGE from staging (re-runs and reprocessed files don't duplicate)
CREATE TABLE IF NOT EXISTS customers_curated (
  customer_id STRING, name STRING, email STRING, updated_at TIMESTAMP_NTZ,
  src_file STRING, load_ts TIMESTAMP_LTZ);

-- Pattern: COPY → staging table (RAW.CUSTOMERS, with a stream) → MERGE into curated
CREATE STREAM IF NOT EXISTS customers_strm ON TABLE customers APPEND_ONLY = TRUE;

MERGE INTO customers_curated t
USING (
  SELECT customer_id, name, email, updated_at::TIMESTAMP_NTZ AS updated_at,
         'RAW.CUSTOMERS' AS src_file, CURRENT_TIMESTAMP() AS load_ts
  FROM customers_strm                      -- only rows not yet processed
  QUALIFY ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY updated_at DESC) = 1
) s
ON t.customer_id = s.customer_id
WHEN MATCHED AND s.updated_at > t.updated_at THEN UPDATE SET
     t.name = s.name, t.email = s.email, t.updated_at = s.updated_at,
     t.src_file = s.src_file, t.load_ts = s.load_ts
WHEN NOT MATCHED THEN INSERT (customer_id, name, email, updated_at, src_file, load_ts)
     VALUES (s.customer_id, s.name, s.email, s.updated_at, s.src_file, s.load_ts);
-- The stream offset advances only when the MERGE commits, so a failed run is simply retried.
-- (Assumes RAW.CUSTOMERS has customer_id, name, email, updated_at columns from the CSV.)

/* Idempotency layers (interview answer):
   1. File level     – COPY load metadata (64 days) + own file_load_log (forever, with MD5)
   2. Row level      – MERGE on business key, QUALIFY ROW_NUMBER() to dedupe
   3. Process level  – each run has a batch_id; re-running a batch = delete batch rows + reload,
                       or MERGE; tasks/Airflow retries become safe
   4. Never use FORCE = TRUE in scheduled pipelines                                        */


/*=============================================================================
  5. PUTTING IT TOGETHER – REUSABLE LOAD PROCEDURE (metadata-driven)
=============================================================================*/
CREATE TABLE IF NOT EXISTS ingest_demo.audit.ingestion_config (
  source_name   STRING,
  stage_path    STRING,     -- e.g. '@ingest_demo.raw.stg_landing/customers/'
  file_format   STRING,     -- e.g. 'ingest_demo.raw.ff_csv_header'
  target_table  STRING,     -- e.g. 'ingest_demo.raw.customers'
  on_error      STRING,     -- 'CONTINUE' | 'ABORT_STATEMENT' | '''SKIP_FILE_5%'''
  is_active     BOOLEAN DEFAULT TRUE
);

INSERT INTO ingest_demo.audit.ingestion_config VALUES
 ('customers', '@ingest_demo.raw.stg_landing/customers/', 'ingest_demo.raw.ff_csv_header',
  'ingest_demo.raw.customers', 'CONTINUE', TRUE);

CREATE OR REPLACE PROCEDURE ingest_demo.audit.sp_load_source(p_source STRING)
RETURNS STRING
LANGUAGE SQL
EXECUTE AS CALLER
AS
$$
DECLARE
  v_stage   STRING;
  v_ff      STRING;
  v_target  STRING;
  v_onerr   STRING;
  v_sql     STRING;
  v_qid     STRING;
  v_loaded  NUMBER DEFAULT 0;
  v_errors  NUMBER DEFAULT 0;
BEGIN
  SELECT stage_path, file_format, target_table, on_error
    INTO :v_stage, :v_ff, :v_target, :v_onerr
  FROM ingest_demo.audit.ingestion_config
  WHERE source_name = :p_source AND is_active;

  -- 1. Schema drift handled by the table setting; idempotency by load metadata
  v_sql := 'COPY INTO ' || v_target || ' FROM ' || v_stage ||
           ' FILE_FORMAT = (FORMAT_NAME = ''' || v_ff || ''')' ||
           ' MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE ON_ERROR = ' || v_onerr;
  EXECUTE IMMEDIATE :v_sql;
  v_qid := LAST_QUERY_ID();

  -- 2. File-level audit
  INSERT INTO ingest_demo.audit.file_load_log
    (target_table, file_name, rows_loaded, errors_seen, status, copy_query_id)
  SELECT :v_target, "file", "rows_loaded", "errors_seen", "status", :v_qid
  FROM TABLE(RESULT_SCAN(:v_qid))
  WHERE "file" IS NOT NULL;

  SELECT COALESCE(SUM(rows_loaded),0), COALESCE(SUM(errors_seen),0)
    INTO :v_loaded, :v_errors
  FROM ingest_demo.audit.file_load_log WHERE copy_query_id = :v_qid;

  -- 3. Row-level errors to quarantine table
  IF (v_errors > 0) THEN
    v_sql := 'INSERT INTO ingest_demo.audit.load_errors (target_table, copy_query_id, file_name, ' ||
             'line_number, column_name, error_message, error_code, error_category, rejected_record) ' ||
             'SELECT ''' || v_target || ''', ''' || v_qid || ''', file, line, column_name, error, code, ' ||
             'category, rejected_record FROM TABLE(VALIDATE(' || v_target || ', JOB_ID => ''' || v_qid || '''))';
    EXECUTE IMMEDIATE :v_sql;
  END IF;

  RETURN p_source || ': rows_loaded=' || v_loaded || ', errors=' || v_errors || ', copy_qid=' || v_qid;
EXCEPTION
  WHEN OTHER THEN
    INSERT INTO ingest_demo.audit.file_load_log (target_table, status, copy_query_id)
      VALUES (:v_target, 'PROC_FAILED: ' || :SQLERRM, :v_qid);
    RAISE;
END;
$$;

CALL ingest_demo.audit.sp_load_source('customers');

-- Schedule it (and alert on errors)
CREATE OR REPLACE TASK ingest_demo.audit.tsk_load_customers
  WAREHOUSE = compute_wh
  SCHEDULE  = 'USING CRON 0 * * * * UTC'
AS CALL ingest_demo.audit.sp_load_source('customers');
-- ALTER TASK ingest_demo.audit.tsk_load_customers RESUME;


/*=============================================================================
  INTERVIEW ONE-LINERS
=============================================================================
  INFER_SCHEMA            : reads file metadata/samples and returns column names and types;
                            with USING TEMPLATE it creates the table automatically.
  ENABLE_SCHEMA_EVOLUTION : with MATCH_BY_COLUMN_NAME, COPY/Snowpipe add new columns and
                            drop NOT NULL on missing columns automatically; no renames or
                            type changes. Changes are recorded in SCHEMA_EVOLUTION_RECORD.
  ON_ERROR                : ABORT_STATEMENT (default COPY), SKIP_FILE (default Snowpipe),
                            CONTINUE, SKIP_FILE_n / n%. Capture rejected rows with
                            VALIDATE(table, JOB_ID) into an error table.
  Idempotency             : COPY load metadata skips already-loaded files for 64 days
                            (14 days for Snowpipe); add a file log with MD5 for longer
                            horizons; MERGE on business keys for row-level safety;
                            never use FORCE = TRUE in scheduled jobs.

  FOLLOW-UPS
  Q: A file was corrected and re-sent with the SAME name. Will COPY load it?
     A: Yes, if its content (ETag/checksum) changed. If unchanged, it's skipped.
        Make the target safe with MERGE / delete-by-file before reload.
  Q: Files older than 64 days are in the stage. What happens?
     A: Their load status is uncertain; COPY skips them by default unless
        LOAD_UNCERTAIN_FILES = TRUE. Better: archive or purge loaded files.
  Q: Source changed a column type from NUMBER to STRING?
     A: Schema evolution won't handle it; COPY errors → error table/alert.
        Land as VARIANT/STRING in RAW, then cast with TRY_ in curated.
  Q: How do you know which load added a column?
     A: INFORMATION_SCHEMA.COLUMNS.SCHEMA_EVOLUTION_RECORD (file name + query id).
  Q: Where do you look for load failures?
     A: COPY output, VALIDATE(), INFORMATION_SCHEMA.COPY_HISTORY (14 days),
        ACCOUNT_USAGE.COPY_HISTORY (365 days), SYSTEM$PIPE_STATUS for pipes.
*******************************************************************************/
