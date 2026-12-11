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

## Incremental version: validation pending

The subsequent changes add purchase deduplication, maturity-aware output and [repeatable BigQuery checks](../tests/validation.sql). The baseline evidence above does not validate these new changes.

Run the coverage check, execute the revised main query and validate the **full** output using the second check in the validation SQL (save results in a US dataset or substitute the main query in its results CTE). Expect zero failures and both mature and immature rows under the default date settings. If any daily source table is missing, investigate before interpreting zero activity. A present table is not proof of complete events.

Full raw-source reconciliation, independent channel classification review, first-touch inconsistency diagnostics and targeted duplicate/conflicting purchase cases remain outstanding. The output checks test internal consistency rather than independently proving every event assignment or transaction. Calendar maturity assumes complete daily coverage; the coverage check is separate from the main query.

The two implementations and these validation checks were developed with AI assistance; BigQuery execution of the baseline was performed by the author.
