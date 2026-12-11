-- GA4 SaaS Growth Analytics | Weekly acquisition cohort analysis
-- GoogleSQL / BigQuery. Run in US processing location.
-- Public synthetic software ecommerce data; website retention, not SaaS product retention.
--
-- Run the whole query in BigQuery Studio. No destination table or billing account is required.
-- Example: Sep-Oct 2026 acquisition cohorts, observed through Nov 30, 2026.
-- To change dates, update settings AND the literal _TABLE_SUFFIX range below.
-- Include one extra daily table at either end for export-calendar/UTC boundaries.
-- Keep horizon_weeks between 1 and 32. Weeks 0..7 represent 56 calendar days.
-- Output grain: acquisition week x first-user channel x country x OS x browser
--               x device language x elapsed week.
-- Cohort size is repeated across weeks; do not sum it across elapsed weeks.

WITH
  settings AS (
    SELECT
      DATE '2026-09-01' AS cohort_start_date,
      DATE '2026-10-31' AS cohort_end_date,
      DATE '2026-11-30' AS observation_end_date,
      8 AS horizon_weeks
  ),

  -- A conservative completeness check: all daily tables in the requested
  -- observation range plus boundary days must be present. Presence alone
  -- does not prove that the contents of a table are complete.
  available_dates AS (
    SELECT SAFE.PARSE_DATE('%Y%m%d', SUBSTR(table_name, 8)) AS export_date
    FROM `ga4dataform-demo-public.analytics_770000002.INFORMATION_SCHEMA.TABLES`
    WHERE REGEXP_CONTAINS(table_name, r'^events_[0-9]{8}$')
      AND table_type = 'BASE TABLE'
  ),
  coverage AS (
    SELECT COUNTIF(a.export_date IS NULL) AS missing_export_days
    FROM settings AS s
    CROSS JOIN UNNEST(GENERATE_DATE_ARRAY(
      DATE_SUB(s.cohort_start_date, INTERVAL 1 DAY),
      DATE_ADD(s.observation_end_date, INTERVAL 1 DAY)
    )) AS expected_date
    LEFT JOIN available_dates AS a ON a.export_date = expected_date
  ),

  -- Keep every event type while establishing the cohort. Extract parameters
  -- as a scalar STRUCT, not a row-producing join to repeated event_params.
  source_events AS (
    SELECT
      NULLIF(TRIM(e.user_pseudo_id), '') AS user_pseudo_id,
      e.event_timestamp,
      DATE(TIMESTAMP_MICROS(e.event_timestamp)) AS activity_date,
      IF(e.user_first_touch_timestamp > 0,
         e.user_first_touch_timestamp, NULL) AS first_touch_timestamp,
      e.event_name,
      COALESCE(NULLIF(TRIM(e.geo.country), ''), 'Unknown') AS country,
      COALESCE(NULLIF(TRIM(e.device.operating_system), ''), 'Unknown') AS os,
      COALESCE(NULLIF(TRIM(e.device.web_info.browser), ''), 'Unknown') AS browser,
      COALESCE(NULLIF(LOWER(LEFT(TRIM(e.device.language), 2)), ''), 'Unknown') AS device_language,
      LOWER(TRIM(COALESCE(e.traffic_source.source, ''))) AS traffic_source,
      LOWER(TRIM(COALESCE(e.traffic_source.medium, ''))) AS traffic_medium,
      LOWER(TRIM(COALESCE(e.traffic_source.name, ''))) AS campaign_name,
      IF(e.event_name = 'purchase',
        (SELECT AS STRUCT
          MAX(IF(p.key = 'transaction_id', NULLIF(TRIM(p.value.string_value), ''), NULL)) AS transaction_id,
          MAX(IF(p.key = 'currency', UPPER(NULLIF(TRIM(p.value.string_value), '')), NULL)) AS currency,
          MAX(IF(p.key = 'value', COALESCE(
            SAFE_CAST(p.value.int_value AS NUMERIC),
            SAFE_CAST(p.value.double_value AS NUMERIC),
            SAFE_CAST(p.value.float_value AS NUMERIC)), NULL)) AS amount,
          COUNTIF(p.key = 'transaction_id') AS id_key_count,
          COUNTIF(p.key = 'currency') AS currency_key_count,
          COUNTIF(p.key = 'value') AS value_key_count
         FROM UNNEST(e.event_params) AS p),
        NULL) AS purchase_params
    FROM `ga4dataform-demo-public.analytics_770000002.events_*` AS e
    CROSS JOIN settings AS s
    WHERE _TABLE_SUFFIX BETWEEN '20260831' AND '20261201'
      AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
      AND DATE(TIMESTAMP_MICROS(e.event_timestamp))
          BETWEEN s.cohort_start_date AND s.observation_end_date
  ),

  -- First-touch consistency: exclude ambiguous identities rather than
  -- silently assigning them to multiple cohorts. Missing timestamps on
  -- individual later events do not exclude an otherwise consistent user.
  user_touch AS (
    SELECT
      user_pseudo_id,
      MIN(first_touch_timestamp) AS first_touch_timestamp,
      COUNT(DISTINCT first_touch_timestamp) AS distinct_first_touches
    FROM source_events
    WHERE user_pseudo_id IS NOT NULL
    GROUP BY user_pseudo_id
  ),
  candidate_cohort AS (
    SELECT
      e.user_pseudo_id,
      t.first_touch_timestamp,
      DATE(TIMESTAMP_MICROS(t.first_touch_timestamp)) AS first_touch_date,
      DATE_TRUNC(DATE(TIMESTAMP_MICROS(t.first_touch_timestamp)), ISOWEEK) AS cohort_week,
      e.country, e.os, e.browser, e.device_language,
      e.traffic_source, e.traffic_medium, e.campaign_name
    FROM source_events AS e
    JOIN user_touch AS t USING (user_pseudo_id)
    CROSS JOIN settings AS s
    WHERE t.distinct_first_touches = 1
      AND DATE(TIMESTAMP_MICROS(t.first_touch_timestamp))
          BETWEEN s.cohort_start_date AND s.cohort_end_date
      -- Require an observable acquisition-day event at or after first touch.
      AND e.event_timestamp >= t.first_touch_timestamp
      AND e.activity_date = DATE(TIMESTAMP_MICROS(t.first_touch_timestamp))
    QUALIFY ROW_NUMBER() OVER (
      PARTITION BY e.user_pseudo_id
      ORDER BY e.event_timestamp,
        IF(e.event_name = 'first_visit', 0, 1),
        e.country, e.os, e.browser, e.device_language,
        e.traffic_source, e.traffic_medium, e.campaign_name, e.event_name
    ) = 1
  ),

  -- Simplified first-user channel rules, with explicit precedence.
  -- These are custom reporting groups, not GA4 default-channel parity.
  channel_inputs AS (
    SELECT *,
      REGEXP_CONTAINS(traffic_source,
        r'(^|[./_-])(google|bing|yahoo|baidu|duckduckgo|ecosia|yandex|search)([./_-]|$)') AS is_search,
      REGEXP_CONTAINS(traffic_source,
        r'(^|[./_-])(facebook|fb|instagram|linkedin|pinterest|tiktok|twitter|x|reddit|youtube|meta)([./_-]|$)') AS is_social,
      REGEXP_CONTAINS(traffic_medium,
        r'^(cpc|ppc|cpm|cpv|cpa|display|retargeting|paid([_ -].*)?)$') AS is_paid
    FROM candidate_cohort
  ),
  classified_cohort AS (
    SELECT *,
      CASE
        WHEN traffic_source IN ('(direct)', 'direct')
          AND traffic_medium IN ('(none)', 'none', '(not set)', '') THEN 'Direct'
        WHEN REGEXP_CONTAINS(campaign_name, r'cross[-_ ]?network|performance[-_ ]?max|(^|[^a-z])pmax([^a-z]|$)')
          OR traffic_medium = 'cross-network' THEN 'Cross-network'
        WHEN traffic_medium IN ('paid_search', 'paid search', 'paid-search')
          OR (is_search AND is_paid) THEN 'Paid Search'
        WHEN traffic_medium IN ('paid_social', 'paid social', 'paid-social')
          OR (is_social AND is_paid) THEN 'Paid Social'
        WHEN is_paid THEN 'Other Paid'
        WHEN traffic_medium = 'organic' AND is_social THEN 'Organic Social'
        WHEN traffic_medium IN ('social', 'social-network', 'social-media', 'organic_social', 'organic social', 'organic-social')
          THEN 'Organic Social'
        WHEN traffic_medium IN ('organic', 'organic_search', 'organic search', 'organic-search')
          THEN 'Organic Search'
        WHEN traffic_medium = 'email' THEN 'Email'
        WHEN traffic_medium = 'referral' THEN 'Referral'
        WHEN traffic_source IN ('', '(not set)', '(none)')
          AND traffic_medium IN ('', '(not set)', '(none)') THEN 'Unknown'
        ELSE 'Other'
      END AS first_user_channel
    FROM channel_inputs
  ),
  cohort AS (
    SELECT
      user_pseudo_id, first_touch_timestamp, first_touch_date, cohort_week,
      first_user_channel, country, os, browser, device_language,
      DENSE_RANK() OVER (
        ORDER BY cohort_week, first_user_channel, country, os, browser, device_language
      ) AS segment_id
    FROM classified_cohort
  ),
  cohort_sizes AS (
    SELECT
      segment_id, cohort_week, first_user_channel, country, os, browser, device_language,
      COUNT(*) AS acquired_users,
      MAX(first_touch_date) AS latest_first_touch
    FROM cohort
    GROUP BY segment_id, cohort_week, first_user_channel, country, os, browser, device_language
  ),

  -- Purchase validation is performed across the entire selected input,
  -- including users outside the eligible cohort, before cohort attribution.
  -- Identical repeated transaction records count once. Missing or conflicting
  -- ownership/currency/amount, duplicate parameter keys, and non-USD or
  -- negative amounts invalidate a transaction for this USD-only example.
  purchase_events AS (
    SELECT
      user_pseudo_id, event_timestamp,
      purchase_params.transaction_id AS transaction_id,
      purchase_params.currency AS currency,
      purchase_params.amount AS amount,
      COALESCE(
        user_pseudo_id IS NOT NULL
        AND purchase_params.transaction_id IS NOT NULL
        AND purchase_params.id_key_count = 1
        AND purchase_params.currency_key_count = 1
        AND purchase_params.value_key_count = 1
        AND purchase_params.currency = 'USD'
        AND purchase_params.amount >= 0, FALSE
      ) AS is_valid_record
    FROM source_events
    WHERE event_name = 'purchase'
  ),
  transaction_audit AS (
    SELECT
      transaction_id,
      MIN(event_timestamp) AS first_purchase_timestamp,
      ANY_VALUE(user_pseudo_id) AS user_pseudo_id,
      ANY_VALUE(amount) AS amount,
      COUNTIF(NOT is_valid_record) = 0
        AND COUNT(DISTINCT user_pseudo_id) = 1
        AND COUNT(DISTINCT currency) = 1
        AND COUNT(DISTINCT amount) = 1 AS is_valid_transaction
    FROM purchase_events
    WHERE transaction_id IS NOT NULL
    GROUP BY transaction_id
  ),

  -- Aggregate event activity at user/week grain before joining purchases.
  -- Elapsed weeks are seven-day buckets since first touch, not ISO calendar
  -- week differences. Keep commercial events even without a session ID.
  eligible_events AS (
    SELECT
      c.user_pseudo_id, c.segment_id,
      DIV(DATE_DIFF(e.activity_date, c.first_touch_date, DAY), 7) AS elapsed_week,
      e.event_name, e.purchase_params.transaction_id AS transaction_id
    FROM source_events AS e
    JOIN cohort AS c USING (user_pseudo_id)
    CROSS JOIN settings AS s
    WHERE e.event_timestamp >= c.first_touch_timestamp
      AND DATE_DIFF(e.activity_date, c.first_touch_date, DAY)
          BETWEEN 0 AND 7 * s.horizon_weeks - 1
  ),
  user_week_activity AS (
    SELECT
      e.user_pseudo_id, e.segment_id, e.elapsed_week,
      COUNT(*) AS total_events,
      COUNTIF(e.event_name IN ('page_view', 'session_start')) > 0 AS is_website_active,
      COUNTIF(e.event_name IN (
        'view_item_list', 'view_item', 'select_item', 'view_search_results',
        'add_to_cart', 'view_cart', 'begin_checkout', 'add_shipping_info',
        'add_payment_info', 'trial_start', 'purchase', 'newsletter_signup'
      )) > 0 AS is_discovery_or_commercial_active,
      COUNTIF(e.event_name = 'first_visit') AS first_visit_events,
      COUNTIF(e.event_name = 'session_start') AS session_start_events,
      COUNTIF(e.event_name = 'page_view') AS page_view_events,
      COUNTIF(e.event_name = 'user_engagement') AS user_engagement_events,
      COUNTIF(e.event_name = 'scroll') AS scroll_events,
      COUNTIF(e.event_name = 'click') AS click_events,
      COUNTIF(e.event_name = 'view_item_list') AS view_item_list_events,
      COUNTIF(e.event_name = 'view_item') AS view_item_events,
      COUNTIF(e.event_name = 'select_item') AS select_item_events,
      COUNTIF(e.event_name = 'view_search_results') AS view_search_results_events,
      COUNTIF(e.event_name = 'add_to_cart') AS add_to_cart_events,
      COUNTIF(e.event_name = 'view_cart') AS view_cart_events,
      COUNTIF(e.event_name = 'begin_checkout') AS begin_checkout_events,
      COUNTIF(e.event_name = 'add_shipping_info') AS add_shipping_info_events,
      COUNTIF(e.event_name = 'add_payment_info') AS add_payment_info_events,
      COUNTIF(e.event_name = 'trial_start') AS trial_start_events,
      COUNTIF(e.event_name = 'newsletter_signup') AS newsletter_signup_events,
      COUNTIF(e.event_name = 'purchase') AS purchase_events,
      COUNTIF(e.event_name = 'purchase'
        AND NOT COALESCE(t.is_valid_transaction, FALSE)) AS invalid_purchase_events
    FROM eligible_events AS e
    LEFT JOIN transaction_audit AS t ON e.transaction_id = t.transaction_id
    GROUP BY e.user_pseudo_id, e.segment_id, e.elapsed_week
  ),
  user_week_purchases AS (
    SELECT
      c.user_pseudo_id, c.segment_id,
      DIV(DATE_DIFF(DATE(TIMESTAMP_MICROS(t.first_purchase_timestamp)),
        c.first_touch_date, DAY), 7) AS elapsed_week,
      COUNT(*) AS valid_transactions,
      COUNTIF(t.amount > 0) AS paid_transactions,
      SUM(t.amount) AS purchase_value_usd
    FROM transaction_audit AS t
    JOIN cohort AS c USING (user_pseudo_id)
    CROSS JOIN settings AS s
    WHERE t.is_valid_transaction
      AND t.first_purchase_timestamp >= c.first_touch_timestamp
      AND DATE_DIFF(DATE(TIMESTAMP_MICROS(t.first_purchase_timestamp)), c.first_touch_date, DAY)
          BETWEEN 0 AND 7 * s.horizon_weeks - 1
    GROUP BY c.user_pseudo_id, c.segment_id, elapsed_week
  ),
  segment_week_activity AS (
    SELECT
      a.segment_id, a.elapsed_week,
      COUNT(*) AS users_with_any_event,
      COUNTIF(a.is_website_active) AS website_active_users,
      COUNTIF(a.is_discovery_or_commercial_active) AS discovery_or_commercial_users,
      COUNTIF(a.view_item_events > 0) AS product_viewers,
      COUNTIF(a.add_to_cart_events > 0) AS cart_users,
      COUNTIF(a.begin_checkout_events > 0) AS checkout_users,
      COUNTIF(a.trial_start_events > 0) AS trial_starters,
      COUNTIF(a.newsletter_signup_events > 0) AS newsletter_signups,
      COUNTIF(a.purchase_events > 0) AS observed_purchasers,
      COUNTIF(p.paid_transactions > 0) AS validated_paid_purchasers,
      SUM(a.total_events) AS total_events,
      SUM(a.first_visit_events) AS first_visit_events,
      SUM(a.session_start_events) AS session_start_events,
      SUM(a.page_view_events) AS page_view_events,
      SUM(a.user_engagement_events) AS user_engagement_events,
      SUM(a.scroll_events) AS scroll_events,
      SUM(a.click_events) AS click_events,
      SUM(a.view_item_list_events) AS view_item_list_events,
      SUM(a.view_item_events) AS view_item_events,
      SUM(a.select_item_events) AS select_item_events,
      SUM(a.view_search_results_events) AS view_search_results_events,
      SUM(a.add_to_cart_events) AS add_to_cart_events,
      SUM(a.view_cart_events) AS view_cart_events,
      SUM(a.begin_checkout_events) AS begin_checkout_events,
      SUM(a.add_shipping_info_events) AS add_shipping_info_events,
      SUM(a.add_payment_info_events) AS add_payment_info_events,
      SUM(a.trial_start_events) AS trial_start_events,
      SUM(a.newsletter_signup_events) AS newsletter_signup_events,
      SUM(a.purchase_events) AS purchase_events,
      SUM(a.invalid_purchase_events) AS invalid_purchase_events,
      SUM(COALESCE(p.valid_transactions, 0)) AS valid_transactions,
      SUM(COALESCE(p.paid_transactions, 0)) AS paid_transactions,
      SUM(COALESCE(p.purchase_value_usd, NUMERIC '0')) AS purchase_value_usd
    FROM user_week_activity AS a
    LEFT JOIN user_week_purchases AS p
      USING (user_pseudo_id, segment_id, elapsed_week)
    GROUP BY a.segment_id, a.elapsed_week
  ),

  -- Cross join the denominator to all requested weeks, not just weeks
  -- with activity. A mature zero is different from an unobservable week.
  cohort_week_grid AS (
    SELECT
      c.*, elapsed_week,
      DATE_ADD(c.latest_first_touch, INTERVAL (7 * elapsed_week + 6) DAY) AS week_complete_date,
      s.observation_end_date,
      v.missing_export_days,
      DATE_ADD(c.latest_first_touch, INTERVAL (7 * elapsed_week + 6) DAY)
        <= s.observation_end_date AND v.missing_export_days = 0 AS is_mature
    FROM cohort_sizes AS c
    CROSS JOIN settings AS s
    CROSS JOIN coverage AS v
    CROSS JOIN UNNEST(GENERATE_ARRAY(0, s.horizon_weeks - 1)) AS elapsed_week
  )

SELECT
  g.cohort_week,
  FORMAT_DATE('%G-%V', g.cohort_week) AS cohort_year_week,
  g.elapsed_week,
  g.first_user_channel, g.country, g.os, g.browser, g.device_language,
  g.acquired_users,
  g.week_complete_date,
  g.observation_end_date,
  g.missing_export_days,
  g.is_mature,
  IF(g.is_mature, COALESCE(a.users_with_any_event, 0), NULL) AS users_with_any_event,
  IF(g.is_mature, COALESCE(a.website_active_users, 0), NULL) AS website_active_users,
  IF(g.is_mature, SAFE_DIVIDE(COALESCE(a.website_active_users, 0), g.acquired_users), NULL) AS retention_rate,
  IF(g.is_mature, COALESCE(a.discovery_or_commercial_users, 0), NULL) AS discovery_or_commercial_users,
  IF(g.is_mature, COALESCE(a.product_viewers, 0), NULL) AS product_viewers,
  IF(g.is_mature, COALESCE(a.cart_users, 0), NULL) AS cart_users,
  IF(g.is_mature, COALESCE(a.checkout_users, 0), NULL) AS checkout_users,
  IF(g.is_mature, COALESCE(a.trial_starters, 0), NULL) AS trial_starters,
  IF(g.is_mature, COALESCE(a.newsletter_signups, 0), NULL) AS newsletter_signups,
  IF(g.is_mature, COALESCE(a.observed_purchasers, 0), NULL) AS observed_purchasers,
  IF(g.is_mature, COALESCE(a.validated_paid_purchasers, 0), NULL) AS validated_paid_purchasers,
  IF(g.is_mature, COALESCE(a.total_events, 0), NULL) AS total_events,
  IF(g.is_mature, COALESCE(a.first_visit_events, 0), NULL) AS first_visit_events,
  IF(g.is_mature, COALESCE(a.session_start_events, 0), NULL) AS session_start_events,
  IF(g.is_mature, COALESCE(a.page_view_events, 0), NULL) AS page_view_events,
  IF(g.is_mature, COALESCE(a.user_engagement_events, 0), NULL) AS user_engagement_events,
  IF(g.is_mature, COALESCE(a.scroll_events, 0), NULL) AS scroll_events,
  IF(g.is_mature, COALESCE(a.click_events, 0), NULL) AS click_events,
  IF(g.is_mature, COALESCE(a.view_item_list_events, 0), NULL) AS view_item_list_events,
  IF(g.is_mature, COALESCE(a.view_item_events, 0), NULL) AS view_item_events,
  IF(g.is_mature, COALESCE(a.select_item_events, 0), NULL) AS select_item_events,
  IF(g.is_mature, COALESCE(a.view_search_results_events, 0), NULL) AS view_search_results_events,
  IF(g.is_mature, COALESCE(a.add_to_cart_events, 0), NULL) AS add_to_cart_events,
  IF(g.is_mature, COALESCE(a.view_cart_events, 0), NULL) AS view_cart_events,
  IF(g.is_mature, COALESCE(a.begin_checkout_events, 0), NULL) AS begin_checkout_events,
  IF(g.is_mature, COALESCE(a.add_shipping_info_events, 0), NULL) AS add_shipping_info_events,
  IF(g.is_mature, COALESCE(a.add_payment_info_events, 0), NULL) AS add_payment_info_events,
  IF(g.is_mature, COALESCE(a.trial_start_events, 0), NULL) AS trial_start_events,
  IF(g.is_mature, COALESCE(a.newsletter_signup_events, 0), NULL) AS newsletter_signup_events,
  IF(g.is_mature, COALESCE(a.purchase_events, 0), NULL) AS purchase_events,
  IF(g.is_mature, COALESCE(a.invalid_purchase_events, 0), NULL) AS invalid_purchase_events,
  IF(g.is_mature, COALESCE(a.valid_transactions, 0), NULL) AS valid_transactions,
  IF(g.is_mature, COALESCE(a.paid_transactions, 0), NULL) AS paid_transactions,
  IF(g.is_mature, COALESCE(a.purchase_value_usd, NUMERIC '0'), NULL) AS purchase_value_usd,
  IF(g.is_mature, SAFE_DIVIDE(COALESCE(a.purchase_value_usd, NUMERIC '0'), g.acquired_users), NULL) AS purchase_value_per_acquired_user_usd
FROM cohort_week_grid AS g
LEFT JOIN segment_week_activity AS a USING (segment_id, elapsed_week)
ORDER BY g.cohort_week, g.elapsed_week, g.first_user_channel, g.country,
  g.os, g.browser, g.device_language;
