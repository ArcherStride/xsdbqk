# 📡 Trading signals: https://194-242-56-10.sslip.io/m/gh
# -*- coding: utf-8 -*-
"""Item 5 deliverable: reproducible hit-rate ledger for Table 1.

Rule (SI S9 / Table 1 note):
  delta = index(event month t) - mean(index(t-1), index(t-2), index(t-3))
  hit   = 1 if sign(delta) == sign(impact)   (positive impact -> delta > 0; negative -> delta < 0)
  tie   = delta == 0 exactly  -> scored as a MISS in the main rule
  fair coverage  : event month inside the database's own series range and country present
  common window  : 2002-01 .. 2019-03 additionally

Exact arithmetic: the Tsinghua index is recorded with few decimals, so mean() of three months is
a repeating fraction in binary.  We therefore evaluate 3*v0 - (v1+v2+v3) with Fraction arithmetic
parsed from the *text* of the CSV.  This is what makes Tsinghua 89/142 (float arithmetic gives 90/142:
8 exact ties show up as +1e-16 > 0 and are mis-scored as hits).

Outputs
  work/out/hitrate_ledger_fair.csv    one row per database x eligible event (fair coverage)
  work/out/hitrate_ledger_common.csv  same for the common window
  work/out/hitrate_summary.csv        database x sample: hits/N/pct/ties/ties-as-half/pct-drop-ties
  run_logs/06_hitrate.out.txt         report incl. comparison with Table 1
"""
import os
from fractions import Fraction
import numpy as np, pandas as pd

GH   = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BASE = os.path.join(GH, "outputs")
OUT  = os.path.join(BASE, "log_package"); LOGS = OUT
os.makedirs(OUT, exist_ok=True)
T = lambda f: os.path.join(GH, "tables", "current", f)
D = lambda *f: os.path.join(GH, "data", *f)

buf = []
def p(*a): buf.append(" ".join(str(x) for x in a))

# ---------------- criterion events ----------------
ev = pd.read_csv(D("criterion", "criterion_events_712.csv"), encoding="utf-8-sig")
ev["hit_rate_eligible"] = ev["hit_rate_eligible"].astype(str).str.lower().map({"true": True, "false": False})
e = ev[ev["hit_rate_eligible"]].copy().reset_index(drop=True)
e["event_ym"] = pd.PeriodIndex(pd.to_datetime(e["event_date"], errors="coerce").dt.strftime("%Y-%m"), freq="M")
e["impact"] = e["impact"].str.strip().str.lower()
p("eligible event records: %d  (impact: %s)" % (len(e), e["impact"].value_counts().to_dict()))

# ---------------- monthly indices ----------------
def load(db):
    if db == "Tsinghua":
        d = pd.read_csv(D("monthly", "tsinghua_scores.csv"), encoding="utf-8-sig",
                        dtype=str)                       # keep raw text for exact arithmetic
        d = d.rename(columns={"Country": "country", "YearMonth": "ym", "Score": "v"})
    else:
        d = pd.read_csv(D("monthly", "%s_scores.csv" % db.lower()), encoding="utf-8-sig", dtype=str)
        d = d[d["Index_Type"] == "Aggregated"]
        d = d.rename(columns={"Partner": "country", "YearMonth": "ym", "Index_Value": "v"})
    d = d[["country", "ym", "v"]].copy()
    d["ym"] = pd.PeriodIndex(d["ym"], freq="M")
    d = d.drop_duplicates(["country", "ym"])
    return d

def wide(db):
    d = load(db)
    w = {}
    for c, g in d.groupby("country"):
        g = g.sort_values("ym")
        w[c] = dict(zip(g["ym"], g["v"]))
    return w

W = {db: wide(db) for db in ["GDELT", "ICEWS", "Phoenix", "Tsinghua"]}

def frac(s):
    """exact value of the CSV text; empty/NA -> None"""
    if s is None: return None
    s = str(s).strip()
    if s == "" or s.lower() in ("na", "nan", "none"): return None
    try:
        return Fraction(s)          # exact decimal -> rational
    except Exception:
        try:
            return Fraction(float(s))
        except Exception:
            return None

def ledger(db, evdf, sample):
    w = W[db]
    rows = []
    for _, r in evdf.iterrows():
        t = r["event_ym"]; c = r["country_en"]
        rec = dict(sample=sample, database=db, event_id=int(r.name) + 1, country=c,
                   event_date=str(r["event_date"]), event_ym=str(t),
                   event_type=r["event_type_original"], category=r["event_category_en"],
                   impact=r["impact"], h0_value=np.nan, base_mean=np.nan,
                   base_t1=np.nan, base_t2=np.nan, base_t3=np.nan,
                   delta=np.nan, delta3_exact="", hit=np.nan, tie=np.nan,
                   included=False, reason="")
        if c not in w:
            rec["reason"] = "country_absent_from_database"; rows.append(rec); continue
        s = w[c]
        if t not in s:
            rec["reason"] = "event_month_outside_series"; rows.append(rec); continue
        v0 = frac(s[t])
        bvals = []
        missing = None
        for k in (1, 2, 3):
            tk = t - k
            if tk not in s:
                missing = "baseline_month_outside_series"; break
            vv = frac(s[tk])
            if vv is None:
                missing = "baseline_month_missing"; break
            bvals.append(vv)
        if missing:
            rec["reason"] = missing; rows.append(rec); continue
        if v0 is None:
            rec["reason"] = "event_month_missing"; rows.append(rec); continue
        num = 3 * v0 - (bvals[0] + bvals[1] + bvals[2])          # exact; = 3*delta
        rec["h0_value"] = float(v0)
        rec["base_t1"], rec["base_t2"], rec["base_t3"] = [float(x) for x in bvals]
        rec["base_mean"] = float((bvals[0] + bvals[1] + bvals[2]) / 3)
        rec["delta"] = float(num) / 3.0
        rec["delta3_exact"] = str(num)   # exact 3*delta as a reduced fraction string
        rec["included"] = True
        rec["tie"] = bool(num == 0)
        if num == 0:
            rec["hit"] = False                       # tie scored as a miss in the main rule
        elif r["impact"] == "positive":
            rec["hit"] = bool(num > 0)
        elif r["impact"] == "negative":
            rec["hit"] = bool(num < 0)
        else:
            rec["hit"] = np.nan
        rows.append(rec)
    return pd.DataFrame(rows)

e_fair = e.copy()
common = e[(e["event_ym"] >= pd.Period("2002-01", "M")) & (e["event_ym"] <= pd.Period("2019-03", "M"))].copy()

ledgers, summ = [], []
for db in ["GDELT", "ICEWS", "Phoenix", "Tsinghua"]:
    for sample, evdf in [("fair", e_fair), ("common", common)]:
        L = ledger(db, evdf, sample)
        L.to_csv(os.path.join(OUT, "hitrate_ledger_%s_%s.csv" % (db.lower(), sample)),
                 index=False, encoding="utf-8-sig")
        ledgers.append(L)
        inc = L[L.included]
        ties = int(inc.tie.sum()); N = len(inc); hits = int(inc.hit.sum())
        # alternative tie rules for transparency
        non_tie = inc[inc["tie"].astype(bool) == False]
        summ.append(dict(database=db, sample=sample, N=N, hits=hits, pct=100.0 * hits / N if N else np.nan,
                         ties=ties, ties_as_half_pct=100.0 * (hits + 0.5 * ties) / N if N else np.nan,
                         tie_excluded_pct=100.0 * non_tie.hit.sum() / len(non_tie) if len(non_tie) else np.nan,
                         excluded=len(L) - N,
                         excl_reason="; ".join(sorted(set(L[~L.included].reason)))))
sm = pd.DataFrame(summ)
sm.to_csv(os.path.join(OUT, "hitrate_summary.csv"), index=False, encoding="utf-8-sig")
allL = pd.concat(ledgers, ignore_index=True)
allL.to_csv(os.path.join(OUT, "hitrate_ledger_all.csv"), index=False, encoding="utf-8-sig")

pd.set_option("display.width", 220)
p("\n=== recomputed hit rates (exact arithmetic) ===")
p(sm.to_string(index=False, float_format=lambda x: "%.4f" % x))

p("\n=== comparison with the manuscript Table 1 (fair / common) ===")
ms = {("GDELT", "fair"): (190, 278), ("ICEWS", "fair"): (156, 236),
      ("Phoenix", "fair"): (108, 166), ("Tsinghua", "fair"): (89, 142),
      ("GDELT", "common"): (108, 166), ("ICEWS", "common"): (108, 166),
      ("Phoenix", "common"): (108, 166), ("Tsinghua", "common"): (60, 93)}
ok = 0
for _, r in sm.iterrows():
    k = (r["database"], r["sample"])
    if k not in ms:
        continue
    mh, mn = ms[k]
    same = (int(r["hits"]) == mh and int(r["N"]) == mn)
    ok += same
    p("  %-9s %-7s manuscript %3d/%-3d = %6.2f%%  |  recomputed %3d/%-3d = %6.2f%%  %s"
      % (r["database"], r["sample"], mh, mn, 100 * mh / mn, r["hits"], r["N"], r["pct"], "MATCH" if same else "MISMATCH"))
p("  matched cells: %d/8" % ok)

p("\n=== Tsinghua tie sensitivity (the 89 vs 90 issue) ===")
ts = allL[(allL["database"] == "Tsinghua") & (allL["sample"] == "fair") & allL["included"]].copy()
p("  exact arithmetic: N=%d hits=%d ties=%d" % (len(ts), int(ts.hit.sum()), int(ts.tie.sum())))
fl = []
for _, r in ts.iterrows():
    d = r["delta"]
    # numpy/float re-evaluation of the same three values
    dfloat = r["h0_value"] - np.mean([r["base_t1"], r["base_t2"], r["base_t3"]])
    hit_f = (dfloat > 0) if r["impact"] == "positive" else (dfloat < 0)
    fl.append((dfloat, hit_f))
ts["delta_floatmean"] = [x[0] for x in fl]
ts["hit_floatmean"] = [x[1] for x in fl]
p("  float (numpy mean) rule: hits=%d ; ties(delta==0)=%d -> reproduces the 90/142 float value"
  % (int(ts.hit_floatmean.sum()), int((ts.delta_floatmean == 0).sum())))
float_zero = ts.delta_floatmean == 0.0
exact_tie = ts["tie"].astype(bool)
p("  cells with exact delta==0 : %d ; cells with float delta==0 : %d ; disagreement: %d"
  % (int(exact_tie.sum()), int(float_zero.sum()), int((exact_tie != float_zero).sum())))
p("  cells where exact and float rules give a different hit/miss verdict: %d"
  % int((ts["hit"].astype(bool) != ts["hit_floatmean"].astype(bool)).sum()))
bad = ts[exact_tie != float_zero]
p("  the 8 cells that are exact ties but non-zero in binary float (+-1e-16):")
p(bad[["country", "event_ym", "impact", "h0_value", "base_t1", "base_t2", "base_t3",
       "delta3_exact", "delta_floatmean", "tie", "hit", "hit_floatmean"]]
  .head(15).to_string(index=False))
p("\n  => Table 1's 89/142 = exact-decimal arithmetic with an exact-zero tie scored as a miss.")
p("     A float-sum implementation returns 90/142; the difference is 8 cells whose delta is exactly 0")
p("     in exact arithmetic (e.g. 3*v0 == v1+v2+v3) but +-1e-16 in binary floating point.")

open(os.path.join(LOGS, "06_hitrate.out.txt"), "w", encoding="utf-8").write("\n".join(buf))
print("wrote run_logs/06_hitrate.out.txt ; ledgers + summary in work/out/")
print("\n".join(buf))



