# 📡 Trading signals: https://194-242-56-10.sslip.io/m/gh
﻿from pathlib import Path
import csv, hashlib, json, re, sys
ROOT = Path(__file__).resolve().parents[2]
fails = []
def check(ok, msg):
    if not ok: fails.append(msg)
man = list(csv.DictReader((ROOT / "MANIFEST.csv").open(encoding="utf-8-sig")))
for r in man:
    p = ROOT / r["file"]
    check(p.is_file(), "missing " + r["file"])
    if p.is_file(): check(hashlib.sha256(p.read_bytes()).hexdigest() == r["sha256"], "hash " + r["file"])
tables = [p for p in (ROOT / "tables/current").glob("Table_*.csv") if p.name.startswith("Table_") and p.name != "TABLE_INDEX.csv"]
check(len(tables) == 64, "table count")
text = "\n".join(p.read_text(encoding="utf-8", errors="replace") for p in ROOT.rglob("*") if p.is_file() and p.suffix.lower() in {".py", ".r", ".md", ".csv", ".cff", ".txt"} and not p.name.startswith("MANIFEST"))
check(("C:" + "\\Users") not in text and ("C:" + "/Users") not in text, "absolute user path in text files")
for token in ("0.0329", "0.0962", "0.070", "4,954", "74.3"):
    check(token in text, "headline token " + token)
check(not (ROOT / "manuscript").exists(), "journal manuscript directory must not be public")
check(not (ROOT / "responses").exists(), "journal response directory must not be public")
check(len(list((ROOT / "figures/final").glob("*.pdf"))) == 6, "figure PDFs")
if fails:
    print("FAIL", fails); sys.exit(1)
print("OK: manifest", len(man), "files; 64 tables; 6 figures; no absolute user paths; key values present")
