--liquibase formatted sql

-- changeset root:WPA_CSTM_ASSET_SCHEMA_CATG_TSK-SUSPEND-VIEW_APPROACH_V8 stripComments:false
-- comment: suspend first, before any object is replaced (no load runs during the deploy)
ALTER TASK IF EXISTS DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_TSK SUSPEND;

-- changeset root:WPA_CSTM_ASSET_SCHEMA_CATG_RULE_TSK-SUSPEND-VIEW_APPROACH_V8 stripComments:false
ALTER TASK IF EXISTS DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_RULE_TSK SUSPEND;

-- changeset root:WPA_CSTM_ASSET_SCHEMA_CATG_VW-VIEW_APPROACH_V8 stripComments:false
-- comment: V8 - adds CNTRY_RISK_CODE / CNTRY_RISK_DESC (standard) + CSTM_CNTRY_RISK_CODE / CSTM_CNTRY_RISK_DESC (custom row override);
-- comment:      output only - rule evaluation and all other columns unchanged
-- comment: V8 - adds RULE_SK (all matching rules, comma-separated) + CSTM_TYPE (MANUAL / RULE / DEFAULT)
-- comment: V5 - CSTM_SUBCATG_CODE format '<cstm sup code>-<sub code>-C/S' (e.g. 10-624-C, 623-05-S)
-- comment: signed-off logic - rule custom codes (-C) on rule path; SUPCATG_DESC/SUBCATG_DESC always standard NPF desc
CREATE OR REPLACE VIEW DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_VW
  COMMENT = 'Oracle npf_asst_typ_mgr (11-arg) + RULE_EVALUATION per customer schema x customer instrument x issue type (issue type from position / transaction AST_ISS_TYPE). RULE CODES variant: rule-matched rows carry the rule custom codes (-C); SUPCATG_DESC/SUBCATG_DESC always standard NPF desc, derived desc in CSTM_*_DESC. Loaded into WPA_CSTM_ASSET_SCHEMA_CATG_TBL by WPA_CSTM_ASSET_SCHEMA_CATG_TSK.'
AS
WITH
-- customers that have a custom schema: limits the scan of the huge position/txn tables
cust_scope AS (
    SELECT DISTINCT cust_sk
    FROM DEV_WPA_ASSET_DB.CORE.NPF_CUST_CSTM_SCHEMA
    WHERE cust_sk IS NOT NULL
),
-- (DT4) instrument + ISSUE TYPE each in-scope customer ever held (any date) or transacted.
-- ISS_TYPE comes from the source row itself (position / transaction AST_ISS_TYPE):
-- one instrument can carry several issue types, each giving its own category ->
-- separate rows.
cust_instr AS (
    SELECT p.cust_sk, p.instr_id, NULLIF(p.ast_iss_type, '') AS iss_type
    FROM DEV_WPA_HOLDINGS_DB.CORE.WPA_AC_POSITION p
    WHERE p.instr_id IS NOT NULL
      AND p.cust_sk IN (SELECT cust_sk FROM cust_scope)
    UNION                                                   -- de-duplicates
    SELECT t.cust_sk, t.instr_id, NULLIF(t.ast_iss_type, '') AS iss_type   -- confirm column name
    FROM DEV_WPA_TRANSACTION_DB.CORE.WPA_TRANSACTION t
    WHERE t.instr_id IS NOT NULL
      AND t.cust_sk IN (SELECT cust_sk FROM cust_scope)
),
-- distinct (instrument, issue type) pairs to categorise
instr_iss AS (
    SELECT DISTINCT instr_id, iss_type FROM cust_instr
),
-- (DT1) standard category per (instrument, issue type) + country per instrument
--       6-arg npf_asst_typ_mgr is called with the passed issue type (position's)
asset_std AS (
    SELECT
        instr_id, iss_type,
        std_sup_code, std_sub_code, std_sup_desc, std_sub_desc, cntry_desc,
        cntry_risk_code,                                     -- CNTRY RISK: output only, not used by rules
        NVL(std_sup_desc, '#NULL#') AS sup_desc_key,
        NVL(std_sub_desc, '#NULL#') AS sub_desc_key,
        NVL(cntry_desc,   '#NULL#') AS cntry_desc_key
    FROM (
        SELECT
            ii.instr_id,
            ii.iss_type,
            -- P1: FETCH overwrites all 4 defaults when a mapping row exists (even NULL values)
            IFF(ac.iss_type IS NULL, '30',            NULLIF(ac.supcatg_code, '')) AS std_sup_code,
            IFF(ac.iss_type IS NULL, '20',            NULLIF(ac.subcatg_code, '')) AS std_sub_code,
            IFF(ac.iss_type IS NULL, 'Other Assets',  NULLIF(ac.supcatg_desc, '')) AS std_sup_desc,
            IFF(ac.iss_type IS NULL, 'Miscellaneous', NULLIF(ac.subcatg_desc, '')) AS std_sub_desc,
            NULLIF(d.dcde_desc, '')                                                  AS cntry_desc,
            a.cntry_risk_dcde                                                        AS cntry_risk_code   -- CNTRY RISK
        FROM instr_iss ii
        JOIN DEV_WPA_ASSET_DB.CORE.NPF_ASSET a                  -- instr must exist in NPF_ASSET
          ON a.instr_id = ii.instr_id
        LEFT JOIN DEV_WPA_ASSET_DB.CORE.NPF_ASSET_CATG ac
               ON ac.rptg_type = 'WLT'
              AND ac.iss_type  = ii.iss_type                     -- position/Tran issue type
        LEFT JOIN DEV_WPA_COMMON_UTIL_DB.CORE.NPF_DECODE d
               ON d.dcde_type = 'CNTRY'
              AND d.dcde_code = a.cntry_risk_dcde
    )
),
-- (DT2) distinct desc combinations - rules depend only on these 3 values
combo AS (
    SELECT std_sup_desc, std_sub_desc, cntry_desc,
           sup_desc_key, sub_desc_key, cntry_desc_key
    FROM asset_std
    GROUP BY ALL
),
-- (DT2) RULE_EVALUATION: per active rule x combo, condition / match counts
rule_eval AS (
    SELECT
        r.schema_id,
        cb.sup_desc_key, cb.sub_desc_key, cb.cntry_desc_key,
        r.rule_sk,
        NULLIF(r.rule_cstm_supcatg_desc, '') AS rule_sup_desc,
        NULLIF(r.rule_cstm_subcatg_desc, '') AS rule_sub_desc,
        NULLIF(r.rule_cstm_supcatg_code, '') AS rule_sup_code,     -- RULE CODES
        NULLIF(r.rule_cstm_subcatg_code, '') AS rule_sub_code,     -- RULE CODES
        MAX(IFF(c.logical_oper = 'OR', 1, 0)) AS has_or,          -- P5
        COUNT(c.rule_sk)                      AS cond_cnt,        -- P6: 0 when no conditions
        COUNT_IF(
             (c.rule_fld_name = 'CSTM_SUPCATG_DESC' AND
               ((c.rule_oper = 'EQUAL'    AND cb.std_sup_desc =  NULLIF(c.rule_fld_value, '')) OR
                (c.rule_oper = 'NOTEQUAL' AND cb.std_sup_desc != NULLIF(c.rule_fld_value, ''))))
          OR (c.rule_fld_name = 'CSTM_SUBCATG_DESC' AND
               ((c.rule_oper = 'EQUAL'    AND cb.std_sub_desc =  NULLIF(c.rule_fld_value, '')) OR
                (c.rule_oper = 'NOTEQUAL' AND cb.std_sub_desc != NULLIF(c.rule_fld_value, ''))))
          OR (c.rule_fld_name = 'CSTM_CNTRY_RISK_DESC' AND
               ((c.rule_oper = 'EQUAL'    AND cb.cntry_desc   =  NULLIF(c.rule_fld_value, '')) OR
                (c.rule_oper = 'NOTEQUAL' AND cb.cntry_desc   != NULLIF(c.rule_fld_value, ''))))
        )                                     AS match_cnt        -- P4: NULL -> not counted
    FROM DEV_WPA_ASSET_DB.CORE.NPF_CSTM_RULE_MSTR r
    LEFT JOIN DEV_WPA_ASSET_DB.CORE.NPF_CSTM_RULE_COND c         -- LEFT: P6
           ON c.rule_sk = r.rule_sk
    CROSS JOIN combo cb                                           -- every rule tested on every combo
    WHERE r.rule_stat = 'A'
      AND r.schema_id IN (SELECT schema_id FROM DEV_WPA_ASSET_DB.CORE.NPF_CUST_CSTM_SCHEMA)
    GROUP BY r.schema_id, cb.sup_desc_key, cb.sub_desc_key, cb.cntry_desc_key,
             r.rule_sk, r.rule_cstm_supcatg_desc, r.rule_cstm_subcatg_desc,
             r.rule_cstm_supcatg_code, r.rule_cstm_subcatg_code      -- RULE CODES
),
-- (DT2) keep matching rules; first (_1) and last (_2, only when >1 match)  - P7
rule_pick AS (
    SELECT
        schema_id, sup_desc_key, sub_desc_key, cntry_desc_key,
        MIN_BY(rule_sup_desc, rule_sk)                          AS r1_sup,
        MIN_BY(rule_sub_desc, rule_sk)                          AS r1_sub,
        IFF(COUNT(*) > 1, MAX_BY(rule_sup_desc, rule_sk), NULL) AS rn_sup,
        IFF(COUNT(*) > 1, MAX_BY(rule_sub_desc, rule_sk), NULL) AS rn_sub,
        MIN_BY(rule_sup_code, rule_sk)                          AS r1_sup_code,   -- RULE CODES
        MIN_BY(rule_sub_code, rule_sk)                          AS r1_sub_code,
        IFF(COUNT(*) > 1, MAX_BY(rule_sup_code, rule_sk), NULL) AS rn_sup_code,
        IFF(COUNT(*) > 1, MAX_BY(rule_sub_code, rule_sk), NULL) AS rn_sub_code,
        LISTAGG(rule_sk, ',') WITHIN GROUP (ORDER BY rule_sk)   AS rule_sk_list  -- RULE_SK: all matching rules, e.g. '284,300'
    FROM rule_eval
    WHERE (has_or = 1 AND match_cnt > 0)
       OR (has_or = 0 AND match_cnt = cond_cnt)
    GROUP BY schema_id, sup_desc_key, sub_desc_key, cntry_desc_key
),
-- (DT3) active WLT custom row per schema + instrument  - P8, P9
cstm_row AS (
    SELECT
        ncs.schema_id,
        ncs.instr_id,
        NULLIF(ncs.cstm_supcatg_code, '') AS cstm_supcatg_code,
        NULLIF(ncs.cstm_supcatg_desc, '') AS cstm_supcatg_desc,
        NULLIF(ncs.npf_supcatg_code,  '') AS npf_supcatg_code,
        NULLIF(ncs.cstm_subcatg_code, '') AS cstm_subcatg_code,
        NULLIF(ncs.cstm_subcatg_desc, '') AS cstm_subcatg_desc,
        NULLIF(ncs.npf_subcatg_code,  '') AS npf_subcatg_code,
        NULLIF(ncs.cstm_cntry_risk_dcde, '') AS cstm_cntry_code,    -- CSTM CNTRY (Oracle get_cstm_cntry_risk_desc)
        NULLIF(ncs.cstm_cntry_risk_desc, '') AS cstm_cntry_desc,
        NULLIF(ncs.npf_cntry_risk_dcde,  '') AS npf_cntry_code
    FROM DEV_WPA_ASSET_DB.CORE.NPF_CSTM_SCHEMA ncs
    WHERE ncs.rptg_type = 'WLT'
      AND ncs.end_dt IS NULL
    QUALIFY ROW_NUMBER() OVER (PARTITION BY ncs.schema_id, ncs.instr_id
                               ORDER BY ncs.start_dt DESC) = 1
),
-- (FINAL) one row per npf_asst_typ_mgr call: customer schema x customer instrument
calls AS (
    SELECT
        s.schema_id, s.cust_sk, s.schema_desc,
        a.instr_id, a.iss_type,
        a.std_sup_code, a.std_sub_code, a.std_sup_desc, a.std_sub_desc,
        a.cntry_risk_code, a.cntry_desc AS cntry_risk_desc,          -- CNTRY RISK
        cr.schema_id AS cstm_hit,                                 -- NOT NULL => Path 1
        cr.cstm_supcatg_code, cr.cstm_supcatg_desc, cr.npf_supcatg_code,
        cr.cstm_subcatg_code, cr.cstm_subcatg_desc, cr.npf_subcatg_code,
        cr.cstm_cntry_code, cr.cstm_cntry_desc, cr.npf_cntry_code,      -- CSTM CNTRY
        NULLIF(dc.dcde_desc, '') AS cr_cntry_decode_desc,               -- CSTM CNTRY: desc of the chosen custom-row code
        rp.r1_sup, rp.r1_sub, rp.rn_sup, rp.rn_sub,
        rp.r1_sup_code, rp.r1_sub_code, rp.rn_sup_code, rp.rn_sub_code,     -- RULE CODES
        rp.schema_id AS rule_hit,                                 -- NOT NULL => a rule matched
        rp.rule_sk_list
    FROM DEV_WPA_ASSET_DB.CORE.NPF_CUST_CSTM_SCHEMA s
    JOIN cust_instr ci ON ci.cust_sk  = s.cust_sk
    JOIN asset_std  a  ON a.instr_id  = ci.instr_id
                      AND EQUAL_NULL(a.iss_type, ci.iss_type)   -- NULL issue type kept (gets defaults)
    LEFT JOIN cstm_row cr
           ON cr.schema_id = s.schema_id
          AND cr.instr_id  = a.instr_id
    LEFT JOIN DEV_WPA_COMMON_UTIL_DB.CORE.NPF_DECODE dc                -- CSTM CNTRY: decode CSTM code, else NPF code
           ON dc.dcde_type = 'CNTRY'
          AND dc.dcde_code = NVL(cr.cstm_cntry_code, cr.npf_cntry_code)
    LEFT JOIN rule_pick rp
           ON rp.schema_id      = s.schema_id
          AND rp.sup_desc_key   = a.sup_desc_key
          AND rp.sub_desc_key   = a.sub_desc_key
          AND rp.cntry_desc_key = a.cntry_desc_key
),
out AS (
    SELECT
        schema_id, cust_sk, instr_id, iss_type, schema_desc,
        cntry_risk_code, cntry_risk_desc,                        -- CNTRY RISK
        -- CSTM_TYPE / RULE_SK: custom row -> MANUAL (rules not evaluated); rule matched -> RULE;
        --   else DEFAULT. A matching rule counts as RULE even if it supplies no desc/code (to confirm).
        CASE WHEN cstm_hit IS NOT NULL THEN 'MANUAL'
             WHEN rule_hit IS NOT NULL THEN 'RULE'
             ELSE 'DEFAULT' END                                        AS cstm_type,
        IFF(cstm_hit IS NULL, rule_sk_list, NULL)                      AS rule_sk,
        std_sup_desc, std_sub_desc,                              -- NPF DESC FIX: carry standard desc
        std_sup_code AS supcatg_code,
        std_sub_code AS subcatg_code,
        CASE WHEN cstm_hit IS NOT NULL THEN cstm_supcatg_desc                   -- P8
             ELSE COALESCE(rn_sup, r1_sup, std_sup_desc) END           AS supcatg_desc,   -- P7
        CASE WHEN cstm_hit IS NOT NULL THEN cstm_subcatg_desc
             ELSE COALESCE(rn_sub, r1_sub, std_sub_desc) END           AS subcatg_desc,
        CASE WHEN cstm_hit IS NOT NULL THEN
                  IFF(cstm_supcatg_code IS NULL, NVL(npf_supcatg_code, '') || '-S',
                                                 cstm_supcatg_code        || '-C')
             -- RULE CODES: code of the rule that supplied the desc (last, else first)
             WHEN rn_sup IS NOT NULL AND rn_sup_code IS NOT NULL                    THEN rn_sup_code || '-C'
             WHEN rn_sup IS NULL AND r1_sup IS NOT NULL AND r1_sup_code IS NOT NULL THEN r1_sup_code || '-C'
             ELSE NVL(std_sup_code, '') || '-S' END                    AS cstm_supcatg_code,   -- P3
        CASE WHEN cstm_hit IS NOT NULL THEN
                  -- V5 SUB CODE FORMAT: bare sub part + its own C/S; the sup prefix is added in the final SELECT.
                  -- NPF_SUBCATG_CODE on the custom row holds '<sup>-<sub>' (e.g. 25-05) -> keep only the sub part.
                  IFF(cstm_subcatg_code IS NULL, SPLIT_PART(NVL(npf_subcatg_code, ''), '-', -1) || '-S',
                                                 cstm_subcatg_code        || '-C')
             WHEN rn_sub IS NOT NULL AND rn_sub_code IS NOT NULL                    THEN rn_sub_code || '-C'
             WHEN rn_sub IS NULL AND r1_sub IS NOT NULL AND r1_sub_code IS NOT NULL THEN r1_sub_code || '-C'
             ELSE NVL(std_sub_code, '') || '-S' END                    AS cstm_sub_part,
        -- CSTM CNTRY (custom row for SCHEMA_ID + INSTR_ID):
        --   CSTM code present -> CSTM code + CSTM desc (blank desc -> NPF_DECODE desc of the CSTM code)
        --   else NPF code     -> NPF code + CSTM desc if not NULL, else NPF_DECODE desc of the NPF code
        --   neither / no custom row -> existing process: NPF_ASSET code + its NPF_DECODE desc.
        --   No code at all -> NULL. Rules do not change the country.
        CASE WHEN cstm_hit IS NOT NULL AND cstm_cntry_code IS NOT NULL THEN cstm_cntry_code   -- plain code, no -C/-S
             WHEN cstm_hit IS NOT NULL AND npf_cntry_code  IS NOT NULL THEN npf_cntry_code
             ELSE cntry_risk_code END                                  AS cstm_cntry_risk_code,
        CASE WHEN cstm_hit IS NOT NULL AND cstm_cntry_code IS NOT NULL THEN NVL(cstm_cntry_desc, cr_cntry_decode_desc)
             WHEN cstm_hit IS NOT NULL AND npf_cntry_code  IS NOT NULL THEN NVL(cstm_cntry_desc, cr_cntry_decode_desc)
             ELSE cntry_risk_desc END                                  AS cstm_cntry_risk_desc
    FROM calls
)
SELECT
    -- keys + grain
    schema_id,
    schema_desc,
    cust_sk,
    instr_id,
    'WLT'        AS rptg_type,
    iss_type,
    -- classification
    cstm_type,                              -- MANUAL / RULE / DEFAULT
    rule_sk,                                -- all matching rules, comma-separated by RULE_SK (RULE rows only), else NULL
    -- standard category
    supcatg_code,
    std_sup_desc AS supcatg_desc,           -- NPF DESC FIX: always standard NPF desc
    subcatg_code,
    std_sub_desc AS subcatg_desc,           -- NPF DESC FIX
    -- custom category
    cstm_supcatg_code,
    out.supcatg_desc AS cstm_supcatg_desc,  -- custom row -> rule -> standard (derived);
                                            -- qualified: the output alias SUPCATG_DESC is the NPF desc
    -- V5 SUB CODE FORMAT: <CSTM_SUPCATG_CODE without -C/-S>-<sub part>-<C/S of the sub part>
    --   10-S + 624-C -> 10-624-C ;  623-C + 25-05-S -> 623-05-S ;  standard 10-S + 100-S -> 10-100-S
    --   no sup code available -> '0' prefix (BA fallback)
    NVL(NULLIF(REGEXP_REPLACE(cstm_supcatg_code, '-[CS]$', ''), ''), '0')
        || '-' || cstm_sub_part                                AS cstm_subcatg_code,
    out.subcatg_desc AS cstm_subcatg_desc,
    -- standard country
    cntry_risk_code,                        -- CNTRY RISK: NPF_ASSET.CNTRY_RISK_DCDE
    cntry_risk_desc,                        -- CNTRY RISK: NPF_DECODE (CNTRY) desc; same value the rules test
    -- custom country
    cstm_cntry_risk_code,                   -- CSTM CNTRY: plain code (CSTM, else NPF on custom row, else NPF_ASSET)
    out.cstm_cntry_risk_desc                -- CSTM CNTRY: desc of the chosen code (custom row, else standard)
FROM out;

-- changeset root:WPA_CSTM_ASSET_SCHEMA_CATG_TBL-VIEW_APPROACH_V8 stripComments:false
-- comment: V8 - recreated with CNTRY_RISK_CODE / _DESC + CSTM_CNTRY_RISK_CODE / _DESC + RULE_SK + CSTM_TYPE; data is dropped, next LOAD_SP run reloads fully
CREATE OR REPLACE TABLE DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_TBL (
    SCHEMA_ID            NUMBER,
    SCHEMA_DESC          VARCHAR,
    CUST_SK              NUMBER,
    INSTR_ID             VARCHAR,
    RPTG_TYPE            VARCHAR,
    ISS_TYPE             VARCHAR,
    CSTM_TYPE            VARCHAR,
    RULE_SK              VARCHAR,
    SUPCATG_CODE         VARCHAR,
    SUPCATG_DESC         VARCHAR,
    SUBCATG_CODE         VARCHAR,
    SUBCATG_DESC         VARCHAR,
    CSTM_SUPCATG_CODE    VARCHAR,
    CSTM_SUPCATG_DESC    VARCHAR,
    CSTM_SUBCATG_CODE    VARCHAR,
    CSTM_SUBCATG_DESC    VARCHAR,
    CNTRY_RISK_CODE      VARCHAR,
    CNTRY_RISK_DESC      VARCHAR,
    CSTM_CNTRY_RISK_CODE VARCHAR,
    CSTM_CNTRY_RISK_DESC VARCHAR,
    LOAD_TS              TIMESTAMP_LTZ
)
COPY GRANTS                                                 -- keep consumer grants on replace
COMMENT = 'Loaded by task WPA_CSTM_ASSET_SCHEMA_CATG_TSK from view WPA_CSTM_ASSET_SCHEMA_CATG_VW (single MERGE insert/update/delete on SCHEMA_ID, CUST_SK, INSTR_ID, ISS_TYPE).';

-- changeset root:WPA_CSTM_ASSET_SCHEMA_CATG_TBL-TRUNCATE-VIEW_APPROACH_V8 stripComments:false
-- comment: one-time - rows loaded on the old key (no ISS_TYPE); next task run reloads fully
TRUNCATE TABLE IF EXISTS DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_TBL;

-- changeset root:NPF_CSTM_RULE_MSTR_CATG_STRM-VIEW_APPROACH_V8 stripComments:false
-- comment: requires CHANGE_TRACKING = TRUE on NPF_CSTM_RULE_MSTR
CREATE STREAM IF NOT EXISTS DEV_WPA_ASSET_DB.CORE.NPF_CSTM_RULE_MSTR_CATG_STRM
  ON TABLE DEV_WPA_ASSET_DB.CORE.NPF_CSTM_RULE_MSTR
  COMMENT = 'Triggers WPA_CSTM_ASSET_SCHEMA_CATG_RULE_TSK on rule master changes';

-- changeset root:NPF_CSTM_RULE_COND_CATG_STRM-VIEW_APPROACH_V8 stripComments:false
-- comment: requires CHANGE_TRACKING = TRUE on NPF_CSTM_RULE_COND
CREATE STREAM IF NOT EXISTS DEV_WPA_ASSET_DB.CORE.NPF_CSTM_RULE_COND_CATG_STRM
  ON TABLE DEV_WPA_ASSET_DB.CORE.NPF_CSTM_RULE_COND
  COMMENT = 'Triggers WPA_CSTM_ASSET_SCHEMA_CATG_RULE_TSK on rule condition changes';

-- changeset root:NPF_CSTM_SCHEMA_CATG_STRM-VIEW_APPROACH_V8 stripComments:false
-- comment: requires CHANGE_TRACKING = TRUE on NPF_CSTM_SCHEMA; custom-row changes -> immediate refresh
CREATE STREAM IF NOT EXISTS DEV_WPA_ASSET_DB.CORE.NPF_CSTM_SCHEMA_CATG_STRM
  ON TABLE DEV_WPA_ASSET_DB.CORE.NPF_CSTM_SCHEMA
  COMMENT = 'Triggers WPA_CSTM_ASSET_SCHEMA_CATG_RULE_TSK on custom schema row changes';

-- changeset root:NPF_CUST_CSTM_SCHEMA_CATG_STRM-VIEW_APPROACH_V8 stripComments:false
-- comment: requires CHANGE_TRACKING = TRUE on NPF_CUST_CSTM_SCHEMA; customer<->schema changes -> immediate refresh
CREATE STREAM IF NOT EXISTS DEV_WPA_ASSET_DB.CORE.NPF_CUST_CSTM_SCHEMA_CATG_STRM
  ON TABLE DEV_WPA_ASSET_DB.CORE.NPF_CUST_CSTM_SCHEMA
  COMMENT = 'Triggers WPA_CSTM_ASSET_SCHEMA_CATG_RULE_TSK on customer schema assignment changes';

-- changeset root:WPA_CSTM_ASSET_SCHEMA_CATG_LOAD_SP-VIEW_APPROACH_V8 stripComments:false splitStatements:false runOnChange:true
-- comment: V4 - consumes all 4 trigger streams (rule mstr/cond, custom schema, customer schema)
-- comment: V5 - single MERGE (view FULL OUTER JOIN target): insert / update / delete in one statement; no temp stage, no separate DELETE
-- comment: single MERGE load (insert / update / delete); consumes the trigger streams first
-- comment: V8 - MERGE carries CNTRY_RISK_CODE / _DESC + CSTM_CNTRY_RISK_CODE / _DESC + RULE_SK + CSTM_TYPE
CREATE OR REPLACE PROCEDURE DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_LOAD_SP()
  RETURNS VARCHAR
  LANGUAGE SQL
  COMMENT = 'Delta load (single MERGE: insert / update / delete) of WPA_CSTM_ASSET_SCHEMA_CATG_TBL from WPA_CSTM_ASSET_SCHEMA_CATG_VW'
  EXECUTE AS CALLER                                         -- must come after COMMENT
AS
$$
DECLARE
    v_ins NUMBER DEFAULT 0;
    v_upd NUMBER DEFAULT 0;
    v_del NUMBER DEFAULT 0;
BEGIN
    -- 0) consume rule streams: a stream offset only moves when DML READS it in a
    --    committed transaction. Target = session temp table, never gets rows.
    --    (CREATE is DDL -> must run before BEGIN TRANSACTION, DDL auto-commits)
    CREATE OR REPLACE TEMPORARY TABLE DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_STRM_SINK (rule_sk NUMBER);
    BEGIN TRANSACTION;
    INSERT INTO DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_STRM_SINK (rule_sk)
        SELECT rule_sk FROM DEV_WPA_ASSET_DB.CORE.NPF_CSTM_RULE_MSTR_CATG_STRM WHERE 1 = 0;
    INSERT INTO DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_STRM_SINK (rule_sk)
        SELECT rule_sk FROM DEV_WPA_ASSET_DB.CORE.NPF_CSTM_RULE_COND_CATG_STRM WHERE 1 = 0;
    INSERT INTO DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_STRM_SINK (rule_sk)
        SELECT schema_id FROM DEV_WPA_ASSET_DB.CORE.NPF_CSTM_SCHEMA_CATG_STRM WHERE 1 = 0;
    INSERT INTO DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_STRM_SINK (rule_sk)
        SELECT schema_id FROM DEV_WPA_ASSET_DB.CORE.NPF_CUST_CSTM_SCHEMA_CATG_STRM WHERE 1 = 0;
    COMMIT;

    -- a) one MERGE: view (evaluated ONCE, no temp stage) FULL OUTER JOIN target on the
    --    4 key columns -> every key appears once:
    --      in view + in target   -> UPDATE if any value changed (NULL-safe IS DISTINCT FROM)
    --      in view only          -> INSERT
    --      in target only        -> is_delete = TRUE -> DELETE (replaces the separate DELETE;
    --                               Snowflake MERGE has no WHEN NOT MATCHED BY SOURCE)
    --    Single statement = atomic; no explicit transaction needed.
    MERGE INTO DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_TBL t
    USING (
        SELECT
            IFF(v.schema_id IS NULL, x.schema_id, v.schema_id) AS schema_id,   -- key from view, or
            IFF(v.schema_id IS NULL, x.cust_sk,   v.cust_sk)   AS cust_sk,     -- from target when the
            IFF(v.schema_id IS NULL, x.instr_id,  v.instr_id)  AS instr_id,    -- row is to be deleted
            IFF(v.schema_id IS NULL, x.iss_type,  v.iss_type)  AS iss_type,    -- (IFF: ISS_TYPE may be NULL)
            v.schema_desc, v.rptg_type, v.cstm_type, v.rule_sk,
            v.supcatg_code, v.supcatg_desc, v.subcatg_code, v.subcatg_desc,
            v.cstm_supcatg_code, v.cstm_supcatg_desc, v.cstm_subcatg_code, v.cstm_subcatg_desc,
            v.cntry_risk_code, v.cntry_risk_desc, v.cstm_cntry_risk_code, v.cstm_cntry_risk_desc,
            (v.schema_id IS NULL)                               AS is_delete   -- no view row on all 4 keys
        FROM DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_VW v
        FULL OUTER JOIN DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_TBL x
          ON  x.schema_id = v.schema_id
          AND x.cust_sk   = v.cust_sk
          AND x.instr_id  = v.instr_id
          AND EQUAL_NULL(x.iss_type, v.iss_type)
    ) s
       ON  t.schema_id = s.schema_id
       AND t.cust_sk   = s.cust_sk
       AND t.instr_id  = s.instr_id
       AND EQUAL_NULL(t.iss_type, s.iss_type)                -- ISS_TYPE is part of the key
    WHEN MATCHED AND s.is_delete THEN DELETE
    WHEN MATCHED AND (   t.schema_desc          IS DISTINCT FROM s.schema_desc      -- NULL-safe change check
                      OR t.rptg_type            IS DISTINCT FROM s.rptg_type
                      OR t.cstm_type            IS DISTINCT FROM s.cstm_type
                      OR t.rule_sk              IS DISTINCT FROM s.rule_sk
                      OR t.supcatg_code         IS DISTINCT FROM s.supcatg_code
                      OR t.supcatg_desc         IS DISTINCT FROM s.supcatg_desc
                      OR t.subcatg_code         IS DISTINCT FROM s.subcatg_code
                      OR t.subcatg_desc         IS DISTINCT FROM s.subcatg_desc
                      OR t.cstm_supcatg_code    IS DISTINCT FROM s.cstm_supcatg_code
                      OR t.cstm_supcatg_desc    IS DISTINCT FROM s.cstm_supcatg_desc
                      OR t.cstm_subcatg_code    IS DISTINCT FROM s.cstm_subcatg_code
                      OR t.cstm_subcatg_desc    IS DISTINCT FROM s.cstm_subcatg_desc
                      OR t.cntry_risk_code      IS DISTINCT FROM s.cntry_risk_code
                      OR t.cntry_risk_desc      IS DISTINCT FROM s.cntry_risk_desc
                      OR t.cstm_cntry_risk_code IS DISTINCT FROM s.cstm_cntry_risk_code
                      OR t.cstm_cntry_risk_desc IS DISTINCT FROM s.cstm_cntry_risk_desc)
    THEN UPDATE SET
         schema_desc          = s.schema_desc,
         rptg_type            = s.rptg_type,
         cstm_type            = s.cstm_type,
         rule_sk              = s.rule_sk,
         supcatg_code         = s.supcatg_code,
         supcatg_desc         = s.supcatg_desc,
         subcatg_code         = s.subcatg_code,
         subcatg_desc         = s.subcatg_desc,
         cstm_supcatg_code    = s.cstm_supcatg_code,
         cstm_supcatg_desc    = s.cstm_supcatg_desc,
         cstm_subcatg_code    = s.cstm_subcatg_code,
         cstm_subcatg_desc    = s.cstm_subcatg_desc,
         cntry_risk_code      = s.cntry_risk_code,
         cntry_risk_desc      = s.cntry_risk_desc,
         cstm_cntry_risk_code = s.cstm_cntry_risk_code,
         cstm_cntry_risk_desc = s.cstm_cntry_risk_desc,
         load_ts              = CURRENT_TIMESTAMP()
    WHEN NOT MATCHED AND NOT s.is_delete THEN INSERT
        (schema_id, schema_desc, cust_sk, instr_id, rptg_type, iss_type, cstm_type, rule_sk,
         supcatg_code, supcatg_desc, subcatg_code, subcatg_desc,
         cstm_supcatg_code, cstm_supcatg_desc, cstm_subcatg_code, cstm_subcatg_desc,
         cntry_risk_code, cntry_risk_desc, cstm_cntry_risk_code, cstm_cntry_risk_desc, load_ts)
    VALUES
        (s.schema_id, s.schema_desc, s.cust_sk, s.instr_id, s.rptg_type, s.iss_type, s.cstm_type, s.rule_sk,
         s.supcatg_code, s.supcatg_desc, s.subcatg_code, s.subcatg_desc,
         s.cstm_supcatg_code, s.cstm_supcatg_desc, s.cstm_subcatg_code, s.cstm_subcatg_desc,
         s.cntry_risk_code, s.cntry_risk_desc, s.cstm_cntry_risk_code, s.cstm_cntry_risk_desc, CURRENT_TIMESTAMP());

    -- b) row counts from the MERGE result (one row: inserted / updated / deleted)
    LET v_qid VARCHAR := LAST_QUERY_ID();
    SELECT "number of rows inserted", "number of rows updated", "number of rows deleted"
      INTO :v_ins, :v_upd, :v_del
      FROM TABLE(RESULT_SCAN(:v_qid));

    RETURN 'inserted: ' || v_ins || ', updated: ' || v_upd || ', deleted: ' || v_del;
EXCEPTION
    WHEN OTHER THEN
        ROLLBACK;                                -- no-op unless step 0 left a transaction open
        RAISE;                                   -- task run shows FAILED with the error
END;
$$;

-- changeset root:WPA_CSTM_ASSET_SCHEMA_CATG_TSK-VIEW_APPROACH_V8 stripComments:false
-- comment: serverless, every 10 minutes (agreed latency) -> LOAD_SP; picks up position/transaction/asset changes
CREATE OR REPLACE TASK DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_TSK
  SCHEDULE = '10 MINUTES'
  USER_TASK_MANAGED_INITIAL_WAREHOUSE_SIZE = 'SMALL'
  TARGET_COMPLETION_INTERVAL = '10 MINUTES'                  -- Snowflake sizes compute to finish within this
  USER_TASK_TIMEOUT_MS = 21600000                           -- 6 hours
  SUSPEND_TASK_AFTER_NUM_FAILURES = 3
  COMMENT = 'Every 10 min: WPA_CSTM_ASSET_SCHEMA_CATG_LOAD_SP (view -> table delta load)'
AS
  CALL DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_LOAD_SP();

-- changeset root:WPA_CSTM_ASSET_SCHEMA_CATG_RULE_TSK-VIEW_APPROACH_V8 stripComments:false
-- comment: serverless, triggered when ANY config table changes (rule mstr/cond, custom schema, customer schema) -> LOAD_SP
CREATE OR REPLACE TASK DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_RULE_TSK
  USER_TASK_MANAGED_INITIAL_WAREHOUSE_SIZE = 'SMALL'
  TARGET_COMPLETION_INTERVAL = '10 MINUTES'                  -- Snowflake sizes compute to finish within this
  USER_TASK_TIMEOUT_MS = 21600000
  SUSPEND_TASK_AFTER_NUM_FAILURES = 3
  COMMENT = 'On config change (rules, custom schema, customer schema): WPA_CSTM_ASSET_SCHEMA_CATG_LOAD_SP (immediate refresh)'
  WHEN SYSTEM$STREAM_HAS_DATA('DEV_WPA_ASSET_DB.CORE.NPF_CSTM_RULE_MSTR_CATG_STRM')
    OR SYSTEM$STREAM_HAS_DATA('DEV_WPA_ASSET_DB.CORE.NPF_CSTM_RULE_COND_CATG_STRM')
    OR SYSTEM$STREAM_HAS_DATA('DEV_WPA_ASSET_DB.CORE.NPF_CSTM_SCHEMA_CATG_STRM')
    OR SYSTEM$STREAM_HAS_DATA('DEV_WPA_ASSET_DB.CORE.NPF_CUST_CSTM_SCHEMA_CATG_STRM')
AS
  CALL DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_LOAD_SP();

-- changeset root:WPA_CSTM_ASSET_SCHEMA_CATG_TSK-RESUME-VIEW_APPROACH_V8 stripComments:false
ALTER TASK DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_TSK RESUME;

-- changeset root:WPA_CSTM_ASSET_SCHEMA_CATG_RULE_TSK-RESUME-VIEW_APPROACH_V8 stripComments:false
ALTER TASK DEV_WPA_ASSET_DB.CORE.WPA_CSTM_ASSET_SCHEMA_CATG_RULE_TSK RESUME;
