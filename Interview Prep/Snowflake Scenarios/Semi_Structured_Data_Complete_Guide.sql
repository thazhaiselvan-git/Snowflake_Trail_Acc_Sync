/*******************************************************************************
  SEMI-STRUCTURED DATA IN SNOWFLAKE – COMPLETE SCENARIO GUIDE
  (JSON, NDJSON, Parquet, Avro, ORC, XML)  →  relational Snowflake tables

  How to use this file:
   - Sections 1–4 (loading) need a stage/S3; they are reference patterns.
   - Sections 5–18 (parsing) are SELF-CONTAINED: they build sample JSON with
     PARSE_JSON inside CTEs, so you can run each statement as-is.

  KEY CONCEPTS (interview one-liners)
   - VARIANT : holds any semi-structured value, up to 128 MB per value (older limit 16 MB).
   - OBJECT  : key/value pairs  {"a":1}       ARRAY : ordered list  [1,2,3]
   - Schema-on-read: land raw JSON as VARIANT, shape it later with SQL.
   - Snowflake automatically stores frequently used VARIANT paths as columns
     internally, so querying v:path still benefits from pruning and compression.
   - Path syntax:  col:key.subkey   col:"Key With Space"   col['key']   col:arr[0]
   - Keys are CASE-SENSITIVE  (v:Name <> v:name).
   - Values come back as VARIANT (strings show "quoted") → always CAST with ::type.
*******************************************************************************/


/*=============================================================================
  SECTION 1 : LOADING JSON FILES FROM A STAGE INTO A VARIANT COLUMN (RAW LAYER)
=============================================================================*/

-- 1a. File format for JSON
CREATE OR REPLACE FILE FORMAT ff_json
  TYPE = JSON
  STRIP_OUTER_ARRAY = TRUE      -- file is [ {...},{...} ] → one row per element
  STRIP_NULL_VALUES = FALSE     -- keep JSON nulls (TRUE drops keys with null)
  IGNORE_UTF8_ERRORS = TRUE
  COMPRESSION = AUTO;
-- NDJSON / JSON Lines (one object per line) needs no special option: TYPE = JSON is enough.

-- 1b. Stage (external S3 example via storage integration)
CREATE OR REPLACE STAGE stg_json
  URL = 's3://my-bucket/orders/'
  STORAGE_INTEGRATION = s3_int
  FILE_FORMAT = ff_json;

-- 1c. Raw landing table: VARIANT + audit columns  (best practice)
CREATE OR REPLACE TABLE raw_orders (
  v            VARIANT,
  file_name    STRING,
  file_row     NUMBER,
  load_ts      TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

COPY INTO raw_orders (v, file_name, file_row)
FROM (SELECT $1, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER FROM @stg_json)
ON_ERROR = CONTINUE;           -- or ABORT_STATEMENT / SKIP_FILE

-- 1d. Query files directly in the stage BEFORE loading (data profiling)
SELECT $1:order_id::STRING, $1 FROM @stg_json (FILE_FORMAT => 'ff_json') LIMIT 10;

-- 1e. Validate without loading
COPY INTO raw_orders (v) FROM @stg_json VALIDATION_MODE = RETURN_ERRORS;


/*=============================================================================
  SECTION 2 : TRANSFORM DURING LOAD (COPY with SELECT) – straight to typed columns
  Use when the structure is stable and you don't need the raw copy.
=============================================================================*/
CREATE OR REPLACE TABLE orders_typed (
  order_id STRING, customer_id STRING, order_ts TIMESTAMP_NTZ, amount NUMBER(12,2)
);

COPY INTO orders_typed
FROM (
  SELECT $1:order_id::STRING,
         $1:customer.id::STRING,
         $1:order_ts::TIMESTAMP_NTZ,
         $1:amount::NUMBER(12,2)
  FROM @stg_json
);
-- Limitation: COPY transformations do not support FLATTEN (no exploding arrays),
-- joins, or GROUP BY. Explode arrays after loading (Section 7).


/*=============================================================================
  SECTION 3 : PARQUET / AVRO / ORC – AUTO SCHEMA DETECTION
=============================================================================*/
CREATE OR REPLACE FILE FORMAT ff_parquet TYPE = PARQUET;

-- 3a. Detect columns from files
SELECT * FROM TABLE(INFER_SCHEMA(LOCATION => '@stg_parquet', FILE_FORMAT => 'ff_parquet'));

-- 3b. Create the table automatically from the detected schema
CREATE OR REPLACE TABLE events_parquet
  USING TEMPLATE (
    SELECT ARRAY_AGG(OBJECT_CONSTRUCT(*))
    FROM TABLE(INFER_SCHEMA(LOCATION => '@stg_parquet', FILE_FORMAT => 'ff_parquet'))
  );

-- 3c. Load by matching column names (no column-position mapping needed)
COPY INTO events_parquet
FROM @stg_parquet
FILE_FORMAT = (FORMAT_NAME = 'ff_parquet')
MATCH_BY_COLUMN_NAME = CASE_INSENSITIVE;

-- 3d. SCHEMA EVOLUTION: new columns in future files get added automatically
ALTER TABLE events_parquet SET ENABLE_SCHEMA_EVOLUTION = TRUE;
-- (the loading role needs EVOLVE SCHEMA privilege, or must own the table;
--  works with MATCH_BY_COLUMN_NAME for Parquet/Avro/ORC/CSV/JSON)

-- 3e. Alternative: keep Parquet as one VARIANT column
--     SELECT $1:col_name::type FROM @stg_parquet   (same path syntax as JSON)


/*=============================================================================
  SECTION 4 : CONTINUOUS / INCREMENTAL LOADING
=============================================================================*/
-- 4a. Snowpipe (file-based, auto-ingest)
CREATE OR REPLACE PIPE pipe_orders AUTO_INGEST = TRUE AS
  COPY INTO raw_orders (v, file_name, file_row)
  FROM (SELECT $1, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER FROM @stg_json);

-- 4b. Stream on raw + Task to parse only new rows into curated
CREATE OR REPLACE STREAM raw_orders_strm ON TABLE raw_orders APPEND_ONLY = TRUE;

CREATE OR REPLACE TASK tsk_parse_orders
  WAREHOUSE = compute_wh
  SCHEDULE = '5 MINUTE'
  WHEN SYSTEM$STREAM_HAS_DATA('RAW_ORDERS_STRM')
AS
  INSERT INTO orders_typed
  SELECT v:order_id::STRING, v:customer.id::STRING, v:order_ts::TIMESTAMP_NTZ, v:amount::NUMBER(12,2)
  FROM raw_orders_strm;

-- 4c. Or declaratively with a Dynamic Table
CREATE OR REPLACE DYNAMIC TABLE dt_order_items
  TARGET_LAG = '10 minutes'
  WAREHOUSE  = compute_wh
AS
  SELECT r.v:order_id::STRING AS order_id,
         i.value:sku::STRING  AS sku,
         i.value:qty::NUMBER  AS qty
  FROM raw_orders r, LATERAL FLATTEN(input => r.v:items) i;


/*=============================================================================
  SAMPLE DATA used in Sections 5–18 (run any statement below standalone)
=============================================================================*/


/*=============================================================================
  SECTION 5 : SIMPLE / FLAT JSON → COLUMNS  (dot notation + casting)
=============================================================================*/
WITH src AS (
  SELECT PARSE_JSON('{"id":101,"name":"Asha","active":true,"salary":75000.50,
                      "joined":"2024-03-15","Dept Name":"Sales"}') AS v
)
SELECT v:id::NUMBER              AS id,
       v:name::STRING            AS name,        -- without ::STRING you get "Asha" (quoted)
       v:active::BOOLEAN         AS active,
       v:salary::NUMBER(10,2)    AS salary,
       v:joined::DATE            AS joined,
       v:"Dept Name"::STRING     AS dept_name,   -- keys with spaces/special chars → quotes
       v['name']::STRING         AS name_bracket -- bracket notation (also good for dynamic keys)
FROM src;


/*=============================================================================
  SECTION 6 : NESTED OBJECTS (object inside object)
=============================================================================*/
WITH src AS (
  SELECT PARSE_JSON('{"order_id":"O1",
                      "customer":{"id":"C9","name":"Ravi",
                                  "address":{"city":"Chennai","pin":"600001"}}}') AS v
)
SELECT v:order_id::STRING                  AS order_id,
       v:customer.id::STRING               AS customer_id,
       v:customer.address.city::STRING     AS city,
       v:customer:address:pin::STRING      AS pin      -- colon chaining also works
FROM src;


/*=============================================================================
  SECTION 7 : ARRAY OF OBJECTS → ONE ROW PER ELEMENT  (LATERAL FLATTEN)
  Most common interview scenario: order header + line items.
=============================================================================*/
WITH src AS (
  SELECT PARSE_JSON('{"order_id":"O1","items":[
                       {"sku":"A1","qty":2,"price":10},
                       {"sku":"B2","qty":1,"price":25}]}') AS v
)
SELECT v:order_id::STRING        AS order_id,
       i.index                   AS line_no,     -- 0-based position in array
       i.value:sku::STRING       AS sku,
       i.value:qty::NUMBER       AS qty,
       i.value:price::NUMBER     AS price
FROM src,
     LATERAL FLATTEN(input => v:items) i;

/* FLATTEN output columns:
   SEQ   – unique sequence per input row
   KEY   – key name (for objects) / NULL for arrays
   PATH  – path to the element, e.g. [0]
   INDEX – array position
   VALUE – the element itself (VARIANT)
   THIS  – the element being flattened                                      */


/*=============================================================================
  SECTION 8 : EMPTY / MISSING ARRAYS – DON'T LOSE PARENT ROWS (OUTER => TRUE)
=============================================================================*/
WITH src AS (
  SELECT PARSE_JSON('{"order_id":"O1","items":[{"sku":"A1"}]}') AS v UNION ALL
  SELECT PARSE_JSON('{"order_id":"O2","items":[]}')                UNION ALL
  SELECT PARSE_JSON('{"order_id":"O3"}')                              -- no items key
)
SELECT v:order_id::STRING AS order_id,
       i.value:sku::STRING AS sku
FROM src,
     LATERAL FLATTEN(input => v:items, OUTER => TRUE) i;
-- Without OUTER => TRUE, O2 and O3 disappear (like an INNER JOIN).


/*=============================================================================
  SECTION 9 : NESTED ARRAYS (array inside array) → DOUBLE FLATTEN
=============================================================================*/
WITH src AS (
  SELECT PARSE_JSON('{"order_id":"O1","items":[
        {"sku":"A1","discounts":[{"code":"D10","amt":1},{"code":"FEST","amt":2}]},
        {"sku":"B2","discounts":[{"code":"D5","amt":0.5}]}]}') AS v
)
SELECT v:order_id::STRING     AS order_id,
       i.value:sku::STRING    AS sku,
       d.value:code::STRING   AS discount_code,
       d.value:amt::NUMBER(6,2) AS discount_amt
FROM src,
     LATERAL FLATTEN(input => v:items)            i,
     LATERAL FLATTEN(input => i.value:discounts, OUTER => TRUE) d;


/*=============================================================================
  SECTION 10 : ARRAY OF SCALARS (e.g. tags, phone numbers)
=============================================================================*/
WITH src AS (
  SELECT PARSE_JSON('{"id":1,"tags":["vip","online","festive"],"phones":["111","222"]}') AS v
)
-- 10a. Explode to rows
SELECT v:id::NUMBER AS id, t.value::STRING AS tag
FROM src, LATERAL FLATTEN(input => v:tags) t;

WITH src AS (
  SELECT PARSE_JSON('{"id":1,"tags":["vip","online","festive"],"phones":["111","222"]}') AS v
)
-- 10b. Keep as columns / helpers without exploding
SELECT v:id::NUMBER                          AS id,
       v:phones[0]::STRING                   AS primary_phone,   -- positional access
       ARRAY_SIZE(v:tags)                    AS tag_count,
       ARRAY_CONTAINS('vip'::VARIANT, v:tags) AS is_vip,
       ARRAY_TO_STRING(v:tags, ',')          AS tags_csv
FROM src;


/*=============================================================================
  SECTION 11 : DYNAMIC / UNKNOWN KEYS (object used like a map)
  e.g. {"metrics":{"2024-01":100,"2024-02":120,...}}  – keys are data, not schema
=============================================================================*/
WITH src AS (
  SELECT PARSE_JSON('{"store":"S1","metrics":{"2024-01":100,"2024-02":120,"2024-03":90}}') AS v
)
SELECT v:store::STRING    AS store,
       m.key::STRING      AS month,        -- FLATTEN over an OBJECT gives KEY + VALUE
       m.value::NUMBER    AS sales
FROM src, LATERAL FLATTEN(input => v:metrics) m;

-- List the keys of an object
SELECT OBJECT_KEYS(PARSE_JSON('{"a":1,"b":2,"c":3}')) AS keys;   -- ["a","b","c"]


/*=============================================================================
  SECTION 12 : DISCOVER THE SCHEMA OF UNKNOWN JSON  (RECURSIVE FLATTEN)
  Interview: "You received JSON with no documentation – how do you find all fields?"
=============================================================================*/
WITH src AS (
  SELECT PARSE_JSON('{"id":1,"customer":{"name":"A","address":{"city":"X"}},
                      "items":[{"sku":"A1","qty":2}]}') AS v
)
SELECT DISTINCT
       REGEXP_REPLACE(f.path, '\\[[0-9]+\\]', '[]') AS json_path,   -- normalize array indexes
       TYPEOF(f.value)                               AS data_type
FROM src, LATERAL FLATTEN(input => v, RECURSIVE => TRUE) f
ORDER BY json_path;
-- Run this over a sample of the raw table to generate your column mapping.


/*=============================================================================
  SECTION 13 : NULL HANDLING – JSON null vs SQL NULL vs missing key
=============================================================================*/
WITH src AS (
  SELECT PARSE_JSON('{"a":null,"b":"x"}') AS v
)
SELECT v:a                       AS json_null,       -- displays null (a VARIANT JSON null)
       v:a IS NULL               AS is_sql_null,     -- FALSE  (it's a JSON null, not SQL NULL)
       IS_NULL_VALUE(v:a)        AS is_json_null,    -- TRUE
       v:a::STRING               AS cast_to_sql,     -- NULL (casting converts to SQL NULL)
       v:missing IS NULL         AS missing_key,     -- TRUE (missing key → SQL NULL)
       STRIP_NULL_VALUE(v:a)     AS stripped         -- converts JSON null → SQL NULL
FROM src;
-- Tip: always cast; or load with STRIP_NULL_VALUES = TRUE in the file format.


/*=============================================================================
  SECTION 14 : BAD / MIXED DATA – SAFE PARSING AND CASTING
=============================================================================*/
WITH src AS (
  SELECT '{"id":"1","amt":"12.5","dt":"2024-01-10"}' AS txt UNION ALL
  SELECT '{"id":"x","amt":"N/A","dt":"10/01/2024"}'           UNION ALL
  SELECT 'this is not json'
)
SELECT txt,
       TRY_PARSE_JSON(txt)                               AS v,          -- NULL instead of error
       TRY_TO_NUMBER(TRY_PARSE_JSON(txt):id::STRING)     AS id,
       TRY_TO_DECIMAL(TRY_PARSE_JSON(txt):amt::STRING, 10, 2) AS amt,
       COALESCE(TRY_TO_DATE(TRY_PARSE_JSON(txt):dt::STRING, 'YYYY-MM-DD'),
                TRY_TO_DATE(TRY_PARSE_JSON(txt):dt::STRING, 'DD/MM/YYYY')) AS dt
FROM src;
-- Route rows where TRY_PARSE_JSON is NULL to an error/quarantine table.


/*=============================================================================
  SECTION 15 : DATES & TIMESTAMPS IN JSON (ISO strings, epoch seconds/millis)
=============================================================================*/
WITH src AS (
  SELECT PARSE_JSON('{"iso":"2024-06-01T10:15:30Z","epoch_s":1717236930,
                      "epoch_ms":1717236930123}') AS v
)
SELECT v:iso::TIMESTAMP_TZ                         AS iso_ts,
       TO_TIMESTAMP_NTZ(v:epoch_s::NUMBER)         AS from_seconds,
       TO_TIMESTAMP_NTZ(v:epoch_ms::NUMBER, 3)     AS from_millis    -- scale 3 = ms
FROM src;


/*=============================================================================
  SECTION 16 : FILTER ON JSON / PICK ONE ELEMENT FROM AN ARRAY
=============================================================================*/
WITH src AS (
  SELECT PARSE_JSON('{"cust":"C1","addresses":[{"type":"home","city":"Chennai"},
                                               {"type":"office","city":"Bangalore"}]}') AS v
)
SELECT v:cust::STRING      AS cust,
       a.value:city::STRING AS office_city
FROM src, LATERAL FLATTEN(input => v:addresses) a
WHERE a.value:type::STRING = 'office';

-- Pivot array of key/value pairs into columns
WITH src AS (
  SELECT PARSE_JSON('{"id":1,"attrs":[{"k":"color","v":"red"},{"k":"size","v":"M"}]}') AS v
)
SELECT v:id::NUMBER AS id,
       MAX(IFF(a.value:k::STRING = 'color', a.value:v::STRING, NULL)) AS color,
       MAX(IFF(a.value:k::STRING = 'size',  a.value:v::STRING, NULL)) AS size
FROM src, LATERAL FLATTEN(input => v:attrs) a
GROUP BY 1;


/*=============================================================================
  SECTION 17 : REVERSE – BUILD JSON FROM TABLES (APIs, exports, nesting back)
=============================================================================*/
WITH items AS (
  SELECT 'O1' AS order_id, 'A1' AS sku, 2 AS qty UNION ALL
  SELECT 'O1', 'B2', 1 UNION ALL
  SELECT 'O2', 'C3', 5
)
SELECT OBJECT_CONSTRUCT(
         'order_id', order_id,
         'items',    ARRAY_AGG(OBJECT_CONSTRUCT('sku', sku, 'qty', qty))
       ) AS order_json
FROM items
GROUP BY order_id;
-- Export: COPY INTO @stage/out/ FROM (SELECT ...) FILE_FORMAT = (TYPE = JSON);
-- OBJECT_CONSTRUCT(*) turns a whole row into JSON (NULL columns are omitted).


/*=============================================================================
  SECTION 18 : XML
=============================================================================*/
-- Loading: CREATE FILE FORMAT ff_xml TYPE = XML STRIP_OUTER_ELEMENT = TRUE;
WITH src AS (
  SELECT PARSE_XML('<order id="O1"><customer>Ravi</customer>
                      <item sku="A1"><qty>2</qty></item>
                      <item sku="B2"><qty>1</qty></item></order>') AS x
)
SELECT x:"@id"::STRING                                    AS order_id,     -- attribute
       XMLGET(x, 'customer'):"$"::STRING                  AS customer,     -- element text
       i.value:"@sku"::STRING                             AS sku,
       XMLGET(i.value, 'qty'):"$"::NUMBER                 AS qty
FROM src,
     LATERAL FLATTEN(input => x:"$") i                    -- "$" = child content
WHERE GET(i.value, '@') = 'item';                         -- keep only <item> elements
/* XML notation:  "@"  = element name,  "@attr" = attribute,  "$" = content/children
   XMLGET(x,'tag',n) returns the nth occurrence of <tag>                        */


/*=============================================================================
  SECTION 19 : JSON INSIDE A CSV / STRING COLUMN
=============================================================================*/
WITH src AS (
  SELECT 1 AS id, '{"device":"ios","ver":"17.2"}' AS payload_str
)
SELECT id,
       PARSE_JSON(payload_str):device::STRING AS device,
       PARSE_JSON(payload_str):ver::STRING    AS ver
FROM src;
-- Escaped JSON inside JSON ("payload":"{\"a\":1}") → PARSE_JSON(v:payload::STRING):a


/*=============================================================================
  SECTION 20 : END-TO-END PATTERN – RAW (VARIANT) → CURATED (HEADER + LINES)
  This is the answer to "how would you design JSON ingestion?"
=============================================================================*/
-- Curated header (one row per order)
CREATE OR REPLACE TABLE cur_order_header AS
SELECT v:order_id::STRING         AS order_id,
       v:customer.id::STRING      AS customer_id,
       v:order_ts::TIMESTAMP_NTZ  AS order_ts,
       v:status::STRING           AS status,
       file_name, load_ts
FROM raw_orders
QUALIFY ROW_NUMBER() OVER (PARTITION BY v:order_id ORDER BY load_ts DESC) = 1;  -- dedupe latest

-- Curated lines (one row per item)
CREATE OR REPLACE TABLE cur_order_line AS
SELECT r.v:order_id::STRING      AS order_id,
       i.index + 1               AS line_no,
       i.value:sku::STRING       AS sku,
       i.value:qty::NUMBER       AS qty,
       i.value:price::NUMBER(12,2) AS price
FROM raw_orders r, LATERAL FLATTEN(input => r.v:items, OUTER => TRUE) i;

-- Ongoing: MERGE from a stream (idempotent upsert)
MERGE INTO cur_order_header t
USING (
  SELECT v:order_id::STRING AS order_id, v:customer.id::STRING AS customer_id,
         v:order_ts::TIMESTAMP_NTZ AS order_ts, v:status::STRING AS status,
         file_name, load_ts
  FROM raw_orders_strm
  QUALIFY ROW_NUMBER() OVER (PARTITION BY v:order_id ORDER BY load_ts DESC) = 1
) s
ON t.order_id = s.order_id
WHEN MATCHED THEN UPDATE SET t.status = s.status, t.order_ts = s.order_ts,
                             t.file_name = s.file_name, t.load_ts = s.load_ts
WHEN NOT MATCHED THEN INSERT (order_id, customer_id, order_ts, status, file_name, load_ts)
                      VALUES (s.order_id, s.customer_id, s.order_ts, s.status, s.file_name, s.load_ts);


/*=============================================================================
  SECTION 21 : PERFORMANCE & BEST PRACTICES (say these in the interview)
=============================================================================
  1. Land raw as VARIANT + metadata (file_name, row, load_ts) → replayable, auditable.
  2. Promote frequently filtered/joined paths to real typed columns in curated layer.
  3. Always cast (::type); compare typed values, not VARIANT.
  4. Use OUTER => TRUE so parent rows aren't dropped on empty arrays.
  5. FLATTEN multiplies rows → aggregate after flattening carefully (avoid double counting
     header amounts when joining header and lines).
  6. Keep files 100–250 MB compressed; STRIP_OUTER_ARRAY for big JSON arrays.
  7. Schema drift: VARIANT landing or ENABLE_SCHEMA_EVOLUTION; detect new keys with
     a recursive FLATTEN key inventory and alert on new paths.
  8. Bad records: ON_ERROR = CONTINUE + VALIDATE()/COPY_HISTORY, TRY_PARSE_JSON + quarantine.
  9. Mixed types in one key (number in some rows, string in others) → Snowflake can't
     columnarize that path efficiently; normalize types in curated layer.
 10. Governance: masking policies can be applied to VARIANT columns, or (better)
     to the extracted PII columns in curated tables.
 11. Large text/JSON blobs that you rarely query: keep them in raw only.
 12. Unstructured files (PDF, images) are a different path: directory tables plus
     Cortex AI_EXTRACT / AI_PARSE_DOCUMENT.

  QUICK FUNCTION CHEAT SHEET
  PARSE_JSON / TRY_PARSE_JSON   string → VARIANT
  PARSE_XML / XMLGET            XML handling
  FLATTEN (OUTER, RECURSIVE, PATH, MODE)   explode arrays/objects
  GET / GET_PATH                programmatic path access: GET_PATH(v,'customer.id')
  TYPEOF / IS_ARRAY / IS_OBJECT / IS_NULL_VALUE   inspect
  ARRAY_SIZE / ARRAY_CONTAINS / ARRAY_TO_STRING / ARRAY_AGG / ARRAY_CONSTRUCT
  OBJECT_KEYS / OBJECT_CONSTRUCT / OBJECT_INSERT / OBJECT_DELETE / OBJECT_PICK
  STRIP_NULL_VALUE / TO_JSON / TO_VARIANT
*******************************************************************************/
