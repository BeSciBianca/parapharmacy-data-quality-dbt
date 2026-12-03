/* Exploratory: quantity flag rates, to spot patterns.
   For each flag of int_quality__quantity_flagged, the share of inventory rows
   (lot x snapshot_date) that raise it, at three levels:
     - total       : whole inventory
     - outlet      : per outlet
     - product_type: per product family (product_families.family_name)
   Two rates per flag:
     - <flag>_rate      : over every staging row in the group ("share of the inventory").
     - <flag>_scope_rate: over the rows the rule can evaluate. Every row is in scope
                          for the rules, but a NULL in a compared quantity makes the
                          comparison NULL, so the row cannot be flagged:
                            listed_exceeds_received -> units_on_sale and units_received not NULL
                            remaining_mismatch      -> units_remaining, units_on_sale and
                                                       units_sold not NULL
                          NULL when the group has no in-scope rows.
   negative_quantity applies to every row, so its rate already is its in-scope rate
   (same for any_flag_rate).
   A row can raise several flags, so the flag rates can add up to more than any_flag_rate.
   Not built as a table. Run the compiled SQL from target/compiled/. */

with

inventory as (
    select
        s.lot_id,
        s.snapshot_date,
        coalesce(b.branch_name, 'unknown outlet') as outlet_name,
        coalesce(f.family_name, s.family_code, 'unknown family') as product_type,
        s.units_on_sale is not null
            and s.units_received is not null as in_listed_scope,
        s.units_remaining is not null
            and s.units_on_sale is not null
            and s.units_sold is not null as in_remaining_scope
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
        boolor_agg(flag = 'listed_exceeds_received') as is_listed_exceeds_received,
        boolor_agg(flag = 'remaining_mismatch') as is_remaining_mismatch,
        boolor_agg(flag = 'negative_quantity') as is_negative_quantity
    from {{ ref('int_quality__quantity_flagged') }}
    group by lot_id, snapshot_date
),

joined as (
    select
        i.outlet_name,
        i.product_type,
        i.in_listed_scope,
        i.in_remaining_scope,
        coalesce(f.is_listed_exceeds_received, false) as is_listed_exceeds_received,
        coalesce(f.is_remaining_mismatch, false) as is_remaining_mismatch,
        coalesce(f.is_negative_quantity, false) as is_negative_quantity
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

    count_if(is_listed_exceeds_received) as listed_exceeds_received_rows,
    round(count_if(is_listed_exceeds_received) / count(*), 4) as listed_exceeds_received_rate,
    count_if(in_listed_scope) as listed_exceeds_received_scope_rows,
    round(count_if(is_listed_exceeds_received) / nullif(count_if(in_listed_scope), 0), 4) as listed_exceeds_received_scope_rate,

    count_if(is_remaining_mismatch) as remaining_mismatch_rows,
    round(count_if(is_remaining_mismatch) / count(*), 4) as remaining_mismatch_rate,
    count_if(in_remaining_scope) as remaining_mismatch_scope_rows,
    round(count_if(is_remaining_mismatch) / nullif(count_if(in_remaining_scope), 0), 4) as remaining_mismatch_scope_rate,

    count_if(is_negative_quantity) as negative_quantity_rows,
    round(count_if(is_negative_quantity) / count(*), 4) as negative_quantity_rate,

    count_if(is_listed_exceeds_received or is_remaining_mismatch or is_negative_quantity) as any_flag_rows,
    round(count_if(is_listed_exceeds_received or is_remaining_mismatch or is_negative_quantity) / count(*), 4) as any_flag_rate
from joined
group by grouping sets ((), (outlet_name), (product_type))
order by
    case grouping_level when 'total' then 1 when 'outlet' then 2 else 3 end,
    any_flag_rate desc
