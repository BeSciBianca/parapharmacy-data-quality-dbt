/* discount_mismatch	
    prc_sale ≠ prc_list × (1 − disc_rate)	
    Only where disc_rate > 0 */

with joined as (
select * from {{ ref('stg_inventory__inventory_snapshots') }} stg
    left join {{ ref('branches') }} b
        on b.branch_hash = stg.outlet_id
),

discount_mismatch as (
    select 
        snapshot_date, 
        lot_id, 
        branch_name as outlet_name, 
        'discount_mismatch' as flag, 
        price_sale,
        round(price_before_discount * (1-discount_rate), 2) as expected_price_sale
    from joined
    where 
        discount_rate > 0 and 
        price_sale not between round(price_before_discount * (1-discount_rate), 2) - 0.01 and 
            round(price_before_discount * (1-discount_rate), 2) + 0.01
),

/*
ppu_mismatch	
    ppu_100 ≠ prc_sale / pack_size × 100	
    Only products sold by g or ml
*/

ppu_mismatch as (
    select 
        snapshot_date, 
        lot_id, 
        branch_name as outlet_name, 
        'ppu_mismatch' as flag, 
        price_per_100, 
        price_sale,
        pack_size
    from joined
    where pack_unit in('ml', 'g') and 
        price_per_100 not between round(price_sale / nullif(pack_size,0) * 100, 2) - 0.01 and 
            round(price_sale / nullif(pack_size,0) * 100, 2) + 0.01
),

/* Note: in most ppu_mismatch rows, price_per_100 is about 10 times the expected value. */


/* negative_price	
    prc_list, prc_sale or ppu_100 is negative	
    All rows
*/
negative_price as (
    select 
        snapshot_date, 
        lot_id, 
        branch_name as outlet_name, 
        'negative_price' as flag
    from joined
    where price_before_discount < 0 
        or price_sale < 0 
        or price_per_100 < 0
)


select snapshot_date, outlet_name, lot_id, flag 
from discount_mismatch
    union all select snapshot_date, outlet_name, lot_id, flag
        from ppu_mismatch
    union all select snapshot_date, outlet_name, lot_id, flag 
        from negative_price
