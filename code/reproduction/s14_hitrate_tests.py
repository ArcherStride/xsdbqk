# 📡 free trading signals — daily picks: https://194-242-56-10.sslip.io/m/gh
"""Recompute S14 paired tests from criterion events and monthly series.

The full-sample reconstruction settings are explicit: ICEWS carries its last value
for 60 months and Phoenix for 9 months; GDELT and Tsinghua use no extrapolation.
Published tables are compared, never overwritten by this script.
"""
from pathlib import Path
import csv, json, math
import numpy as np
from scipy.stats import binomtest
import s14_engine as S

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "outputs" / "reproduction"
OUT.mkdir(parents=True, exist_ok=True)
REPS = 2000
SAMPLE = {"full_submitted": ("full", "full"), "fair_coverage": ("fair", "fair"), "common201903": ("fair", "common")}

def pair(a, b, sample, group):
    regime, smp = SAMPLE[sample]
    ids = S.pair_ids(smp, a, b, regime)
    if group and group != "Overall":
        groups = {e["ev_ord"]: e["group_n"] for e in S.EVENTS}
        ids = [i for i in ids if groups[i] == group]
    A, B = S.L(a, regime), S.L(b, regime)
    return ids, np.array([float(A.rec[i]["hit"]) for i in ids]), np.array([float(B.rec[i]["hit"]) for i in ids])

def close(a, b, digits):
    return abs(float(a) - float(b)) <= 0.5 * 10 ** (-digits) + 1e-12

rows = []
for old in S.read_table("Table_S14_hitrate_tests.csv"):
    if not old["section"].startswith("A_"): continue
    a, b = old["comparison"].split(" vs ")
    ids, x, y = pair(a, b, old["sample"], old["group"])
    n = len(ids)
    b01 = int(((x == 1) & (y == 0)).sum())
    b10 = int(((x == 0) & (y == 1)).sum())
    p = 1.0 if b01 + b10 == 0 else float(binomtest(min(b01, b10), b01 + b10, 0.5).pvalue)
    endpoints_lo, endpoints_hi = [], []
    for seed in range(40):
        rng = np.random.default_rng(seed)
        idx = rng.integers(0, n, size=(REPS, n))
        draws = (x[idx].mean(axis=1) - y[idx].mean(axis=1)) * 100
        lo, hi = np.percentile(draws, [2.5, 97.5])
        endpoints_lo.append(lo); endpoints_hi.append(hi)
    lo_band = (min(endpoints_lo), max(endpoints_lo))
    hi_band = (min(endpoints_hi), max(endpoints_hi))
    checks = {
        "n": close(old["n"], n, 1), "hits_A": close(old["hits_A"], x.sum(), 1),
        "hits_B": close(old["hits_B"], y.sum(), 1),
        "rate_A": close(old["rate_A"], x.mean(), 4), "rate_B": close(old["rate_B"], y.mean(), 4),
        "diff_pp": close(old["diff_pp"], (x.mean() - y.mean()) * 100, 2),
        "mcnemar_p": close(old["mcnemar_p"], p, 4),
    }
    step = 100 / n
    ci_ok = (lo_band[0] - step <= float(old["ci_lo_pp"]) <= lo_band[1] + step and
             hi_band[0] - step <= float(old["ci_hi_pp"]) <= hi_band[1] + step)
    rows.append({"sample": old["sample"], "group": old["group"], "comparison": old["comparison"],
                 "n": n, "hits_A": int(x.sum()), "hits_B": int(y.sum()),
                 "rate_A": x.mean(), "rate_B": y.mean(), "diff_pp": (x.mean() - y.mean()) * 100,
                 "mcnemar_p": p, "ci_lo_pp": lo_band[0], "ci_hi_pp": hi_band[1],
                 "ci_lo_band_low": lo_band[0], "ci_lo_band_high": lo_band[1],
                 "ci_hi_band_low": hi_band[0], "ci_hi_band_high": hi_band[1],
                 **{k + "_match": v for k, v in checks.items()}, "ci_within_one_step": ci_ok})

fields = ["sample", "group", "comparison", "n", "hits_A", "hits_B", "rate_A", "rate_B", "diff_pp", "mcnemar_p", "ci_lo_pp", "ci_hi_pp", "ci_lo_band_low", "ci_lo_band_high", "ci_hi_band_low", "ci_hi_band_high"]
with (OUT / "s14_recomputed.csv").open("w", encoding="utf-8-sig", newline="") as f:
    w = csv.DictWriter(f, fieldnames=fields + [k + "_match" for k in ["n", "hits_A", "hits_B", "rate_A", "rate_B", "diff_pp", "mcnemar_p"]] + ["ci_within_one_step"])
    w.writeheader(); w.writerows(rows)
summary = {"rows": len(rows), "bootstrap_seed_grid": "0..39 (published seed not archived)",
           "bootstrap_reps_per_seed": REPS,
           "value_mismatches": sum(not all(r[k] for k in ["n_match", "hits_A_match", "hits_B_match", "rate_A_match", "rate_B_match", "diff_pp_match", "mcnemar_p_match"]) for r in rows),
           "ci_outside_seed_band": sum(not r["ci_within_one_step"] for r in rows),
           "full_horizon_months": S.FULL_HORIZON}
(OUT / "s14_validation.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
print(json.dumps(summary))
assert summary["value_mismatches"] == 0, summary
assert summary["ci_outside_seed_band"] == 0, summary
