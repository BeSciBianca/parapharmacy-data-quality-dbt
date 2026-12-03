/* Exploratory: is ppu_mismatch caused by the pack_unit normalisation in staging?
   Compares the flag rate per raw spelling of pack_unit (G, gr, ML, mL, ...) with the
   rate on rows already spelled g or ml, per product family.
   Finding: variant spellings are flagged at the same rate as clean ones, so the
   normalisation is not the cause.
   Raw rows are matched to staging on lot_id and snapshot date (exact duplicates are
   collapsed with distinct first, as in staging).
   Not built as a table. Run the compiled SQL from target/compiled/. */

with

flagged as (
    select distinct lot_id, snapshot_date
    from {{ ref('int_quality__price_flagged') }}
    where flag = 'ppu_mismatch'
),

raw_units as (
    select distinct
        lot_id,
        try_cast(snapshot_dt as date) as snapshot_date,
        pack_unit as raw_pack_unit
    from {{ source('inventory', 'inventory_snapshots') }}
),

rows_in_scope as (
    select
        s.family_code,
        s.pack_unit,
        r.raw_pack_unit,
        f.lot_id is not null as is_flagged
    from {{ ref('stg_inventory__inventory_snapshots') }} s
        inner join raw_units r
            on s.lot_id = r.lot_id
            and s.snapshot_date = r.snapshot_date
        left join flagged f
            on s.lot_id = f.lot_id
            and s.snapshot_date = f.snapshot_date
    where s.pack_unit in ('g', 'ml')
)

select
    family_code,
    pack_unit,
    raw_pack_unit,
    count(*) as rows_in_scope,
    count_if(is_flagged) as flagged_rows,
    round(count_if(is_flagged) / count(*), 4) as flagged_rate
from rows_in_scope
group by all
order by family_code, pack_unit, raw_pack_unit
