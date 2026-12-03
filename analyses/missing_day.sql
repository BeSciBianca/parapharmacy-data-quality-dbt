with outlets as (
    select distinct outlet_id from {{ ref('stg_inventory__inventory_snapshots') }}
),
days as (
    select distinct snapshot_date from {{ ref('stg_inventory__inventory_snapshots') }}
),
present as (
    select distinct outlet_id, snapshot_date from {{ ref('stg_inventory__inventory_snapshots') }}
)
select o.outlet_id, d.snapshot_date
from outlets as o
cross join days as d
left join present as p
    on p.outlet_id = o.outlet_id
   and p.snapshot_date = d.snapshot_date
where p.outlet_id is null

-- 2026-10-14 is missing