# Digital Loan Origination Funnel & Conversion Optimization (SQL, Excel & Tableau)

## Overview
An end-to-end business and product analytics project analyzing **15,500 applicants** across a **6-stage digital loan origination funnel** (*Install → KYC → Bank Statement → Bureau Pull → Offer → Disbursal*). The pipeline evaluates stage-to-stage conversion, drop-off rates, median turnaround times, segment-level leakage across **city tier**, **acquisition channel**, and **ticket bucket**, and simulated disbursal recovery (`+5pp` and `+10pp` drop-off cuts) in SQL and Tableau.

## Key Funnel & Leakage Findings
- **Portfolio Funnel Baseline:** **15,500 total applicants**, **2,632 disbursed loans**, and a **16.98% end-to-end (E2E) conversion rate**, alongside **₹1,713,464,000 (~₹1.71B)** in total leaked pipeline value.
- **Primary Stage Drop-Off Hotspots:** **Bank Statement (`43.76%` stage drop-off)** and **Offer (`35.70%` stage drop-off)** represent major attrition gates where underwriting effort and borrower intent are already concentrated.
- **High-Ticket & Channel Dynamics:** **Large ticket loans (`>₹2L`)** generate substantial rupee leakage even where conversion differs across acquisition channels (*Organic, Paid Search, Referral, Social, Affiliate*) and city tiers (*Tier 1–3*).
- **Simulated Recovery Upside:** Reducing drop-offs on **Stage 3 (Bank Statement)** and **Stage 5 (Offer)** unlocks **₹101,580,398 (~₹10.16 Cr)** in simulated recovery upside at a **+10pp** improvement (alongside **+5pp** scenario modeling).

## Project Architecture & Workflow
1. **Staging & Event Validation (`01_staging_and_event_cleaning.sql`):**
  - Created `public.funnel_events` with primary/foreign-style constraints, stage range checks (`1` through `6`), and composite indexes on `(applicant_id, stage_order)` and `(city_tier, channel, ticket_bucket)`.
  - Ran post-load sanity checks across total rows, unique applicants, unique event IDs, and event timestamp bounds.
2. **Ordered Stage Progression (`02_funnel_stage_progression.sql`):**
  - Used window functions (`LAG`) partitioned by `applicant_id` and ordered by `stage_order, event_timestamp` to detect event sequence and prevent out-of-order logs or skipped steps from distorting conversion.
  - Aggregated earliest stage timestamps per applicant and enforced sequential progression (`s2_ts >= s1_ts`, etc.) across all 6 stages.
3. **Conversion, Drop-Off & Turnaround Metrics (`03_conversion_dropoff_and_duration.sql`):**
  - Computed stage reach (`COUNT(DISTINCT applicant_id)`), applicants dropped, stage-to-stage drop-off (`stage_dropoff_pct`), stage conversion (`stage_conversion_pct`), and cumulative conversion from Install (`cum_conversion_pct`).
  - Calculated median (`PERCENTILE_CONT(0.5)`) stage-to-stage turnaround times in minutes so right-skewed sessions or paused applications do not distort typical completion speed.
4. **Segment Leakage & Recovery Simulation (`04_segment_leakage_and_value_lost.sql`, `05_recovery_simulation_and_kpis.sql`):**
  - Segmented funnel progression, requested INR, actual disbursed INR, leaked pipeline INR, and share of total leakage across **City Tier**, **Acquisition Channel**, and **Ticket Bucket** (`Small <₹50k`, `Medium ₹50k–₹2L`, `Large >₹2L`).
  - Modeled **+5pp** and **+10pp** drop-off cuts across **Stage 3 (Bank Statement)** and **Stage 5 (Offer)** to estimate incremental and projected disbursed INR while pairing conversion recommendations with credit risk guardrails (`30+ DPD`).

## Repository Structure
- `README.md` — Project overview, key findings, workflow, and repository guide
- `sql/` — Numbered PostgreSQL scripts (`01` through `05`) for staging, progression logic, funnel/duration metrics, segment leakage, and recovery simulation
- `tableau/` — Tableau workbook (`.twbx`) and dashboard preview screenshot (`Screenshot 2026-11-29 160135.jpg`)

## Dashboard Preview

![Digital Loan Origination Funnel & Revenue Leakage Analysis](tableau/loan_funnel_dashboard_overview.png)

