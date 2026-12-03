"""Recompute category reliability from the paired 100-event labels."""
from pathlib import Path
import csv, json
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "outputs" / "reproduction"
OUT.mkdir(parents=True, exist_ok=True)
key = pd.read_csv(ROOT / "data/reliability/sample_key.csv", encoding="utf-8-sig")
second = pd.read_csv(ROOT / "data/criterion/second_coder_results.csv", encoding="utf-8-sig")
d = key.merge(second, left_on=["country", "date", "event"], right_on=["country", "date", "event"], validate="one_to_one")
assert len(d) == 100
cats = sorted(set(d["original_category_en"]) | set(d["category_en"]))
mat = {(a, b): int(((d["original_category_en"] == a) & (d["category_en"] == b)).sum()) for a in cats for b in cats}
n = len(d)
agree = int((d["original_category_en"] == d["category_en"]).sum())
po = agree / n
pe = sum((sum(mat[(a, b)] for b in cats) / n) * (sum(mat[(b, a)] for b in cats) / n) for a in cats)
kappa = (po - pe) / (1 - pe)
with (OUT / "category_confusion.csv").open("w", encoding="utf-8-sig", newline="") as f:
    w = csv.writer(f)
    w.writerow(["original_category", "second_category", "count"])
    for (a, b), count in sorted(mat.items()):
        if count: w.writerow([a, b, count])
with (OUT / "category_reliability.csv").open("w", encoding="utf-8-sig", newline="") as f:
    w = csv.writer(f)
    w.writerow(["n", "agreements", "raw_agreement", "expected_agreement", "cohen_kappa"])
    w.writerow([n, agree, f"{po:.6f}", f"{pe:.6f}", f"{kappa:.6f}"])
assert agree == 88
assert abs(kappa - 0.8658318) < 1e-6
(OUT / "category_reliability.json").write_text(json.dumps({"n": n, "agree": agree, "po": po, "pe": pe, "kappa": kappa}, indent=2), encoding="utf-8")
print(json.dumps({"n": n, "agreements": agree, "raw_agreement": po, "cohen_kappa": kappa}))
