# Tiger Analytics – Snowflake Architect (Round 2)
## Scenario-Based Questions: Data Architecture & Data Modelling

> How to answer any scenario: **Clarify → Assumptions → Design (draw it) → Trade-offs → Risks/Governance → How you'd validate.**
> Always ask about: data volume, latency SLA, number of sources, consumers, compliance (PII/GDPR/HIPAA), budget, cloud provider, existing tools/skills.

---

## PART A – DATA ARCHITECTURE SCENARIOS

### A1. Design an end-to-end data platform on Snowflake for a retail client
**Scenario:** SAP (ERP), Salesforce (CRM), POS files on S3 (~200 GB/day), web clickstream (Kafka). Business wants daily sales dashboards plus near-real-time inventory (≤15 min).

**Clarifying questions:** Peak volumes? History to migrate? BI tool? PII present? Multi-region? Team skill set (SQL vs Python)?

**Answer (structure):**
```
Sources            Ingestion                   Snowflake layers                      Consumption
SAP  ──► Fivetran/ADF/Openflow ─┐
SFDC ──► Fivetran / connector  ─┼─► RAW (as-is, VARIANT, append-only)
POS S3 ─► Snowpipe auto-ingest ─┤        │ Streams + Tasks / Dynamic Tables / dbt
Kafka ──► Snowpipe Streaming ───┘        ▼
                                    CURATED (cleansed, conformed, SCD2, Data Vault/3NF)
                                         ▼
                                    CONSUMPTION (star schemas / data marts / aggregates)
                                         ▼
                              Power BI/Tableau · Secure Shares · Cortex Analyst · APIs
```
- **Ingestion choice:** batch files → Snowpipe (serverless, event-driven, no warehouse needed); Kafka → Snowpipe Streaming (row-level, low latency, cheapest for streaming); SaaS → managed connectors (don't build what you can buy).
- **Transformations:** dbt for SQL batch models (tests, lineage, CI/CD); Dynamic Tables for the 15-min inventory pipeline (declarative `TARGET_LAG = '10 minutes'`); Streams + Tasks where procedural control is needed.
- **Environments:** separate databases per layer per env (`RAW_DEV`, `CURATED_PROD`…), or separate accounts for PROD if strict isolation is needed.
- **Compute isolation:** `WH_INGEST`, `WH_TRANSFORM`, `WH_BI` (multi-cluster), `WH_DS`. Prevents workload contention, enables per-team cost chargeback.
- **Governance:** RBAC (access roles + functional roles), tag-based masking on PII, row access policies by region, object tagging for cost.
- **Ops:** resource monitors, alerting on task failures, DMFs for data quality, Git + CI/CD.

**Trade-offs to mention:** Dynamic Tables are simpler but give less control than Streams + Tasks; Snowpipe has per-file overhead, so tiny files cost more (aim for 100–250 MB compressed).

---

### A2. Migrate an on-prem Teradata/Oracle warehouse (50 TB, 3,000 ETL jobs) to Snowflake
**Answer – phased approach:**
1. **Assess:** inventory objects, jobs, dependencies, usage (kill unused ~20–30%), classify by complexity. Tools: SnowConvert for code conversion.
2. **Design:** target architecture, naming standards, RBAC, environments, data modelling decisions (lift-and-shift vs re-model).
3. **Migrate history:** export to Parquet → cloud storage → `COPY INTO` (large warehouse, parallel files). Validate row counts, checksums, aggregates.
4. **Migrate code:** convert BTEQ/PLSQL to Snowflake SQL / dbt / Snowpark procs; replace indexes with clustering where needed; drop indexes/stats logic.
5. **Parallel run:** both systems run for 2–4 cycles; automated reconciliation (counts, sums, hash of key columns).
6. **Cutover:** wave-wise by subject area, with a rollback plan; repoint BI.
7. **Optimize & decommission.**

**Key point:** "Lift-and-shift first, then optimize" reduces risk; re-modelling everything at once is the most common reason migrations fail. But don't carry over anti-patterns (e.g., Teradata-style index tuning or excessive temp tables).

**Follow-up – how do you validate 50 TB?** Row counts per table/partition, `SUM`/`MIN`/`MAX` on numeric columns, `HASH_AGG(*)` comparison per date slice, sample-based column-level diffs.

---

### A3. Client wants real-time fraud alerts and daily reporting from the same data. Lambda or Kappa?
- **Lambda:** separate batch and speed layers, which means two code paths and the risk of inconsistency.
- **Kappa:** a single stream path, with reprocessing done by replaying the stream.
- **On Snowflake:** Snowpipe Streaming → raw table → Dynamic Tables (low lag) for fraud features, and the same tables feed daily marts. This is close to Kappa with one code base.
- **Honest trade-off:** if alerts need sub-second latency, score in the streaming layer (Kafka/Flink) and land the results in Snowflake. Snowflake is near-real-time (seconds to minutes), not a CEP engine.

---

### A4. Data Lake vs Data Warehouse vs Lakehouse – client already has S3 data lake with Spark. Where does Snowflake fit?
- Option 1: Ingest into native Snowflake tables (best performance, full features).
- Option 2: **Apache Iceberg tables** – data stays in the client's S3 in an open format, and Snowflake (as the catalog or via an external catalog such as Glue/Polaris) and Spark both read and write it. Avoids lock-in and duplicate copies.
- Option 3: External tables, for read-only, infrequent queries (slowest).
- **Recommendation:** Iceberg for shared/open data; native tables for heavily-queried gold marts. Justify by query frequency, performance need, and interoperability.

---

### A5. Multi-tenant SaaS: one platform serving 100 customers' data. How do you isolate?
| Model | Isolation | Cost/Ops | When |
| --- | --- | --- | --- |
| Account per tenant | Strongest | High ops | Regulated, large tenants |
| Database/schema per tenant | Good | Medium | Tens–hundreds of tenants |
| Shared tables + `TENANT_ID` + Row Access Policy | Logical | Lowest | Many small tenants |

- Row Access Policy using a mapping table (`role/user → tenant_id`), and cluster on `TENANT_ID`.
- Deliver data to tenants with **Secure Data Sharing** / reader accounts, with no copies.

---

### A6. Data sharing with external partners without copying data
- Secure Data Sharing (same region), or **listings with auto-fulfilment** (cross-region/cloud).
- Share **secure views** only, never base tables; apply row access policies per consumer account (`CURRENT_ACCOUNT()`).
- Partners without Snowflake → reader accounts (the provider pays compute) or a clean room for privacy-preserving joins.

---

### A7. Design a metadata-driven, reusable ingestion framework (the JD mentions reusable frameworks)
```
CONFIG.INGESTION_CONTROL (source_name, stage, file_pattern, file_format,
                          target_table, load_type [FULL/INCR], merge_keys,
                          is_active, schedule)
        │
        ▼
Generic Snowpark/SQL proc SP_INGEST(source_name)
   1. read config  2. COPY INTO raw  3. schema-drift check
   4. DQ checks (nulls, dupes, row count)  5. MERGE into curated using merge_keys
   6. write AUDIT.LOAD_LOG (rows, status, duration, error)
        │
        ▼
Task DAG / Airflow triggers per source; alerts on failure
```
**Benefits:** onboarding a new source becomes one config row instead of new code; standard logging and quality checks; easy to review.
**Extras:** `INFER_SCHEMA` + `ENABLE_SCHEMA_EVOLUTION` for drift; `COPY` `ON_ERROR` handling plus an error table; idempotency through load history.

---

### A8. Choosing an orchestration tool
| Need | Choice |
| --- | --- |
| Everything inside Snowflake, simple DAGs | Tasks / Task Graphs, Dynamic Tables |
| Cross-system dependencies (APIs, Spark, S3, Snowflake) | Airflow (MWAA / Astronomer) |
| Azure shop, low-code | ADF |
| dbt-centric | dbt Cloud jobs or Airflow + Cosmos |

Answer with: "It depends on the dependencies outside Snowflake, the team's skills, and the existing enterprise standard." Avoid adding a new tool if the client already has one.

---

### A9. Define the data consumption/distribution pattern for downstream systems
- BI → consumption layer star schemas on a dedicated multi-cluster warehouse.
- Data science → curated layer + Snowpark; feature store tables.
- Apps/APIs → Hybrid tables or Snowflake Postgres for low-latency point lookups, or a cache.
- Other teams/partners → shares/listings.
- Reverse ETL → Hightouch/Census, or tasks that unload to stage.
- GenAI → semantic views + Cortex Analyst; Cortex Search on documents.

---

### A10. Disaster recovery / business continuity design
- Database and account replication to a secondary region; **failover groups** (Business Critical edition) covering databases, roles, warehouses and integrations.
- Client Redirect (connection URL) for transparent failover.
- Define RPO/RTO with the client, then set the replication schedule (e.g., every 10 min → RPO ≈ 10 min).
- Time Travel (up to 90 days on Enterprise) for logical errors; Fail-safe (7 days, Snowflake support only) as the last resort.

---

## PART B – DATA MODELLING SCENARIOS

### B1. Model a sales data mart – walk me through dimensional modelling
**Kimball 4 steps:**
1. **Business process:** retail sales.
2. **Grain:** one row per order line per product (state the grain first, always).
3. **Dimensions:** Date, Customer, Product, Store, Promotion, Channel.
4. **Facts:** quantity, gross_amount, discount, net_amount, cost (additive).

```
                DIM_DATE
                   │
DIM_CUSTOMER ── FACT_SALES ── DIM_PRODUCT
                   │    \
             DIM_STORE  DIM_PROMOTION
```
- Surrogate keys on dimensions (sequence/hash), natural keys kept as attributes.
- Store the "unknown" member (`-1`) for late or missing dimensions.
- Star schema rather than snowflaked dimensions: fewer joins, simpler BI, and storage is cheap in Snowflake.

---

### B2. Customer address changes and history must be reported "as it was at the time of sale" – which SCD?
- **SCD Type 2** on DIM_CUSTOMER: `customer_sk, customer_id, address, ..., eff_start_ts, eff_end_ts, is_current, hash_diff`.
- The fact table stores the `customer_sk` that was current at transaction time, so history is preserved automatically.

**Implementation in Snowflake (Streams + MERGE pattern):**
```sql
-- 1. Expire changed rows
MERGE INTO dim_customer d
USING (
  SELECT s.*, MD5(CONCAT_WS('|', s.name, s.address, s.city)) AS hash_diff
  FROM stg_customer s
) s
ON d.customer_id = s.customer_id AND d.is_current
WHEN MATCHED AND d.hash_diff <> s.hash_diff THEN
  UPDATE SET d.is_current = FALSE, d.eff_end_ts = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN
  INSERT (customer_id, name, address, city, hash_diff, eff_start_ts, eff_end_ts, is_current)
  VALUES (s.customer_id, s.name, s.address, s.city, s.hash_diff, CURRENT_TIMESTAMP(), '9999-12-31', TRUE);

-- 2. Insert new versions for rows just expired
INSERT INTO dim_customer (customer_id, name, address, city, hash_diff, eff_start_ts, eff_end_ts, is_current)
SELECT s.customer_id, s.name, s.address, s.city, MD5(CONCAT_WS('|', s.name, s.address, s.city)),
       CURRENT_TIMESTAMP(), '9999-12-31', TRUE
FROM stg_customer s
JOIN dim_customer d
  ON d.customer_id = s.customer_id
 AND d.is_current = FALSE
 AND d.eff_end_ts >= DATEADD(minute, -5, CURRENT_TIMESTAMP())
WHERE NOT EXISTS (SELECT 1 FROM dim_customer c
                  WHERE c.customer_id = s.customer_id AND c.is_current);
```
- Alternatives: dbt `snapshot` (simplest in practice), or a single MERGE using the "union of NULL merge key" trick.
- Other SCD types to mention: **Type 1** overwrites (corrections); **Type 3** keeps a previous-value column (limited history); **Type 4** uses a mini/history table for rapidly changing attributes; **Type 6** = 1+2+3 hybrid.

**Follow-up – the dimension changes very frequently (e.g., customer credit score daily)?** Pull it into a **mini-dimension** (banded score) or keep it as a fact; otherwise SCD2 explodes in size.

---

### B3. Kimball vs Inmon vs Data Vault – which would you choose for a bank with 40 source systems and frequent source changes?
| | Kimball | Inmon (3NF EDW) | Data Vault 2.0 |
| --- | --- | --- | --- |
| Focus | Business-friendly marts | Enterprise integrated model | Auditable, scalable integration |
| Change tolerance | Low–medium | Low | **High** (add satellites, no rework) |
| Auditability | Medium | Medium | **Full history, load_dts, record_source** |
| Query ease | **Easy** | Medium | Hard (needs marts on top) |

**Recommendation for the bank:** **Data Vault in the curated/integration layer** (auditability, regulatory lineage, parallel loads with hash keys, absorbs source changes) **+ Kimball star schemas on top** for consumption. This "hybrid" answer is what architects are expected to give.

**Data Vault components:**
- **Hub:** unique business keys (`hub_customer: customer_hk, customer_id, load_dts, record_source`).
- **Link:** relationships (`link_customer_account`).
- **Satellite:** descriptive, history-tracked attributes (`sat_customer_details` with `hash_diff`).
- PIT and Bridge tables to speed up queries; business vault for derived rules.

---

### B4. Order lifecycle: ordered → packed → shipped → delivered. Business wants time between stages. Which fact type?
- **Accumulating snapshot fact:** one row per order, with multiple date keys (`order_date_key, pack_date_key, ship_date_key, deliver_date_key`) and lag measures, **updated** as milestones happen.
- Compare with the other two fact types:
  - **Transaction fact:** one row per event, immutable.
  - **Periodic snapshot:** one row per entity per period, e.g. daily inventory balance or month-end account balance.
- In Snowflake, implement with MERGE on order_id. Frequent updates rewrite micro-partitions, so batch the updates (e.g., hourly), not row-by-row.

---

### B5. Measures that can't be summed – account balance, inventory level, ratios
- **Semi-additive:** balances add up across accounts but not across time. Use the last value in the period, or the average.
- **Non-additive:** ratios and percentages. Store the numerator and denominator, and compute the ratio in the semantic layer.
- Mention defining these in a **semantic view** so Cortex Analyst / BI tools aggregate correctly.

---

### B6. A product belongs to multiple categories / a patient has multiple diagnoses (many-to-many)
- **Bridge table** (`bridge_product_category` with `weighting_factor`) between the fact and the dimension, so allocations don't double-count.
- Or flatten into an ARRAY column for filtering when allocation isn't needed.

---

### B7. Dimensions with hierarchies – org chart / employee-manager (ragged, variable depth)
- Parent-child table + **recursive CTE** or `CONNECT BY` to flatten:
```sql
SELECT emp_id, mgr_id, SYS_CONNECT_BY_PATH(emp_name, ' > ') AS path, LEVEL
FROM employees
START WITH mgr_id IS NULL
CONNECT BY PRIOR emp_id = mgr_id;
```
- For BI, materialize a flattened hierarchy (level1..levelN) or a closure table (ancestor, descendant, depth).

---

### B8. Late-arriving facts and early-arriving facts (dimension not yet loaded)
- **Fact arrives before its dimension:** insert an **inferred member** into the dimension (natural key only, `is_inferred = TRUE`), use its surrogate key, and update the attributes when the real record arrives (as Type 1 for that row).
- **Late-arriving fact (old transaction date):** look up the SCD2 version valid at the *transaction date* (`txn_date BETWEEN eff_start AND eff_end`), not the current row.
- Reprocess the affected partitions only (incremental model with a lookback window).

---

### B9. JSON from APIs with changing structure – how do you model semi-structured data?
- Land raw as `VARIANT` (schema-on-read, no breakage when fields are added).
- Curated layer: `LATERAL FLATTEN` arrays into child tables, cast to typed columns.
```sql
SELECT r.v:order_id::STRING      AS order_id,
       i.value:sku::STRING       AS sku,
       i.value:qty::NUMBER       AS qty
FROM raw_orders r,
     LATERAL FLATTEN(input => r.v:items) i;
```
- Keep frequently filtered paths as real columns (Snowflake auto-columnarizes common VARIANT paths, but explicit columns are clearer for pruning and governance).
- Schema evolution for Parquet/Avro/CSV files: `ENABLE_SCHEMA_EVOLUTION = TRUE`.

---

### B10. Surrogate keys in Snowflake: sequence vs hash keys?
| | Sequence / IDENTITY | Hash key (MD5/SHA of business key) |
| --- | --- | --- |
| Size/join speed | Small integer, fast | 32-char string, larger |
| Parallel loads | Need lookup to dimension | **Deterministic, no lookup**, parallel-friendly |
| Cross-system consistency | No | Yes (same key everywhere) |

- Data Vault → hash keys. Kimball marts → sequences, or hash keys if loads are distributed.
- Note: sequences in Snowflake are unique, but **gap-free ordering isn't guaranteed**.

---

### B11. Snowflake doesn't enforce PK/FK – then why define them, and how do you ensure integrity?
- Declare them anyway: documentation, BI tools and ERDs use them, and the optimizer can use `RELY` constraints for join elimination.
- Enforce in the pipeline: dedupe with `QUALIFY ROW_NUMBER() ... = 1`, dbt `unique`/`not_null`/`relationships` tests, DMFs (`DUPLICATE_COUNT`, `NULL_COUNT`), and MERGE (not INSERT) for idempotency.

---

### B12. Physical design: how does your model affect Snowflake performance?
- **Micro-partitions & pruning:** load data in natural date order; filter on columns with good locality.
- **Clustering keys** only on large tables (multi-TB) with selective filter patterns (e.g., `event_date, tenant_id`); check with `SYSTEM$CLUSTERING_INFORMATION`. Avoid high-cardinality keys like a timestamp; use `TO_DATE(ts)`.
- **Search Optimization** for point lookups or `LIKE` on high-cardinality columns.
- **Materialized views / Dynamic Tables** for expensive repeated aggregates.
- Wide denormalized tables are fine (columnar storage), but avoid huge VARIANT blobs in hot queries.
- **Transient tables** for staging (no Fail-safe means lower storage cost); permanent for curated and gold.

---

### B13. Design a semantic layer for self-service and GenAI (Cortex Analyst)
- Build **semantic views** on top of the gold star schema: logical tables, relationships, dimensions, facts, metrics (e.g., `net_revenue = SUM(net_amount)`), synonyms, and verified queries.
- One semantic view per business domain (sales, finance), not one giant model.
- Benefit: consistent metric definitions across BI, Cortex Analyst and Agents, with governance inherited from RBAC and masking.

---

### B14. Data modelling for an ML / data-science use case
- A feature table at entity grain (e.g., one row per customer per day) built from facts. Make it point-in-time correct to avoid leakage: features as of the prediction date.
- Snowflake Feature Store (Snowpark ML) or Dynamic Tables to keep features fresh.

---

### B15. Two source systems have different customer IDs for the same person (master data)
- Build a **customer master / golden record**: matching rules (exact on email/phone, fuzzy on name+address via `JAROWINKLER_SIMILARITY` / `EDITDISTANCE`, or Cortex AI for entity resolution), survivorship rules (most recent, most trusted source), and a crosswalk table `source_system, source_id → master_customer_id`.
- In Data Vault, use a **Same-As Link**.

---

## PART C – GOVERNANCE & SECURITY IN THE ARCHITECTURE (often asked inside design questions)

### C1. Design RBAC for 3 business units × DEV/QA/PROD
```
ACCOUNTADMIN
  └─ SYSADMIN
       ├─ FR_SALES_ENGINEER  ──► AR_SALES_RAW_RW, AR_SALES_CURATED_RW (DEV)
       ├─ FR_SALES_ANALYST   ──► AR_SALES_GOLD_RO (PROD)
       └─ FR_FIN_ANALYST     ──► AR_FIN_GOLD_RO
SECURITYADMIN / USERADMIN manage roles & users
```
- **Access roles** (database roles) hold object privileges; **functional roles** map to job functions and inherit access roles; users get functional roles only (granted via SCIM from Azure AD/Okta).
- Managed access schemas + future grants; no object ownership by individual users; service users for pipelines with key-pair auth.

### C2. PII must be hidden from analysts but visible to the compliance team
- Classify (`SYSTEM$CLASSIFY` / auto-classification) → tag columns `PII=EMAIL` → **tag-based masking policy** (`CASE WHEN IS_ROLE_IN_SESSION('COMPLIANCE') THEN val ELSE '***' END`).
- Row access policy for regional restrictions.
- Projection policies to prevent selecting certain columns at all; aggregation policies for privacy.

---

## PART D – RAPID-FIRE "WHY / WHAT IF" FOLLOW-UPS (practise one-liners)

| Question | Crisp answer |
| --- | --- |
| Why star over snowflake schema in Snowflake? | Fewer joins, simpler BI, storage is cheap, columnar compression handles redundancy. |
| Why separate RAW layer? | Replayability, audit, decouples ingestion from business logic changes. |
| When NOT to use Dynamic Tables? | Need procedural logic, external calls, or non-deterministic functions; need exact scheduling control. |
| How to make pipelines idempotent? | MERGE on keys, load-history tracking, dedupe with QUALIFY, deterministic hash keys. |
| One big table (OBT) vs star? | OBT fits a single dashboard well; star is reusable and governed. Often build OBT views on top of the star. |
| Normalize or denormalize in Snowflake? | Normalize/Vault for integration, denormalize for consumption. |
| How do you handle deletes from source? | CDC delete flags / soft deletes (`is_deleted`), or full-snapshot compare for sources without CDC. |
| How do you handle schema drift? | VARIANT landing, schema evolution, contract tests in CI, alerts. |
| How do you document the model? | dbt docs + ERD (PK/FK declared), object comments, Horizon catalog, semantic views. |
| How do you test a data model? | dbt tests (unique, not_null, relationships, accepted_values), reconciliation to source, DMFs in prod. |

---

## PART E – PRACTISE THESE OUT LOUD (15 min each, draw the diagram)
1. Insurance client: claims, policies and customers from 3 systems, with regulatory auditability → expect **Data Vault + Kimball**.
2. E-commerce: clickstream sessionization + orders + returns → expect **transaction facts, factless facts, SCD2 product**.
3. Healthcare: patients/diagnoses many-to-many, with HIPAA → expect **bridge tables, masking, row access**.
4. Manufacturing IoT: 1 billion sensor rows/day, needed within 5 min → expect **Snowpipe Streaming, clustering by device/date, Dynamic Tables, aggregates**.
5. A finance team wants an AI chatbot over its revenue data → expect **gold star schema → semantic view → Cortex Analyst / Agent, with RBAC**.

**Closing tip:** End every design answer with: *"How I'd validate it: reconciliation, data quality checks, performance baseline, and cost monitoring. And what I'd revisit in phase 2."* That is what separates an architect from an engineer.
