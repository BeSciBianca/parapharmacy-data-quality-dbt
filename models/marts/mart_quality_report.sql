/* flagged rows per rule per day + error rate per flag + daily error rate any flag*/


with

total_lots_per_day as (
select 
    snapshot_date, 
    count(*) as total_lots
from {{ ref('stg_inventory__inventory_snapshots') }}
group by snapshot_date
),


flags as (
select distinct 
    flag
from {{ ref('fct_quality_flags') }}
),

day_flag_spine as (
select 
    snapshot_date,
    flag, 
    total_lots
from total_lots_per_day
    cross join flags
),

flagged_lots_per_day_per_flag as (
select 
    snapshot_date, 
    flag,
    count(lot_id) as flagged_lots
from {{ ref('fct_quality_flags') }}
group by snapshot_date, flag
), 

flagged_lots_per_day_any_flag as (
select 
    snapshot_date, 
    count(distinct lot_id) as lots_flagged_any_rule
from {{ ref('fct_quality_flags') }}
group by snapshot_date
),

final as (
select 
    snapshot_date,
    flag,
    total_lots,
    coalesce(flagged_lots, 0) as flagged_lots,
    round(coalesce(flagged_lots, 0) *1.0 / total_lots, 4) as flag_error_rate,
    coalesce(lots_flagged_any_rule, 0) as lots_flagged_any_rule,
    round(coalesce(lots_flagged_any_rule, 0) * 1.0 / total_lots, 4) as any_flag_error_rate
from day_flag_spine
    left join flagged_lots_per_day_per_flag
        using (snapshot_date, flag)
    left join flagged_lots_per_day_any_flag
        using (snapshot_date)
)


select * from final
