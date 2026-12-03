with 

outlet_inventory_snapshot as (
select outlet_id, snapshot_date, branch_name as outlet_name
from {{ ref('stg_inventory__inventory_snapshots') }}
left join {{ ref('branches') }}
on outlet_id = branch_hash
),

/*
rows_per_outlet as (
select outlet_name, count(*) as rows_per_outlet
from outlet_inventory_snapshot
group by outlet_name
), */

rows_per_outlet_per_day as (
select outlet_id, outlet_name, snapshot_date, count(*) as rows_per_outlet_per_day
from outlet_inventory_snapshot
group by outlet_id, outlet_name, snapshot_date
), 

summary as (
select 
    outlet_name, 
    sum(rows_per_outlet_per_day) as tot_outlet_rows,
    count(*) as days_present,
    min(rows_per_outlet_per_day) as min_daily_rows,
    max(rows_per_outlet_per_day) as max_daily_rows,
    round(sum(rows_per_outlet_per_day) / count(distinct outlet_id), 2) as average_daily_rows_per_outlet
from  rows_per_outlet_per_day
group by outlet_name
order by outlet_name
),

avg_rows_per_outlet as (
select
    snapshot_date,
    count(*) / count(distinct outlet_id) as avg_rows_per_outlet
from {{ ref('stg_inventory__inventory_snapshots') }}
group by snapshot_date
order by snapshot_date
)

select * from avg_rows_per_outlet
