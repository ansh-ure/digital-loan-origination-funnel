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
segment_base AS (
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
        COALESCE(SUM(disbursed_amount_inr) FILTER (WHERE max_stage >= 6), 0) AS actual_disbursed_inr,
        COALESCE(SUM(loan_amount_inr) FILTER (WHERE max_stage < 6), 0) AS leaked_pipeline_inr,
        COALESCE(AVG(disbursed_amount_inr) FILTER (WHERE max_stage >= 6), 0) AS avg_disbursed_ticket_inr
    FROM applicant_summary
    GROUP BY city_tier, channel, ticket_bucket
),
rates AS (
    SELECT
        *,
        CASE WHEN s3_bank_stmt > 0 THEN (s6_disbursed::NUMERIC / s3_bank_stmt) ELSE 0 END AS s3_to_s6_rate,
        CASE WHEN s5_offer > 0 THEN (s6_disbursed::NUMERIC / s5_offer) ELSE 0 END AS s5_to_s6_rate
    FROM segment_base
)
SELECT
    city_tier,
    channel,
    ticket_bucket,
    s1_install AS total_applicants,
    s6_disbursed AS disbursed_applicants,
    ROUND((s6_disbursed::NUMERIC / NULLIF(s1_install, 0)) * 100, 2) AS e2e_conversion_pct,
    ROUND(actual_disbursed_inr::NUMERIC, 2) AS actual_disbursed_inr,
    ROUND(leaked_pipeline_inr::NUMERIC, 2) AS leaked_pipeline_inr,
    ROUND((
        (s2_kyc * 0.05 * s3_to_s6_rate * avg_disbursed_ticket_inr) +
        (s4_bureau * 0.05 * s5_to_s6_rate * avg_disbursed_ticket_inr)
    )::NUMERIC, 2) AS extra_disbursed_inr_5pp_cut,
    ROUND((
        (s2_kyc * 0.10 * s3_to_s6_rate * avg_disbursed_ticket_inr) +
        (s4_bureau * 0.10 * s5_to_s6_rate * avg_disbursed_ticket_inr)
    )::NUMERIC, 2) AS extra_disbursed_inr_10pp_cut,
    ROUND((
        actual_disbursed_inr +
        (s2_kyc * 0.10 * s3_to_s6_rate * avg_disbursed_ticket_inr) +
        (s4_bureau * 0.10 * s5_to_s6_rate * avg_disbursed_ticket_inr)
    )::NUMERIC, 2) AS projected_disbursed_inr_10pp_cut
FROM rates
ORDER BY extra_disbursed_inr_10pp_cut DESC;