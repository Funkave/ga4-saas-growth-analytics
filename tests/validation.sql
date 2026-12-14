-- Run the two checks independently in BigQuery Studio (EU).
-- 1. Daily source coverage: expect zero missing days. Update dates with the main query.
WITH expected AS (
  SELECT day FROM UNNEST(GENERATE_DATE_ARRAY(DATE '2026-08-31', DATE '2026-12-01')) AS day
), available AS (
  SELECT SAFE.PARSE_DATE('%Y%m%d', SUBSTR(table_name, 8)) AS day
  FROM `ga4dataform-demo-public.analytics_770000003.INFORMATION_SCHEMA.TABLES`
  WHERE REGEXP_CONTAINS(table_name, r'^events_[0-9]{8}$')
    AND table_type = 'BASE TABLE'
)
SELECT COUNTIF(a.day IS NULL) AS missing_export_days,
       ARRAY_AGG(IF(a.day IS NULL, e.day, NULL) IGNORE NULLS ORDER BY e.day) AS missing_dates
FROM expected AS e LEFT JOIN available AS a USING (day);

-- 2. Output integrity: save the full weekly query result to an EU dataset
-- and substitute your own project/dataset/table below. Alternatively replace
-- the results CTE with the complete weekly query (without its final semicolon).
-- Expect zero failures; expect immature_rows > 0 with the default October cutoff.
-- These checks are internal consistency checks, not independent source reconciliation.
WITH results AS (
  SELECT * FROM `YOUR_PROJECT.YOUR_EU_DATASET.weekly_cohort_results`
), segments AS (
  SELECT cohort_week, first_user_channel, country, os, browser, device_language,
    COUNT(*) AS rows_per_segment, COUNT(DISTINCT elapsed_week) AS distinct_weeks,
    COUNT(DISTINCT acquired_users) AS distinct_denominators
  FROM results
  GROUP BY 1,2,3,4,5,6
)
SELECT
  COUNT(*) AS result_rows,
  COUNTIF(is_mature) AS mature_rows,
  COUNTIF(NOT is_mature) AS immature_rows,
  (SELECT COUNTIF(rows_per_segment != 8 OR distinct_weeks != 8) FROM segments) AS invalid_week_grids,
  (SELECT COUNTIF(distinct_denominators != 1) FROM segments) AS inconsistent_denominators,
  COUNTIF(acquired_users <= 0 OR elapsed_week NOT BETWEEN 0 AND 7) AS invalid_cohort_rows,
  COUNTIF(is_mature IS NULL OR is_mature != (week_complete_date <= observation_end_date)) AS invalid_maturity_flags,
  COUNTIF(is_mature AND (
    website_active_users IS NULL OR retention_rate IS NULL OR total_events IS NULL
    OR purchase_value_usd IS NULL OR valid_transactions IS NULL
    OR website_active_users > acquired_users OR website_active_users < 0
    OR ABS(retention_rate - SAFE_DIVIDE(website_active_users, acquired_users)) > 1e-10
  )) AS invalid_retention_rows,
  COUNTIF(NOT is_mature AND (
    website_active_users IS NOT NULL OR retention_rate IS NOT NULL
    OR total_events IS NOT NULL OR purchase_value_usd IS NOT NULL
    OR valid_transactions IS NOT NULL OR raw_purchase_event_value_usd IS NOT NULL
  )) AS unmasked_immature_rows,
  COUNTIF(is_mature AND total_events != (
    first_visit_events + session_start_events + page_view_events + user_engagement_events
    + scroll_events + click_events + view_item_list_events + view_item_events
    + select_item_events + view_search_results_events + add_to_cart_events + view_cart_events
    + begin_checkout_events + add_shipping_info_events + add_payment_info_events
    + trial_start_events + newsletter_signup_events + purchase_events
  )) AS event_reconciliation_failures,
  COUNTIF(is_mature AND (
    valid_transactions < 0 OR invalid_purchase_events < 0 OR purchase_value_usd < 0
    OR valid_transactions + invalid_purchase_events > purchase_events
    OR observed_purchasers > acquired_users OR observed_purchasers > purchase_events
  )) AS invalid_purchase_rows
FROM results;
-- Update the week-count and elapsed-week expectations if horizon_weeks changes.
-- Event reconciliation assumes the same 18 observed event types; new event types
-- should be investigated rather than silently discarded.
