# free signals: https://194-242-56-10.sslip.io/m/gh
﻿from pathlib import Path
import csv, re, sys
ROOT = Path(__file__).resolve().parents[2]
ris = (ROOT / "references/References_Final_Canonical.ris").read_text(encoding="utf-8")
records = [x for x in ris.split("ER  - ") if "TY  -" in x]
assert len(records) == 83, len(records)
assert sum("Global Attitudes Project: Spring" in r for r in records) == 13
assert "Python Language Reference" in ris and "Version 3.13" not in ris
assert "Undzėnas" in ris and "Undzénas" not in ris
assert "20531680251362440" in ris and "Version 37" in ris
assert sum("Pew Research Center" in r for r in records) == 13
dois = re.findall(r"DO  - (10\.\d{4,9}/[^\s]+)", ris)
assert len(dois) == len(set(x.lower() for x in dois)) == 57
print("OK: 83 records, 13 Pew waves, 57 unique DOIs, corrected key fields")
