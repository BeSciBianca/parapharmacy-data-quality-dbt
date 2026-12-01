
select 
    snapshot_date, 
    lot_id, 
    flag, 
    count(*) as n_rows
from {{ ref('fct_quality_flags') }}
group by snapshot_date, lot_id, flag
having count(*) > 1