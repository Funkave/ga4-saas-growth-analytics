# GA4 SaaS Growth Analytics

A BigQuery SQL portfolio project demonstrating analytical methods developed during my professional experience in SaaS growth and product analytics.

The project adapts my professional weekly acquisition cohort methodology to a public dataset. It transforms raw GA4 events into reporting-ready data for evaluating acquisition quality, returning visitor behaviour and commercial conversion.

## Business objectives

- Compare weekly retention across acquisition channels, countries, operating systems, browsers and device languages.
- Measure product discovery, trial starts, checkout activity and purchases within acquisition cohorts.
- Identify behavioural differences between user segments and quantify observed purchase revenue.

## Dataset

The source is the [Superform Labs / GA4Dataform public GA4 dataset](https://ga4dataform.com/public-ga4-dataset/):

```text
ga4dataform-demo-public.analytics_770000003.events_*
```

This is externally generated synthetic event-level data for a software ecommerce website, using the GA4 BigQuery export schema. The selected dataset is the EU version; query and destination dataset locations must match. See the provider for access terms and dataset availability. The US counterpart (analytics_770000002) was used during development; the final validation summary matched exactly in both regions. Purchase amounts remain in USD regardless of processing region.

The project measures website engagement and commercial behaviour, not actual in-product usage, subscription retention, churn or MRR. Pseudonymous GA4 user identities are not necessarily unique people.

## SQL scripts

| Script | Purpose |
| --- | --- |
| [`sql/weekly_cohort_analysis.sql`](sql/weekly_cohort_analysis.sql) | Acquisition cohorts, elapsed-week website retention, event counts and commercial metrics by stable first-touch dimensions |

The query uses native GoogleSQL, with CTEs for readability and explicit date settings for reproducibility. Supporting validation checks document the tested output conditions.

## Run the weekly cohort query

Copy the complete weekly cohort SQL file into BigQuery Studio and run it using GoogleSQL in the EU processing location. Check estimated bytes processed before execution. No destination table is required.

The default example covers September–October 2026 acquisitions, observed through November 30, 2026, with eight elapsed weeks (0–7). Update the settings CTE, literal daily-table suffix range and test dates if changing dates. Run the coverage check in [tests/validation.sql](tests/validation.sql) before interpreting results; the main query assumes complete daily export coverage.

The query assigns a single acquisition-day record to each eligible pseudonymous identity, joins its subsequent activity and produces cohort-week metrics segmented by first-user channel, country, OS, browser and device language. Recent cohorts are included; a week is mature only when every identity in the segment has had the opportunity to finish that elapsed week. Immature metrics are NULL; a mature zero indicates no qualifying activity, conditional on complete source coverage. Retention uses page views or session starts; week 0 is initial-week website activity.

The output includes counts for all 18 observed event types. Raw USD purchase event value is retained alongside validated, deduplicated USD transaction count and value. Duplicate valid purchases are counted once at the earliest recorded timestamp in the selected input; missing or ambiguous transaction identifiers, ownership, amounts, duplicate parameter keys and non-USD records are excluded from validated revenue. Cohort denominators repeat each week: to roll up retention at one elapsed week, sum website-active users and divide by summed acquired users. Do not sum denominators across weeks or average segment retention percentages without weights.

## Development approach and AI disclosure

The business questions, original analytical approach and professional experience are mine. This portfolio baseline was generated with ChatGPT assistance from those requirements, using public data; it is not the original employer SQL or a claim of unaided authorship.

The baseline intentionally keeps the query compact. A more extensive AI-assisted implementation was developed earlier in [PR #3](https://github.com/Funkave/ga4-saas-growth-analytics/pull/3). Selected improvements are now introduced in separate commits: transaction deduplication, maturity-aware reporting and reproducible validation. First-touch consistency diagnostics and full source reconciliation remain future work. The Git history records the actual order of development, rather than suggesting the baseline predates AI assistance.

The [architecture document](docs/architecture.md) describes the target methodology, including enhancements not yet implemented in the current query. A separate user behaviour query (V2) is deferred and is not required for this portfolio release.

## Documentation

- [Event dictionary](docs/event_dictionary.md): observed events, relevant parameters and limitations.
- [SQL architecture and methodology](docs/architecture.md): metric definitions, scope and validation plan.
- [Validation results](docs/validation_results.md): baseline evidence, final BigQuery PASS result and limitations.
- [Validation SQL](tests/validation.sql): reusable source coverage and output integrity checks.

## Data and privacy

This is a new personal implementation based on public data and general analytical methods. It does not publish former employer code, data, custom instrumentation or infrastructure identifiers.

## Project status

V1 implementation and output validation are complete. On December 14, 2026, the author ran the combined BigQuery validation separately in US and EU, with identical summaries: 91,912 result rows, 71,714 acquired pseudonymous identities, and zero failures across the tested checks. Source table presence and internal consistency were verified; independent raw-source reconciliation and targeted edge-case tests remain outside this release.
