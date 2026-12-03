/* Exploratory: price flag rates, to spot patterns.
   For each flag of int_quality__price_flagged, the share of inventory rows
   (lot x snapshot_date) that raise it, at three levels:
     - total       : whole inventory
     - outlet      : per outlet
     - product_type: per product family (product_families.family_name)
   Two rates per flag:
     - <flag>_rate      : over every staging row in the group ("share of the inventory").
     - <flag>_scope_rate: over the rows the rule can evaluate, so outlets and product
                          types with a different mix compare fairly:
                            discount_mismatch -> discount_rate > 0, with price_sale and
                                                 price_before_discount not NULL
                            ppu_mismatch      -> pack_unit in ('g', 'ml'), pack_size <> 0,
                                                 with price_sale and price_per_100 not NULL
                          NULL when the group has no in-scope rows.
   negative_price applies to every row, so its rate already is its in-scope rate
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
        -- In scope = the rule's filter, minus the rows where the comparison returns NULL
        -- (the model cannot flag those, so they would dilute the rate).
        coalesce(
            s.discount_rate > 0
            and s.price_sale is not null
            and s.price_before_discount is not null,
            false) as in_discount_scope,
        coalesce(
            s.pack_unit in ('g', 'ml')
            and s.pack_size <> 0
            and s.price_sale is not null
            and s.price_per_100 is not null,
            false) as in_ppu_scope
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
        boolor_agg(flag = 'discount_mismatch') as is_discount_mismatch,
        boolor_agg(flag = 'ppu_mismatch') as is_ppu_mismatch,
        boolor_agg(flag = 'negative_price') as is_negative_price
    from {{ ref('int_quality__price_flagged') }}
    group by lot_id, snapshot_date
),

joined as (
    select
        i.outlet_name,
        i.product_type,
        i.in_discount_scope,
        i.in_ppu_scope,
        coalesce(f.is_discount_mismatch, false) as is_discount_mismatch,
        coalesce(f.is_ppu_mismatch, false) as is_ppu_mismatch,
        coalesce(f.is_negative_price, false) as is_negative_price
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

    count_if(is_discount_mismatch) as discount_mismatch_rows,
    round(count_if(is_discount_mismatch) / count(*), 4) as discount_mismatch_rate,
    count_if(in_discount_scope) as discount_mismatch_scope_rows,
    round(count_if(is_discount_mismatch) / nullif(count_if(in_discount_scope), 0), 4) as discount_mismatch_scope_rate,

    count_if(is_ppu_mismatch) as ppu_mismatch_rows,
    round(count_if(is_ppu_mismatch) / count(*), 4) as ppu_mismatch_rate,
    count_if(in_ppu_scope) as ppu_mismatch_scope_rows,
    round(count_if(is_ppu_mismatch) / nullif(count_if(in_ppu_scope), 0), 4) as ppu_mismatch_scope_rate,

    count_if(is_negative_price) as negative_price_rows,
    round(count_if(is_negative_price) / count(*), 4) as negative_price_rate,

    count_if(is_discount_mismatch or is_ppu_mismatch or is_negative_price) as any_flag_rows,
    round(count_if(is_discount_mismatch or is_ppu_mismatch or is_negative_price) / count(*), 4) as any_flag_rate
from joined
group by grouping sets ((), (outlet_name), (product_type))
order by
    case grouping_level when 'total' then 1 when 'outlet' then 2 else 3 end,
    any_flag_rate desc
