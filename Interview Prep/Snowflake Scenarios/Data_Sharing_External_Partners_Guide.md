# Snowflake Data Sharing with External Partners – Complete Guide
### Secure Data Sharing · Listings & Auto-Fulfilment · Secure Views · Row Access per Consumer · Reader Accounts · Clean Rooms

> **Interview one-liner:** *"Snowflake shares data **without copying it**. The consumer gets a read-only, live pointer to the provider's storage and queries it with their own compute. Same region: a direct share. Cross-region or cross-cloud: a listing with auto-fulfilment. I expose only secure views, filter rows per consumer with `CURRENT_ACCOUNT()` and a mapping table, use reader accounts for partners without Snowflake, and use a clean room when neither side may see the other's raw data."*

---

## 1. Why sharing in Snowflake is different (zero-copy)

```
        PROVIDER ACCOUNT                               CONSUMER ACCOUNT
 ┌────────────────────────────┐                ┌────────────────────────────┐
 │ DB SALES                   │   SHARE        │ DB SALES_FROM_VENDOR       │
 │  ├─ private.orders (table) │ ─────────────► │  (read-only, created FROM  │
 │  └─ public.v_orders (secure│  metadata only │   SHARE)                   │
 │       view)                │                │  queried with CONSUMER's   │
 └──────────┬─────────────────┘                │  warehouse                 │
            │                                  └──────────┬─────────────────┘
            └────────────── same micro-partitions ────────┘  (no data copied)
```
- **No copy, no ETL, no files:** the consumer reads the provider's micro-partitions directly.
- **Always live:** updates from the provider are visible immediately.
- **Storage** is paid by the provider (stored once). **Compute** is paid by the consumer, using their warehouse (except reader accounts, see section 6).
- **Read-only** for consumers: they can't modify shared objects.
- The provider can revoke access instantly (`ALTER SHARE ... REMOVE ACCOUNTS`).

**Replaces:** SFTP file drops, APIs, nightly extracts, and duplicate copies that go stale.

---

## 2. Choosing the sharing mechanism (decision tree)

```
Is the partner on Snowflake?
 ├─ NO ──► Reader account (provider pays compute)
 │         or ask them to get an account / use a listing
 │         or clean room (if privacy-preserving joins are needed)
 │
 └─ YES ─► Same region & cloud as provider?
           ├─ YES ──► Direct share  (CREATE SHARE ... ADD ACCOUNTS)
           │          or private listing (adds metadata, usage metrics, terms)
           └─ NO ───► Listing with Cross-Cloud Auto-Fulfilment
                      (Snowflake replicates to the consumer region automatically)

Do both parties need to combine sensitive data without exposing raw rows?
 └─ YES ──► Data Clean Room
Is it data for many / unknown consumers, possibly monetised?
 └─ YES ──► Public Snowflake Marketplace listing (free / paid / personalised)
Within your own organisation?
 └─ YES ──► Internal Marketplace / organisation listing
```

| Option | Who | Region | Copies? | Who pays compute | Best for |
| --- | --- | --- | --- | --- | --- |
| Direct share | Specific Snowflake accounts | Same region | None | Consumer | Known partners, simple |
| Private listing | Specific accounts | Any (auto-fulfilment) | Replica per remote region, managed by Snowflake | Consumer | Partners across regions/clouds, with usage analytics |
| Public Marketplace listing | Anyone | Any | Managed | Consumer | Data products, monetisation |
| Internal Marketplace / org listing | Accounts in your org | Any | Managed | Consumer | Enterprise data mesh |
| Reader account | Partner **without** Snowflake | Provider's region | None | **Provider** | Small partners, no Snowflake contract |
| Data Clean Room | Two or more parties | Any | None (governed joins) | Per setup | Overlap/attribution analysis without raw data exposure |

---

## 3. Direct Secure Data Sharing (same region)

### 3.1 Recommended layout: private vs public schema
```
SALES_DB
 ├─ PRIVATE   (never shared)  : base tables, mapping/entitlement table
 └─ PUBLIC    (shared)        : secure views only
```

### 3.2 End-to-end example
```sql
USE ROLE ACCOUNTADMIN;   -- or a role with CREATE SHARE + ownership/USAGE WITH GRANT OPTION

-- 1. Base data (private)
CREATE DATABASE IF NOT EXISTS sales_db;
CREATE SCHEMA IF NOT EXISTS sales_db.private;
CREATE SCHEMA IF NOT EXISTS sales_db.public;

CREATE OR REPLACE TABLE sales_db.private.shipments (
  shipment_id STRING, client_id STRING, ship_date DATE, origin STRING,
  destination STRING, weight_kg NUMBER(10,2), cost NUMBER(12,2), internal_margin NUMBER(12,2)
);

-- 2. Secure view – exposes only what partners should see (no internal_margin)
CREATE OR REPLACE SECURE VIEW sales_db.public.v_shipments AS
SELECT shipment_id, client_id, ship_date, origin, destination, weight_kg, cost
FROM sales_db.private.shipments;

-- 3. Create share and grant objects
CREATE SHARE shp_partner_share COMMENT = 'Shipment data for logistics partners';
GRANT USAGE  ON DATABASE sales_db               TO SHARE shp_partner_share;
GRANT USAGE  ON SCHEMA   sales_db.public        TO SHARE shp_partner_share;
GRANT SELECT ON VIEW     sales_db.public.v_shipments TO SHARE shp_partner_share;

-- 4. Add consumer accounts (same region)
ALTER SHARE shp_partner_share ADD ACCOUNTS = myorg.partner_a, myorg.partner_b;
-- (use <org_name>.<account_name>, or the account locator)

-- 5. Inspect
SHOW SHARES;
DESC SHARE shp_partner_share;
SHOW GRANTS TO SHARE shp_partner_share;
```

### 3.3 Consumer side
```sql
-- Consumer account
SHOW SHARES;                                   -- see INBOUND shares
CREATE DATABASE shipments_from_vendor FROM SHARE provider_org.provider_acct.shp_partner_share;
GRANT IMPORTED PRIVILEGES ON DATABASE shipments_from_vendor TO ROLE analyst;
SELECT * FROM shipments_from_vendor.public.v_shipments;
```

### 3.4 Views that reference another database
If the secure view reads tables in a **different database** you own, grant `REFERENCE_USAGE` on that database to the share first:
```sql
SELECT * FROM TABLE(GET_OBJECT_REFERENCES(DATABASE => 'SALES_DB', SCHEMA => 'PUBLIC', NAME => 'V_SHIPMENTS'));
GRANT REFERENCE_USAGE ON DATABASE ref_db TO SHARE shp_partner_share;
GRANT SELECT ON VIEW sales_db.public.v_shipments TO SHARE shp_partner_share;
```

### 3.5 What can be shared
Tables, dynamic tables, external tables, Iceberg tables, secure views, secure materialized views, secure UDFs, plus (via listings) Native Apps, Cortex Search services, semantic views and models, depending on feature availability. Check the docs for the current list.

---

## 4. Share secure views, not base tables

**What the docs say:** Snowflake **strongly recommends** sharing secure views and/or secure UDFs instead of directly sharing tables. New shares accept only secure objects by default (`SECURE_OBJECTS_ONLY = TRUE`). Sharing tables directly is still possible, but secure views are the governed pattern.

### Why secure views?
| Reason | Explanation |
| --- | --- |
| **Hide columns** | Expose only partner-relevant columns (drop margins, internal IDs, PII). |
| **Filter rows** | Per-consumer filters (`CURRENT_ACCOUNT()`), date ranges, status. |
| **Hide logic** | Consumers can't see the view definition (`GET_DDL`/`SHOW VIEWS` hide the SQL). |
| **Prevent data inference** | Secure views disable optimizations that could leak filtered rows (e.g., via error messages, or predicate push-down tricks with UDFs). |
| **Decouple** | Rename or restructure base tables without breaking consumers; the view is a stable **data contract**. |
| **Version** | `v1`, `v2` views let consumers migrate on their own schedule. |

**Trade-off:** secure views can be slightly slower, because some optimizations are disabled. Mitigate with **clustering keys on the base table** (the docs recommend this for multi-TB shared tables) and by keeping the views simple.

```sql
-- Convert an existing view
ALTER VIEW sales_db.public.v_shipments SET SECURE;
-- Check
SHOW VIEWS LIKE 'V_SHIPMENTS' IN SCHEMA sales_db.public;  -- is_secure = true
```

---

## 5. Row-level filtering per consumer account – `CURRENT_ACCOUNT()`

### 5.1 The problem
One table, many partners (Walmart, Target, Costco). Each must see **only their own rows**, and you don't want one table, view or share per partner.

### 5.2 The key idea
When the consumer queries shared data, the query runs in the **consumer's account**:
- `CURRENT_ACCOUNT()` returns the **consumer's account locator**, so it identifies who is querying.
- Provider roles don't exist in the consumer account, so `CURRENT_ROLE()`-based logic doesn't work for consumers.
- So: **mapping table (account → allowed keys) + filter on `CURRENT_ACCOUNT()`**.

### 5.3 Option A – Secure view with mapping table (documented pattern)
```sql
-- Mapping table (private schema, NOT shared)
CREATE OR REPLACE TABLE sales_db.private.share_entitlements (
  consumer_account STRING,     -- account locator returned by CURRENT_ACCOUNT() in consumer
  client_id        STRING
);
INSERT INTO sales_db.private.share_entitlements VALUES
  ('AB12345','WALMART'), ('CD67890','TARGET'), ('EF11223','COSTCO');

CREATE OR REPLACE SECURE VIEW sales_db.public.v_shipments AS
SELECT s.shipment_id, s.client_id, s.ship_date, s.origin, s.destination, s.weight_kg, s.cost
FROM sales_db.private.shipments s
JOIN sales_db.private.share_entitlements e
  ON  e.client_id        = s.client_id
  AND e.consumer_account = CURRENT_ACCOUNT();
```

### 5.4 Option B – Row access policy on the base table (centralised governance)
```sql
CREATE OR REPLACE ROW ACCESS POLICY sales_db.private.rap_by_consumer
AS (p_client_id STRING) RETURNS BOOLEAN ->
     IS_ROLE_IN_SESSION('SALES_ADMIN')                 -- provider's internal users see all
  OR EXISTS (SELECT 1
             FROM sales_db.private.share_entitlements e
             WHERE e.consumer_account = CURRENT_ACCOUNT()
               AND e.client_id        = p_client_id);

ALTER TABLE sales_db.private.shipments
  ADD ROW ACCESS POLICY sales_db.private.rap_by_consumer ON (client_id);
-- Now every secure view / share / internal query on this table is filtered automatically.
```

| | Secure view filter | Row access policy |
| --- | --- | --- |
| Where the rule lives | In each view | Once, on the table |
| Reuse | Repeat in every view | Applies to all views and queries |
| Governance | Decentralised | Central; separate policy admin role |
| Best for | Simple, one shared view | Many views/shares, enterprise governance |

**Best practice:** a row access policy on the base table **plus** a secure view on top (column selection + data contract).

### 5.5 Test as a consumer before you share
```sql
-- Simulate what consumer account AB12345 will see (provider side)
ALTER SESSION SET SIMULATED_DATA_SHARING_CONSUMER = 'AB12345';
SELECT * FROM sales_db.public.v_shipments;      -- only WALMART rows
ALTER SESSION UNSET SIMULATED_DATA_SHARING_CONSUMER;
```

### 5.6 Onboarding / offboarding a partner
```sql
-- Onboard: one row + add account
INSERT INTO sales_db.private.share_entitlements VALUES ('GH44556','KROGER');
ALTER SHARE shp_partner_share ADD ACCOUNTS = GH44556;

-- Offboard: instant
ALTER SHARE shp_partner_share REMOVE ACCOUNTS = GH44556;
DELETE FROM sales_db.private.share_entitlements WHERE consumer_account = 'GH44556';
```

### 5.7 Gotchas
- `CURRENT_ACCOUNT()` returns the **locator**; store locators in the mapping table, and use a consistent identifier scheme. With cross-region listings, the consumer locator differs per region, so map each one explicitly.
- Never share the mapping table.
- Combine with **masking policies** for column-level protection (e.g., mask `email` unless the consumer is entitled).

---

## 6. Partners without Snowflake – Reader Accounts

A **reader account** is a Snowflake account **created, owned and paid for by the provider**, used only to consume the provider's shares.

```sql
USE ROLE ACCOUNTADMIN;
CREATE MANAGED ACCOUNT partner_x_reader
  ADMIN_NAME = 'partner_x_admin',
  ADMIN_PASSWORD = '<strong-password>',
  TYPE = READER;

SHOW MANAGED ACCOUNTS;           -- get the reader account locator / URL
ALTER SHARE shp_partner_share ADD ACCOUNTS = <reader_account_locator>;
```

Then **inside the reader account** (logged in as its admin), the provider or partner sets up:
```sql
CREATE WAREHOUSE reader_wh WAREHOUSE_SIZE = XSMALL AUTO_SUSPEND = 60 AUTO_RESUME = TRUE;
CREATE RESOURCE MONITOR reader_rm WITH CREDIT_QUOTA = 20
  TRIGGERS ON 90 PERCENT DO SUSPEND ON 100 PERCENT DO SUSPEND_IMMEDIATE;
ALTER WAREHOUSE reader_wh SET RESOURCE_MONITOR = reader_rm;
CREATE DATABASE vendor_data FROM SHARE <provider_acct>.shp_partner_share;
CREATE USER partner_analyst PASSWORD='...' DEFAULT_ROLE = PUBLIC;
GRANT IMPORTED PRIVILEGES ON DATABASE vendor_data TO ROLE PUBLIC;
```

**Key facts (from the docs):**
- The **provider pays all compute** in the reader account, and warehouses can consume unlimited credits, so **always set a resource monitor**.
- A reader account can **only consume data from the provider that created it**.
- It's read-focused: it **can't upload or modify data**, refresh dynamic tables, set data metric functions, or unload via storage integrations.
- No Snowflake contract is needed for the partner.

**When to use:** small partners, short-term access, or when you want to control their experience and cost. **When not to:** large partners with heavy usage (cost goes to you), or partners who need to load their own data. Encourage them to get their own Snowflake account instead.

---

## 7. Cross-region / cross-cloud – Listings with Auto-Fulfilment

Direct shares work only within the **same region**. For partners in another region or cloud (e.g., you're on AWS Mumbai and the partner is on Azure US-East):

### 7.1 Old way vs new way
- **Old:** manually replicate the database to an account in the partner's region, then share from there (you manage replication, accounts and costs).
- **New:** **Listing + Cross-Cloud Auto-Fulfilment.** You attach the share to a listing, and Snowflake **automatically replicates** the data product to consumer regions as needed.

### 7.2 How it works
```
Provider (AWS ap-south-1)
   SHARE ──► LISTING (private: target accounts, or public on Marketplace)
                 │ auto-fulfilment enabled, refresh schedule (e.g. every 1 hour)
                 ▼
   Snowflake-managed replication ──► consumer region (Azure eastus2) ──► Consumer "Get" listing
```
```sql
-- Simplified: create a private listing for specific accounts with auto-fulfilment
CREATE EXTERNAL LISTING partner_shipments_listing
SHARE shp_partner_share AS
$$
title: "Partner Shipments"
description: "Daily shipment data for logistics partners"
listing_terms:
  type: "OFFLINE"
targets:
  accounts: ["PARTNERORG.PARTNERACCT"]
auto_fulfillment:
  refresh_type: "SUB_DATABASE"
  refresh_schedule: "60 MINUTE"
$$
PUBLISH = TRUE;
-- (Manifest fields vary by version; check the docs before using. Requires CREATE LISTING,
--  and MANAGE LISTING AUTO FULFILLMENT for cross-region fulfilment.)
```

### 7.3 Things to know
- **Not available on trial accounts.** Auto-fulfilment and listings need a full account.
- Data is **replicated** to remote regions: there's a cost to the provider (replication compute + storage in the remote region) and a **refresh lag** (according to the refresh schedule). It's "zero-copy" within a region only.
- Listings add **metadata, usage analytics** (`SNOWFLAKE.DATA_SHARING_USAGE` views), terms of use, sample queries, and optional **monetisation** (paid listings).
- The same row-filtering logic (`CURRENT_ACCOUNT()` mapping) still applies, but consumer locators are per region.

---

## 8. Data Clean Rooms – privacy-preserving collaboration

**Problem:** a retailer and a brand want to know their **customer overlap** or **campaign attribution**, but neither may see the other's raw customer data (privacy laws, contracts).

**Snowflake Data Clean Rooms** (a Snowflake-provided Native App with UI + APIs) let parties:
- Join datasets on hashed/matched identifiers (email hash, customer ID) **without exposing rows**.
- Run only **pre-approved query templates** (e.g., overlap counts, audience size, attribution).
- Enforce **minimum aggregation thresholds** (e.g., no result for groups under 50 people).
- Optionally apply **differential privacy**.
- Keep everyone's data in their own account, where nothing is copied out.

```
 Retailer account (customers)           Brand account (campaign exposures)
          │   policies: join only on hashed_email, aggregate ≥ 50
          └──────────────► CLEAN ROOM ◄──────────┘
                     approved template: "overlap by region"
                     output: region | overlap_count  (aggregates only)
```

**Underlying Snowflake building blocks** (useful to mention):
- **Aggregation policies:** force queries to return only aggregated groups of at least N rows.
- **Projection policies:** allow a column to be used in joins/filters but **not selected** (e.g., `hashed_email`).
- **Row access + masking policies, secure UDFs**, and Native App packaging.

```sql
-- Example building blocks
CREATE AGGREGATION POLICY ap_min_50 AS () RETURNS AGGREGATION_CONSTRAINT ->
  AGGREGATION_CONSTRAINT(MIN_GROUP_SIZE => 50);
ALTER TABLE customers SET AGGREGATION POLICY ap_min_50;

CREATE PROJECTION POLICY pp_no_select AS () RETURNS PROJECTION_CONSTRAINT ->
  PROJECTION_CONSTRAINT(ALLOW => FALSE);
ALTER TABLE customers MODIFY COLUMN hashed_email SET PROJECTION POLICY pp_no_select;
```

**When to use:** advertising/media measurement, retail media networks, healthcare/pharma research, banking fraud consortiums, and any "join but don't reveal" use case.

---

## 9. Security & governance checklist for external sharing
1. **Private/public schema split.** Share only the public schema of secure views.
2. **Least privilege:** share specific views, not whole databases.
3. **Row filtering** by `CURRENT_ACCOUNT()` mapping (secure view or row access policy).
4. **Column protection:** exclude columns in views, plus masking policies for PII.
5. **Tag-based classification** of PII before anything is shared.
6. **Test with `SIMULATED_DATA_SHARING_CONSUMER`** before adding accounts.
7. **Dedicated role** for share administration (`CREATE SHARE` granted to a share-admin role, not everyday use of ACCOUNTADMIN).
8. **Contract and versioning:** stable view names, versioned schemas (`v1`, `v2`), and deprecation notices.
9. **Monitor usage:** `SNOWFLAKE.DATA_SHARING_USAGE` (listing telemetry) and `ACCOUNT_USAGE` views.
10. **Reader accounts:** always add resource monitors.
11. **Revoke quickly:** `ALTER SHARE ... REMOVE ACCOUNTS`.
12. **Performance:** cluster large base tables; keep secure views simple.

---

## 10. Interview Q&A – follow-up questions

**Q1. Does data sharing copy data?**
No. Within a region, the consumer reads the provider's storage directly: zero-copy and live. Cross-region via auto-fulfilment, Snowflake replicates to the remote region (managed, with a refresh lag and some cost).

**Q2. Who pays what?**
The provider pays storage. The consumer pays compute (their warehouse). For a reader account, the provider pays compute too. For auto-fulfilment, the provider pays replication.

**Q3. Can a consumer modify shared data, or reshare it?**
No modifications: shared databases are read-only. Resharing is possible only if the provider allows it (for listings). Consumers can create their own tables and views on top, in their own databases.

**Q4. Why share secure views instead of tables?**
Column/row restriction, hidden logic, protection against data inference, and a stable data contract. Snowflake strongly recommends it, and new shares accept only secure objects by default.

**Q5. How do you give 50 partners different rows from one table?**
One share, one secure view (or a row access policy on the table) filtered by `CURRENT_ACCOUNT()` through a private mapping table. Onboarding = insert a mapping row + `ADD ACCOUNTS`.

**Q6. How do you test the per-consumer filter?**
`ALTER SESSION SET SIMULATED_DATA_SHARING_CONSUMER = '<account>'`, then query the view.

**Q7. Partner is on Azure, you're on AWS. How do you share?**
A private listing with Cross-Cloud Auto-Fulfilment. Snowflake replicates and refreshes on a schedule. The alternative is manual database replication to your own account in that region, then a direct share.

**Q8. Partner doesn't have Snowflake?**
A reader account (provider-managed and provider-paid, read-only, with a resource monitor). For heavy use, recommend they get their own account. If they need files, the fallback is unloading to their cloud storage, but that's a copy.

**Q9. Two companies want overlap analysis without seeing each other's customers?**
Snowflake Data Clean Rooms: approved templates, joins on hashed IDs, aggregation thresholds, projection policies, and optionally differential privacy.

**Q10. Share vs replication vs listing – difference?**
A share gives same-region, live, zero-copy access to specific accounts. Replication copies databases to your own accounts (for DR or other regions). A listing packages a share with metadata, terms, analytics, optional monetisation and auto-fulfilment, privately or on the Marketplace.

**Q11. Can you share data from an imported (shared-to-you) database?**
Only if the original provider permits resharing. Then wrap it in a secure view in a database you own and share that.

**Q12. Shared view is slow for the consumer. Why, and what do you do?**
Secure views disable some optimizations. Cluster the base table on common filter columns (e.g., date, client_id), simplify the view, consider secure materialized views or Dynamic Tables for heavy aggregates, and check the consumer's warehouse size.

**Q13. What happens if you drop or rename the underlying table?**
The consumer's queries break. That's why you expose versioned secure views as a contract, and change the base tables behind them.

**Q14. Can you share Iceberg tables or data in S3?**
Yes. Iceberg tables (Snowflake-managed or catalog-linked) can be shared like native tables, so the data stays in open format in your storage. External tables can also be shared. Check the current docs for limitations.

**Q15. How would you design a data-as-a-product offering for a client?**
Curated gold layer → secure views as the contract → row access by `CURRENT_ACCOUNT()` → private listings for named partners (auto-fulfilment for other regions) or public Marketplace listings for monetisation → usage telemetry → SLAs on freshness (Dynamic Tables / Tasks) → versioning and a deprecation policy.

---

## 11. 60-second answer
> "Snowflake sharing is zero-copy: the consumer gets a live, read-only reference to my storage and uses their own compute. For partners in the same region I use a **direct share**; for other regions or clouds, a **listing with cross-cloud auto-fulfilment**, where Snowflake replicates for me. I never expose base tables. I share **secure views** from a public schema, which hide columns and logic and act as a data contract. For row-level separation I keep a private **mapping table of consumer account to allowed keys**, enforced through a **row access policy using `CURRENT_ACCOUNT()`**, and I test it with `SIMULATED_DATA_SHARING_CONSUMER`. Partners without Snowflake get a **reader account**, which I pay for, so I cap it with a resource monitor. When two parties need to join sensitive data without seeing each other's rows, I use a **Data Clean Room** with aggregation and projection policies."
