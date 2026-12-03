with missing_date_type as (
select *
from {{ source('inventory', 'inventory_snapshots') }}
where date_type is null
)

select snapshot_dt, count(*) from missing_date_type group by snapshot_dt order by snapshot_dt;
