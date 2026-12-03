# 📡 free trading signals — daily picks: https://194-242-56-10.sslip.io/m/gh
from pathlib import Path

import csv
import re
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
GH = ROOT
OUT = ROOT / "outputs" / "reproduction" / "lp"
R = pd.read_csv(OUT / "lp_irf_all.csv")
R = R[(R.db != "Tsinghua") | (R.spec == "TS-Total")].copy()
assert len(R) == 210, len(R)
lookup = {(r.db, r.spec, r.trade, int(r.h)): r for r in R.itertuples()}
FILES = {"GDELT":"Table_S11a_LP_GDELT.csv", "ICEWS":"Table_S11b_LP_ICEWS.csv", "Phoenix":"Table_S11c_LP_Phoenix.csv", "Tsinghua":"Table_S11d_LP_Tsinghua.csv"}
cell_re = re.compile(r"^(-?\d+\.\d+)(\*{0,3}) \((-?\d+\.\d+)\)$")
rows = []
for db, filename in FILES.items():
    src = GH / "tables" / "current" / filename
    lines = src.read_text(encoding="utf-8-sig").splitlines()
    out_lines = [lines[0]]
    for line in lines[1:]:
        if not line or line.startswith("Note:") or line.startswith("#"):
            continue
        parsed = next(csv.reader([line]))
        if len(parsed) < 10:
            continue
        spec_label, trade = parsed[1], parsed[2]
        specs = ["TS-Total"] if db == "Tsinghua" else [f"{dict(GDELT='GD',ICEWS='IW',Phoenix='PH')[db]}-{x}" for x in ("Total","Export","Import")]
        candidates = specs if db == "Tsinghua" else [spec_label]
        rr = None
        for spec in candidates:
            key = (db,spec,trade,0)
            if key in lookup:
                rr = lookup[key]; break
        if rr is None:
            raise KeyError((db,spec_label,trade))
        new_cells = []
        for h in range(7):
            rr = lookup[(db,spec,trade,h)]
            stars = "***" if rr.pv < .001 else "**" if rr.pv < .01 else "*" if rr.pv < .05 else ""
            cell = f"{rr.Est:.3f}{stars} ({rr.SE:.3f})"
            new_cells.append(cell)
            old_cell = parsed[h+3].strip()
            m = cell_re.match(old_cell)
            rows.append({"db":db,"spec":spec,"trade":trade,"h":h,"old_cell":old_cell,
                         "new_cell":cell,"old_est":m.group(1) if m else "","new_est":f"{rr.Est:.3f}",
                         "old_se":m.group(3) if m else "","new_se":f"{rr.SE:.3f}","p":rr.pv,"n":rr.n,
                         "coef_match":bool(m and abs(float(m.group(1))-round(rr.Est,3))<1e-12),
                         "se_match":bool(m and abs(float(m.group(3))-round(rr.SE,3))<1e-12),
                         "star_match":bool(m and m.group(2)==stars)})
        out_lines.append(",".join(parsed[:3]+new_cells))
    note = ("Note: *** p < 0.001, ** p < 0.01, * p < 0.05 (two-tailed). Cells show coefficient (standard error); "
            "country-clustered standard errors. All coefficient/SE pairs were re-estimated from the released monthly series and panel. "
            "These are distributed-lag associations, not future-outcome local projections.")
    out_lines.append(note)
    (OUT / filename).write_text("\n".join(out_lines)+"\n",encoding="utf-8-sig")
D = pd.DataFrame(rows)
D.to_csv(OUT / "lp_cell_comparison.csv",index=False,encoding="utf-8-sig")
print({"cells":len(D),"coef_match":int(D.coef_match.sum()),"se_match":int(D.se_match.sum()),"star_match":int(D.star_match.sum()),
       "coef_diff":int((~D.coef_match).sum()),"se_diff":int((~D.se_match).sum()),"star_diff":int((~D.star_match).sum())})
print(D[(~D.coef_match)|(~D.se_match)].head(30).to_string(index=False))
