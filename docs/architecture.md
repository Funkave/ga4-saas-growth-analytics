# SQL architecture (v0.1 proposal)

## Design principles

Use GoogleSQL in BigQuery, no external orchestration or dbt dependency for the first release. Build a repeatable, testable flow from raw event data to reporting tables. The demo uses a fictional web product, synthetic data and public GA4 schema documentation, not employer code or datasets.

## Proposed repository layout

```text
README.md
docs/event_dictionary.md
docs/architecture.md
sample_data/generate_sample_events.sql
sql/01_normalise_events.sql
sql/02_user_cohorts.sql
sql/03_user_week_activity.sql
sql/04_weekly_retention.sql
sql/05_feature_adoption.sql
sql/06_conversion_analysis.sql
tests/validate_models.sql
```

Only the two design documents are delivered in this change. The SQL files and tests are planned.

## Models and grain

| Model | Input | Output grain | Purpose |
| --- | --- | --- | --- |
| normalised_events | Raw daily GA4 event tables or synthetic equivalent | One row per input event | Extract scalar parameters and first-user traffic fields; preserve cardinality |
| user_cohorts | normalised_events | One row per eligible user_pseudo_id | Assign first-touch date, ISO cohort week, first-user channel and stable first-touch dimensions |
| user_week_activity | normalised_events + user_cohorts | One row per user and elapsed week with qualifying activity | Count product events without multiplying rows |
| weekly_retention | user_cohorts + user_week_activity | Cohort week, first-user channel, elapsed week | Eligible cohort size, retained users and retention rate; include observed zeroes |
| feature_adoption | normalised_events + user_cohorts | Cohort week, channel, feature, content language | Distinct adopters, activity count; document observation window |
| conversion_analysis | normalised_events + user_cohorts | Cohort week and channel | 7-day activation, 30-day sign-up and purchase conversion; deduplicated transactions and currency-specific revenue |

Country, device category, OS, browser and device language are stable first-touch attributes in user_cohorts, available for later optional reporting segments. Avoid grouping raw event rows into multiple competing cohort assignments. Select one deterministic earliest observed first-touch event per user; flag missing or conflicting first-touch values. Exclude null user identifiers from user-level models and report exclusions. No cross-device identity stitching in v1.

## Time and retention contract

- Explicit cohort_start_date, cohort_end_date and observation_end_date (inclusive); UTC date derived from microsecond event timestamps. Demo dates are fixed for reproducibility. Production property-timezone differences must be documented before adaptation.
- Use only finalized daily export tables, not overlapping intraday exports; read sufficient history to observe first-touch records for the selected cohort. Do not assume every user in a partial export is new.
- Cohort labels use ISO Monday week of first touch. Elapsed week = DIV(DATE_DIFF(event_date_utc, first_touch_date, DAY), 7), with nonnegative differences only. Week 0 is days 0–6; week 31 is days 217–223. This is elapsed-week retention, not calendar-week or rolling retention.
- Retention numerator = distinct users with qualifying activity in that bucket. Denominator = all eligible acquired users in that cohort/channel. No denominator restriction to users who ever performed a feature.
- Generate weeks 0–31, but publish a cohort/week rate only once the entire cohort group has had the opportunity to finish that bucket: latest first_touch_date in that group + (7 * week_index + 6) days <= observation_end_date. Mature weeks with no activity are zero; immature weeks are NULL or absent (document choice; prefer NULL for charting).
- Apply analogous maturity rules to 7-day activation and 30-day conversion. Feature adoption v1 uses a fixed first 30-day window, with complete cohorts only. Do not count activity before first touch or after the configured cutoff; use timestamps as well as dates to exclude pre-acquisition activity.

## Attribution and commercial measures

Classify first-user acquisition using GA4 traffic_source.source, medium and name, normalized to lowercase. Use a documented simplified rule set, not a claim of exact parity with GA4's Default Channel Group. Planned groups: Direct, Paid Search, Paid Social, Other Paid, Organic Search, Organic Social, Email, Referral, Other and Unknown. Missing traffic fields remain Unknown rather than being assumed Direct; use documented precedence for overlapping rules. First-user acquisition is not session or conversion attribution.

Count converted users separately from event counts. Deduplicate purchases by nonblank transaction_id across the observed input using deterministic ordering; flag conflicting values and currencies. Exclude invalid purchase records from validated revenue and report exclusions. Keep currency explicit; demo uses EUR. Revenue is observed purchase value, not net revenue, lifetime value or MRR. No ad cost data, so CAC and ROAS are out of scope.

## Sample data and acceptance tests

Create a small deterministic fixture with known expected outcomes, plus optional larger synthetic data later. Cover multiple channels, languages, feature values, repeat users, a user with no qualifying activity, delayed activity, duplicate purchase transaction IDs, changing devices/countries, null IDs and a recent immature cohort.

Acceptance tests:
- Normalisation preserves raw event row count, including events with no optional parameters.
- One cohort row per eligible user; channel and first-touch dimensions remain stable.
- One row per user/week; no negative weeks or post-cutoff activity.
- Retained users never exceed eligible users; rates lie in [0,1]; mature zero and immature NULL are distinguishable.
- Feature adopter counts use distinct users and must not be summed across features to estimate total unique users.
- Conversion counts use distinct users; repeated transactions cannot inflate validated revenue.
- A small hand-calculated fixture matches expected cohort sizes, active users, retention and purchase counts.

## Execution

Run scripts in numerical order in a user-owned BigQuery project and dataset; configure source and destination identifiers and region explicitly. The first release will include setup instructions and BigQuery validation results before public release. Keep raw production data, credentials and real infrastructure identifiers out of Git history.
