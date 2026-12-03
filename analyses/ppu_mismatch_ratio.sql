/* Exploratory: how far off is the stored price per 100 on ppu_mismatch rows?
   ratio = stored price_per_100 / computed price (price_sale / pack_size x 100).
   Buckets the ratio, per product family and pack unit.
   Finding: most flagged rows sit at 10x (as if the price were per kg or litre); the rest
   sit at 0.5x, 1.5x, 2x, or are negative (those are also flagged by negative_price).
   Not built as a table. Run the compiled SQL from target/compiled/. */

with

flagged as (
    select distinct lot_id, snapshot_date
    from {{ ref('int_quality__price_flagged') }}
    where flag = 'ppu_mismatch'
),

ratios as (
    select
        coalesce(p.family_name, s.family_code) as product_type,
        s.pack_unit,
        s.price_per_100 / (s.price_sale / s.pack_size * 100) as ratio   -- pack_size <> 0 on flagged rows
    from {{ ref('stg_inventory__inventory_snapshots') }} s
        inner join flagged f
            on s.lot_id = f.lot_id
            and s.snapshot_date = f.snapshot_date
        left join {{ ref('product_families') }} p
            on s.family_code = p.family_cd
)

select
    case
        when ratio < 0 then 'negative'
        when ratio between 9.5 and 10.5 then 'about 10x'
        when ratio between 1.9 and 2.1 then 'about 2x'
        when ratio between 1.4 and 1.6 then 'about 1.5x'
        when ratio between 0.4 and 0.6 then 'about 0.5x'
        else 'other'
    end as ratio_bucket,
    product_type,
    pack_unit,
    count(*) as flagged_rows,
    round(min(ratio), 3) as min_ratio,
    round(median(ratio), 3) as median_ratio,
    round(max(ratio), 3) as max_ratio
from ratios
group by all
order by ratio_bucket, flagged_rows desc
