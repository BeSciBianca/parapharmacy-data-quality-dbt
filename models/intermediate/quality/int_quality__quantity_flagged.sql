/* `listed_exceeds_received`
        `qty_listed > qty_recv`
        All rows */

with joined as (
select * from {{ ref('stg_inventory__inventory_snapshots') }} stg
    left join {{ ref('branches') }} b
        on b.branch_hash = stg.outlet_id
),

listed_exceeds_received as (
    select 
        snapshot_date, 
        lot_id, 
        branch_name as outlet_name, 
        'listed_exceeds_received' as flag, 
        units_on_sale,
        units_received 
    from joined
    where units_on_sale > units_received
), 


/* `remaining_mismatch`
        `qty_remaining` ≠ `qty_listed − qty_sold`
        All rows */
remaining_mismatch as (
select  
    snapshot_date, 
    lot_id, 
    branch_name as outlet_name, 
    'remaining_mismatch' as flag, 
    units_remaining, 
    units_on_sale - units_sold as expected_units_remaining
from joined
where units_remaining <> units_on_sale - units_sold
), 

/* `negative_quantity`
        Any quantity column is negative
        All rows */

negative_quantity as (
select 
    snapshot_date, 
    lot_id, 
    branch_name as outlet_name, 
    'negative_quantity' as flag, 
    units_received,
    units_on_sale,
    units_sold,
    units_remaining
from joined
where units_received < 0
    or units_on_sale < 0
    or units_sold < 0
    or units_remaining < 0
 
)


select
    snapshot_date, 
    outlet_name, 
    lot_id, 
    flag
from listed_exceeds_received
union all select 
        snapshot_date, 
        outlet_name, 
        lot_id, 
        flag
    from remaining_mismatch
union all select 
        snapshot_date, 
        outlet_name, 
        lot_id, 
        flag
    from negative_quantity
