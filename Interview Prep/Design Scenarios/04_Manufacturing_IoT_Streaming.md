# Scenario 4 – Manufacturing IoT: 1 Billion Sensor Rows/Day, Needed within 5 Minutes
**Expected design:** Snowpipe Streaming, clustering by device/date, Dynamic Tables, aggregates, alerts

## Clarify first
- 1B rows/day ≈ **11.6K rows/sec average**; what is the peak? Row size? How many devices and plants?
- "Within 5 minutes": dashboards, alerts, or both? Is sub-second detection needed (edge/stream processing)?
- Retention: raw for how long? Aggregates forever?

## Flow diagram
```
 EDGE / SOURCES            STREAMING                 RAW (BRONZE)                      CURATED (SILVER)                  GOLD (AGGREGATES)                 CONSUME
┌──────────────────┐   ┌────────────────────┐   ┌──────────────────────────┐   ┌──────────────────────────────┐   ┌──────────────────────────────┐  ┌─────────────────────┐
│ PLC / sensors    │   │ MQTT → Kafka /     │   │ RAW_SENSOR_READINGS      │   │ DT_SENSOR_CLEAN              │   │ DT_SENSOR_1MIN_AGG           │  │ Plant ops dashboard │
│ (temp, vibration,│──►│ Azure Event Hubs / │──►│ (device_id, ts, metric,  │──►│ (Dynamic Table, lag 1 min:   │──►│ (avg/min/max per device/min, │─►│ (Streamlit/Power BI │
│  pressure)       │   │ Kinesis            │   │  value, plant_id)        │   │  dedupe, unit conversion,    │   │  lag 2 min)                  │  │  refresh 1 min)     │
└──────────────────┘   └─────────┬──────────┘   │                          │   │  join DIM_DEVICE)            │   │ DT_SENSOR_HOURLY_AGG         │  ├─────────────────────┤
┌──────────────────┐             │              │ Snowpipe Streaming       │   └──────────────────────────────┘   │ DT_DEVICE_HEALTH (OEE,       │  │ ALERTS: Snowflake   │
│ Edge gateway     │             └─────────────►│ (Kafka connector,        │                                      │  anomalies via z-score /     │─►│ Alert / Task →      │
│ (pre-aggregation,│                            │  seconds latency,        │                                      │  Cortex ANOMALY_DETECTION)   │  │ email/Teams/webhook │
│  buffering)      │                            │  exactly-once offsets)   │                                      └──────────────────────────────┘  ├─────────────────────┤
└──────────────────┘                            │ CLUSTER BY               │                                                                        │ Predictive          │
┌──────────────────┐                            │  (event_date, device_id) │                                                                        │ maintenance ML      │
│ MES / ERP (asset │──► Openflow / Fivetran ───►│ DIM_DEVICE, DIM_PLANT    │                                                                        │ (Snowpark ML)       │
│  master, shifts) │                            └──────────────────────────┘                                                                        └─────────────────────┘

 TIMELINE TO MEET 5 MIN:   sensor ──(≤10 s)──► raw ──(≤1 min)──► clean DT ──(≤2 min)──► 1-min agg DT ──(≤1 min)──► dashboard / alert   ≈ 3–4 min end-to-end
 LIFECYCLE:  raw 30–90 days in Snowflake (then unload / Iceberg on cheap storage)  ·  aggregates kept for years
```

## Physical design (key points)
```
 RAW_SENSOR_READINGS (≈365B rows/year)
 ├─ Ingest: Snowpipe Streaming (no files, lowest cost and latency at this volume)
 ├─ Clustering: CLUSTER BY (event_date, device_id)   ← most queries filter by date + device/plant
 │     (TO_DATE(ts), not raw ts: a high-cardinality key is costly to maintain)
 ├─ Search Optimization on device_id for point lookups ("show device X last 24h")
 └─ Narrow table (device_id, ts, metric, value), not wide JSON → better compression
```
```sql
CREATE DYNAMIC TABLE dt_sensor_1min_agg
  TARGET_LAG = '2 minutes'
  WAREHOUSE  = wh_iot_transform
AS
SELECT device_id, plant_id, metric,
       DATE_TRUNC('minute', ts) AS minute_ts,
       AVG(value) AS avg_val, MIN(value) AS min_val, MAX(value) AS max_val, COUNT(*) AS readings
FROM dt_sensor_clean
GROUP BY ALL;      -- incremental refresh: only new data is processed
```

## Why this design (talking points)
| Requirement | Design answer |
| --- | --- |
| 1B rows/day, continuous | **Snowpipe Streaming** via Kafka connector: row-level, seconds latency, cheaper than micro-files with Snowpipe. |
| ≤ 5 minutes to insight | Chain of **Dynamic Tables** with small target lags (1–2 min) and incremental refresh; dashboards read small aggregates. |
| Fast queries on billions of rows | **Clustering** by (date, device); pre-aggregated 1-min/hourly tables; Search Optimization for lookups. |
| Alerts | Snowflake Alerts / serverless Tasks on the 1-min aggregate (thresholds, z-score, or Cortex anomaly detection). |
| Sub-second safety alarms | Handle at the **edge / stream processor** (Flink, Kafka Streams); Snowflake is near-real-time, not hard real-time. Say this honestly. |
| Cost | Separate warehouses for ingest-transform vs BI; only 1-min/hourly aggregates hit dashboards; raw retention policy; monitor DT refresh credits. |

## Closing (always say this)
> **How I'd validate it:** reconcile Kafka offsets/message counts vs rows landed per device per hour; DQ checks (late or out-of-order events, duplicates, devices silent > N minutes, out-of-range values); **latency SLA monitoring** (sensor ts → aggregate ts, p95 < 5 min); performance baseline on dashboards; cost monitoring for streaming, DT refresh and clustering credits.
> **Phase 2:** predictive-maintenance models (Snowpark ML), digital-twin data products shared with OEM partners, Iceberg tables for cheap long-term raw history, Cortex Agent for plant engineers.
