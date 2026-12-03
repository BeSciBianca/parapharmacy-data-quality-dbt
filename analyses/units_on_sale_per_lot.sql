with distinct_units_on_sale_per_lot as(
select 
    lot_id,
    count(distinct units_on_sale) as distinct_units_on_sale 
from {{ ref('stg_inventory__inventory_snapshots') }}
group by lot_id
)

select lot_id, distinct_units_on_sale
from distinct_units_on_sale_per_lot
where distinct_units_on_sale > 1
