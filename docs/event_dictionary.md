# Event dictionary (v0.1 proposal)

## Scope

A fictional web-based productivity workspace with multilingual content. This is a new illustrative taxonomy, not an export or mapping of any employer's instrumentation. The input is a deliberately small subset of GA4's daily BigQuery event export schema. All demo values are synthetic.

## Events

| Event | GA4 type | Trigger | Required demo parameters |
| --- | --- | --- | --- |
| first_visit | Automatically collected | First observed website visit | None |
| session_start | Automatically collected | Session starts | ga_session_id |
| page_view | Automatically collected | Page loads or eligible history change | page_location (fictional URLs) |
| user_engagement | Automatically collected | GA4 engagement signal | None |
| sign_up | Recommended | Account creation succeeds | method (optional in GA4; required in demo) |
| login | Recommended | Successful sign-in | method (optional in GA4; required in demo) |
| tutorial_complete | Recommended | User finishes onboarding tutorial | None |
| begin_checkout | Recommended | User starts checkout | currency, value, items (use GA4 ecommerce item structure) |
| purchase | Recommended | Successful web payment | transaction_id, currency, value, items (use GA4 ecommerce item structure) |
| workspace_item_created | Illustrative custom | Item successfully created | content_language (nullable if not applicable) |
| feature_used | Illustrative custom | Successful meaningful feature use | feature_name, content_language (nullable if not applicable) |
| workspace_item_exported | Illustrative custom | Item successfully exported | content_language (nullable if not applicable) |

The demo is web-only and does not model mobile in-app purchases, browser-extension installs, refunds or recurring billing. Automatically collected events are simulated only for test data, not manually re-instrumented in a real property.

## Parameters and example values

| Parameter | Type | Example | Notes |
| --- | --- | --- | --- |
| ga_session_id | INT64 | 1704067200 | Scoped to a pseudonymous user; not globally unique |
| method | STRING | email, google | GA4 recommended parameter |
| feature_name | STRING | organise, translate, summarise | Illustrative, extensible feature vocabulary |
| content_language | STRING | en, fr, de, es | Lowercase language code; distinct from device language |
| transaction_id | STRING | demo-txn-0001 | Unique synthetic transaction identifier |
| currency | STRING | EUR | ISO 4217; demo uses EUR only |
| value | Numeric | 12.00 | Transaction amount; not recurring revenue |
| items | REPEATED RECORD | synthetic plan item | GA4 ecommerce item array, not an event_params key |

Extract known scalar parameters from the repeated event_params array without increasing the event row count. Accept unknown events and unknown feature values for inspection; do not silently relabel them. Missing required values or duplicate parameter keys should be flagged in data quality checks. No email addresses, real document text, real IDs or company-specific tracking names.

## Analytical definitions

- Acquisition population: distinct non-null user_pseudo_id values whose recorded first-touch date is within the cohort range and whose first-touch record is observable in the selected input. These are pseudonymous browser/device identities, not guaranteed unique people.
- Qualifying product activity: workspace_item_created, feature_used, workspace_item_exported. Page views, sessions, sign-ups, logins, tutorials and purchases are separately measured but do not alone count as meaningful product retention.
- Activation: at least one qualifying product activity within the first seven days (days 0–6).
- Feature adoption: distinct users with a feature_used event, broken down by feature and optional content language; report observation window explicitly.
- Conversion: first observed sign-up and first valid paid purchase within 30 days (days 0–29) after first touch. Report separately. Purchase counts use unique nonblank transaction IDs. Do not equate purchases to subscriptions or MRR.
- Retention: distinct cohort users with qualifying product activity in an elapsed seven-day bucket divided by the full eligible acquisition cohort. See architecture.md for time and censoring rules.

## Official references

- [GA4 BigQuery export schema](https://support.google.com/analytics/answer/7029846)
- [Automatically collected events](https://support.google.com/analytics/answer/9234069)
- [Recommended events](https://developers.google.com/analytics/devguides/collection/ga4/reference/events)
- [Custom and recommended event setup](https://developers.google.com/analytics/devguides/collection/ga4/events)
