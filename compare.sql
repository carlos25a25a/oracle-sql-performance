-- Keep client-generated DBMS_OUTPUT calls out of the cursor history.
whenever sqlerror exit failure rollback
set serveroutput off
set linesize 180
set pagesize 1000

-- Equal totals can hide different events. Compare primary keys in both directions.
declare
  differences number;
  event_count number;
  units_sum number;
  boundary_count number;
  included_count number;
begin
  with a as (
    select event_id from lab_events_0229
    where trunc(posted_at) = date '2024-02-29'
  ), b as (
    select event_id from lab_events_0229
    where posted_at >= date '2024-02-29' and posted_at < date '2024-03-01'
  ), a_only as (
    select event_id from a minus select event_id from b
  ), b_only as (
    select event_id from b minus select event_id from a
  ), totals as (
    select count(*) as n, sum(units) as total_units,
           count(case when event_id < 0 then 1 end) as boundary_rows,
           count(case when event_id in (-2, -3) then 1 end) as included_rows
    from lab_events_0229 where event_id in (select event_id from b)
  )
  select (select count(*) from a_only) + (select count(*) from b_only),
         n, total_units, boundary_rows, included_rows
  into differences, event_count, units_sum, boundary_count, included_count
  from totals;
  if differences <> 0 or event_count <> 1442 or nvl(units_sum, 0) <> 8644
     or boundary_count <> 2 or included_count <> 2 then
    raise_application_error(-20001, 'Day membership or fixture mismatch');
  end if;
end;
/
prompt Identical IDs. Expected 1442 events and 8644 units in each result.

prompt A - Function on the indexed column
select /*+ gather_plan_statistics */ /* day_lab_a */
       count(*) as events, sum(units) as total_units
from lab_events_0229
where trunc(posted_at) = date '2024-02-29';

select * from table(dbms_xplan.display_cursor(null, null, 'ALLSTATS LAST +PREDICATE'));

prompt B - Half-open interval
select /*+ gather_plan_statistics */ /* day_lab_b */
       count(*) as events, sum(units) as total_units
from lab_events_0229
where posted_at >= date '2024-02-29' and posted_at < date '2024-03-01';

select * from table(dbms_xplan.display_cursor(null, null, 'ALLSTATS LAST +PREDICATE'));

whenever sqlerror continue none
