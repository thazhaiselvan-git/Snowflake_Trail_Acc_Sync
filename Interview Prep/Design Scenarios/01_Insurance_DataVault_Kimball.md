# Scenario 1 – Insurance: Claims, Policies, Customers from 3 Systems (Regulatory Auditability)
**Expected design:** Data Vault 2.0 (integration layer) + Kimball star schemas (consumption layer)

## Clarify first (say these out loud)
- Which 3 systems? (e.g., Policy Admin = Guidewire, Claims = Duck Creek, CRM = Salesforce)
- Volumes, latency (daily vs intraday)? Regulators (IRDAI / Solvency II / IFRS 17)? How long must history be kept?
- Do the same customers exist in multiple systems with different IDs?

## Flow diagram
```
 SOURCES                 INGEST                 RAW (BRONZE)           RAW VAULT (SILVER)                 BUSINESS VAULT        MARTS (GOLD)               CONSUME
┌──────────────┐                                                   ┌───────────────────────────┐
│ Policy Admin │─┐                                                 │ HUB_CUSTOMER  HUB_POLICY  │
│ (Oracle)     │ │      ┌──────────────┐     ┌────────────────┐    │ HUB_CLAIM                 │     ┌────────────────┐    ┌────────────────────┐   ┌─────────────┐
└──────────────┘ ├─CDC─►│ Fivetran /   │────►│ RAW_POLICY     │───►│                           │────►│ PIT tables     │───►│ FACT_CLAIM         │──►│ Power BI    │
┌──────────────┐ │      │ GoldenGate / │     │ RAW_CLAIM      │    │ LNK_POLICY_CUSTOMER       │     │ Bridge tables  │    │ FACT_PREMIUM       │   │ Regulatory  │
│ Claims (SQL  │─┤      │ Openflow     │     │ RAW_CRM        │    │ LNK_CLAIM_POLICY          │     │ Business rules │    │ DIM_CUSTOMER (SCD2)│   │ reports     │
│ Server)      │ │      └──────────────┘     │ (append-only,  │    │                           │     │ (loss ratio,   │    │ DIM_POLICY  (SCD2) │   │ Actuarial   │
└──────────────┘ │      ┌──────────────┐     │  load_dts,     │    │ SAT_CUSTOMER_<src>        │     │  reserves)     │    │ DIM_DATE, DIM_AGENT│   │ (Snowpark)  │
┌──────────────┐ │      │ Snowpipe     │────►│  record_source)│    │ SAT_POLICY_<src>          │     └────────────────┘    └────────────────────┘   └─────────────┘
│ CRM (SaaS)   │─┘      │ (files)      │     └────────────────┘    │ SAT_CLAIM_<src>           │
└──────────────┘        └──────────────┘                           │ SAL_CUSTOMER (same-as     │
                                                                   │  link: matches IDs)       │
                                                                   └───────────────────────────┘
                     ORCHESTRATION: dbt (automate_dv / datavault4dbt) + Airflow / Tasks    ·    CI/CD: Git + dbt tests
 GOVERNANCE ───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
 RBAC per layer · tag-based masking on PII (name, phone, PAN/SSN) · Access History for audit · Time Travel 90 days · Horizon lineage
```

## Data Vault model (draw this)
```
          ┌──────────────┐        ┌──────────────────────┐        ┌──────────────┐
          │ HUB_CUSTOMER │◄───────│ LNK_POLICY_CUSTOMER  │───────►│  HUB_POLICY  │
          │ customer_hk  │        │ link_hk, cust_hk,    │        │  policy_hk   │
          │ customer_bk  │        │ policy_hk, load_dts  │        │  policy_no   │
          └──────┬───────┘        └──────────────────────┘        └──────┬───────┘
                 │                                                       │
     ┌───────────┴───────────┐                               ┌───────────┴──────────┐
     │ SAT_CUSTOMER_CRM      │                               │ SAT_POLICY_DETAILS   │
     │ SAT_CUSTOMER_POLICYSYS│                               │ (premium, status,    │
     │ (hash_diff, load_dts, │                               │  start/end, hash_diff)│
     │  record_source)       │                               └──────────────────────┘
     └───────────────────────┘                                           ▲
                                     ┌───────────────────┐               │
                                     │ LNK_CLAIM_POLICY  │───────────────┘
                                     └─────────┬─────────┘
                                               ▼
                                        ┌──────────────┐     ┌────────────────────┐
                                        │  HUB_CLAIM   │────►│ SAT_CLAIM_STATUS   │
                                        └──────────────┘     │ (status history)   │
                                                             └────────────────────┘
```

## Why this design (talking points)
| Requirement | Design answer |
| --- | --- |
| Regulatory auditability | Data Vault is insert-only: every change is kept with `load_dts` and `record_source`. Nothing is overwritten, so you can show "what we knew, when". |
| 3 systems with different IDs | Hubs on business keys; a **same-as link** maps CRM ID ↔ policy system ID into a golden customer. |
| Source systems change often | Adding a source = new satellites, with no rework of existing tables. |
| Parallel, scalable loads | Hash keys (MD5 of business key) remove lookups, so hubs, links and satellites load in parallel. |
| Business-friendly reporting | Kimball stars on top: `FACT_CLAIM` (claim transactions), `FACT_PREMIUM`, SCD2 dimensions. |
| Fast queries over the vault | PIT (point-in-time) and bridge tables in the business vault. |

## Snowflake specifics to mention
- Hash keys: `MD5(UPPER(TRIM(policy_no)))`; `hash_diff` on the satellite attributes to detect changes.
- Streams + Tasks or dbt incremental models to load the vault; Dynamic Tables for PIT tables.
- Time Travel (up to 90 days) + Fail-safe; long-term regulatory history lives in the satellites themselves.
- Masking policies on PII, row access by line of business/region; Access History to prove who saw what.

## Closing (always say this)
> **How I'd validate it:** reconcile source → raw → vault counts per load, plus policy/claim amounts vs source; dbt tests on hub uniqueness, link integrity and satellite hash_diff; performance baseline on regulatory reports; resource monitors and warehouse cost per layer.
> **Phase 2:** IFRS 17 calculation marts, near-real-time claims (Snowpipe Streaming), fraud-scoring features for data science, Cortex Analyst for claims analysts.
