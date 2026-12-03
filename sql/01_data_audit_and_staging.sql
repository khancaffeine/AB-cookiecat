-- ============================================================================
-- COOKIE CATS A/B TEST: DATA INTEGRITY AUDIT & STAGING VIEWS
-- Engine: DuckDB (compatible with PostgreSQL syntax)
-- Prerequisite: Raw CSV loaded into table `raw_cookie_cats`
-- ============================================================================

-- 1. DATA INTEGRITY AUDIT
-- Checks for duplicate users, missing values, negative rounds, and cross-group leaks
CREATE OR REPLACE VIEW vw_data_quality_audit AS
WITH cross_assigned AS (
    SELECT COUNT(*) AS users_in_multiple_groups
    FROM (
        SELECT userid
        FROM raw_cookie_cats
        GROUP BY userid
        HAVING COUNT(DISTINCT version) > 1
    )
)
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT userid) AS unique_users,
    COUNT(*) - COUNT(DISTINCT userid) AS duplicate_user_rows,
    (SELECT users_in_multiple_groups FROM cross_assigned) AS cross_assigned_users,
    SUM(CASE WHEN version IS NULL THEN 1 ELSE 0 END) AS null_version,
    SUM(CASE WHEN sum_gamerounds IS NULL THEN 1 ELSE 0 END) AS null_gamerounds,
    SUM(CASE WHEN retention_1 IS NULL THEN 1 ELSE 0 END) AS null_ret1,
    SUM(CASE WHEN retention_7 IS NULL THEN 1 ELSE 0 END) AS null_ret7,
    SUM(CASE WHEN sum_gamerounds < 0 THEN 1 ELSE 0 END) AS negative_gamerounds
FROM raw_cookie_cats;


-- 2. TRAFFIC SPLIT (SRM INPUT) & TOP-LINE METRIC SUMMARY
-- Inspects group balance, gate exposure rates, skew, and raw retention rates
CREATE OR REPLACE VIEW vw_experiment_summary AS
SELECT
    version,
    COUNT(*) AS users,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 3) AS traffic_share_pct,
    SUM(CASE WHEN sum_gamerounds = 0 THEN 1 ELSE 0 END) AS zero_round_users,
    ROUND(100.0 * AVG(CASE WHEN sum_gamerounds >= 30 THEN 1.0 ELSE 0.0 END), 2) AS pct_reached_lvl30,
    ROUND(100.0 * AVG(CASE WHEN sum_gamerounds >= 40 THEN 1.0 ELSE 0.0 END), 2) AS pct_reached_lvl40,
    ROUND(AVG(sum_gamerounds), 2) AS mean_rounds,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY sum_gamerounds) AS median_rounds,
    PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY sum_gamerounds) AS p99_rounds,
    MAX(sum_gamerounds) AS max_rounds,
    ROUND(100.0 * AVG(CAST(retention_1 AS INTEGER)), 3) AS ret_1d_pct,
    ROUND(100.0 * AVG(CAST(retention_7 AS INTEGER)), 3) AS ret_7d_pct
FROM raw_cookie_cats
GROUP BY version
ORDER BY version;


-- 3. NON-DESTRUCTIVE PRODUCTION STAGING VIEW
-- Preserves all users for Intent-to-Treat (ITT) analysis while adding clean
-- boolean flags for outlier sensitivity checks and engagement diagnostics
CREATE OR REPLACE VIEW vw_cookie_cats_clean AS
WITH bounds AS (
    SELECT
        PERCENTILE_CONT(0.999) WITHIN GROUP (ORDER BY sum_gamerounds) AS p999_rounds
    FROM raw_cookie_cats
)
SELECT
    r.userid,
    r.version,
    CASE WHEN r.version = 'gate_40' THEN 1 ELSE 0 END AS is_treatment,
    r.sum_gamerounds,
    CAST(r.retention_1 AS INTEGER) AS ret_1d,
    CAST(r.retention_7 AS INTEGER) AS ret_7d,

    -- Diagnostic flags (never drop raw rows silently)
    CASE WHEN r.sum_gamerounds = 0 THEN 1 ELSE 0 END AS is_zero_round_install,
    CASE WHEN r.sum_gamerounds > 10000 THEN 1 ELSE 0 END AS is_extreme_outlier,
    CASE WHEN r.sum_gamerounds > b.p999_rounds THEN 1 ELSE 0 END AS is_above_p999,

    -- Engagement buckets for post-hoc exposure diagnostics
    CASE
        WHEN r.sum_gamerounds = 0 THEN '0_no_play'
        WHEN r.sum_gamerounds BETWEEN 1 AND 29 THEN '1_pre_gate_1_to_29'
        WHEN r.sum_gamerounds BETWEEN 30 AND 39 THEN '2_gate_window_30_to_39'
        ELSE '3_post_gate_40_plus'
    END AS engagement_tier
FROM raw_cookie_cats r
CROSS JOIN bounds b;