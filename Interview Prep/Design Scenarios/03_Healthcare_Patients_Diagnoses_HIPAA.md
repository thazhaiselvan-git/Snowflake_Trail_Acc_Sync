# Scenario 3 – Healthcare: Patients ↔ Diagnoses (Many-to-Many) with HIPAA
**Expected design:** bridge tables, masking policies, row access policies, secure PHI handling

## Clarify first
- Sources: EHR (Epic/Cerner via HL7/FHIR), claims, lab systems? Volume?
- Who consumes: clinicians, analysts, researchers (de-identified only?)
- HIPAA: BAA with Snowflake, Business Critical edition, Tri-Secret Secure, PrivateLink needed?

## Flow diagram
```
 SOURCES                  INGEST                       RAW (PHI ZONE)              CURATED                               GOLD                              CONSUME
┌───────────────────┐  ┌──────────────────────┐   ┌───────────────────────┐   ┌───────────────────────────┐   ┌─────────────────────────────────┐  ┌──────────────────┐
│ EHR (FHIR JSON /  │─►│ Openflow / Snowpipe  │──►│ RAW_FHIR_PATIENT      │──►│ PATIENT (MPI: master      │──►│ DIM_PATIENT (SCD2)              │─►│ Clinicians:      │
│ HL7)              │  │ (PrivateLink, TLS,   │   │ RAW_FHIR_ENCOUNTER    │   │  patient index)           │   │ DIM_DIAGNOSIS (ICD-10)          │  │ full PHI, own    │
└───────────────────┘  │  encrypted S3)       │   │ RAW_FHIR_CONDITION    │   │ ENCOUNTER                 │   │ DIM_PROVIDER, DIM_FACILITY      │  │ facility only    │
┌───────────────────┐  └──────────────────────┘   │ (VARIANT)             │   │ DIAGNOSIS                 │   │ BRIDGE_ENCOUNTER_DIAGNOSIS      │  ├──────────────────┤
│ Claims (837/835)  │─►│ Snowpipe             │──►│ RAW_CLAIMS            │──►│ CLAIM                     │   │  (encounter ↔ many diagnoses,   │  │ Analysts:        │
└───────────────────┘  └──────────────────────┘   └───────────────────────┘   └───────────────────────────┘   │   primary flag, weight)         │  │ masked PHI       │
┌───────────────────┐                                                                                         │ FACT_ENCOUNTER                  │  ├──────────────────┤
│ Lab results       │─►  Snowpipe  ───────────────►  RAW_LABS  ───────────────►  LAB_RESULT  ─────────────────►│ FACT_LAB_RESULT                 │  │ Researchers:     │
└───────────────────┘                                                                                         └─────────────────────────────────┘  │ de-identified    │
                                                                                                                              │                    │ secure views /   │
                                                                                                                              └── DE-ID VIEWS ────►│ clean room       │
 GOVERNANCE (applies to every layer) ─────────────────────────────────────────────────────────────────────────────────────────────────────────────└──────────────────┘
 Auto-classification + tags (PHI=NAME/SSN/DOB/MRN) · tag-based MASKING · ROW ACCESS by facility/role · Access History audit · Business Critical + Tri-Secret Secure
```

## Many-to-many with a bridge table (draw this)
```
 DIM_PATIENT ──┐
               │
 DIM_PROVIDER ─┼──► FACT_ENCOUNTER ──► BRIDGE_ENCOUNTER_DIAGNOSIS ──► DIM_DIAGNOSIS
               │    (grain: 1 visit;    (encounter_key, diagnosis_key,  (ICD-10 code,
 DIM_FACILITY ─┘     cost, LOS)          diagnosis_seq, is_primary,      description,
                                         allocation_weight = 1/N)        category hierarchy)
```
- One encounter has many diagnoses; one diagnosis appears in many encounters.
- `allocation_weight` lets you split cost across diagnoses **without double counting**: `SUM(cost * allocation_weight)`.
- `is_primary` lets reports use only the primary diagnosis when required.

## Security policies (key SQL to mention)
```sql
-- Masking: only clinical roles see the real value
CREATE MASKING POLICY mask_phi_string AS (val STRING) RETURNS STRING ->
  CASE WHEN IS_ROLE_IN_SESSION('CLINICIAN') THEN val
       WHEN IS_ROLE_IN_SESSION('ANALYST')   THEN SHA2(val)      -- consistent pseudonym, joinable
       ELSE '***MASKED***' END;
ALTER TAG phi_tag SET MASKING POLICY mask_phi_string;           -- tag-based: applies to all tagged columns

-- Row access: users see only their facilities
CREATE ROW ACCESS POLICY rap_facility AS (facility_id STRING) RETURNS BOOLEAN ->
  IS_ROLE_IN_SESSION('HIPAA_ADMIN')
  OR EXISTS (SELECT 1 FROM gov.user_facility_map m
             WHERE m.user_name = CURRENT_USER() AND m.facility_id = facility_id);
ALTER TABLE fact_encounter ADD ROW ACCESS POLICY rap_facility ON (facility_id);
```

## Why this design (talking points)
| Requirement | Design answer |
| --- | --- |
| Patient ↔ diagnosis many-to-many | **Bridge table** with weighting factor and primary flag. |
| HIPAA minimum necessary access | Tag-based **masking** (PHI hidden or pseudonymised by role) + **row access** by facility. |
| Research on de-identified data | Secure views that remove the 18 HIPAA identifiers, generalise dates/ZIP codes, plus **aggregation policies** or a clean room. |
| Audit | `ACCESS_HISTORY` (who read which columns), login history, immutable raw zone. |
| Infrastructure | Business Critical edition (HIPAA support with BAA), PrivateLink, Tri-Secret Secure, network policies, MFA/SSO. |
| Same patient across systems | Master patient index (MPI) with matching rules → `patient_key`. |

## Closing (always say this)
> **How I'd validate it:** reconcile encounter and claim counts vs EHR/claims extracts; DQ checks on valid ICD-10 codes, orphan bridge rows and duplicate MRNs; **security testing**: query as each role and confirm masking/row filters (negative tests); performance baseline on clinical dashboards; cost monitoring per department.
> **Phase 2:** FHIR-native near-real-time feed, readmission-risk ML model, Cortex AI to extract diagnoses from clinical notes (with strict governance).
