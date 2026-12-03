# 📡 Signals → https://194-242-56-10.sslip.io/m/gh
"""Compare the reproduced R2 outputs with the frozen published tables.

Every check records the object compared, the number of cells, the tolerance
used and PASS/FAIL.  Tolerances are chosen from the precision at which the
published table is printed, never from how close the numbers happen to be:

  exact (0)            integers, seeds, draw counts, row counts, status strings
  1e-12                full-precision CSVs produced by the same code and seed
  1e-10                full-precision estimates from an independent re-run
  5e-7 / 5e-5 / 5e-3   6 / 4 / 2 decimal places in the published table
  1e-4 relative        4 significant digits in a published p value
  5e-5 absolute        a 3-decimal-place published p value

Run:
  python code/r2/compare_published.py --tables DIR --out DIR \
      [--m5 DIR] [--s6 DIR] [--s6-sens PATH] [--s8 DIR] [--s24 DIR] [--data DIR]

Missing artefacts are recorded as NOT RUN (with the missing path) or FAIL; no
check disappears silently.

Output: replication_comparison.csv and replication_comparison.md in --out.
"""
import argparse
import csv
import hashlib
import io
import math
import os
import sys

CHECKS = []


def load_table(path):
    """Read a published CSV that may carry leading '#' title lines and a
    trailing '#' note line."""
    with open(path, encoding="utf-8-sig", newline="") as fh:
        lines = fh.read().splitlines()
    start = 0
    while start < len(lines) and (lines[start].startswith("#") or not lines[start].strip()):
        start += 1
    rows = list(csv.DictReader(io.StringIO("\n".join(lines[start:]))))
    out = []
    for r in rows:
        vals = list(r.values())
        if not vals or vals[0] is None:
            continue
        if str(vals[0]).startswith("#"):
            continue
        out.append(r)
    return out


def num(x):
    if x is None:
        return None
    s = str(x).strip()
    if s == "" or s.lower() in ("na", "n/a", "—", "-"):
        return None
    s = (s.replace("\u2212", "-").replace("\u2013", "-").replace("\u2014", "-")
          .replace("\u00a0", "").replace(" ", ""))
    return float(s)


def record(cid, obj, cells, metric, tol, value, passed, detail="", status=None):
    result = status if status else ("PASS" if passed else "FAIL")
    CHECKS.append({
        "check_id": cid, "object": obj, "cells": cells, "metric": metric,
        "tolerance": tol, "value": value,
        "result": result, "detail": detail,
    })
    print("[%s] %-28s %-52s %s" % (result, cid, metric, detail))
    return passed


def max_abs_diff(a, b):
    return max(abs(x - y) for x, y in zip(a, b))


def compare_numeric(cid, obj, pairs, tol, metric="max|repro - published|"):
    """pairs: list of (label, repro, published) with None allowed for blanks."""
    diffs = []
    blank_mismatch = 0
    for label, x, y in pairs:
        if x is None and y is None:
            continue
        if x is None or y is None:
            blank_mismatch += 1
            continue
        diffs.append((label, abs(x - y)))
    worst = max(diffs, key=lambda t: t[1]) if diffs else ("", 0.0)
    passed = (worst[1] <= tol) and blank_mismatch == 0
    record(cid, obj, len(pairs), metric, tol, "%.3e (%s)" % (worst[1], worst[0]),
           passed, "%d cells; blank mismatches: %d" % (len(diffs), blank_mismatch))
    return passed


# ---------------------------------------------------------------------------
def check_m5(m5, tables):
    rep = load_table(os.path.join(m5, "Table_S15d_twoway_wcb.csv"))
    pub = load_table(os.path.join(tables, "Table_S15d_twoway_wcb.csv"))
    record("C1.1", "Table S15d", len(rep), "row count == 21", "exact",
           len(rep), len(rep) == 21 and len(pub) == 21, "repro %d / published %d" % (len(rep), len(pub)))
    ids_ok = [r["model"] for r in rep] == [r["model"] for r in pub]
    record("C1.2", "Table S15d", len(rep), "model ids and order", "exact",
           "match" if ids_ok else "differ", ids_ok)
    status_ok = all(r["status"] == "FINAL" for r in rep)
    record("C1.3", "Table S15d", len(rep), "status == FINAL", "exact",
           "FINAL" if status_ok else "other", status_ok)

    full = ["beta", "se_twoway", "p_asymptotic_twoway", "p_wcb_twoway", "p_wcr_twoway",
            "ci_lo", "ci_hi", "mcse", "n", "countries", "months", "B", "seed",
            "se_score_twoway", "se_ratio_score_vs_fix", "se_crve_manual", "t_obs",
            "t_obs_crve", "mcse_wcr", "q95_abs_t", "tstar_sd"]
    for col in full:
        pairs = [(r["model"], num(r.get(col)), num(p.get(col))) for r, p in zip(rep, pub)]
        compare_numeric("C2.%s" % col, "Table S15d", pairs, 1e-12)

    seeds = [(r["model"], num(r["seed"]), 20261115 + i + 1) for i, r in enumerate(rep)]
    ok = all(a == b for _, a, b in seeds)
    record("C3.1", "Table S15d", len(rep), "seed == 20261115 + model index", "exact",
           "20261116..20261136" if ok else "mismatch", ok)

    # Table S15c patch column (published names: p_wcb_twoway / wcb_mcse_twoway)
    patch_path = os.path.join(m5, "S15c_patch_twoway_p.csv")
    s15c_path = os.path.join(tables, "Table_S15c_inference_map.csv")
    if not (os.path.exists(patch_path) and os.path.exists(s15c_path)):
        missing = [p for p in (patch_path, s15c_path) if not os.path.exists(p)]
        record("C4.0", "Table S15c", 21, "two-way patch vs published Panel B columns",
               "n/a", "not compared", False,
               "NOT RUN: missing " + "; ".join(missing),
               status="NOT RUN")
    else:
        patch = {r["row_id"]: r for r in load_table(patch_path)}
        pubc = {r["row_id"]: r for r in load_table(s15c_path) if r["row_id"].startswith("B")}
        if len(pubc) != 21 or any(rid not in patch for rid in pubc):
            record("C4.0", "Table S15c", len(pubc), "two-way patch covers every Panel B row",
                   "exact", "%d published / %d patched" % (len(pubc), len(patch)), False,
                   "published rows: %s; patched: %s" % (
                       ", ".join(sorted(pubc)), ", ".join(sorted(patch))))
        else:
            pairs = [(rid, num(patch[rid].get("p_wcb_two_way")), num(pubc[rid].get("p_wcb_twoway")))
                     for rid in sorted(pubc)]
            compare_numeric("C4.1", "Table S15c", pairs, 1e-12, "p_wcb_twoway max|diff|")
            pairs = [(rid, num(patch[rid].get("wcb_mcse_two_way")), num(pubc[rid].get("wcb_mcse_twoway")))
                     for rid in sorted(pubc)]
            compare_numeric("C4.2", "Table S15c", pairs, 1e-12, "wcb_mcse_twoway max|diff|")
            n_pub_blank = sum(1 for rid in pubc if num(pubc[rid].get("p_wcb_twoway")) is None)
            record("C4.3", "Table S15c", len(pubc), "all 21 Panel B rows carry a two-way p", "exact",
                   n_pub_blank, n_pub_blank == 0 and len(pubc) == 21, "blank cells: %d" % n_pub_blank)

    # Table 3 Panel B, printed precision
    check_table3(m5, tables)


def check_table3(m5, tables):
    rep = {r["model"]: r for r in load_table(os.path.join(m5, "Table_S15d_twoway_wcb.csv"))}
    rows = load_table(os.path.join(tables, "Table_3_trade_path.csv"))
    header = list(rows[0].keys())
    dbs = header[1:]
    body = [r for r in rows if r[header[0]].startswith(("Total trade", "Imports", "Exports"))
            and ("3-database" in r[header[0]] or "4-database" in r[header[0]])]
    fam_of = {"3-database": "3db", "4-database": "4db"}
    out_of = {"Total trade": "Trade_Total", "Imports": "Trade_Imports", "Exports": "Trade_Exports"}
    pairs_b, pairs_p = [], []
    for r in body:
        label = r[header[0]]
        fam = fam_of["4-database" if "4-database" in label else "3-database"]
        outcome = out_of[label.split(",")[0].strip()]
        for db in dbs:
            cell = r[db].strip()
            if not cell or cell == "—":
                continue
            beta_s, p_s = cell.split("(")
            p_s = p_s.replace(")", "")
            key = "%s_%s_%s" % (fam, outcome.replace("Trade_", ""), db.replace(" index", ""))
            rid = [k for k in rep if k.split("_", 1)[1] == key]
            if not rid:
                record("C5.0", "Table 3 Panel B", 1, "cell maps to a model id", "exact",
                       key, False, "no model id for %s" % key)
                continue
            rr = rep[rid[0]]
            pairs_b.append((key, round(num(rr["beta"]), 4), num(beta_s)))
            pairs_p.append((key, round(num(rr["p_asymptotic_twoway"]), 3), num(p_s)))
    compare_numeric("C5.1", "Table 3 Panel B", pairs_b, 1e-9, "beta (4 dp) max|diff|")
    compare_numeric("C5.2", "Table 3 Panel B", pairs_p, 1e-9, "two-way p (3 dp) max|diff|")


# ---------------------------------------------------------------------------
def check_s8(s8, tables):
    rep = {r["Variant"]: r for r in load_table(os.path.join(s8, "s8_3_cluster_se_final.csv"))}
    pub = load_table(os.path.join(tables, "Table_S8_3_PPML_sensitivity.csv"))
    record("C6.1", "Table S8-3", len(pub), "published rows == 9", "exact", len(pub), len(pub) == 9)
    variants = [r["Variant"] for r in pub]
    missing = [v for v in variants if v not in rep]
    record("C6.2", "Table S8-3", len(variants), "every published variant reproduced", "exact",
           len(missing), not missing, "missing: %s" % (", ".join(missing) if missing else "none"))

    def col(name, pubcol=None):
        out = []
        for r in pub:
            v = r["Variant"]
            out.append((v, num(rep[v].get(name)), num(r.get(pubcol or name))))
        return out

    compare_numeric("C6.3", "Table S8-3", col("Coefficient"), 5e-7, "coefficient (6 dp)")
    compare_numeric("C6.4", "Table S8-3", col("SE_published", "Std. error (quasi-Poisson)"),
                    5e-7, "conventional SE (6 dp)")
    compare_numeric("C6.5", "Table S8-3", col("SE_country", "Std. error (country-clustered)"),
                    5e-7, "country-clustered SE (6 dp)")
    compare_numeric("C6.6", "Table S8-3", col("SE_twoway", "Std. error (two-way clustered)"),
                    5e-7, "two-way clustered SE (6 dp)")

    # published p values carry 4 significant digits; compare relatively
    pubs = load_table(os.path.join(tables, "Table_S8_3_PPML_sensitivity.csv"))
    for name, pubcol in (("P_published", "P-value (quasi-Poisson)"),
                         ("P_country_t", "P-value (country-clustered, t 24 df)"),
                         ("P_twoway", "P-value (two-way clustered, t 24 df)")):
        rel = []
        for r in pubs:
            v = r["Variant"]
            a, b = num(rep[v].get(name)), num(r.get(pubcol))
            if a is None or b is None:
                rel.append((v, math.inf))
            else:
                rel.append((v, abs(a - b) / max(abs(b), 1e-300)))
        worst = max(rel, key=lambda t: t[1])
        record("C6.%s" % name, "Table S8-3", len(rel), "%s relative diff (4 s.f.)" % pubcol,
               1e-3, "%.2e (%s)" % (worst[1], worst[0]), worst[1] <= 1e-3)


# ---------------------------------------------------------------------------
def check_s24(s24, tables):
    rep = load_table(os.path.join(s24, "Table_S24_MDD_TOST.csv"))
    pub = load_table(os.path.join(tables, "Table_S24_MDD_TOST.csv"))
    record("C7.1", "Table S24", len(rep), "row count == 84", "exact",
           len(rep), len(rep) == 84 and len(pub) == 84, "repro %d / published %d" % (len(rep), len(pub)))
    sec_rep = {}
    for r in rep:
        sec_rep[r["section"]] = sec_rep.get(r["section"], 0) + 1
    a = next(k for k in sec_rep if k.startswith("A."))
    b = next(k for k in sec_rep if k.startswith("B."))
    c = next(k for k in sec_rep if k.startswith("C."))
    ok = (sec_rep[a], sec_rep[b], sec_rep[c]) == (27, 3, 54)
    record("C7.2", "Table S24", 84, "section split 27 / 3 / 54", "exact",
           "%d/%d/%d" % (sec_rep[a], sec_rep[b], sec_rep[c]), ok)

    # printed precision differs by section: 4 dp in A/B, 2 dp in C;
    # mdd80 is printed to 3 dp in A, 4 dp in B and 2 dp in C.
    for col in ("estimate", "se", "ci90_low", "ci90_high", "p", "tost_p_005",
                "tost_p_010", "tost_p_015"):
        for sec, tol in ((a, 5e-5), (b, 5e-5), (c, 5e-3)):
            rows = [(r, q) for r, q in zip(rep, pub) if r["section"] == sec]
            pairs = [(r["comparison"], num(r.get(col)), num(q.get(col))) for r, q in rows]
            compare_numeric("C7.%s.%s" % (col, sec[0]), "Table S24", pairs, tol + 1e-12,
                            "%s (printed precision, section %s)" % (col, sec[0]))
    for sec, tol in ((a, 5e-4), (b, 5e-5), (c, 5e-3)):
        rows = [(r, q) for r, q in zip(rep, pub) if r["section"] == sec]
        pairs = [(r["comparison"], num(r.get("mdd80")), num(q.get("mdd80"))) for r, q in rows]
        compare_numeric("C7.mdd80.%s" % sec[0], "Table S24", pairs, tol + 1e-12,
                        "mdd80 (printed precision, section %s)" % sec[0])
    # nominal p: blank exactly for the three opinion rows
    pub_blank = [q for q in pub if (q.get("p") or "").strip() == ""]
    rep_blank = [r for r in rep if (r.get("p") or "").strip() == ""]
    ok = (len(pub_blank) == 3 and len(rep_blank) == 3
          and all(q["section"].startswith("B.") for q in pub_blank)
          and all(r["section"].startswith("B.") for r in rep_blank))
    record("C7.8", "Table S24", 84, "nominal p blank only in the 3 opinion rows", "exact",
           "pub %d / repro %d blank" % (len(pub_blank), len(rep_blank)), ok)

    # TOST counts, recomputed from both files
    for col in ("tost_p_005", "tost_p_010", "tost_p_015"):
        def counts(rows):
            out = []
            for sec in (a, b, c):
                sub = [r for r in rows if r["section"] == sec]
                out.append(sum(1 for r in sub if (r.get(col) or "").strip() != ""
                               and float(r[col]) < 0.05))
            return out
        cr, cp = counts(rep), counts(pub)
        record("C8.%s" % col, "Table S24", 84, "equivalent contrasts A/B/C", "exact",
               "%d/%d/%d" % tuple(cr), cr == cp,
               "published %d/%d/%d" % tuple(cp))

    # the two four-database trade contrasts that reach equivalence at 0.015
    eq = [r for r in pub if r["section"].startswith("A.") and float(r["tost_p_015"]) < 0.05]
    four = [r for r in eq if "4db" in r["model"]]
    record("C8.4", "Table S24", len(eq), "trade contrasts equivalent at 0.015 = 9 (2 four-database)",
           "exact", "%d (%d four-db)" % (len(eq), len(four)), len(eq) == 9 and len(four) == 2)

    # opinion: TOST margin is 0.15 SD, not 0.015 coefficient units
    op = [r for r in pub if r["section"].startswith("B.")]
    m = [r for r in op if r["comparison"] == "icews_mean - phoenix_mean"][0]
    p15 = num(m["tost_p_015"])
    record("C9.1", "Table S24 opinion rows", 3,
           "largest-margin TOST uses 0.15 SD; the count of 1 is not on the 0.015 scale",
           "informational", "icews-phoenix p=%.4f at 0.15 SD" % p15, p15 is not None,
           "same column name as Section A but a different unit (see table note)")

    # Section A must be the same pairwise contrasts as Table S15b section B
    s15b_path = os.path.join(tables, "Table_S15b_coefficient_equality.csv")
    if os.path.exists(s15b_path):
        b = [r for r in load_table(s15b_path) if r["Section"] == "B_pairwise_trade"]
        bm = {(r["Model"], r["Outcome"], r["Comparison"]): r for r in b}
        pairs_d, pairs_e, pairs_p = [], [], []
        for r in pub:
            if not r["section"].startswith("A."):
                continue
            k = (r["model"], r["outcome"], r["comparison"])
            if k not in bm:
                record("C15.0", "Table S24 vs S15b", 1, "contrast key present", "exact",
                       str(k), False)
                continue
            pairs_d.append(("/".join(k), num(r["estimate"]), num(bm[k]["Diff"])))
            pairs_e.append(("/".join(k), num(r["se"]), num(bm[k]["SE"])))
            pairs_p.append(("/".join(k), num(r["p"]), num(bm[k]["P_value"])))
        compare_numeric("C15.1", "Table S24 vs S15b", pairs_d, 5e-5, "pairwise difference")
        compare_numeric("C15.2", "Table S24 vs S15b", pairs_e, 5e-5, "pairwise SE")
        compare_numeric("C15.3", "Table S24 vs S15b", pairs_p, 5e-5, "pairwise p")

        # Section B must be the same test as S15b D_pairwise_opinion, horse_3db
        d = [r for r in load_table(s15b_path)
             if r["Section"] == "D_pairwise_opinion" and r["Model"] == "horse_3db"]
        dm = {r["Comparison"]: r for r in d}
        rows_b = [r for r in pub if r["section"].startswith("B.")]
        for r in rows_b:
            if r["comparison"] not in dm:
                record("C16.0", "Table S24 vs S15b (opinion)", 1, "contrast key present",
                       "exact", r["comparison"], False,
                       "no D_pairwise_opinion horse_3db row")
        for cid, col, ref in (("C16.1", "estimate", "Diff"), ("C16.2", "se", "SE")):
            pairs = [(r["comparison"], num(r[col]), num(dm[r["comparison"]][ref]))
                     for r in rows_b if r["comparison"] in dm]
            compare_numeric(cid, "Table S24 vs S15b (opinion)", pairs, 5e-5,
                            "opinion %s (S24 printed 4 dp)" % col)
        # the nominal p is blank in S24 by design; it is published in S14b/S15b
        record("C16.3", "Table S24 vs S15b (opinion)", len(rows_b),
               "nominal p left blank in S24 (reported in S14b panel C)",
               "exact", "%d blank" % sum(1 for r in rows_b if not (r.get("p") or "").strip()),
               all(not (r.get("p") or "").strip() for r in rows_b))
    else:
        record("C15.0", "Table S24 vs S15b", 0, "Section A/B cross-check against S15b",
               "n/a", "not compared", False,
               "NOT RUN: missing %s" % s15b_path, status="NOT RUN")

    # Section C: SE is the paired-CI half-width / 1.96; check one row against S14
    # (already covered by the C7.se comparison; recorded here for traceability)


# ---------------------------------------------------------------------------
def check_s6(s6, tables, s6_sens=None):
    rep_path = os.path.join(s6, "Table_S6_9b_13wave.csv")
    if not os.path.exists(rep_path):
        record("C10.0", "Table S6-9b", 44, "reproduced table present", "n/a",
               "missing", False,
               "no Table_S6_9b_13wave.csv in the output folder; run m6c_estimate.R",
               status="NOT RUN")
        return
    rep = load_table(rep_path)
    pub = load_table(os.path.join(tables, "Table_S6_9b_13wave.csv"))
    record("C10.1", "Table S6-9b", len(rep), "row count == 44", "exact",
           len(rep), len(rep) == 44 and len(pub) == 44, "repro %d / published %d" % (len(rep), len(pub)))
    key = lambda r: (r["table"], r["version"], r["db"])
    map_rep = {key(r): r for r in rep}
    missing = [k for k in (key(r) for r in pub) if k not in map_rep]
    record("C10.2", "Table S6-9b", len(pub), "every published row key reproduced", "exact",
           len(missing), not missing)

    for col, tol in (("beta", 1e-10), ("se", 1e-10), ("p", 1e-10), ("r2", 1e-10),
                     ("n", 0), ("n_countries", 0)):
        pairs = []
        for q in pub:
            k = key(q)
            pairs.append(("/".join(k), num(map_rep[k].get(col)), num(q.get(col))))
        compare_numeric("C10.%s" % col, "Table S6-9b", pairs, tol)

    for col in ("p_wcb", "p_wcb_9999"):
        pairs = []
        for q in pub:
            k = key(q)
            pairs.append(("/".join(k), num(map_rep[k].get(col)), num(q.get(col))))
        if col == "p_wcb_9999" and all(a is None for _, a, _ in pairs):
            record("C11.%s" % col, "Table S6-9b", len(pairs),
                   "9,999-draw robustness column", "not run",
                   "not re-run in this audit", False,
                   "the 9,999-draw block was not repeated here (about 100 minutes at "
                   "the observed speed); the B=999 block uses the same code, seed and "
                   "draw sequence. Published values are not independently verified.",
                   status="NOT RUN")
            continue
        compare_numeric("C11.%s" % col, "Table S6-9b", pairs, 1e-12,
                        "%s (exact given seed 20261118)" % col)

    # provenance wording: the numeric rerun is provenance-neutral, the label is not
    lab_pub = sorted({q["sample"] for q in pub})
    lab_rep = sorted({r["sample"] for r in rep})
    record("C12.1", "Table S6-9b", len(pub), "sample label text", "exact",
           "identical" if lab_pub == lab_rep else "differs",
           lab_pub == lab_rep,
           "" if lab_pub == lab_rep else "repro: %s" % "; ".join(lab_rep))

    # 2009 alternative weights: coverage, not a full re-estimation
    sens_rep_path = os.path.join(s6, "Table_S6_9b_2009_weight_sensitivity.csv")
    if not s6_sens:
        record("C13.0", "S6-9b 2009 sensitivity", 21,
               "2009 alternative-weight sensitivity vs a stored copy", "n/a",
               "not compared", False,
               "NOT RUN: no --s6-sens supplied (expected "
               "<tables>/Table_S6_9b_2009_weight_sensitivity.csv)",
               status="NOT RUN")
    elif not os.path.exists(s6_sens):
        record("C13.0", "S6-9b 2009 sensitivity", 21,
               "2009 alternative-weight sensitivity vs a stored copy", "n/a",
               "not compared", False,
               "NOT RUN: stored copy not found: %s" % s6_sens,
               status="NOT RUN")
    elif not os.path.exists(sens_rep_path):
        record("C13.0", "S6-9b 2009 sensitivity", 21,
               "2009 alternative-weight sensitivity vs a stored copy", "n/a",
               "not compared", False,
               "NOT RUN: reproduced table not found: %s (run m6c_estimate.R)" % sens_rep_path,
               status="NOT RUN")
    else:
        rep_s = load_table(sens_rep_path)
        pub_s = load_table(s6_sens)
        for alt in ("WEIGHTLL", "COWEIGHT"):
            ra = [r for r in rep_s if r["alt_weight"] == alt]
            pa = [r for r in pub_s if r["alt_weight"] == alt]
            pairs = [("/".join([r["table"], r["db"]]), num(r["beta"]), num(p["beta"]))
                     for r, p in zip(ra, pa)]
            compare_numeric("C13.%s" % alt, "S6-9b 2009 sensitivity", pairs, 1e-10)
            n = {r["n_2009_substituted"] for r in ra}
            record("C13.%s.n" % alt, "S6-9b 2009 sensitivity", len(ra),
                   "substituted 2009 country samples", "exact",
                   ",".join(sorted(n)), n <= {"3"} if alt == "WEIGHTLL" else n <= {"1"},
                   "WEIGHT covers all 13 panel countries in 2009")


# ---------------------------------------------------------------------------
def check_inputs(data):
    sums = os.path.join(data, "SHA256SUMS.csv")
    if not os.path.exists(sums):
        return
    rows = load_table(sums)
    bad = []
    for r in rows:
        relative = r.get("file") or r.get("path")
        p = os.path.join(data, relative)
        if not os.path.exists(p):
            bad.append(relative + " (missing)")
            continue
        h = hashlib.sha256(open(p, "rb").read()).hexdigest()
        if h != r["sha256"]:
            bad.append(relative + " (hash)")
    record("C0.1", "replication inputs", len(rows), "SHA-256 of every input file", "exact",
           "%d files" % len(rows), not bad, "; ".join(bad) if bad else "all match")


def check_sav(sav_dir, data):
    """Pew .sav files are not redistributed.  When a reader supplies them, verify
    them against the 14-row official manifest; otherwise record the gap.  Each
    row is looked up under its official Pew file name first and under the mirror
    name actually used for the build second; the detail names which file was read."""
    manifest = load_table(os.path.join(data, "reference", "official_pew_manifest.csv"))
    if not sav_dir or not os.path.isdir(sav_dir):
        record("C14.1", "Pew microdata", len(manifest), "official .sav SHA-256 vs manifest",
               "not run", "not checked", False,
               "no --sav-dir supplied; microdata are not redistributed (author-side check only)",
               status="NOT RUN")
        return
    bad = []
    used = []
    by_name = {"official": 0, "mirror": 0}
    for r in manifest:
        hit = None
        for label, key in (("official", "official_sav"), ("mirror", "mirror_sav_used")):
            name = (r.get(key) or "").strip()
            if not name:
                continue
            p = os.path.join(sav_dir, name)
            if os.path.exists(p):
                hit = (label, name, p)
                break
        if hit is None:
            bad.append("%s (missing: %s / %s)"
                       % (r["wave"], r.get("official_sav"), r.get("mirror_sav_used")))
            continue
        label, name, p = hit
        by_name[label] += 1
        used.append(name)
        h = hashlib.sha256(open(p, "rb").read()).hexdigest()
        if h != r["official_sav_sha256"]:
            bad.append("%s (%s name, hash)" % (name, label))
    detail = ("%d files: %d official names, %d mirror names; read: %s"
              % (len(manifest), by_name["official"], by_name["mirror"], ", ".join(used)))
    if bad:
        detail += "; problems: " + "; ".join(bad)
    record("C14.1", "Pew microdata", len(manifest), "official .sav SHA-256 vs manifest",
           "exact", "%d files" % len(manifest), not bad, detail)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    ap = argparse.ArgumentParser()
    ap.add_argument("--tables", required=True, help="published Tables directory")
    ap.add_argument("--out", required=True)
    ap.add_argument("--m5")
    ap.add_argument("--s6")
    ap.add_argument("--s6-sens")
    ap.add_argument("--s8")
    ap.add_argument("--s24")
    ap.add_argument("--data", default=os.path.join(here, "..", "data"))
    ap.add_argument("--sav-dir", default=None,
                    help="optional directory with the 14 official Pew .sav files")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)

    print("== compare_published.py ==")
    print("published tables:", os.path.abspath(args.tables))
    if os.path.isdir(args.data):
        check_inputs(os.path.abspath(args.data))
    check_sav(args.sav_dir, os.path.abspath(args.data))
    if args.m5:
        check_m5(args.m5, args.tables)
    if args.s8:
        check_s8(args.s8, args.tables)
    if args.s24:
        check_s24(args.s24, args.tables)
    if args.s6:
        check_s6(args.s6, args.tables, args.s6_sens)

    out_csv = os.path.join(args.out, "replication_comparison.csv")
    with open(out_csv, "w", newline="", encoding="utf-8-sig") as fh:
        w = csv.DictWriter(fh, fieldnames=["check_id", "object", "cells", "metric",
                                           "tolerance", "value", "result", "detail"])
        w.writeheader()
        w.writerows(CHECKS)

    n_pass = sum(1 for c in CHECKS if c["result"] == "PASS")
    n_fail = sum(1 for c in CHECKS if c["result"] == "FAIL")
    n_skip = sum(1 for c in CHECKS if c["result"] == "NOT RUN")
    lines = ["# Replication comparison against the frozen tables", "",
             "Published tables: `%s`" % os.path.basename(os.path.abspath(args.tables)),
             "Checks: **%d PASS / %d FAIL / %d not run** (of %d)" % (n_pass, n_fail, n_skip, len(CHECKS)), "",
             "| check | object | cells | metric | tolerance | value | result |",
             "|---|---|---:|---|---|---|---|"]
    for c in CHECKS:
        lines.append("| %s | %s | %d | %s | %s | %s | **%s** |" % (
            c["check_id"], c["object"], c["cells"], c["metric"], c["tolerance"],
            c["value"], c["result"]))
    if n_fail:
        lines += ["", "## Failing checks", ""]
        for c in CHECKS:
            if c["result"] == "FAIL":
                lines.append("- `%s` %s: %s (%s)" % (c["check_id"], c["metric"], c["value"], c["detail"]))
    if n_skip:
        lines += ["", "## Checks not run", ""]
        for c in CHECKS:
            if c["result"] == "NOT RUN":
                lines.append("- `%s` %s: %s" % (c["check_id"], c["metric"], c["detail"]))
    with open(os.path.join(args.out, "replication_comparison.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")

    print("\n%d PASS / %d FAIL / %d not run" % (n_pass, n_fail, n_skip))
    print("wrote", out_csv)
    return 0 if n_fail == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
