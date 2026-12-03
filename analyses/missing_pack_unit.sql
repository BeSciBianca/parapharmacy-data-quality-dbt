with missing_unit as (
select *
from {{ source('inventory', 'inventory_snapshots') }}
where pack_unit is null
)

select * from missing_unit where ppu_100 <> 0.00;