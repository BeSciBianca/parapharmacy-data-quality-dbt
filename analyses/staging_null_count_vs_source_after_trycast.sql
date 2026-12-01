/* Exploratory: values that are present in the raw export but become NULL after the
   try_cast in stg_inventory__inventory_snapshots (i.e. values that failed to parse).
   Uses the same casts as staging. All counts should be 0: if so, every NULL in
   staging was already missing in the raw export. */

select
  count_if(snapshot_dt   is not null and try_cast(snapshot_dt   as date)           is null) as snapshot_date_failed,
  count_if(expiry_dt     is not null and try_cast(expiry_dt     as date)           is null) as expiry_date_failed,
  count_if(prc_list      is not null and try_cast(prc_list      as number(10, 2))  is null) as price_before_discount_failed,
  count_if(disc_rate     is not null and try_cast(disc_rate     as number(10, 2))  is null) as discount_rate_failed,
  count_if(prc_sale      is not null and try_cast(prc_sale      as number(10, 2))  is null) as price_sale_failed,
  count_if(pack_size     is not null and try_cast(pack_size     as integer)        is null) as pack_size_failed,
  count_if(ppu_100       is not null and try_cast(ppu_100       as number(10, 2))  is null) as price_per_100_failed,
  count_if(qty_recv      is not null and try_cast(qty_recv      as integer)        is null) as units_received_failed,
  count_if(qty_listed    is not null and try_cast(qty_listed    as integer)        is null) as units_on_sale_failed,
  count_if(qty_sold      is not null and try_cast(qty_sold      as integer)        is null) as units_sold_failed,
  count_if(qty_remaining is not null and try_cast(qty_remaining as integer)        is null) as units_remaining_failed
from {{ source('inventory', 'inventory_snapshots') }}
