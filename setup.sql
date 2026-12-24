-- Run once in a fresh, disposable schema. Oracle DDL commits implicitly.
whenever oserror exit failure rollback
whenever sqlerror exit failure rollback

begin
  if sys_context('USERENV', 'CURRENT_SCHEMA') <> user then
    raise_application_error(-20000, 'Connect as the scratch schema owner');
  end if;
end;
/

-- A name collision stops the script before it can modify an existing table.
create table lab_events_0229 as
select level as event_id,
       date '2024-01-01' + (level - 1) / 1440 as posted_at,
       1 + mod(level - 1, 11) as units
from dual
connect by level <= 90 * 1440
union all select -1, date '2024-02-29' - 1 / 86400, 1 from dual
union all select -2, date '2024-02-29',             2 from dual
union all select -3, date '2024-03-01' - 1 / 86400, 3 from dual
union all select -4, date '2024-03-01',             4 from dual
union all select -5, cast(null as date),            5 from dual;

alter table lab_events_0229 add primary key (event_id);
create index lab_events_0229_dt on lab_events_0229 (posted_at);

begin
  dbms_stats.gather_table_stats(
    ownname => user, tabname => 'LAB_EVENTS_0229',
    method_opt => 'FOR ALL COLUMNS SIZE 1', cascade => true
  );
end;
/
prompt Ready. Run @compare.sql to check membership and inspect executed plans.
whenever sqlerror continue none
whenever oserror continue none
