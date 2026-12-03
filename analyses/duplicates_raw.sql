with duplicates as (
select 
    snapshot_dt, 
    lot_id,
    count(*) as id_count
from {{ source('inventory', 'inventory_snapshots') }}
group by 
    snapshot_dt, 
    lot_id
having (count(*) > 1) 
), 

stg_duplicates as (
select 
    snapshot_date, 
    lot_id,
    count(*) as id_count
from {{ ref('stg_inventory__inventory_snapshots') }}
group by 
    snapshot_date, 
    lot_id
having (count(*) > 1) 
)

select count(distinct lot_id) from duplicates
