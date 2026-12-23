# Scenario 2 – E-commerce: Clickstream Sessionization + Orders + Returns
**Expected design:** transaction facts, factless facts, SCD2 product dimension, sessionization logic

## Clarify first
- Clickstream volume (events/day)? Source (Kafka, Segment, GA4 export)?
- Session definition (30-min inactivity)? Do anonymous users get stitched to logged-in customers?
- Returns: partial returns per line? Latency needed for dashboards?

## Flow diagram
```
 SOURCES                    INGEST                    RAW (BRONZE)             CURATED (SILVER)                     GOLD (STAR SCHEMA)               CONSUME
┌───────────────────┐   ┌────────────────────┐    ┌──────────────────┐   ┌──────────────────────────────┐   ┌──────────────────────────────┐  ┌─────────────────┐
│ Web/App events    │──►│ Kafka → Snowpipe   │───►│ RAW_EVENTS       │──►│ STG_EVENTS (flattened JSON,  │──►│ FACT_PAGE_VIEW / FACT_EVENT  │─►│ Funnel &        │
│ (JSON, Kafka)     │   │ Streaming          │    │ (VARIANT)        │   │  bot filter, dedupe)         │   │ FACT_SESSION (1 row/session) │  │ conversion      │
└───────────────────┘   └────────────────────┘    └──────────────────┘   │ SESSIONIZED_EVENTS           │   │                              │  │ dashboards      │
┌───────────────────┐   ┌────────────────────┐    ┌──────────────────┐   │  (session_id via LAG +       │   │ FACT_ORDER_LINE (transaction)│  │ (Power BI)      │
│ Orders DB (MySQL/ │──►│ CDC (Fivetran /    │───►│ RAW_ORDERS       │──►│   30-min gap rule)           │   │ FACT_RETURN_LINE(transaction)│  ├─────────────────┤
│ Postgres)         │   │ Openflow)          │    │ RAW_ORDER_LINES  │   │ ORDERS, ORDER_LINES          │   │ FACT_PRODUCT_VIEW_NO_SALE    │  │ Recommendations │
└───────────────────┘   └────────────────────┘    │ RAW_RETURNS      │   │ RETURNS                      │   │  (factless: views w/o buy)   │  │ (Snowpark ML)   │
┌───────────────────┐   ┌────────────────────┐    └──────────────────┘   │ IDENTITY_MAP                 │   │ FACT_PROMO_COVERAGE(factless)│  ├─────────────────┤
│ Product catalog   │──►│ Snowpipe (files)   │───►│ RAW_PRODUCTS     │──►│  (anonymous_id → customer_id)│   │                              │  │ Marketing       │
│ (PIM, daily file) │   └────────────────────┘    └──────────────────┘   └──────────────────────────────┘   │ DIM_PRODUCT (SCD2: price,    │  │ attribution     │
└───────────────────┘                                                                                      │  category changes)           │  └─────────────────┘
                     Dynamic Tables (TARGET_LAG 15 min) for events → sessions    ·    dbt for orders/returns │ DIM_CUSTOMER, DIM_DATE,      │
                                                                                                           │ DIM_CHANNEL, DIM_DEVICE      │
                                                                                                           └──────────────────────────────┘
```

## Star schema (draw this)
```
                        DIM_DATE        DIM_CHANNEL
                            │                │
   DIM_CUSTOMER ──── FACT_ORDER_LINE ──── DIM_PRODUCT (SCD2) ──── FACT_RETURN_LINE ──── DIM_RETURN_REASON
        │           (grain: 1 order line)        │                (grain: 1 returned line,
        │                                        │                 links to original order_line_id)
        │                                        │
   FACT_SESSION ─────────────────────── FACT_PRODUCT_VIEW_NO_SALE  (factless)
 (grain: 1 session: duration,            (grain: customer × product × date viewed, no purchase)
  pages, converted_flag)
```

## Sessionization logic (key SQL to mention)
```sql
WITH e AS (
  SELECT user_key, event_ts,
         IFF(DATEDIFF('minute', LAG(event_ts) OVER (PARTITION BY user_key ORDER BY event_ts), event_ts) > 30
             OR LAG(event_ts) OVER (PARTITION BY user_key ORDER BY event_ts) IS NULL, 1, 0) AS new_session
  FROM stg_events)
SELECT *, user_key || '-' || SUM(new_session) OVER (PARTITION BY user_key ORDER BY event_ts) AS session_id
FROM e;
```

## Why this design (talking points)
| Requirement | Design answer |
| --- | --- |
| Orders and returns | **Transaction facts** at line grain; return fact references the original order line, so net sales = sales − returns. |
| "Products viewed but not bought", promo coverage | **Factless facts**: rows record that an event/coverage happened, with no measures. Answer questions with `COUNT`/`NOT EXISTS`. |
| Product price/category changes | **SCD2 DIM_PRODUCT**: sales are reported with the price/category valid at the time of the order. |
| Huge clickstream | Snowpipe Streaming → VARIANT raw → Dynamic Tables; cluster events by `event_date`; keep raw events 90 days, aggregates forever. |
| Anonymous → logged-in | Identity map table stitches `anonymous_id` to `customer_id` after login. |

## Closing (always say this)
> **How I'd validate it:** reconcile order and return totals vs the source OMS daily; event counts vs Kafka offsets; DQ checks (duplicate events, bot traffic %, sessions with zero events); performance baseline for funnel dashboards; cost monitoring on the streaming + Dynamic Table warehouses.
> **Phase 2:** real-time personalisation features, multi-touch attribution model, Cortex AI sentiment on product reviews and return reasons.
