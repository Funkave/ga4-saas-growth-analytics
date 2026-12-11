-- GA4 SaaS Growth Analytics | Weekly cohort analysis
-- Analytical approach: Luca Cavenago's professional cohort analysis methodology.
-- This new public-data implementation was written with ChatGPT assistance.
-- Source: synthetic software ecommerce GA4 data; US processing location.
-- Run the entire query in BigQuery Studio. No destination table is needed.
-- When changing dates, also update the literal daily table suffix range.
-- Run tests/validation.sql to check daily export coverage before interpreting zero activity.

WITH
  settings AS (
    SELECT
      DATE '2026-09-01' AS cohort_start,
      DATE '2026-10-31' AS cohort_end,
      DATE '2026-11-30' AS observation_end,
      8 AS horizon_weeks
  ),

  -- Read the events and retain the acquisition and device dimensions.
  -- One input row remains one event; scalar subqueries extract purchase parameters.
  events AS (
    SELECT
      user_pseudo_id,
      event_timestamp,
      DATE(TIMESTAMP_MICROS(event_timestamp)) AS activity_date,
      user_first_touch_timestamp AS first_touch_timestamp,
      DATE(TIMESTAMP_MICROS(user_first_touch_timestamp)) AS first_touch_date,
      event_name,
      COALESCE(NULLIF(geo.country, ''), 'Unknown') AS country,
      COALESCE(NULLIF(device.operating_system, ''), 'Unknown') AS os,
      COALESCE(NULLIF(device.web_info.browser, ''), 'Unknown') AS browser,
      COALESCE(NULLIF(LOWER(LEFT(device.language, 2)), ''), 'Unknown') AS device_language,
      LOWER(TRIM(COALESCE(traffic_source.source, ''))) AS source,
      LOWER(TRIM(COALESCE(traffic_source.medium, ''))) AS medium,
      LOWER(TRIM(COALESCE(traffic_source.name, ''))) AS campaign,
      IF(event_name = 'purchase',
        (SELECT MAX(NULLIF(TRIM(p.value.string_value), ''))
         FROM UNNEST(event_params) AS p WHERE p.key = 'transaction_id'), NULL) AS transaction_id,
      IF(event_name = 'purchase',
        (SELECT COUNTIF(p.key IN ('transaction_id', 'currency', 'value'))
         FROM UNNEST(event_params) AS p), NULL) AS purchase_key_count,
      IF(event_name = 'purchase',
        (SELECT MAX(UPPER(p.value.string_value))
         FROM UNNEST(event_params) AS p WHERE p.key = 'currency'), NULL) AS currency,
      IF(event_name = 'purchase',
        (SELECT MAX(COALESCE(SAFE_CAST(p.value.int_value AS NUMERIC),
                            SAFE_CAST(p.value.double_value AS NUMERIC),
                            SAFE_CAST(p.value.float_value AS NUMERIC)))
         FROM UNNEST(event_params) AS p WHERE p.key = 'value'), NULL) AS purchase_value
    FROM `ga4dataform-demo-public.analytics_770000002.events_*`
    CROSS JOIN settings AS s
    WHERE _TABLE_SUFFIX BETWEEN '20260831' AND '20261201'
      AND DATE(TIMESTAMP_MICROS(event_timestamp)) BETWEEN s.cohort_start AND s.observation_end
  ),

  -- Select one observed acquisition-day record per identity before joining
  -- subsequent events. Retain recent cohorts; mask incomplete weeks below.
  cohort AS (
    SELECT
      user_pseudo_id, first_touch_timestamp, first_touch_date,
      DATE_TRUNC(first_touch_date, ISOWEEK) AS cohort_week,
      country, os, browser, device_language,
      CASE
        WHEN source IN ('(direct)', 'direct') AND medium IN ('(none)', 'none', '(not set)', '')
          THEN 'Direct'
        WHEN REGEXP_CONTAINS(campaign, r'cross[-_ ]?network|performance[-_ ]?max|(^|[^a-z])pmax([^a-z]|$)')
          OR medium = 'cross-network' THEN 'Cross-network'
        WHEN medium IN ('paid_search', 'paid search', 'paid-search')
          OR (REGEXP_CONTAINS(source, r'(^|[./_-])(google|bing|yahoo|baidu|duckduckgo|ecosia|yandex|search)([./_-]|$)')
              AND REGEXP_CONTAINS(medium, r'^(cpc|ppc|cpm|cpv|cpa|display|retargeting|paid([_ -].*)?)$'))
          THEN 'Paid Search'
        WHEN medium IN ('paid_social', 'paid social', 'paid-social')
          OR (REGEXP_CONTAINS(source, r'(^|[./_-])(facebook|fb|instagram|linkedin|pinterest|tiktok|twitter|x|reddit|youtube|meta)([./_-]|$)')
              AND REGEXP_CONTAINS(medium, r'^(cpc|ppc|cpm|cpv|cpa|display|retargeting|paid([_ -].*)?)$'))
          THEN 'Paid Social'
        WHEN REGEXP_CONTAINS(medium, r'^(cpc|ppc|cpm|cpv|cpa|display|retargeting|paid([_ -].*)?)$')
          THEN 'Other Paid'
        WHEN medium IN ('social', 'social-network', 'social-media', 'organic_social', 'organic social', 'organic-social')
          OR (medium = 'organic' AND REGEXP_CONTAINS(source, r'(^|[./_-])(facebook|fb|instagram|linkedin|pinterest|tiktok|twitter|x|reddit|youtube|meta)([./_-]|$)'))
          THEN 'Organic Social'
        WHEN medium IN ('organic', 'organic_search', 'organic search', 'organic-search')
          THEN 'Organic Search'
        WHEN medium = 'email' THEN 'Email'
        WHEN medium = 'referral' THEN 'Referral'
        WHEN source IN ('', '(not set)', '(none)') AND medium IN ('', '(not set)', '(none)')
          THEN 'Unknown'
        ELSE 'Other'
      END AS first_user_channel
    FROM events
    CROSS JOIN settings AS s
    WHERE NULLIF(TRIM(user_pseudo_id), '') IS NOT NULL
      AND first_touch_timestamp > 0
      AND first_touch_date BETWEEN s.cohort_start AND s.cohort_end
      AND activity_date = first_touch_date
      AND event_timestamp >= first_touch_timestamp
    QUALIFY ROW_NUMBER() OVER (
      PARTITION BY user_pseudo_id
      ORDER BY event_timestamp, IF(event_name = 'first_visit', 0, 1),
        first_touch_timestamp, country, os, browser, device_language, source, medium, campaign, event_name
    ) = 1
  ),

  -- Validate and deduplicate purchases across the selected input, not only
  -- eligible cohort users. Reject ambiguous ownership, currency or amount.
  -- Keep raw events for behavioural counts; credit revenue only once.
  purchase_rows AS (
    SELECT *,
      transaction_id IS NOT NULL
      AND COUNTIF(
        NULLIF(TRIM(user_pseudo_id), '') IS NULL
        OR COALESCE(purchase_key_count, 0) != 3
        OR COALESCE(currency, '') != 'USD'
        OR purchase_value IS NULL OR purchase_value < 0
      ) OVER txn = 0
      AND COUNT(DISTINCT user_pseudo_id) OVER txn = 1
      AND COUNT(DISTINCT purchase_value) OVER txn = 1
        AS valid_purchase_record,
      ROW_NUMBER() OVER (PARTITION BY transaction_id ORDER BY event_timestamp, user_pseudo_id) = 1
        AS first_transaction_record
    FROM events
    WHERE event_name = 'purchase'
    WINDOW txn AS (PARTITION BY transaction_id)
  ),
  measured_events AS (
    SELECT *, FALSE AS valid_purchase_record, FALSE AS first_transaction_record
    FROM events WHERE event_name != 'purchase' OR event_name IS NULL
    UNION ALL
    SELECT * FROM purchase_rows
  ),

  -- Calculate elapsed seven-day periods relative to each user's first touch.
  activity AS (
    SELECT
      e.user_pseudo_id,
      DIV(DATE_DIFF(e.activity_date, c.first_touch_date, DAY), 7) AS elapsed_week,
      e.event_name, e.currency, e.purchase_value,
      e.valid_purchase_record, e.first_transaction_record
    FROM measured_events AS e
    JOIN cohort AS c USING (user_pseudo_id)
    CROSS JOIN settings AS s
    WHERE e.event_timestamp >= c.first_touch_timestamp
      AND DATE_DIFF(e.activity_date, c.first_touch_date, DAY)
          BETWEEN 0 AND 7 * s.horizon_weeks - 1
  ),

-- Retain every acquired user in every requested week. Mark a week mature
-- only when all users in the segment have had the full seven days.
  weekly_metrics AS (
SELECT
  c.cohort_week,
  FORMAT_DATE('%G-%V', c.cohort_week) AS cohort_year_week,
  week_index AS elapsed_week,
  c.first_user_channel, c.country, c.os, c.browser, c.device_language,
  COUNT(DISTINCT c.user_pseudo_id) AS acquired_users,
  DATE_ADD(MAX(c.first_touch_date), INTERVAL (7 * week_index + 6) DAY) AS week_complete_date,
  MAX(s.observation_end) AS observation_end_date,
  DATE_DIFF(MAX(s.observation_end), MAX(c.first_touch_date), DAY) >= 7 * week_index + 6 AS is_mature,
  COUNT(DISTINCT a.user_pseudo_id) AS users_with_any_event,
  COUNT(DISTINCT IF(a.event_name IN ('page_view', 'session_start'), c.user_pseudo_id, NULL))
    AS website_active_users,
  SAFE_DIVIDE(
    COUNT(DISTINCT IF(a.event_name IN ('page_view', 'session_start'), c.user_pseudo_id, NULL)),
    COUNT(DISTINCT c.user_pseudo_id)
  ) AS retention_rate,
  COUNT(DISTINCT IF(a.event_name = 'view_item', c.user_pseudo_id, NULL)) AS product_viewers,
  COUNT(DISTINCT IF(a.event_name = 'add_to_cart', c.user_pseudo_id, NULL)) AS cart_users,
  COUNT(DISTINCT IF(a.event_name = 'begin_checkout', c.user_pseudo_id, NULL)) AS checkout_users,
  COUNT(DISTINCT IF(a.event_name = 'trial_start', c.user_pseudo_id, NULL)) AS trial_starters,
  COUNT(DISTINCT IF(a.event_name = 'newsletter_signup', c.user_pseudo_id, NULL)) AS newsletter_signups,
  COUNT(DISTINCT IF(a.event_name = 'purchase', c.user_pseudo_id, NULL)) AS observed_purchasers,
  COUNT(a.event_name) AS total_events,
  COUNTIF(a.event_name = 'first_visit') AS first_visit_events,
  COUNTIF(a.event_name = 'session_start') AS session_start_events,
  COUNTIF(a.event_name = 'page_view') AS page_view_events,
  COUNTIF(a.event_name = 'user_engagement') AS user_engagement_events,
  COUNTIF(a.event_name = 'scroll') AS scroll_events,
  COUNTIF(a.event_name = 'click') AS click_events,
  COUNTIF(a.event_name = 'view_item_list') AS view_item_list_events,
  COUNTIF(a.event_name = 'view_item') AS view_item_events,
  COUNTIF(a.event_name = 'select_item') AS select_item_events,
  COUNTIF(a.event_name = 'view_search_results') AS view_search_results_events,
  COUNTIF(a.event_name = 'add_to_cart') AS add_to_cart_events,
  COUNTIF(a.event_name = 'view_cart') AS view_cart_events,
  COUNTIF(a.event_name = 'begin_checkout') AS begin_checkout_events,
  COUNTIF(a.event_name = 'add_shipping_info') AS add_shipping_info_events,
  COUNTIF(a.event_name = 'add_payment_info') AS add_payment_info_events,
  COUNTIF(a.event_name = 'trial_start') AS trial_start_events,
  COUNTIF(a.event_name = 'newsletter_signup') AS newsletter_signup_events,
  COUNTIF(a.event_name = 'purchase') AS purchase_events,
  -- Raw USD purchase event value; NOT deduplicated transaction revenue.
  SUM(IF(a.event_name = 'purchase' AND a.currency = 'USD',
         COALESCE(a.purchase_value, NUMERIC '0'), NUMERIC '0')) AS raw_purchase_event_value_usd,
  COUNTIF(a.valid_purchase_record AND a.first_transaction_record) AS valid_transactions,
  COUNTIF(a.event_name = 'purchase' AND NOT a.valid_purchase_record) AS invalid_purchase_events,
  SUM(IF(a.valid_purchase_record AND a.first_transaction_record,
         a.purchase_value, NUMERIC '0')) AS purchase_value_usd
FROM cohort AS c
CROSS JOIN settings AS s
CROSS JOIN UNNEST(GENERATE_ARRAY(0, s.horizon_weeks - 1)) AS week_index
LEFT JOIN activity AS a
  ON a.user_pseudo_id = c.user_pseudo_id AND a.elapsed_week = week_index
GROUP BY c.cohort_week, cohort_year_week, week_index,
  c.first_user_channel, c.country, c.os, c.browser, c.device_language
  )

-- An immature week is unknown, not zero. Keep the denominator and maturity metadata.
SELECT * REPLACE (
  IF(is_mature, users_with_any_event, NULL) AS users_with_any_event,
  IF(is_mature, website_active_users, NULL) AS website_active_users,
  IF(is_mature, retention_rate, NULL) AS retention_rate,
  IF(is_mature, product_viewers, NULL) AS product_viewers,
  IF(is_mature, cart_users, NULL) AS cart_users,
  IF(is_mature, checkout_users, NULL) AS checkout_users,
  IF(is_mature, trial_starters, NULL) AS trial_starters,
  IF(is_mature, newsletter_signups, NULL) AS newsletter_signups,
  IF(is_mature, observed_purchasers, NULL) AS observed_purchasers,
  IF(is_mature, total_events, NULL) AS total_events,
  IF(is_mature, first_visit_events, NULL) AS first_visit_events,
  IF(is_mature, session_start_events, NULL) AS session_start_events,
  IF(is_mature, page_view_events, NULL) AS page_view_events,
  IF(is_mature, user_engagement_events, NULL) AS user_engagement_events,
  IF(is_mature, scroll_events, NULL) AS scroll_events,
  IF(is_mature, click_events, NULL) AS click_events,
  IF(is_mature, view_item_list_events, NULL) AS view_item_list_events,
  IF(is_mature, view_item_events, NULL) AS view_item_events,
  IF(is_mature, select_item_events, NULL) AS select_item_events,
  IF(is_mature, view_search_results_events, NULL) AS view_search_results_events,
  IF(is_mature, add_to_cart_events, NULL) AS add_to_cart_events,
  IF(is_mature, view_cart_events, NULL) AS view_cart_events,
  IF(is_mature, begin_checkout_events, NULL) AS begin_checkout_events,
  IF(is_mature, add_shipping_info_events, NULL) AS add_shipping_info_events,
  IF(is_mature, add_payment_info_events, NULL) AS add_payment_info_events,
  IF(is_mature, trial_start_events, NULL) AS trial_start_events,
  IF(is_mature, newsletter_signup_events, NULL) AS newsletter_signup_events,
  IF(is_mature, purchase_events, NULL) AS purchase_events,
  IF(is_mature, raw_purchase_event_value_usd, NULL) AS raw_purchase_event_value_usd,
  IF(is_mature, valid_transactions, NULL) AS valid_transactions,
  IF(is_mature, invalid_purchase_events, NULL) AS invalid_purchase_events,
  IF(is_mature, purchase_value_usd, NULL) AS purchase_value_usd
)
FROM weekly_metrics
ORDER BY cohort_week, elapsed_week, first_user_channel, country, os, browser, device_language;
