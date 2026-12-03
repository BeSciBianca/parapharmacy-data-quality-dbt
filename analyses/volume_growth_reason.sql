with lots as (
    select lot_id, min(snapshot_date) as first_seen, max(snapshot_date) as last_seen
    from {{ ref('stg_inventory__inventory_snapshots') }}
    group by lot_id
),
arrivals as (
    select first_seen as snapshot_date, count(*) as new_lots from lots group by first_seen
),
departures as (
    select last_seen as snapshot_date, count(*) as last_seen_lots from lots group by last_seen
)
/*
select a.snapshot_date, a.new_lots, d.last_seen_lots
from arrivals as a
left join departures as d
    on a.snapshot_date = d.snapshot_date
order by a.snapshot_date */

select avg(a.new_lots) as average_arrivals, avg(d.last_seen_lots) as average_departures
from arrivals as a
left join departures as d
    on a.snapshot_date = d.snapshot_date
where a.snapshot_date between '2026-10-02' and '2026-10-29' and d.snapshot_date between '2026-10-02' and '2026-10-29'