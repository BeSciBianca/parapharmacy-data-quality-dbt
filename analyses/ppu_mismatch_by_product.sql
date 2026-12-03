/* Exploratory: is ppu_mismatch tied to specific products?
   Share of each product's in-scope rows (sold by g or ml) that are flagged.
   Finding: 29 products (17 skincare, 12 sports nutrition) are flagged on 100% of their
   rows, at every outlet and on every day; every other product is at about 1% or less.
   Pack size does not explain it (affected products range from 15 to 800 g/ml).
   Not built as a table. Run the compiled SQL from target/compiled/. */

with

flagged as (
    select distinct lot_id, snapshot_date
    from {{ ref('int_quality__price_flagged') }}
    where flag = 'ppu_mismatch'
),

rows_in_scope as (
    select
        s.product_id,
        s.product_name,
        coalesce(p.family_name, s.family_code) as product_type,
        s.pack_size,
        s.pack_unit,
        s.outlet_id,
        f.lot_id is not null as is_flagged
    from {{ ref('stg_inventory__inventory_snapshots') }} s
        left join flagged f
            on s.lot_id = f.lot_id
            and s.snapshot_date = f.snapshot_date
        left join {{ ref('product_families') }} p
            on s.family_code = p.family_cd
    where s.pack_unit in ('g', 'ml')
)

select
    product_type,
    product_id,
    any_value(product_name) as product_name,     -- label only; grouping is on product_id
    any_value(pack_size) as pack_size,
    count(distinct pack_size) as distinct_pack_sizes,
    count(distinct outlet_id) as outlets,
    count(*) as rows_in_scope,
    count_if(is_flagged) as flagged_rows,
    round(count_if(is_flagged) / count(*), 4) as flagged_rate
from rows_in_scope
group by product_type, product_id
order by flagged_rate desc, product_type, product_id
