# Weekly cohort validation

## Baseline execution evidence (December 11, 2026)

The project author executed the AI-assisted baseline from PR #4 and the earlier enhanced query from PR #3 in BigQuery. ChatGPT rechecked the two supplied CSV exports with pandas after the baseline merge.

- Baseline: September 1–30 acquisition dates, November 30 cutoff, eight elapsed weeks. 41,478 rows, 38 columns.
- Earlier enhanced query: September 1–October 31 acquisition dates, November 30 cutoff, eight elapsed weeks. 31,988 rows, 48 columns.
- Both exports end partway through a cohort; the exact export limit is unknown. The baseline ends during week 2 of the September 28 cohort, and the earlier enhanced export ends during week 2 of the September 21 cohort.
- No raw source data or CSVs are committed.

## Observed checks

| Baseline check | Failures |
| --- | ---: |
| Duplicate cohort/segment/week keys | 0 |
| Inconsistent acquired-user denominator across exported weeks | 0 |
| Retention calculation mismatch | 0 |
| Website active users above acquired users | 0 |
| Event total differs from sum of all 18 event types | 0 |
| Negative numeric metrics | 0 |
| ISO year/week label mismatch | 0 |

Joining on cohort week, first-user channel, country, OS, browser, device language and elapsed week yielded 31,988 overlapping rows, including a partial fourth cohort. All shared metric columns matched, and raw USD purchase event value matched the enhanced query's validated purchase value on every overlapping row. This is agreement on the available export, not proof that both queries are correct in all conditions.

Four fully represented baseline cohorts (September 1–27 acquisition dates, ISO weeks starting August 31, September 7, 14 and 21) contain 29,951 acquired pseudonymous identities, 3,953 purchase events and USD 1,477,153 raw purchase event value across eight weeks.

| Elapsed week | Weighted website retention |
| ---: | ---: |
| 0 | 100.00% |
| 1 | 24.07% |
| 2 | 19.73% |
| 3 | 16.06% |
| 4 | 12.85% |
| 5 | 10.53% |
| 6 | 8.76% |
| 7 | 7.29% |

Weighted retention divides summed website-active users by summed acquired users within each elapsed week. The dataset is synthetic; these figures are not real SaaS customer outcomes.

## Final V1 validation — US (December 14, 2026)

The author executed a standalone BigQuery query combining the PR #5 cohort implementation (commit `6979ddc`) with source-table coverage and output integrity checks. The returned CSV contains one row and covers the complete query result, rather than a truncated export of detailed rows.

Settings: September 1–October 31, 2026 acquisitions; November 30, 2026 observation cutoff; eight elapsed weeks (0–7); US processing location.

**Overall result: PASS.**

| Check | Failures |
| --- | ---: |
| Missing daily export tables | 0 |
| Invalid cohort/week grids | 0 |
| Inconsistent denominators | 0 |
| Invalid cohort rows | 0 |
| Invalid maturity flags | 0 |
| Invalid retention rows | 0 |
| Unmasked immature rows | 0 |
| Event-count reconciliation failures | 0 |
| Invalid purchase rows | 0 |
| Invalid count metrics | 0 |

| Informational metric | Result |
| --- | ---: |
| Total result rows | 91,912 |
| Mature rows | 79,776 |
| Immature rows | 12,136 |
| Mature rows with zero website-active users | 44,155 |
| Acquired pseudonymous identities (week 0 denominator) | 71,714 |
| Validated transactions in mature rows | 8,752 |
| Invalid purchase events in mature rows | 0 |
| Validated USD purchase value in mature rows | 3,322,518 |

The checks confirm that recent cohort weeks are masked, mature zero website activity is distinguishable from missing follow-up, and the reported metrics satisfy the tested integrity conditions. Transaction totals and purchase value include mature rows only. These results describe synthetic website data, not a real company's performance.

To reproduce the core checks, use [tests/validation.sql](../tests/validation.sql) with the full output of [weekly_cohort_analysis.sql](../sql/weekly_cohort_analysis.sql), or embed the main query in the results CTE. The standalone run additionally checked all masked activity metrics and nonnegative/non-null mature count metrics.

## EU migration validation (December 14, 2026)

The author reran the standalone validation against `ga4dataform-demo-public.analytics_770000003` in EU. The EU script differs from the US script only in the two dataset references and header comments. The two one-row CSV summaries were compared directly: all 20 fields match, including the blank missing_dates field. Both returned PASS with zero failure counters and the same informational totals shown above.

The default source is now EU; historical baseline and US results are retained unchanged. Processing region does not change the currency of the synthetic purchases (USD). Matching aggregate validation summaries do not establish row-level identity of the two sources.

## Validation boundaries

PASS establishes internal consistency and the presence of all expected daily tables, not complete event coverage, independent raw-source reconciliation or proof that every acquisition assignment and purchase deduplication is correct. Targeted duplicate/conflicting purchase fixtures, first-touch consistency diagnostics and independent channel classification review are not part of this release.

Both implementations and validation checks were developed with AI assistance; BigQuery execution was performed by the author. V1 is the completed portfolio scope. The proposed V2 behaviour query is deferred.
