/* Cold-chain items (C) don't have EXP (both in type and a date), 
   or ambient items (A) don't have their family's expected_date_type, 
   or the date type is missing.
   A cold-chain lot with no date type raises both cold_chain_flag and missing_date_type_flag.
   
   Exclude Quarantine (Q) from scope */

with joined as (
select * from {{ ref('stg_inventory__inventory_snapshots') }} stg
    left join {{ ref('product_families') }} seed
        on stg.family_code = seed.family_cd
    left join {{ ref('branches') }} b
        on b.branch_hash = stg.outlet_id
),

cold_chain_flag as (
    select 
        snapshot_date, 
        lot_id,
        branch_name as outlet_name,
        date_type as actual_date_type,
        'EXP' as expected_date_type, 
        'cold_chain_flag' as flag
    from joined   
    -- coalesce: a missing date type is not EXP, so it must be flagged too
    -- (otherwise date_type <> 'EXP' returns NULL and the row is skipped)
    where storage_zone = 'C' and 
        (coalesce(date_type, '') <> 'EXP' or expiry_date is null)
), 

ambient_flag as (
    select 
        snapshot_date, 
        lot_id,
        branch_name as outlet_name,
        date_type as actual_date_type,
        expected_date_type, 
        'ambient_flag' as flag
    from joined
    where storage_zone = 'A' and date_type <> expected_date_type
), 

missing_date_type_flag as (
    select 
        snapshot_date, 
        lot_id,
        branch_name as outlet_name,
        date_type as actual_date_type,
        expected_date_type, 
        'missing_date_type_flag' as flag
    from joined
    where storage_zone <> 'Q' and date_type is null 
)

select 
    snapshot_date, outlet_name, lot_id, flag
from cold_chain_flag 
    union all select snapshot_date, outlet_name, lot_id, flag
        from ambient_flag 
    union all select snapshot_date, outlet_name, lot_id, flag
        from missing_date_type_flag
