select
  count_if(nullif(trim(prc_sale), '') is not null
           and try_cast(trim(prc_sale) as number(10,2)) is null) as price_sale_failed,
  count_if(nullif(trim(snapshot_dt), '') is not null
           and try_cast(trim(snapshot_dt) as date) is null)      as snapshot_date_failed
  -- … one line per column that staging casts
from {{ source('inventory', 'inventory_snapshots') }}