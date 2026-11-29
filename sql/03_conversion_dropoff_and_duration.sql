WITH stage_times AS (
    SELECT
        applicant_id,
        ticket_bucket,
        MIN(CASE WHEN stage_order = 1 THEN event_timestamp END) AS t1,
        MIN(CASE WHEN stage_order = 2 THEN event_timestamp END) AS t2,
        MIN(CASE WHEN stage_order = 3 THEN event_timestamp END) AS t3,
        MIN(CASE WHEN stage_order = 4 THEN event_timestamp END) AS t4,
        MIN(CASE WHEN stage_order = 5 THEN event_timestamp END) AS t5,
        MIN(CASE WHEN stage_order = 6 THEN event_timestamp END) AS t6
    FROM public.funnel_events
    GROUP BY applicant_id, ticket_bucket
),
stage_durations AS (
    SELECT
        ticket_bucket,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY EXTRACT(EPOCH FROM (t2 - t1)) / 60.0)
            FILTER (WHERE t2 >= t1) AS med_mins_s1_to_s2,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY EXTRACT(EPOCH FROM (t3 - t2)) / 60.0)
            FILTER (WHERE t3 >= t2) AS med_mins_s2_to_s3,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY EXTRACT(EPOCH FROM (t4 - t3)) / 60.0)
            FILTER (WHERE t4 >= t3) AS med_mins_s3_to_s4,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY EXTRACT(EPOCH FROM (t5 - t4)) / 60.0)
            FILTER (WHERE t5 >= t4) AS med_mins_s4_to_s5,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY EXTRACT(EPOCH FROM (t6 - t5)) / 60.0)
            FILTER (WHERE t6 >= t5) AS med_mins_s5_to_s6
    FROM stage_times
    GROUP BY ticket_bucket
),
stage_segment AS (
    SELECT
        ticket_bucket,
        stage_order,
        stage_name,
        COUNT(DISTINCT applicant_id) AS applicants_reached
    FROM public.funnel_events
    GROUP BY ticket_bucket, stage_order, stage_name
),
stage_rates AS (
    SELECT
        ticket_bucket,
        stage_order,
        stage_name,
        applicants_reached,
        LAG(applicants_reached) OVER (
            PARTITION BY ticket_bucket ORDER BY stage_order
        ) AS prev_applicants,
        FIRST_VALUE(applicants_reached) OVER (
            PARTITION BY ticket_bucket ORDER BY stage_order
        ) AS start_applicants
    FROM stage_segment
)
SELECT
    r.ticket_bucket,
    r.stage_order,
    r.stage_name,
    r.applicants_reached,
    COALESCE(r.prev_applicants - r.applicants_reached, 0) AS applicants_dropped,
    CASE
        WHEN r.prev_applicants IS NULL THEN 0.0
        ELSE ROUND(((r.prev_applicants - r.applicants_reached)::NUMERIC / NULLIF(r.prev_applicants, 0)) * 100, 2)
    END AS stage_dropoff_pct,
    CASE
        WHEN r.prev_applicants IS NULL THEN 100.0
        ELSE ROUND((r.applicants_reached::NUMERIC / NULLIF(r.prev_applicants, 0)) * 100, 2)
    END AS stage_conversion_pct,
    ROUND((r.applicants_reached::NUMERIC / NULLIF(r.start_applicants, 0)) * 100, 2) AS cum_conversion_pct,
    ROUND(
        CASE r.stage_order
            WHEN 2 THEN d.med_mins_s1_to_s2
            WHEN 3 THEN d.med_mins_s2_to_s3
            WHEN 4 THEN d.med_mins_s3_to_s4
            WHEN 5 THEN d.med_mins_s4_to_s5
            WHEN 6 THEN d.med_mins_s5_to_s6
        END::NUMERIC, 2
    ) AS median_prev_stage_mins
FROM stage_rates r
LEFT JOIN stage_durations d
    ON r.ticket_bucket = d.ticket_bucket
ORDER BY r.ticket_bucket, r.stage_order;