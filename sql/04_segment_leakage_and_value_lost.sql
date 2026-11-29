WITH applicant_summary AS (
    SELECT
        applicant_id,
        city_tier,
        channel,
        ticket_bucket,
        MAX(loan_amount_inr) AS loan_amount_inr,
        MAX(disbursed_amount_inr) AS disbursed_amount_inr,
        MAX(stage_order) AS max_stage
    FROM public.funnel_events
    GROUP BY applicant_id, city_tier, channel, ticket_bucket
),
segment_leakage AS (
    SELECT
        city_tier,
        channel,
        ticket_bucket,
        COUNT(*) AS s1_install,
        COUNT(*) FILTER (WHERE max_stage >= 2) AS s2_kyc,
        COUNT(*) FILTER (WHERE max_stage >= 3) AS s3_bank_stmt,
        COUNT(*) FILTER (WHERE max_stage >= 4) AS s4_bureau,
        COUNT(*) FILTER (WHERE max_stage >= 5) AS s5_offer,
        COUNT(*) FILTER (WHERE max_stage >= 6) AS s6_disbursed,
        COALESCE(SUM(loan_amount_inr), 0) AS total_requested_inr,
        COALESCE(SUM(disbursed_amount_inr) FILTER (WHERE max_stage >= 6), 0) AS actual_disbursed_inr,
        COALESCE(SUM(loan_amount_inr) FILTER (WHERE max_stage < 6), 0) AS leaked_pipeline_inr,
        COALESCE(AVG(disbursed_amount_inr) FILTER (WHERE max_stage >= 6), 0) AS avg_disbursed_ticket_inr
    FROM applicant_summary
    GROUP BY city_tier, channel, ticket_bucket
)
SELECT
    city_tier,
    channel,
    ticket_bucket,
    s1_install AS total_applicants,
    s2_kyc,
    s3_bank_stmt,
    s4_bureau,
    s5_offer,
    s6_disbursed AS disbursed_applicants,
    ROUND((s6_disbursed::NUMERIC / NULLIF(s1_install, 0)) * 100, 2) AS e2e_conversion_pct,
    ROUND(total_requested_inr::NUMERIC, 2) AS total_requested_inr,
    ROUND(actual_disbursed_inr::NUMERIC, 2) AS actual_disbursed_inr,
    ROUND(leaked_pipeline_inr::NUMERIC, 2) AS leaked_pipeline_inr,
    ROUND(
        (leaked_pipeline_inr::NUMERIC / NULLIF(SUM(leaked_pipeline_inr) OVER (), 0)) * 100, 2
    ) AS share_of_total_leakage_pct,
    ROUND(avg_disbursed_ticket_inr::NUMERIC, 2) AS avg_disbursed_ticket_inr
FROM segment_leakage
ORDER BY leaked_pipeline_inr DESC;