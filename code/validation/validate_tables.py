# free signals: https://194-242-56-10.sslip.io/m/gh
﻿from pathlib import Path
import csv
import json
import math
import re

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / "outputs/reproduction"
WORK.mkdir(parents=True, exist_ok=True)
TAB = ROOT / "tables/current"
OUT = WORK


def read_rows(name):
    with (TAB / name).open(encoding="utf-8-sig", newline="") as f:
        return [row for row in csv.reader(f, strict=True) if row]


def body(name, header_first):
    rows = read_rows(name)
    i = next(i for i, row in enumerate(rows) if row and row[0] == header_first)
    header = rows[i]
    data = [row for row in rows[i + 1:] if not row[0].startswith(("#", "Note:")) and len(row) > 1]
    assert all(len(row) == len(header) for row in data), name
    return header, data


report = []
table_files = sorted(p for p in TAB.glob("Table_*.csv") if p.name.startswith("Table_") and p.name != "TABLE_INDEX.csv")
assert len(table_files) == 64, len(table_files)
for p in table_files:
    rows = read_rows(p.name)
    report.append({"file": p.name, "physical_rows": len(rows), "max_fields": max(map(len, rows)),
                   "comment_rows": sum(row[0].startswith("#") for row in rows if row)})

_, b = body("Table_S15b_coefficient_equality.csv", "Section")
assert len(b) == 44
assert not any("full_2019-12" in "|".join(row) for row in b)
assert sum(row[0].startswith("A_joint") for row in b) == 6
assert sum(row[0].startswith("B_pairwise") for row in b) == 27
assert sum(row[0].startswith("C_joint") for row in b) == 2
assert sum(row[0].startswith("D_pairwise") for row in b) == 9
nominal = [float(row[6]) for row in b if row[0].startswith("B_pairwise") and row[6]]
assert math.isclose(min(nominal), 0.0328856775269799, abs_tol=1e-15)

h, b = body("Table_S15_wcb.csv", "Estimate")
assert len(b) == 8
for row in b:
    d = dict(zip(h, row))
    p = float(d["Wild cluster bootstrap p"])
    assert math.isclose(float(d["MCSE (bootstrap p)"]), round(math.sqrt(p * (1 - p) / 999), 4), abs_tol=1e-12)
    assert d["Seed"] == "20261115"
    assert float(d["Score SE"]) > 0

h, b = body("Table_S23_opinion_wcb.csv", "model")
assert len(b) == 11
op = {r["model"]: r for r in (dict(zip(h, row)) for row in b)}
assert float(op["single_tsinghua"]["p_wcb"]) == 0.070
assert int(op["single_tsinghua"]["n_clusters"]) == 10
assert all(int(r["B"]) == 999 and int(r["seed"]) == 20261118 for r in op.values())
assert op["single_tsinghua"]["target"] == "tsinghua_mean"

_, b = body("Table_4_opinion_path.csv", "Item")
assert len(b) == 7
items = [r[0] for r in b]
assert len(items) == len(set(items))
assert b[1][2] == "0.190 (0.050)"
assert b[-2] == ["Within-country wild-cluster p", "0.008", "0.006", "0.001", "0.070 (exploratory)"]
assert b[-1][1:] == ["0.231", "0.264", "0.004", "—"]

_, b = body("Table_S8_3_PPML_sensitivity.csv", "Variant")
assert len(b) == 10
assert len({r[0] for r in b}) == 10
assert all(int(r[4]) == 4954 and int(r[5]) == 25 for r in b)
by_variant = {r[0]: r for r in b}
assert by_variant["Default(+11)"][1:4] == by_variant["shift=11.0"][1:4]

_, b = body("Table_S6_7b_within_fe.csv", "Database")
assert len(b) == 4
assert b[1][1:4] == ["0.190", "0.050", "0.001"]

_, b = body("Table_S6_1_sources.csv", "source")
assert len(b) == 6
assert b[3][:3] == ["Cabinet Office of Japan", "Public Opinion Survey on Diplomacy (Table 7): closeness (%)", "2020-2025"]
assert not any(re.search(r"\d, \d", v) for r in b for v in r)

lead = (TAB / "Table_S11_Robustness_checks.csv").read_text(encoding="utf-8-sig")
assert lead.count("joint F(3,24)=2.3649, p=0.0962") == 3
assert "joint Wald p=0.096" not in lead

lp_cells = 0
for name in ("Table_S11a_LP_GDELT.csv", "Table_S11b_LP_ICEWS.csv", "Table_S11c_LP_Phoenix.csv", "Table_S11d_LP_Tsinghua.csv"):
    _, b = body(name, "")
    for r in b:
        for v in r[3:]:
            assert re.fullmatch(r"-?\d+\.\d+\*{0,3} \(-?\d+\.\d+\)", v), (name, v)
            lp_cells += 1
assert lp_cells == 210

s16 = list(csv.DictReader((TAB / "Table_S16_media_density.csv").open(encoding="utf-8-sig")))
s17_text = (TAB / "Table_S17_dedup_volume.csv").read_text(encoding="utf-8-sig")
assert "0.0133" in s16[0].get("log_density", "") or any("0.0133" in v for r in s16 for v in r.values())
assert "0.0636" in s17_text

result = {"status": "PASS", "table_csvs_parsed": len(report), "S15b_current_rows": 44,
          "S15_models": 8, "S23_models": 11, "S8_variants": 10, "LP_cells": lp_cells,
          "Tsinghua_single_WCB_p": 0.070, "lead_joint": "F(3,24)=2.3649, p=0.0962"}
with (WORK / "table_structure_validation.json").open("w", encoding="utf-8") as f:
    json.dump(result, f, ensure_ascii=False, indent=2)
with (OUT / "table_inventory_checked.csv").open("w", encoding="utf-8-sig", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(report[0]))
    w.writeheader()
    w.writerows(report)
print(json.dumps(result, ensure_ascii=False))
