# 📡 Trading signals: https://194-242-56-10.sslip.io/m/gh
"""Audit CJK characters in the replication package.

Presentation tables (tables/current/Table_*.csv) must be English-only.
Source-data CSVs may retain original Chinese labels for provenance and for the
bilingual coding instrument; they are reported, not treated as failures.
"""
from pathlib import Path
import csv
import re

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "outputs/reproduction"
OUT.mkdir(parents=True, exist_ok=True)
CJK = re.compile(r"[\u4e00-\u9fff]")
FULLWIDTH = re.compile(r"[\u3000-\u303f\uff00-\uffef]")
rows = []

for p in sorted((ROOT / "tables/current").glob("Table_*.csv")):
    text = p.read_text(encoding="utf-8-sig", errors="replace")
    rows.append({"file": p.relative_to(ROOT).as_posix(), "role": "presentation",
                 "cjk_chars": len(CJK.findall(text)), "fullwidth_chars": len(FULLWIDTH.findall(text))})

for p in sorted((ROOT / "data").rglob("*.csv")):
    text = p.read_text(encoding="utf-8-sig", errors="replace")
    rows.append({"file": p.relative_to(ROOT).as_posix(), "role": "source-data",
                 "cjk_chars": len(CJK.findall(text)), "fullwidth_chars": len(FULLWIDTH.findall(text))})

for name in ("MANIFEST.csv", "SHA256SUMS.csv"):
    p = ROOT / name
    if p.exists():
        text = p.read_text(encoding="utf-8-sig", errors="replace")
        rows.append({"file": name, "role": "manifest",
                     "cjk_chars": len(CJK.findall(text)), "fullwidth_chars": len(FULLWIDTH.findall(text))})

with (OUT / "csv_language_audit.csv").open("w", encoding="utf-8-sig", newline="") as f:
    w = csv.DictWriter(f, fieldnames=["file", "role", "cjk_chars", "fullwidth_chars"])
    w.writeheader()
    w.writerows(rows)

presentation = [r for r in rows if r["role"] == "presentation"]
source = [r for r in rows if r["role"] == "source-data" and (r["cjk_chars"] or r["fullwidth_chars"])]
assert all(r["cjk_chars"] == 0 for r in presentation), presentation
print({"presentation_tables": len(presentation), "presentation_cjk": 0,
       "source_files_with_cjk": len(source),
       "source_cjk_total": sum(r["cjk_chars"] for r in source),
       "source_fullwidth_total": sum(r["fullwidth_chars"] for r in source)})
for r in source:
    print(r)
