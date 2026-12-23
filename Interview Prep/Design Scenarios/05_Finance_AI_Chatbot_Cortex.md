# Scenario 5 – Finance Team Wants an AI Chatbot over Revenue Data
**Expected design:** gold star schema → semantic view → Cortex Analyst / Cortex Agent, with RBAC (plus Cortex Search for documents)

## Clarify first
- Questions they'll ask? ("Revenue by region last quarter vs budget", "Why did APAC margin drop?")
- Data: ERP GL, billing, CRM bookings, budget/forecast files? Also documents (policies, board packs)?
- Who uses it: CFO office, regional controllers (should they see only their region)?
- Where: Snowflake Intelligence, Teams/Slack, or a custom Streamlit app?

## Flow diagram
```
 SOURCES                 PIPELINE                    GOLD STAR SCHEMA                    SEMANTIC LAYER                       AI LAYER                         USERS
┌────────────────┐                              ┌──────────────────────────┐   ┌───────────────────────────────┐   ┌──────────────────────────────┐   ┌──────────────────┐
│ ERP / GL (SAP) │─┐                            │ FACT_REVENUE             │   │ SEMANTIC VIEW: finance_sv     │   │ CORTEX ANALYST               │   │ "Revenue by      │
└────────────────┘ │    ┌──────────────────┐    │ (invoice line grain)     │   │  tables: fact_revenue,        │   │ (text → SQL, uses semantic   │◄──│  region Q3 vs    │
┌────────────────┐ ├───►│ Fivetran /       │───►│ FACT_BUDGET (month ×     │──►│   fact_budget, dims           │──►│  view; verified queries)     │   │  budget?"        │
│ Billing (Zuora)│─┤    │ Openflow → RAW → │    │  cost center × account)  │   │  relationships (keys)         │   └──────────────┬───────────────┘   └──────────────────┘
└────────────────┘ │    │ dbt (tested,     │    │ DIM_DATE (fiscal cal.)   │   │  dimensions: region, product, │                  │                            ▲
┌────────────────┐ │    │ documented)      │    │ DIM_CUSTOMER  DIM_PRODUCT│   │   fiscal_quarter              │   ┌──────────────▼───────────────┐                │
│ CRM (bookings) │─┤    └──────────────────┘    │ DIM_REGION   DIM_ACCOUNT │   │  metrics: net_revenue =       │   │ CORTEX AGENT                 │   answer + chart
└────────────────┘ │                            └──────────────────────────┘   │   SUM(net_amount), gross_     │   │  (orchestrates tools:        │   + SQL shown   │
┌────────────────┐ │                                                           │   margin_pct, variance_vs_budget│  │   Analyst for numbers,       │────────────────┘
│ Budget files   │─┘                                                           │  synonyms: "sales"="revenue"  │   │   Search for documents,      │
│ (Excel → stage)│                                                             │  verified queries (VQR)       │   │   custom tools/UDFs)         │
└────────────────┘                                                             └───────────────────────────────┘   └──────────────▲───────────────┘
┌────────────────┐    ┌──────────────────┐    ┌──────────────────────────┐                                                        │
│ PDFs: policies,│───►│ Stage + AI_PARSE_│───►│ CORTEX SEARCH SERVICE    │────────────────────────────────────────────────────────┘
│ board packs    │    │ DOCUMENT, chunk  │    │ (hybrid vector + keyword)│      "What is our revenue recognition policy for SaaS?"
└────────────────┘    └──────────────────┘    └──────────────────────────┘

 FRONT END: Snowflake Intelligence  /  Streamlit in Snowflake  /  Teams-Slack bot via Agent REST API
 GOVERNANCE ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
 RBAC: role FINANCE_ANALYST gets USAGE on agent + semantic view + SELECT on gold · ROW ACCESS by region for controllers
 Masking on customer PII · CORTEX_USER database role · AI cost monitoring (CORTEX_*_USAGE_HISTORY) · feedback logging
```

## Request flow (draw this as a sequence)
```
 User question
     │
     ▼
 Cortex Agent ──(plan)──► Is it about numbers?  ──YES──► Cortex Analyst ──► uses semantic view ──► generates SQL
     │                                                                                                  │
     │                       Is it about documents/policy? ──YES──► Cortex Search ──► relevant chunks    │
     │                                                                                                  ▼
     │                                                            SQL runs AS THE USER'S ROLE (RBAC, row access, masking apply)
     ▼                                                                                                  │
 Answer composed (numbers + citations + chart) ◄──────────────────────────────────────────────────────────┘
```

## Semantic view (key snippet to mention)
```sql
CREATE OR REPLACE SEMANTIC VIEW finance.gold.finance_sv
  TABLES (
    rev    AS finance.gold.fact_revenue PRIMARY KEY (revenue_line_id),
    dt     AS finance.gold.dim_date     PRIMARY KEY (date_key),
    reg    AS finance.gold.dim_region   PRIMARY KEY (region_key)
  )
  RELATIONSHIPS (
    rev (date_key)   REFERENCES dt,
    rev (region_key) REFERENCES reg
  )
  DIMENSIONS (
    dt.fiscal_quarter AS fiscal_quarter,
    reg.region_name   AS region_name WITH SYNONYMS = ('geo', 'territory')
  )
  METRICS (
    rev.net_revenue AS SUM(rev.net_amount) WITH SYNONYMS = ('sales', 'revenue'),
    rev.gross_margin_pct AS DIV0(SUM(rev.net_amount - rev.cost_amount), SUM(rev.net_amount))
  )
  COMMENT = 'Finance revenue model for Cortex Analyst';
```

## Why this design (talking points)
| Requirement | Design answer |
| --- | --- |
| Accurate numbers (no hallucination) | LLM doesn't "know" numbers; **Cortex Analyst generates SQL** over a governed **semantic view**, and the result comes from the warehouse. Show the SQL for transparency. |
| Consistent definitions | Metrics (net revenue, margin, variance) defined once in the semantic view; **verified queries** for top questions. |
| Clean, simple data | **Gold star schema**: conformed dimensions, fiscal calendar, one fact grain. Messy raw data gives bad AI answers. |
| Documents + numbers in one chat | **Cortex Agent** orchestrates Analyst (structured) + **Cortex Search** (unstructured). |
| Security | Agent queries run with the **user's role**: RBAC, row access (regional controllers see their region) and masking all apply automatically. Data never leaves Snowflake. |
| Trust & adoption | Feedback loop (thumbs up/down), monitor failed questions, add synonyms/verified queries; evaluation set of 50 benchmark questions. |
| Cost | Monitor Cortex usage views; cache common answers via verified queries; right-size the warehouse. |

## Closing (always say this)
> **How I'd validate it:** reconcile gold revenue vs the ERP general ledger (must tie to the penny); **AI accuracy testing**: a benchmark set of ~50 finance questions with expected answers, tracked accuracy % before go-live; RBAC tests (controller A can't see region B); performance baseline (answer latency); cost monitoring for Cortex credits and warehouse usage.
> **Phase 2:** forecasting with Cortex ML functions, variance commentary generated with AI_COMPLETE, write-back for planning, expand the agent to procurement and AP data domains.
