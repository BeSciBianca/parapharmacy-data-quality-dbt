/* Exploratory: date-type flag rates, to spot patterns.
   For each flag of int_quality__date_type_flagged, the share of inventory rows
   (lot x snapshot_date) that raise it, at three levels:
     - total       : whole inventory
     - outlet      : per outlet
     - product_type: per product family (product_families.family_name)
   Two rates per flag:
     - <flag>_rate      : over every staging row in the group, Quarantine included
                          ("share of the inventory").
     - <flag>_scope_rate: over the rows the rule applies to, so outlets and product
                          types with a different zone mix compare fairly:
                            cold_chain        -> storage_zone = 'C'
                            ambient           -> storage_zone = 'A'
                            missing_date_type -> storage_zone <> 'Q' (also any_flag)
                          NULL when the group has no in-scope rows.
   A row can raise several flags, so the flag rates can add up to more than any_flag_rate.
   Not built as a table. Run the compiled SQL from target/compiled/. */

with

inventory as (
    select
        s.lot_id,
        s.snapshot_date,
        coalesce(b.branch_name, 'unknown outlet') as outlet_name,
        coalesce(f.family_name, s.family_code, 'unknown family') as product_type,
        s.storage_zone
    from {{ ref('stg_inventory__inventory_snapshots') }} s
        left join {{ ref('branches') }} b
            on s.outlet_id = b.branch_hash
        left join {{ ref('product_families') }} f
            on s.family_code = f.family_cd
),

-- One row per lot x snapshot_date, one boolean per flag, so the join below cannot fan out.
flags_per_row as (
    select
        lot_id,
        snapshot_date,
        boolor_agg(flag = 'cold_chain_flag') as is_cold_chain,
        boolor_agg(flag = 'ambient_flag') as is_ambient,
        boolor_agg(flag = 'missing_date_type_flag') as is_missing_date_type
    from {{ ref('int_quality__date_type_flagged') }}
    group by lot_id, snapshot_date
),

joined as (
    select
        i.outlet_name,
        i.product_type,
        coalesce(i.storage_zone = 'C', false) as in_cold_chain_scope,
        coalesce(i.storage_zone = 'A', false) as in_ambient_scope,
        coalesce(i.storage_zone <> 'Q', false) as in_date_type_scope,  -- same filter as the model
        coalesce(f.is_cold_chain, false) as is_cold_chain,
        coalesce(f.is_ambient, false) as is_ambient,
        coalesce(f.is_missing_date_type, false) as is_missing_date_type
    from inventory i
        left join flags_per_row f
            on i.lot_id = f.lot_id
            and i.snapshot_date = f.snapshot_date
)

select
    case
        when grouping(outlet_name) = 0 then 'outlet'
        when grouping(product_type) = 0 then 'product_type'
        else 'total'
    end as grouping_level,
    coalesce(outlet_name, product_type, 'all inventory') as group_name,
    count(*) as total_rows,

    count_if(is_cold_chain) as cold_chain_rows,
    round(count_if(is_cold_chain) / count(*), 4) as cold_chain_rate,
    count_if(in_cold_chain_scope) as cold_chain_scope_rows,
    round(count_if(is_cold_chain) / nullif(count_if(in_cold_chain_scope), 0), 4) as cold_chain_scope_rate,

    count_if(is_ambient) as ambient_rows,
    round(count_if(is_ambient) / count(*), 4) as ambient_rate,
    count_if(in_ambient_scope) as ambient_scope_rows,
    round(count_if(is_ambient) / nullif(count_if(in_ambient_scope), 0), 4) as ambient_scope_rate,

    count_if(is_missing_date_type) as missing_date_type_rows,
    round(count_if(is_missing_date_type) / count(*), 4) as missing_date_type_rate,
    count_if(in_date_type_scope) as missing_date_type_scope_rows,
    round(count_if(is_missing_date_type) / nullif(count_if(in_date_type_scope), 0), 4) as missing_date_type_scope_rate,

    count_if(is_cold_chain or is_ambient or is_missing_date_type) as any_flag_rows,
    round(count_if(is_cold_chain or is_ambient or is_missing_date_type) / count(*), 4) as any_flag_rate,
    round(count_if(is_cold_chain or is_ambient or is_missing_date_type) / nullif(count_if(in_date_type_scope), 0), 4) as any_flag_scope_rate
from joined
group by grouping sets ((), (outlet_name), (product_type))
order by
    case grouping_level when 'total' then 1 when 'outlet' then 2 else 3 end,
    any_flag_rate desc
