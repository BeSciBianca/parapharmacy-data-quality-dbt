"""
Generate the synthetic dataset for the parapharmacy data-quality project.

Fictional scenario: a chain of 15 parapharmacy outlets in Belgium sells
near-expiry health products (supplements, skincare, baby food, OTC medicines...)
at a discount. Every day each outlet exports a stock snapshot: one row per
stock lot on sale that day.

The data is entirely synthetic. It is not based on any real company's data.

Outputs (paths relative to the repo root):
    data/raw/inventory_snapshots.csv   raw daily snapshots (load into RAW as a source)
    seeds/product_families.csv         reference table (dbt seed)
    seeds/branches.csv                 reference table (dbt seed)

Run from the repo root:
    python scripts/generate_data.py

Uses only the Python standard library. The random seed is fixed, so running it
again produces identical files.
"""

import csv
import hashlib
import random
from datetime import date, timedelta
from pathlib import Path

SEED = 20261119
rng = random.Random(SEED)

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "data" / "raw"
SEED_DIR = ROOT / "seeds"

WINDOW_START = date(2026, 10, 1)
WINDOW_END = date(2026, 10, 30)          # inclusive: 30 daily snapshots
SIM_START = WINDOW_START - timedelta(days=14)  # stock already on shelves on day 1


def daterange(start, end):
    d = start
    while d <= end:
        yield d
        d += timedelta(days=1)


# --------------------------------------------------------------------------
# Reference data
# --------------------------------------------------------------------------

# family_cd, family_name, default zone, expected date type, units, price range
FAMILIES = [
    ("SUPP", "Food supplements",                 "A", "BBE", ["unit", "g"], (8.0, 35.0), 18),
    ("SKIN", "Skincare & dermocosmetics",        "A", "BBE", ["ml"],        (6.0, 40.0), 20),
    ("BABY", "Baby food & formula",              "A", "BBE", ["g"],         (3.0, 30.0), 14),
    ("COLD", "Refrigerated probiotics & meals",  "C", "EXP", ["g", "ml"],   (3.0, 25.0), 12),
    ("OTCM", "Over-the-counter medicines",       "A", "EXP", ["unit"],      (4.0, 20.0), 14),
    ("HYGN", "Hygiene & oral care",              "A", "BBE", ["ml"],        (2.0, 12.0), 10),
    ("SPRT", "Sports nutrition & health snacks", "A", "BBE", ["g"],         (1.5, 15.0), 12),
    ("DEVC", "First aid & medical devices",      "A", "EXP", ["unit"],      (3.0, 25.0),  8),
]

NOUNS = {
    "SUPP": ["Vitamin D3", "Magnesium complex", "Omega-3", "Iron + C", "Zinc", "Collagen", "Multivitamin", "Melatonin"],
    "SKIN": ["Hydrating cream", "Sun fluid SPF50", "Micellar water", "Repair balm", "Cleansing gel", "Night serum"],
    "BABY": ["Infant formula 1", "Follow-on formula 2", "Baby cereal", "Fruit puree pouch", "Rice porridge"],
    "COLD": ["Probiotic drink", "Kefir shot", "Fresh baby meal", "Probiotic yoghurt", "Live culture tonic"],
    "OTCM": ["Paracetamol 500mg", "Ibuprofen 200mg", "Throat lozenges", "Antihistamine 10mg", "Rehydration salts"],
    "HYGN": ["Mouthwash", "Toothpaste sensitive", "Intimate wash", "Hand sanitiser", "Shower oil"],
    "SPRT": ["Protein bar", "Oat bites", "Electrolyte powder", "Whey protein", "Energy gel"],
    "DEVC": ["Sterile gauze", "Wound dressings", "Saline ampoules", "Plasters assorted", "Disinfectant wipes"],
}
BRANDS = ["Vitalis", "Natura+", "Dermacare", "Puravie", "Medilab", "Bioform", "Kidsvia", "Activa"]

PACK_SIZES = {
    "g": [30, 50, 100, 150, 200, 250, 400, 500, 800],
    "ml": [15, 30, 50, 75, 100, 150, 200, 250, 500],
    "unit": [1, 10, 20, 30, 60, 90],
}

BRANCH_CITIES = [
    ("Brussels Centre", "Brussels", "Brussels-Capital"),
    ("Ixelles", "Brussels", "Brussels-Capital"),
    ("Schaerbeek", "Brussels", "Brussels-Capital"),
    ("Antwerp Meir", "Antwerp", "Flanders"),
    ("Ghent Korenmarkt", "Ghent", "Flanders"),
    ("Leuven", "Leuven", "Flanders"),
    ("Mechelen", "Mechelen", "Flanders"),
    ("Bruges", "Bruges", "Flanders"),
    ("Hasselt", "Hasselt", "Flanders"),
    ("Liège Centre", "Liège", "Wallonia"),
    ("Namur", "Namur", "Wallonia"),
    ("Mons", "Mons", "Wallonia"),
    ("Charleroi", "Charleroi", "Wallonia"),
    ("Louvain-la-Neuve", "Ottignies-Louvain-la-Neuve", "Wallonia"),
    ("Wavre", "Wavre", "Wallonia"),
]


def branch_hash(i):
    return hashlib.sha256(f"branch-{i}-{SEED}".encode()).hexdigest()[:16]


BRANCHES = [
    {"branch_hash": branch_hash(i), "branch_name": n, "city": c, "region": r}
    for i, (n, c, r) in enumerate(BRANCH_CITIES)
]

# Story elements, chosen once
OUTLIER_UNEXPLOITABLE_BRANCH = BRANCHES[11]["branch_hash"]   # receives a lot of stock it never puts on sale
MANUAL_COUNT_BRANCHES = {BRANCHES[4]["branch_hash"], BRANCHES[9]["branch_hash"]}  # error-prone stock counts
MISSING_DAY = (BRANCHES[6]["branch_hash"], date(2026, 10, 14))  # export never arrived

# --------------------------------------------------------------------------
# Product catalogue
# --------------------------------------------------------------------------

products = []
family_weights = [f[6] for f in FAMILIES]
for i in range(1, 141):
    fam = rng.choices(FAMILIES, weights=family_weights)[0]
    code, _, _, _, units, (pmin, pmax), _ = fam
    unit = rng.choice(units)
    size = rng.choice(PACK_SIZES[unit])
    noun = rng.choice(NOUNS[code])
    brand = rng.choice(BRANDS)
    suffix = f"{size}{'' if unit == 'unit' else unit}" + (" pcs" if unit == "unit" and size > 1 else "")
    products.append({
        "product_id": f"P-{i:04d}",
        "product_name": f"{brand} {noun} {suffix}".strip(),
        "family_cd": code,
        "pack_unit": unit,
        "pack_size": size,
        "list_price": round(rng.uniform(pmin, pmax), 2),
        # Master-data bug: price per 100 g/ml calculated per 1000 (x10) for
        # most skincare and part of the sports range.
        "ppu_bug": (code == "SKIN" and rng.random() < 0.70) or (code == "SPRT" and rng.random() < 0.50),
    })

FAMILY_BY_CODE = {f[0]: f for f in FAMILIES}

# --------------------------------------------------------------------------
# Simulate stock lots and daily snapshots
# --------------------------------------------------------------------------


def discount_for(days_to_expiry):
    if days_to_expiry > 45:
        return 0.0
    if days_to_expiry >= 30:
        return 0.2
    if days_to_expiry >= 15:
        return 0.3
    if days_to_expiry >= 7:
        return 0.5
    return 0.7


lots = []
lot_seq = 0
for b in BRANCHES:
    for d in daterange(SIM_START, WINDOW_END):
        for _ in range(rng.randint(2, 5)):
            lot_seq += 1
            p = rng.choice(products)
            fam = FAMILY_BY_CODE[p["family_cd"]]
            received = rng.randint(6, 48)

            # Unexploitable stock: part of the delivery never put on sale
            p_short = 0.40 if b["branch_hash"] == OUTLIER_UNEXPLOITABLE_BRANCH else 0.10
            short = 0
            if rng.random() < p_short:
                max_short = max(1, int(received * (0.45 if b["branch_hash"] == OUTLIER_UNEXPLOITABLE_BRANCH else 0.2)))
                short = rng.randint(1, max_short)
            listed = received - short

            # Rule: listed must not exceed received (injected, lot level)
            listed_gt_received = rng.random() < 0.006
            if listed_gt_received:
                listed = received + rng.randint(1, 5)

            # Date type (master data, lot level)
            expected_dt = fam[3]
            date_type = expected_dt
            if p["family_cd"] == "COLD" and rng.random() < 0.18:
                date_type = "BBE"
            elif rng.random() < 0.015:
                date_type = "BBE" if expected_dt == "EXP" else "EXP"
            if rng.random() < 0.01:
                date_type = None

            zone = "Q" if rng.random() < 0.02 else fam[2]

            lots.append({
                "lot_id": f"L-{lot_seq:06d}",
                "branch": b["branch_hash"],
                "product": p,
                "arrival": d,
                "expiry": d + timedelta(days=rng.randint(7, 75)),
                "received": received,
                "listed": listed,
                "date_type": date_type,
                "zone": zone,
                # hidden issue: some lots stay on sale after expiry
                "overstay_days": rng.randint(1, 3) if rng.random() < 0.03 else 0,
            })

rows = []
for lot in lots:
    p = lot["product"]
    sold = 0
    d = lot["arrival"]
    last_day = min(WINDOW_END, lot["expiry"] + timedelta(days=lot["overstay_days"]))
    while d <= last_day:
        if d > lot["arrival"]:
            dte = (lot["expiry"] - d).days
            disc = discount_for(dte)
            rate = 0.04 + disc * 0.25
            sold = min(lot["listed"], sold + sum(rng.random() < rate for _ in range(lot["listed"] - sold)))
        remaining = lot["listed"] - sold

        if d >= WINDOW_START and not (lot["branch"], d) == MISSING_DAY:
            dte = (lot["expiry"] - d).days
            disc = discount_for(dte)
            list_price = p["list_price"]
            sale_price = round(list_price * (1 - disc), 2)

            # Rule: discount not applied correctly (row level)
            if disc > 0 and rng.random() < 0.010:
                sale_price = list_price if rng.random() < 0.6 else round(list_price * (1 - rng.choice([0.1, 0.2, 0.3, 0.5])), 2)
                if abs(sale_price - round(list_price * (1 - disc), 2)) < 0.01:
                    sale_price = list_price

            if p["pack_unit"] == "unit":
                ppu = 0.0
            else:
                ppu = round(sale_price / p["pack_size"] * 100, 2)
                if p["ppu_bug"]:
                    ppu = round(ppu * 10, 2)
                elif rng.random() < 0.01:
                    ppu = round(ppu * rng.choice([0.5, 1.5, 2.0]), 2)

            q_recv, q_listed, q_sold, q_rem = lot["received"], lot["listed"], sold, remaining

            # Rule: remaining != listed - sold (row level, worse in two branches)
            p_rem = 0.03 if lot["branch"] in MANUAL_COUNT_BRANCHES else 0.005
            if rng.random() < p_rem:
                q_rem = q_rem + rng.choice([-3, -2, -1, 1, 2, 3])

            # Rule: negative quantity (row level)
            if rng.random() < 0.0015:
                which = rng.choice(["recv", "sold", "rem"])
                if which == "recv":
                    q_recv = -q_recv
                elif which == "sold":
                    q_sold = -max(q_sold, 1)
                else:
                    q_rem = -max(q_rem, 1)

            # Rule: negative price (row level)
            if rng.random() < 0.0015:
                which = rng.choice(["list", "sale", "ppu"])
                if which == "list":
                    list_price = -list_price
                elif which == "sale":
                    sale_price = -sale_price
                else:
                    ppu = -ppu if ppu else -1.0

            # Messy units from a second export system (row level)
            unit = p["pack_unit"]
            if rng.random() < 0.03:
                unit = {"g": rng.choice(["G", "gr"]), "ml": rng.choice(["ML", "mL"]),
                        "unit": rng.choice(["pcs", "pc", ""])}[unit]

            rows.append({
                "snapshot_dt": d.isoformat(),
                "branch_hash": lot["branch"],
                "lot_id": lot["lot_id"],
                "product_id": p["product_id"],
                "product_name": p["product_name"],
                "family_cd": p["family_cd"],
                "storage_zone": lot["zone"],
                "date_type": lot["date_type"] if lot["date_type"] else "",
                "expiry_dt": lot["expiry"].isoformat(),
                "prc_list": f"{list_price:.2f}",
                "disc_rate": f"{disc:.2f}",
                "prc_sale": f"{sale_price:.2f}",
                "pack_size": p["pack_size"],
                "pack_unit": unit,
                "ppu_100": f"{ppu:.2f}",
                "qty_recv": q_recv,
                "qty_listed": q_listed,
                "qty_sold": q_sold,
                "qty_remaining": q_rem,
            })

        if remaining <= 0:
            break
        d += timedelta(days=1)

# Duplicate rows: the export occasionally sends a row twice
dupes = [r for r in rows if rng.random() < 0.003]
rows.extend(dupes)

# Order like a daily export: by date, then shuffled within the day
rng.shuffle(rows)
rows.sort(key=lambda r: r["snapshot_dt"])

# --------------------------------------------------------------------------
# Write files
# --------------------------------------------------------------------------

RAW_DIR.mkdir(parents=True, exist_ok=True)
SEED_DIR.mkdir(parents=True, exist_ok=True)

with open(RAW_DIR / "inventory_snapshots.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)

with open(SEED_DIR / "product_families.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["family_cd", "family_name", "default_storage_zone", "expected_date_type"])
    for code, name, zone, dt, *_ in FAMILIES:
        w.writerow([code, name, zone, dt])

with open(SEED_DIR / "branches.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=["branch_hash", "branch_name", "city", "region"])
    w.writeheader()
    w.writerows(BRANCHES)

print(f"inventory_snapshots.csv: {len(rows)} rows, {len(lots)} lots simulated")
print(f"product_families.csv: {len(FAMILIES)} rows")
print(f"branches.csv: {len(BRANCHES)} rows")
