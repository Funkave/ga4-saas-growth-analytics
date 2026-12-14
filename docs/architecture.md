# SQL architecture and methodology

## Scope

The current release contains one principal GoogleSQL script, following the general analytical approach of my professional cohort analysis work. A separate behaviour analysis script (V2) is deferred. Use the existing public software ecommerce GA4 dataset, not a new simulated SaaS application or a universal analytics framework. No external framework or orchestration is required.

## Repository layout (planned)

```text
README.md
docs/event_dictionary.md
docs/architecture.md
sql/weekly_cohort_analysis.sql
sql/user_behaviour_analysis.sql
exploration/event_inventory.sql
exploration/event_parameters.sql
exploration/returning_user_behaviour.sql
tests/validation.sql
```

The weekly cohort script and output-validation SQL are implemented and the final V1 output passed the combined BigQuery validation. The layout above includes deferred possibilities, not release requirements. See [validation results](validation_results.md) for evidence and outstanding checks.

## Common source and cohort logic

Use `ga4dataform-demo-public.analytics_770000003.events_*` (EU). Restrict daily table suffixes to an explicit date range; exclude intraday tables. Set cohort start/end, observation cutoff and observation horizon explicitly. Use fixed dates in the documented example so results can be reproduced. The maximum usable horizon depends on actual table coverage, including complete observation and any missing days.

- Build the eligible cohort before filtering to engagement events. One row per non-null `user_pseudo_id` with a valid first-touch timestamp in the cohort range and observable first-touch day in the source; flag inconsistent timestamps and exclusions.
- Assign ISO acquisition week (Monday start), first-user channel, country, OS, browser and device language from a single deterministic earliest observed acquisition record per user. Do not group the raw events by changing device or geography before joining them back to users. Preserve unknown dimensions.
- Classify first-user acquisition using normalized `traffic_source.source`, `medium` and `name`, with documented precedence for Direct, Paid Search, Paid Social, Cross-network (where identifiable), Other Paid, Organic Search, Organic Social, Email, Referral, Other and Unknown. This is a simplified custom classification, not GA4 default-channel parity or session attribution.
- Derive UTC dates from event/first-touch timestamps consistently; table suffix dates follow the export calendar, so allow boundary-day coverage when necessary. Exclude events earlier than first touch or after the observation cutoff.
- Use scalar extraction for needed nested parameters; never multiply the event count through repeated joins. Distinguish device language from content language.

## Script 1: weekly_cohort_analysis.sql

Current implementation: the compact baseline plus selected AI-assisted transaction and maturity improvements. The main query uses deterministic acquisition-day selection; first-touch conflict diagnostics are still planned. Source coverage is checked separately in tests/validation.sql, so calendar maturity in the main query is conditional on complete export coverage.

The central cohort query. CTEs: source and settings, eligible cohort, event extraction, user-week activity, cohort/week aggregation and final reporting output.

- Cohort labels use ISO acquisition weeks. Elapsed week = DIV(DATE_DIFF(activity_date, first_touch_date, DAY), 7), with nonnegative differences only. Week 0 is days 0–6, week 1 is days 7–13. A configurable 32-week horizon means weeks 0–31 (224 days); begin with eight weeks (0–7), consistent with the exploratory 56-day window.
- Group output by acquisition week, elapsed week and stable first-touch segmentation dimensions. A separate cohort/channel rollup can be computed without summing across overlapping behavioural flags.
- Report acquired users (denominator), distinct website-active users, retention rate, discovery and commercial event counts, distinct trial starters and purchasers, valid transaction counts and purchase value. Website activity means page_view or session_start; commercial events can be measured even when a session ID is absent.
- Build a cohort/week grid, retaining users without qualifying activity in the denominator. A cohort segment is mature when its latest first-touch date plus (7 * week_index + 6) days is on or before the observation cutoff and source coverage is complete. Mature weeks without activity are zero; incomplete weeks have NULL metrics and a maturity indicator. Week 0 represents initial-week activity.
- Retention = website-active users / eligible acquired users. This is elapsed-week website retention, not subscription or in-product retention. Weekly distinct user counts cannot be summed to infer total unique users across weeks.

## Deferred script 2: user_behaviour_analysis.sql

A complementary user-level behavioural query. CTEs: source and settings, eligible cohort, event extraction, user aggregation and final reporting output.

- One row per eligible pseudonymous user, retaining the same acquisition attributes.
- Use a configurable fixed first-N-day observation window; initially 56 days (days 0–55) with complete follow-up only, to compare users fairly. No activity after the window or before acquisition.
- Include active days/weeks, event totals for product discovery, cart, checkout, trial_start, purchase and newsletter_signup, and retrospective ever_* indicators for selected event types within that window.
- Include first observed trial and purchase timestamps or days since acquisition, distinct validated purchase transactions and purchase value. Product page context can describe observed preferences without equating page views to actual feature use.
- Flags describe behaviour over the whole selected window; they contain future information relative to earlier weeks. They are not prospective predictors or causal drivers of retention. For any future prediction use only information known at the prediction cutoff.
- Keep event counts separate from distinct user conversion counts. Aggregate the output in BigQuery or Looker Studio for reporting if needed.

## Purchase handling

Extract purchase transaction_id, currency and numeric value. Deduplicate valid nonblank transaction IDs deterministically across the selected input before joining to user metrics; flag inconsistent transaction ownership, amounts or currencies and exclude ambiguous records from validated revenue. Track missing or invalid IDs/values separately from raw event totals. Use USD for the documented example, verify currency and avoid summing different currencies without conversion. Do not treat gross observed purchase value as net revenue, MRR or LTV. CAC and ROAS are outside scope without ad spend.

## Exploration evidence and validation

The November 2026 event inventory identified 18 events, including trial_start and purchase. A separate returning-activity exploration on the historical US counterpart (`analytics_770000002`) returned 129,248 user identities with eight weeks of observation, of which 78,920 were active in at least two distinct weeks (61.06%). This used all events and is not the final retention definition. Reproduce the query and record its actual date bounds before using those figures as benchmark outputs.

Planned tests:

- Source date coverage and missing/null user identifiers, first-touch timestamps and parameter keys.
- Exactly one cohort row and one behaviour row per eligible user; no many-to-many join inflation.
- No negative or post-cutoff activity; one row per user/week before cohort aggregation.
- Retained users never exceed eligible acquired users; rates lie in [0,1]; zero is distinguishable from immature NULL.
- Event totals reconcile to eligible raw events under the same date and event filters; transaction deduplication prevents revenue inflation.
- Compare a small hand-checked sample of users and cohort groups against raw events; investigate identical checkout counts and first_visit discrepancies without assuming sequential funnels.

## Execution

Run each principal script independently in BigQuery after setting dates and the query location to EU for the selected public dataset. If saving results, use a user-owned destination dataset in the same location. The earlier US source was validated separately; the EU validation produced an identical aggregate summary. Currency remains USD. Keep employer identifiers and code, credentials and non-public data out of Git history. The baseline was executed and checked using exported results. The incremental implementation passed the combined BigQuery output and source-table presence checks on December 14, 2026; see [validation results](validation_results.md) for scope and limitations.
