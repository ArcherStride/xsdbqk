# free signals: https://194-242-56-10.sslip.io/m/gh
from pathlib import Path
import json
import math
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "outputs/reproduction"
REF = ROOT / "outputs/reference"


def close(a, b, tol=1e-12):
    return math.isclose(float(a), float(b), rel_tol=tol, abs_tol=tol)


def compare_numeric(left, right, columns):
    assert len(left) == len(right), (len(left), len(right))
    for col in columns:
        for i, (a, b) in enumerate(zip(left[col], right[col])):
            assert close(a, b), (col, i, a, b)


lead = pd.read_csv(OUT / "lead_joint_repro.csv")
assert close(lead["wald_stat"].iloc[0], 2.364870, 1e-6)
assert close(lead["wald_p"].iloc[0], 0.09618912, 1e-7)
assert int(lead["wald_df1"].iloc[0]) == 3 and int(lead["wald_df2"].iloc[0]) == 24

trade = pd.read_csv(OUT / "N4_wcb.csv")
trade_ref = pd.read_csv(REF / "N4_wcb.csv")
assert len(trade) == len(trade_ref) == 8
compare_numeric(trade, trade_ref, ["bhat", "se_country_fixest", "se_score", "p_fixest", "p_wcb_sym", "q95_abs_t", "ci_lo", "ci_hi"])
assert list(trade["n"].astype(int)) == list(trade_ref["n"].astype(int))

opinion = pd.read_csv(OUT / "opinion_wcb_summary.csv")
opinion_ref = pd.read_csv(REF / "opinion_wcb_summary.csv")
assert len(opinion) == len(opinion_ref) == 11
compare_numeric(opinion, opinion_ref, ["bhat", "se_country", "p_asymptotic", "t_obs", "p_wcb", "mcse", "ci_lo", "ci_hi", "q95_abs_t"])
single_ts = opinion.loc[opinion["model"] == "single_tsinghua"].iloc[0]
assert close(single_ts["p_wcb"], 0.070)

cells = pd.read_csv(OUT / "lp/lp_cell_comparison.csv")
assert len(cells) == 210
assert int(cells["coef_match"].sum()) == 210
assert int(cells["se_match"].sum()) == 210
assert int(cells["star_match"].sum()) == 210

s8 = pd.read_csv(OUT / "s8_final.csv")
s8_ref = pd.read_csv(REF / "s8_final.csv")
assert len(s8) == len(s8_ref) == 10 and s8["Variant"].nunique() == 10
assert set(s8["N"].astype(int)) == {4954} and set(s8["Countries"].astype(int)) == {25}
compare_numeric(s8.sort_values("Variant").reset_index(drop=True), s8_ref.sort_values("Variant").reset_index(drop=True), ["Coefficient", "SE", "P"])

s16 = pd.read_csv(OUT / "N5_media_density.csv")
s16_ref = pd.read_csv(ROOT / "data/analysis/s16/N5_media_density.csv")
compare_numeric(s16, s16_ref, ["coef", "se_HC1", "t", "p", "ci_lo", "ci_hi", "n", "r2", "adj_r2"])
density = s16.loc[(s16["dep"] == "GDELT-ICEWS") & (s16["term"] == "log_density")].iloc[0]
assert close(density["coef"], 0.0133, 1e-4) and close(density["p"], 0.7655, 1e-4)

for name, cols in [("N6_dedup_volume.csv", ["est", "se", "p", "n", "nclust"]),
                   ("N6_index_correlations.csv", ["rho", "rho_shock", "n"]),
                   ("N6_volume_growth.csv", ["value"])]:
    got = pd.read_csv(OUT / name)
    ref = pd.read_csv(ROOT / "data/analysis/s17" / name)
    compare_numeric(got, ref, cols)
growth = pd.read_csv(OUT / "N6_volume_growth.csv").set_index("item")["value"]
assert close(growth["growth_multiple"], 8.038052, 1e-6)
assert close(growth["dup_share_overall"], 0.7430392, 1e-7)

hits = pd.read_csv(ROOT / "outputs/log_package/hitrate_summary.csv", encoding="utf-8-sig")
fair = hits[hits["sample"] == "fair"].set_index("database")
assert int(fair.loc["GDELT", "hits"]) == 190 and int(fair.loc["GDELT", "N"]) == 278
assert int(fair.loc["Tsinghua", "hits"]) == 89 and int(fair.loc["Tsinghua", "N"]) == 142
assert close(fair.loc["Tsinghua", "pct"], 62.67605633802817, 1e-10)

s21 = pd.read_csv(OUT / "../current/Table_S21_same_transformation.csv")
s21_ref = pd.read_csv(ROOT / "tables/current/Table_S21_same_transformation.csv")
s21 = s21[~s21["analysis"].astype(str).str.startswith("#")].reset_index(drop=True)
s21_ref = s21_ref[~s21_ref["analysis"].astype(str).str.startswith("#")].reset_index(drop=True)
compare_numeric(s21, s21_ref, ["Coefficient", "SE", "P_value", "N", "N_countries"])
s22 = pd.read_csv(OUT / "../current/Table_S22_trade_vif.csv")
s22_ref = pd.read_csv(ROOT / "tables/current/Table_S22_trade_vif.csv")
s22 = s22[~s22["Specification"].astype(str).str.startswith("#")].reset_index(drop=True)
s22_ref = s22_ref[~s22_ref["Specification"].astype(str).str.startswith("#")].reset_index(drop=True)
compare_numeric(s22, s22_ref, ["VIF", "N", "N_countries"])

result = {"status": "PASS", "lead_joint": {"F": float(lead["wald_stat"].iloc[0]), "df1": 3, "df2": 24, "p": float(lead["wald_p"].iloc[0])},
          "trade_wcb_models": 8, "opinion_wcb_models": 11, "tsinghua_single_wcb_p": float(single_ts["p_wcb"]),
          "lp_cells": 210, "lp_coef_matches": 210, "lp_se_matches": 210, "lp_star_matches": 210,
          "s8_variants": 10, "s8_N": 4954, "s16_density_coef": float(density["coef"]), "s16_density_p": float(density["p"]),
          "s17_volume_growth": float(growth["growth_multiple"]), "s17_duplicate_share": float(growth["dup_share_overall"]),
          "table1_GDELT_fair": "190/278", "table1_Tsinghua_fair": "89/142",
          "s21_rows": len(s21), "s22_rows": len(s22)}
(OUT / "reproduction_validation.json").write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
print(json.dumps(result, ensure_ascii=False))
