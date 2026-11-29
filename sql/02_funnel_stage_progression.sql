WITH ordered_events AS (
    SELECT
        event_id,
        applicant_id,
        stage_order,
        stage_name,
        event_timestamp,
        channel,
        city_tier,
        loan_amount_inr,
        ticket_bucket,
        disbursed_amount_inr,
        LAG(stage_order) OVER (
            PARTITION BY applicant_id
            ORDER BY stage_order, event_timestamp
        ) AS prev_stage_order,
        LAG(event_timestamp) OVER (
            PARTITION BY applicant_id
            ORDER BY stage_order, event_timestamp
        ) AS prev_event_timestamp
    FROM public.funnel_events
),
applicant_stages AS (
    SELECT
        applicant_id,
        MAX(city_tier) AS city_tier,
        MAX(channel) AS channel,
        MAX(ticket_bucket) AS ticket_bucket,
        MAX(loan_amount_inr) AS loan_amount_inr,
        MAX(disbursed_amount_inr) AS disbursed_amount_inr,
        MIN(CASE WHEN stage_order = 1 THEN event_timestamp END) AS s1_ts,
        MIN(CASE WHEN stage_order = 2 THEN event_timestamp END) AS s2_ts,
        MIN(CASE WHEN stage_order = 3 THEN event_timestamp END) AS s3_ts,
        MIN(CASE WHEN stage_order = 4 THEN event_timestamp END) AS s4_ts,
        MIN(CASE WHEN stage_order = 5 THEN event_timestamp END) AS s5_ts,
        MIN(CASE WHEN stage_order = 6 THEN event_timestamp END) AS s6_ts
    FROM ordered_events
    GROUP BY applicant_id
)
SELECT
    applicant_id,
    city_tier,
    channel,
    ticket_bucket,
    loan_amount_inr,
    disbursed_amount_inr,
    s1_ts,
    CASE WHEN s2_ts >= s1_ts THEN s2_ts END AS s2_valid_ts,
    CASE WHEN s3_ts >= s2_ts AND s2_ts >= s1_ts THEN s3_ts END AS s3_valid_ts,
    CASE WHEN s4_ts >= s3_ts AND s3_ts >= s2_ts AND s2_ts >= s1_ts THEN s4_ts END AS s4_valid_ts,
    CASE WHEN s5_ts >= s4_ts AND s4_ts >= s3_ts AND s3_ts >= s2_ts AND s2_ts >= s1_ts THEN s5_ts END AS s5_valid_ts,
    CASE WHEN s6_ts >= s5_ts AND s5_ts >= s4_ts AND s4_ts >= s3_ts AND s3_ts >= s2_ts AND s2_ts >= s1_ts THEN s6_ts END AS s6_valid_ts
FROM applicant_stages;

