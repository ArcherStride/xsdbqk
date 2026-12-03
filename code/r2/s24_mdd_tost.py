# free signals: https://194-242-56-10.sslip.io/m/gh
"""Table S24: minimum detectable differences (MDD) and TOST equivalence tests.

Rebuilds the 84-row table from deposited/derived inputs only:

  data/s24/mdd_tost_table.csv                 27 trade contrasts (common window,
                                              two-way clustered SE)
  data/s24/Table_S14b_opinion_2019.csv         3 opinion contrasts: panel C
                                              (coefficient-equality test) of the
                                              baseline three-database model, i.e.
                                              the same-equation difference and
                                              its same-equation SE
  data/s24/Table_S14_hitrate_tests.csv        54 paired hit-rate contrasts (SE
                                              implied by the paired 95% CI)

When the published Tables folder is available (--tables), the three Section B
rows are asserted against Table S15b `D_pairwise_opinion`, model `horse_3db`.

Output: Table_S24_MDD_TOST.csv (header + 84 rows + one '# Notes' line) and
run_log.txt, in --out (default ../outputs).

Run:  python code/r2/s24_mdd_tost.py [--data DIR] [--out DIR] [--tables DIR]
"""
import argparse
import csv
import math
import os
import sys

Z975 = 1.959963984540054
Z90 = 1.6448536269514722
Z80 = 0.8416212335729143

SECTION_A = "A. Trade coefficients (common window, two-way clustering)"
SECTION_B = "B. Opinion coefficients (3-database baseline)"
SECTION_C = "C. Hit-rate paired differences (all samples)"

FIELDS = ["section", "model", "outcome", "comparison", "estimate", "se", "p",
          "ci90_low", "ci90_high", "mdd80", "mdd80_units", "tost_p_005",
          "tost_p_010", "tost_p_015", "note"]

NOTES = (
    "# Notes: MDD80 = (1.96 + 0.84) x SE of the pairwise difference: the smallest true difference the design "
    "would detect with 80% power at a two-sided 5% level, using the pairwise SE only, not the point estimate. "
    "MDD80 is a statement about detectability and is not an equivalence claim; equivalence is assessed only by "
    "the TOST columns, where the p-value tests the null that the absolute difference is at least the stated "
    "margin and equivalence at a margin requires p < 0.05. Section A (27 trade contrasts, common window, two-way "
    "country and year-month clustering; 25 countries in the three-database race and 11 in the four-database "
    "race) uses margins of 0.005, 0.010 and 0.015 in coefficient units. Section B (3 opinion contrasts, "
    "three-database Pew coefficients) uses margins of 0.05, 0.10 and 0.15 in standardised-favorability units, "
    "i.e. 5, 10 and 15 per cent of one standard deviation, so the shared column names do not indicate the same "
    "scale as Section A. The Section B difference and its same-equation SE are the coefficient-equality test of "
    "the baseline three-database model (Table S14b panel C; Table S15b D_pairwise_opinion, model horse_3db, is "
    "the same test and agrees exactly), so no covariance approximation is used; the nominal difference p is "
    "reported in Table S14b panel C and left blank here. Section C (54 hit-rate contrasts: six database pairs x "
    "three outcome groups x three samples - the full submitted panel, fair coverage, and the common 2019-03 "
    "window) uses margins of 5, 10 and 15 percentage points; the SE is implied by each pair's paired 95% CI "
    "half-width (half-width / 1.96) from Table S14, which is an event-level paired bootstrap interval and does "
    "not incorporate country clustering. No contrast is equivalent at the smallest margin. At the middle margin "
    "12 of 84 contrasts are equivalent (4 trade, 8 hit-rate, 0 opinion), with one trade contrast (ICEWS - "
    "Phoenix, total trade) at p = 0.0500 exactly on the boundary and not counted as equivalent; at the largest "
    "margin 42 of 84 are equivalent (9 trade, 1 opinion, 32 hit-rate). The table reports what the design could "
    "have detected; only the TOST columns carry an equivalence decision."
)


def phi(x):
    return 0.5 * (1 + math.erf(x / math.sqrt(2)))


def tost(diff, se, margin):
    return max(1 - phi((diff + margin) / se), 1 - phi((margin - diff) / se))


def read_rows(path):
    with open(path, encoding="utf-8-sig", newline="") as fh:
        return list(csv.DictReader(fh))


def s15b_opinion(path):
    """Table S15b `D_pairwise_opinion`, model `horse_3db`: the same coefficient-
    equality test as Table S14b panel C.  Returns None when the table is absent."""
    if not os.path.exists(path):
        return None
    out = {}
    for r in read_rows(path):
        if r.get("Section") == "D_pairwise_opinion" and r.get("Model") == "horse_3db":
            out[r["Comparison"]] = (float(r["Diff"]), float(r["SE"]), float(r["P_value"]))
    return out


def resolve_tables(explicit, data, here):
    cands = [explicit, os.environ.get("R2_TABLES_DIR", ""),
             os.path.join(data, "..", "..", "Tables"),
             os.path.join(here, "..", "..", "Tables")]
    for c in cands:
        if c and os.path.exists(os.path.join(c, "Table_S15b_coefficient_equality.csv")):
            return os.path.abspath(c)
    return None


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    here = os.path.dirname(os.path.abspath(__file__))
    ap.add_argument("--data", default=os.environ.get("R2_DATA_DIR", os.path.join(here, "..", "data")))
    ap.add_argument("--out", default=os.environ.get("R2_OUT_DIR", os.path.join(here, "..", "outputs")))
    ap.add_argument("--tables", default=None,
                    help="published Tables folder, for the Table S15b cross-check")
    args = ap.parse_args()

    data = os.path.abspath(args.data)
    out = os.path.abspath(args.out)
    os.makedirs(out, exist_ok=True)
    log = []

    def say(msg=""):
        log.append(str(msg))
        print(msg)

    say("== s24_mdd_tost.py ==")
    say("python: %s" % sys.version.split()[0])
    say("data: %s" % data)
    say("out : %s" % out)

    rows = []

    # A. Trade: deposited pairwise contrasts (two-way clustering, common window)
    path_a = os.path.join(data, "s24", "mdd_tost_table.csv")
    for r in read_rows(path_a):
        rows.append({
            "section": SECTION_A,
            "model": r["model"], "outcome": r["flow"], "comparison": r["comparison"],
            "estimate": r["diff"], "se": r["se"], "p": r["p_nominal"],
            "ci90_low": r["ci90_low"], "ci90_high": r["ci90_high"],
            "mdd80": r["mdd80"], "mdd80_units": "coefficient (z-scored shock)",
            "tost_p_005": r["tost_p_delta_0.005"], "tost_p_010": r["tost_p_delta_0.010"],
            "tost_p_015": r["tost_p_delta_0.015"],
            "note": "MDD80 = (1.96+0.84)*SE; TOST margins 0.005/0.010/0.015",
        })
    say("section A: %d trade contrasts" % len(rows))

    # B. Opinion: same-equation coefficient-equality test, S14b panel C
    path_b = os.path.join(data, "s24", "Table_S14b_opinion_2019.csv")
    op = {}
    for r in read_rows(path_b):
        if (r.get("panel") == "C. coefficient-equality test"
                and r.get("sample") == "Pew 2005-2019 (baseline)"):
            op[r["db"]] = (float(r["estimate"]), float(r["se"]), float(r["p"]))
    pairs_b = [("gdelt_mean", "icews_mean"), ("gdelt_mean", "phoenix_mean"),
               ("icews_mean", "phoenix_mean")]
    want = {"%s = %s" % ab for ab in pairs_b}
    if set(op) != want:
        raise SystemExit("S14b panel C baseline rows: expected %s, got %s"
                         % (sorted(want), sorted(op)))

    tables = resolve_tables(args.tables, data, here)
    s15b = s15b_opinion(os.path.join(tables, "Table_S15b_coefficient_equality.csv")) if tables else None
    if s15b is None:
        say("cross-check: Table S15b not found (--tables); S14b panel C used alone")
    else:
        say("cross-check: Table S15b D_pairwise_opinion horse_3db in %s" % tables)

    n_b = 0
    worst = 0.0
    for a, b in pairs_b:
        diff, se, p_eq = op["%s = %s" % (a, b)]
        if s15b is not None:
            key = "%s - %s" % (a, b)
            if key not in s15b:
                raise SystemExit("S15b has no D_pairwise_opinion horse_3db row: %s" % key)
            d15, s15, p15 = s15b[key]
            worst = max(worst, abs(diff - d15), abs(se - s15), abs(p_eq - p15))
            if max(abs(diff - d15), abs(se - s15), abs(p_eq - p15)) > 1e-12:
                raise SystemExit(
                    "S14b panel C and S15b disagree for %s: diff %.15g/%.15g "
                    "se %.15g/%.15g p %.15g/%.15g" % (key, diff, d15, se, s15, p_eq, p15))
        mdd = (Z975 + Z80) * se
        rows.append({
            "section": SECTION_B,
            "model": "Pew 2005-2019", "outcome": "favorability", "comparison": "%s - %s" % (a, b),
            "estimate": "%.4f" % diff, "se": "%.4f" % se, "p": "",
            "ci90_low": "%.4f" % (diff - Z90 * se), "ci90_high": "%.4f" % (diff + Z90 * se),
            "mdd80": "%.4f" % mdd, "mdd80_units": "standardised favorability",
            "tost_p_005": "%.4f" % tost(diff, se, 0.05),
            "tost_p_010": "%.4f" % tost(diff, se, 0.10),
            "tost_p_015": "%.4f" % tost(diff, se, 0.15),
            "note": ("Same-equation diff/SE from Table S14b panel C (= S15b "
                     "D_pairwise_opinion horse_3db); nominal p in S14b"),
        })
        n_b += 1
    if s15b is not None:
        say("cross-check vs S15b D_pairwise_opinion horse_3db: max|d diff/se/p| = %.3e" % worst)
    say("section B: %d opinion contrasts (same-equation SE)" % n_b)

    # C. Hit-rate: all paired comparisons in Table S14 section A
    wanted = {"GDELT vs ICEWS", "GDELT vs Phoenix", "GDELT vs Tsinghua",
              "ICEWS vs Phoenix", "ICEWS vs Tsinghua", "Phoenix vs Tsinghua"}
    path_c = os.path.join(data, "s24", "Table_S14_hitrate_tests.csv")
    n_c = 0
    for r in read_rows(path_c):
        if r.get("section") != "A_paired_McNemar_bootstrap":
            continue
        if r["comparison"] not in wanted:
            continue
        diff = float(r["diff_pp"])
        lo = float(r["ci_lo_pp"])
        hi = float(r["ci_hi_pp"])
        se = (hi - lo) / (2 * Z975)
        mdd = (Z975 + Z80) * se
        rows.append({
            "section": SECTION_C,
            "model": r["sample"] + " / " + r["window"], "outcome": r["group"],
            "comparison": r["comparison"],
            "estimate": "%.2f" % diff, "se": "%.2f" % se, "p": r["mcnemar_p"],
            "ci90_low": "%.2f" % (diff - Z90 * se), "ci90_high": "%.2f" % (diff + Z90 * se),
            "mdd80": "%.2f" % mdd, "mdd80_units": "percentage points",
            "tost_p_005": "%.4f" % tost(diff, se, 5),
            "tost_p_010": "%.4f" % tost(diff, se, 10),
            "tost_p_015": "%.4f" % tost(diff, se, 15),
            "note": "SE from paired 95% CI half-width/1.96; TOST margins 5/10/15 pp",
        })
        n_c += 1
    say("section C: %d hit-rate contrasts" % n_c)

    if len(rows) != 84:
        raise SystemExit("expected 84 rows, got %d" % len(rows))

    # margin counts, recomputed from the rows just built; the note states them
    expect = {"tost_p_005": [0, 0, 0], "tost_p_010": [4, 0, 8], "tost_p_015": [9, 1, 32]}
    for col in ("tost_p_005", "tost_p_010", "tost_p_015"):
        counts = []
        for sec in (SECTION_A, SECTION_B, SECTION_C):
            sub = [r for r in rows if r["section"] == sec]
            counts.append(sum(1 for r in sub if r[col] != "" and float(r[col]) < 0.05))
        say("%s: %s (total %d/84)" % (col, " / ".join(str(c) for c in counts), sum(counts)))
        if counts != expect[col]:
            raise SystemExit("%s counts %s differ from the note (%s); update NOTES"
                             % (col, counts, expect[col]))

    out_csv = os.path.join(out, "Table_S24_MDD_TOST.csv")
    with open(out_csv, "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=FIELDS, lineterminator="\n")
        w.writeheader()
        w.writerows(rows)
        w.writer.writerow([NOTES] + [""] * (len(FIELDS) - 1))
    say("wrote %s (%d data rows)" % (out_csv, len(rows)))

    with open(os.path.join(out, "run_log.txt"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(log) + "\n")


if __name__ == "__main__":
    main()
