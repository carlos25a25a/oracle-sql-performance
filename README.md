# One day, two Oracle execution plans

A daily dispatch report needs every event on February 29, 2024. Can a rewrite make better use of a B-tree index while preserving exactly which events count?

| Predicate on an Oracle `DATE` | Expected events | Expected units |
| --- | ---: | ---: |
| `TRUNC(posted_at) = DATE '2024-02-29'` | 1,442 | 8,644 |
| `posted_at >= DATE '2024-02-29' AND posted_at < DATE '2024-03-01'` | 1,442 | 8,644 |

**Why the upper bound matters.** The fixture contains two events at exactly midnight on March 1. An inclusive `BETWEEN` would count both in February. The half-open interval keeps them in March, includes February's final second and excludes missing timestamps.

## Run the portable checks

From the repository root, use Python 3.11+ with its standard SQLite module.

```sh
python3 -B -m unittest -v
```

Four tests cover the exact event IDs, totals, the inclusive-end mistake and adjacent days. SQLite uses fixed-width ISO timestamps here. These tests check calendar logic only. Oracle performance must be measured on Oracle.

## Measure on Oracle

Use a fresh, disposable Oracle 19c schema in SQL*Plus or SQLcl. The scripts expect table and index space, permission to create a table and gather its statistics, and access to [DBMS_XPLAN.DISPLAY_CURSOR](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_XPLAN.html) and its required views. DDL commits implicitly. A SQL error exits the client.

```sql
@setup.sql
@compare.sql
```

1. [Setup](setup.sql) creates `LAB_EVENTS_0229` with one row per minute for 90 days from January 1 plus five boundary cases. It stops on a name collision. The table and indexes remain in the scratch schema for repeat runs.
2. [Comparison](compare.sql) checks primary keys with `MINUS` in both directions before running the two aggregates. It requests row-source statistics and prints the last executed plan after each query.
3. Repeat `@compare.sql` in the same session. Confirm the query labels `day_lab_a` and `day_lab_b` in the output before comparing results. If statistics are missing, treat the measurement as incomplete.

## Read the evidence

Compare **Buffers** at the statement level, **A-Rows** versus **E-Rows** at the data access step, and the **access** and **filter** predicates. The range gives Oracle a direct lower and upper key on the date index. A full scan can still be cheaper. Record the plan hash and buffers for each run before drawing conclusions.

The arithmetic assumes one calendar and a consistent local clock. For time-zone-aware data, define the reporting zone and derive both local midnights first.
