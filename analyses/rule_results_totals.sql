/* Exploratory: flagged rows per rule over the whole month, for the README rule-results table.
   Same numbers as mart_quality_report summed over all days. Denominator is every
   staging row (lot x snapshot_date), quarantine included.
   Extra rows:
     - ANY                  : rows that broke at least one rule (counted once)
     - ANY except ppu       : the same, ignoring ppu_mismatch, which dominates the total
   Not built as a table. Run the compiled SQL from target/compiled/. */

with

report as (
    select * from {{ ref('mart_quality_report') }}
),

days as (
    select distinct snapshot_date, total_lots, lots_flagged_any_rule
    from report
),

total as (
    select count(*) as total_rows
    from {{ ref('stg_inventory__inventory_snapshots') }}
),

any_except_ppu as (
    select count(distinct lot_id, snapshot_date) as flagged_rows
    from {{ ref('fct_quality_flags') }}
    where flag <> 'ppu_mismatch'
)

select
    flag as rule,
    sum(flagged_lots) as flagged_rows,
    sum(total_lots) as total_rows,
    round(sum(flagged_lots) / sum(total_lots), 4) as share_of_rows
from report
group by flag

union all

select
    'ANY',
    sum(lots_flagged_any_rule),
    sum(total_lots),
    round(sum(lots_flagged_any_rule) / sum(total_lots), 4)
from days

union all

select
    'ANY except ppu_mismatch',
    a.flagged_rows,
    t.total_rows,
    round(a.flagged_rows / t.total_rows, 4)
from any_except_ppu a
    cross join total t

order by flagged_rows desc
