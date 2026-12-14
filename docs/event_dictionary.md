# Event dictionary

## Source and evidence

Default source: `ga4dataform-demo-public.analytics_770000003.events_*` (EU). Historical exploration source: `ga4dataform-demo-public.analytics_770000002.events_*` (US) ([provider documentation](https://ga4dataform.com/public-ga4-dataset/)). This is synthetic software ecommerce website data, not a production SaaS application export.

The following historical US event and parameter inventories are preserved as development evidence; the final EU and US cohort validation summaries matched, but the complete inventories were not independently rerun in EU. The event inventory covers November 1–30, 2026, using daily table suffixes. All 18 events below were observed on all 30 days. Counts are raw event counts and distinct non-null `user_pseudo_id` values per event, respectively. They are overlapping populations, not a sequential funnel.

## Observed events

| Event | Analytical category | Events | Identified users |
| --- | --- | ---: | ---: |
| first_visit | Acquisition | 46,558 | 41,015 |
| session_start | Visit activity | 152,170 | 71,056 |
| page_view | Visit activity | 278,323 | 71,801 |
| user_engagement | Visit activity | 79,041 | 47,693 |
| scroll | Interaction | 61,748 | 35,532 |
| click | Interaction | 3,295 | 2,803 |
| view_item_list | Product discovery | 61,216 | 36,819 |
| view_item | Product discovery | 80,509 | 43,669 |
| select_item | Product discovery | 23,287 | 17,488 |
| view_search_results | Product discovery | 14,233 | 11,383 |
| add_to_cart | Commercial intent | 26,414 | 19,520 |
| view_cart | Commercial intent | 16,271 | 12,578 |
| begin_checkout | Checkout | 9,299 | 7,492 |
| add_shipping_info | Checkout | 9,299 | 7,492 |
| add_payment_info | Checkout | 9,299 | 7,492 |
| trial_start | Trial conversion (custom) | 5,492 | 4,548 |
| purchase | Purchase conversion | 6,786 | 5,658 |
| newsletter_signup | Lead conversion (custom) | 2,707 | 2,355 |

These analytical categories are project definitions, not official GA4 channel or event groupings. Trial starts are not equivalent to account registration, and newsletter signups are not paid conversions.

## Relevant parameters

A second November inventory inspected nested `event_params` for `trial_start`, `purchase`, `view_item`, `begin_checkout` and `newsletter_signup`.

| Parameter | Observed type | Use / finding |
| --- | --- | --- |
| transaction_id | STRING | 6,786 occurrences and 6,786 distinct strings on purchases; validate uniqueness across the full analysis window |
| value | INT64 | 91 distinct values on purchase events; use only purchase values for revenue; support other numeric slots if present |
| currency | STRING | USD observed on purchase, view_item and begin_checkout |
| page_location | STRING | Ten distinct URLs on trial_start and view_item; product-page preference proxy |
| page_title | STRING | Ten distinct titles on trial_start and view_item; examples include plans, add-ons and services |
| ga_session_id | INT64 | Missing on some inspected events; not a globally unique identifier |
| ga_session_number | INT64 | Available on inspected event types but not every purchase |
| engagement_time_msec | INT64 | Available on inspected event types; optional engagement measure |
| session_engaged | STRING | Observed 0/1 values |

Use scalar parameter extraction without multiplying raw event rows. Missing or duplicate keys should be checked. Product-page URLs and titles are context, not proof of actual plan adoption or usage. The nested `items` array has not been inventoried and item-level revenue or subscription analysis is outside the first implementation.

## Analytical use

- Acquisition: derive first touch from `user_first_touch_timestamp` rather than counting first_visit events.
- Website retention: observed return activity in an elapsed week; count distinct identifiable users with a page_view or session_start. Week 0 is initial-week website activity, not product activation. Keep a separate optional count of users with commercial or discovery activity.
- Behaviour: count observed discovery, cart, checkout, trial, purchase and newsletter events; derive retrospective flags such as ever_viewed_item, ever_started_trial and ever_purchased within a defined window.
- Commercial outcomes: report trial starters, purchasers, validated transaction counts and purchase value separately. Do not equate transactions with subscriptions or recurring revenue.
- Language: retain device language as a segmentation attribute; no content-language or in-product feature-use data is established.

## Data quality considerations

- The three checkout-stage events have identical event and user totals. This may reflect generator logic; counts alone cannot establish event sequences or abandonment.
- first_visit events exceed distinct identified users. Repeated events, null identifiers or both may explain this; check before drawing conclusions.
- Some purchases have missing session/page parameters. Do not require these fields to identify purchases.
- No explicit trial duration or subscription status was found in the inspected event parameters.
- The event and parameter inventories are exploratory query results supplied by the project author, not independent validation of the full dataset.

## References

- [Public dataset documentation](https://ga4dataform.com/public-ga4-dataset/)
- [GA4 BigQuery export schema](https://support.google.com/analytics/answer/7029846)
- [GA4 recommended events](https://developers.google.com/analytics/devguides/collection/ga4/reference/events)
