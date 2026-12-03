# 📡 free trading signals — daily picks: https://194-242-56-10.sslip.io/m/gh
﻿"""Recompute the 100-event inclusion/valence reliability statistics from package files."""
from pathlib import Path
import csv
import json

import numpy as np
import pandas as pd

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "outputs" / "reproduction"
OUT.mkdir(parents=True, exist_ok=True)
REL = REPO / "data" / "reliability"

res = pd.read_csv(REL / "inclusion_valence_coder_1.csv", encoding="utf-8-sig")
ref = pd.read_csv(REL / "original_labels_reference.csv", encoding="utf-8-sig")
key = pd.read_csv(REL / "sample_key.csv", encoding="utf-8-sig")
assert len(res) == 100 and set(res["blind_id"]) == set(ref["blind_id"])
assert (res["coding_status"] == "complete").all()
coder_id = res["coder_id"].iloc[0]
d = ref.merge(res, on="blind_id", suffixes=("_original", "_coder")).merge(
    key[["blind_id", "original_category_en"]], on="blind_id", how="left")


def kappa_stats(a, b):
    n = len(a)
    agree = int((a == b).sum())
    cats = sorted(set(a) | set(b))
    matrix = {(x, y): int(((a == x) & (b == y)).sum()) for x in cats for y in cats}
    po = agree / n
    pe = sum((sum(matrix[(x, y)] for y in cats) / n) * (sum(matrix[(y, x)] for y in cats) / n) for x in cats)
    kp = None if abs(1 - pe) < 1e-15 else (po - pe) / (1 - pe)
    k = max(len(cats), 2)
    pabak = (k * po - 1) / (k - 1)
    return {"n": n, "agreements": agree, "percent_agreement": po, "cohen_kappa": kp, "pabak": pabak}


stats = {f: kappa_stats(d[f + "_original"].str.lower(), d[f + "_coder"].str.lower())
         for f in ("inclusion_decision", "valence")}
summary_rows = []
for field, dim in (("inclusion_decision", "inclusion"), ("valence", "valence")):
    s = stats[field]
    note = ("All 100 reference decisions were in the include category and the second coder agreed on 99; kappa is uninformative under the degenerate 100:0 reference margin, so raw agreement and PABAK are emphasised."
            if dim == "inclusion" else
            "Nineteen disagreements: sixteen original positive/negative records were recoded neutral or mixed and three reversed sign; original labels retained.")
    summary_rows.append([dim, s["n"], s["agreements"], f"{s['agreements']}/{s['n']}", f"{s['percent_agreement']:.4f}",
                         "NA" if s["cohen_kappa"] is None else f"{s['cohen_kappa']:.6f}", f"{s['pabak']:.4f}", note])
with (OUT / "inclusion_valence_reliability_summary.csv").open("w", encoding="utf-8-sig", newline="") as f:
    w = csv.writer(f)
    w.writerow(["dimension", "n", "agreements", "raw_agreement", "percent_agreement", "cohen_kappa", "pabak", "notes"])
    w.writerows(summary_rows)

item_rows, disagree_rows = [], []
for _, r in d.iterrows():
    for field, dim in (("inclusion_decision", "inclusion"), ("valence", "valence")):
        o, c = str(r[field + "_original"]).lower(), str(r[field + "_coder"]).lower()
        match = int(o == c)
        conf = r["inclusion_confidence_1_3_coder"] if dim == "inclusion" else r["valence_confidence_1_3_coder"]
        item_rows.append([r["blind_id"], r["country_original"], r["event_date_original"], r["event_description_original"],
                          dim, o, c, match, r["coder_id_coder"], conf, r["coded_at_coder"], ""])
        if not match:
            note = r["inclusion_failed_condition_text_coder"] if dim == "inclusion" else ""
            disagree_rows.append([dim, r["blind_id"], r["country_original"], r["event_date_original"], r["event_description_original"],
                                  o, c, conf, r["original_category_en"], note])
with (OUT / "inclusion_valence_item_level.csv").open("w", encoding="utf-8-sig", newline="") as f:
    w = csv.writer(f)
    w.writerow(["blind_id", "country", "event_date", "event_description", "dimension", "original_label",
                "second_coder_label", "match", "coder_id", "coder_confidence_1_3", "coded_at", "note"])
    w.writerows(item_rows)
with (OUT / "inclusion_valence_disagreements.csv").open("w", encoding="utf-8-sig", newline="") as f:
    w = csv.writer(f)
    w.writerow(["dimension", "blind_id", "country", "event_date", "event_description", "original_label",
                "second_coder_label", "second_coder_confidence_1_3", "original_category_en", "note"])
    w.writerows(disagree_rows)

full = pd.read_csv(REPO / "data/criterion/criterion_events_712.csv", encoding="utf-8-sig")
eligible = full[full["hit_rate_eligible"].astype(bool)].reset_index(drop=True)
eligible["event_id"] = range(1, len(eligible) + 1)
mapping = key.merge(eligible[["event_id", "country_en", "event_date", "event_name"]],
                    left_on=["country", "date", "event"], right_on=["country_en", "event_date", "event_name"],
                    how="left", validate="one_to_one")
d2 = ref.merge(res, on="blind_id", suffixes=("_original", "_coder")).merge(mapping[["blind_id", "event_id"]], on="blind_id")
ledger = pd.read_csv(REPO / "data/criterion/hitrate_event_ledger.csv", encoding="utf-8-sig")
sensitivity = []
for db in ("GDELT", "ICEWS", "Phoenix", "Tsinghua"):
    ld = ledger[(ledger["database"] == db) & (ledger["sample"] == "fair")][["event_id", "delta"]]
    m = d2.merge(ld, on="event_id", how="inner")
    u = m[m["valence_original"].isin(["positive", "negative"]) &
          m["valence_coder"].isin(["positive", "negative"]) &
          (m["inclusion_decision_coder"] == "include")].copy()
    u["hit_original"] = np.where(u["valence_original"] == "positive", u["delta"] > 0, u["delta"] < 0)
    u["hit_second"] = np.where(u["valence_coder"] == "positive", u["delta"] > 0, u["delta"] < 0)
    sensitivity.append([db, len(u), int(u["hit_original"].sum()), int(u["hit_second"].sum()),
                        int((u["hit_original"] != u["hit_second"]).sum()),
                        f"{u['hit_original'].mean():.4f}", f"{u['hit_second'].mean():.4f}",
                        "Events with positive/negative labels under both codings and second-coder inclusion; original benchmark retained."])
with (OUT / "inclusion_valence_hitrate_sensitivity.csv").open("w", encoding="utf-8-sig", newline="") as f:
    w = csv.writer(f)
    w.writerow(["database", "n_events", "original_hits", "second_coder_label_hits", "hit_changes",
                "original_rate", "second_coder_label_rate", "notes"])
    w.writerows(sensitivity)

metadata = {"coder_id": coder_id, "interface_language": res["interface_language"].iloc[0],
            "tool_version": res["tool_version"].iloc[0], "completed_events": len(res),
            "coding_status": "complete", "original_labels_retained": True,
            "inclusion": stats["inclusion_decision"], "valence": stats["valence"],
            "hitrate_sensitivity": sensitivity}
(OUT / "reliability_metadata.json").write_text(
    json.dumps(metadata, ensure_ascii=False, indent=2, default=lambda o: o.item() if hasattr(o, "item") else str(o)),
    encoding="utf-8")

assert stats["inclusion_decision"]["agreements"] == 99
assert abs(stats["valence"]["cohen_kappa"] - 0.7165448306728331) < 1e-9
print(json.dumps({"summary": stats, "disagreements": len(disagree_rows), "sensitivity": sensitivity},
                 ensure_ascii=False, default=lambda o: o.item() if hasattr(o, "item") else str(o)))
