DROP TABLE IF EXISTS funnel_events;

CREATE TABLE funnel_events (
    event_id VARCHAR(32) PRIMARY KEY,
    applicant_id VARCHAR(20) NOT NULL,
    stage_order SMALLINT NOT NULL CHECK (stage_order BETWEEN 1 AND 6),
    stage_name VARCHAR(30) NOT NULL,
    event_timestamp TIMESTAMP NOT NULL,
    channel VARCHAR(30) NOT NULL,
    city_tier VARCHAR(15) NOT NULL,
    loan_amount_inr INTEGER NOT NULL,
    ticket_bucket VARCHAR(25) NOT NULL,
    disbursed_amount_inr NUMERIC(12, 2) NULL
);

CREATE INDEX idx_funnel_applicant_stage ON funnel_events (applicant_id, stage_order);
CREATE INDEX idx_funnel_stage_order ON funnel_events (stage_order);
CREATE INDEX idx_funnel_segments ON funnel_events (city_tier, channel, ticket_bucket);

-- Post-load verification query
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT applicant_id) AS unique_applicants,
    COUNT(DISTINCT event_id) AS unique_events,
    MIN(event_timestamp) AS min_event_ts,
    MAX(event_timestamp) AS max_event_ts
FROM public.funnel_events;