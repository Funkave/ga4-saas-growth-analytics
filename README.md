# GA4 SaaS Growth Analytics

A BigQuery SQL portfolio project demonstrating analytical methods developed during my professional experience in SaaS growth and product analytics.

The project adapts two complementary analytical methods from my professional experience to a public dataset: weekly acquisition cohorts and user behaviour over time. It transforms raw GA4 events into reporting-ready data for evaluating acquisition quality, returning visitor behaviour and commercial conversion.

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
| [`sql/weekly_cohort_analysis.sql`](sql/weekly_cohort_analysis.sql) | Baseline acquisition cohort, elapsed-week website retention, event counts and commercial metrics by stable first-touch dimensions |
| `sql/user_behaviour_analysis.sql` | User-level behaviour, observed event totals, retrospective behavioural flags and conversions over a fixed observation window |

Both scripts will use native GoogleSQL, with CTEs for readability and explicit date settings for reproducibility. Supporting exploration queries and validation checks will document the underlying data and test the results.

## Run the baseline

Copy the complete weekly cohort SQL file into BigQuery Studio and run it using GoogleSQL in the US processing location. Check estimated bytes processed before execution. No destination table is required.

The default example covers September 2026 acquisitions, observed through November 30, 2026, with eight elapsed weeks (0–7). The settings CTE and literal daily-table suffix range must both be updated if dates change. Verify daily export availability before running: the baseline assumes complete source coverage.

The query assigns a single acquisition-day record to each eligible pseudonymous identity, joins its subsequent activity and produces cohort-week metrics segmented by first-user channel, country, OS, browser and device language. Only identities with enough calendar follow-up for the entire requested horizon are included. A zero indicates no qualifying activity in that week, conditional on complete source coverage. Retention uses page views or session starts; week 0 is initial-week website activity.

The output includes counts for all 18 observed event types. USD purchase event value is a raw sum, not deduplicated transaction revenue. Cohort denominators repeat each week: to roll up retention at one elapsed week, sum website-active users and divide by summed acquired users. Do not sum denominators across weeks or average segment retention percentages without weights.

## Development approach and AI disclosure

The business questions, original analytical approach and professional experience are mine. This portfolio baseline was generated with ChatGPT assistance from those requirements, using public data; it is not the original employer SQL or a claim of unaided authorship.

The baseline intentionally keeps the query compact. The proposed enhanced implementation was developed earlier in a separate branch, and remains available for later incremental improvements: transaction deduplication, first-touch consistency diagnostics, table coverage checks and maturity-aware reporting. The Git history records the actual order of development, rather than suggesting the baseline predates AI assistance.

The [architecture document](docs/architecture.md) describes the target methodology, including enhancements not yet implemented in the baseline. The user behaviour script is planned separately.

## Documentation

- [Event dictionary](docs/event_dictionary.md): observed events, relevant parameters and limitations.
- [SQL architecture and methodology](docs/architecture.md): metric definitions, scope and validation plan.

## Data and privacy

This is a new personal implementation based on public data and general analytical methods. It does not publish former employer code, data, custom instrumentation or infrastructure identifiers.

## Project status

Under development. The AI-assisted baseline weekly cohort query is implemented; BigQuery execution and result validation are pending. Enhanced cohort safeguards, the user behaviour query and supporting exploration/validation files are not included in this baseline.
