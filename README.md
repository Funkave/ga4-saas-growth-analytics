# GA4 SaaS Growth Analytics

A BigQuery SQL portfolio project demonstrating analytical methods developed during my professional experience in SaaS growth and product analytics.

The project independently implements two complementary analyses: weekly acquisition cohorts and user behaviour over time. It transforms raw GA4 events into reporting-ready data for evaluating acquisition quality, returning visitor behaviour and commercial conversion.

## Business objectives

- Compare weekly retention across acquisition channels, countries, operating systems, browsers and device languages.
- Measure product discovery, trial starts, checkout activity and purchases within acquisition cohorts.
- Identify behavioural differences between user segments and quantify observed purchase revenue.

## Dataset

The source is the [Superform Labs / GA4Dataform public GA4 dataset](https://ga4dataform.com/public-ga4-dataset/):

```text
ga4dataform-demo-public.analytics_770000002.events_*
```

This is externally generated synthetic event-level data for a software ecommerce website, using the GA4 BigQuery export schema. The selected dataset is the US version; query and destination dataset locations must match. See the provider for access terms and dataset availability.

The project measures website engagement and commercial behaviour, not actual in-product usage, subscription retention, churn or MRR. Pseudonymous GA4 user identities are not necessarily unique people.

## SQL scripts

| Script | Purpose |
| --- | --- |
| [`sql/weekly_cohort_analysis.sql`](sql/weekly_cohort_analysis.sql) | Acquisition cohort, elapsed-week retention, event counts and commercial metrics by stable first-touch dimensions |
| `sql/user_behaviour_analysis.sql` | User-level behaviour, observed event totals, retrospective behavioural flags and conversions over a fixed observation window |

Both scripts will use native GoogleSQL, with CTEs for readability and explicit date settings for reproducibility. Supporting exploration queries and validation checks will document the underlying data and test the results.

## Run the weekly cohort query

1. Open [BigQuery Studio](https://console.cloud.google.com/bigquery) in your own Google Cloud project.
2. Copy the full contents of [weekly_cohort_analysis.sql](sql/weekly_cohort_analysis.sql) into a new query. Select US as the processing location; use no destination table for the first run.
3. Review the query's estimated bytes processed before executing.
4. The example uses September–October 2026 acquisition cohorts, an observation cutoff of November 30, 2026 and eight elapsed weeks (0–7). To change dates, edit both the settings CTE and the literal _TABLE_SUFFIX range, including the boundary days.
5. Check missing_export_days and is_mature. The coverage check is conservative: if any daily table in the requested scan range is absent, all metrics remain NULL until coverage is resolved. Table presence does not establish row-level completeness.
6. Review mature cohort rows first. Retention is a fraction between 0 and 1. For a channel/cohort rollup at a single elapsed week, divide summed website_active_users by summed acquired_users over mature segments only. Never sum retention rates or cohort sizes across elapsed weeks.

Raw purchase events and observed purchasers are distinct from validated transactions and paid purchasers. Purchase revenue is USD only; duplicate or inconsistent transaction records are handled conservatively within the selected input window. Missing identifiers and inconsistent first-touch records are excluded from the cohort, with separate exclusion-count diagnostics planned for validation.

## Documentation

- [Event dictionary](docs/event_dictionary.md): observed events, relevant parameters and limitations.
- [SQL architecture and methodology](docs/architecture.md): metric definitions, scope and validation plan.

## Data and privacy

This is a new personal implementation based on public data and general analytical methods. It does not publish former employer code, data, custom instrumentation or infrastructure identifiers.

## Project status

Under development. The weekly cohort query has been implemented and is awaiting BigQuery execution and validation. The user behaviour query and supporting exploration/validation files are planned.
