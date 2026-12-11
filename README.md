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

## Planned SQL scripts

| Script | Purpose |
| --- | --- |
| `sql/weekly_cohort_analysis.sql` | Acquisition cohort, elapsed-week retention, event counts and commercial metrics by stable first-touch dimensions |
| `sql/user_behaviour_analysis.sql` | User-level behaviour, observed event totals, retrospective behavioural flags and conversions over a fixed observation window |

Both scripts will use native GoogleSQL, with CTEs for readability and explicit date settings for reproducibility. Supporting exploration queries and validation checks will document the underlying data and test the results.

## Documentation

- [Event dictionary](docs/event_dictionary.md): observed events, relevant parameters and limitations.
- [SQL architecture and methodology](docs/architecture.md): metric definitions, scope and validation plan.

## Data and privacy

This is a new personal implementation based on public data and general analytical methods. It does not publish former employer code, data, custom instrumentation or infrastructure identifiers.

## Project status

Under development. Initial dataset exploration has been performed; the two main SQL scripts and validation are planned, not yet implemented.
