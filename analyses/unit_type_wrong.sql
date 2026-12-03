with wrong_unit as (
select *
from {{ source('inventory', 'inventory_snapshots') }}
where pack_unit not in ('g', 'ml', 'unit')
)

select count(*) from wrong_unit