from pathlib import Path
import csv, hashlib
ROOT = Path(__file__).resolve().parents[2]
rows = []
for p in sorted(ROOT.rglob("*")):
    if not p.is_file():
        continue
    rel = p.relative_to(ROOT).as_posix()
    if rel in {"MANIFEST.csv", "SHA256SUMS.csv", "code/validation/build_manifest.py"} or rel.startswith("outputs/reproduction/") or rel.startswith("outputs/log_package/") or rel.startswith("outputs/current/") or rel.startswith("outputs/diagnostics/") or rel.startswith("outputs/current/") or rel.startswith("outputs/diagnostics/") or rel.startswith("outputs/raw_s17/") or rel.endswith(".pyc"):
        continue
    rows.append({"file": rel, "bytes": p.stat().st_size, "sha256": hashlib.sha256(p.read_bytes()).hexdigest()})
with (ROOT / "MANIFEST.csv").open("w", encoding="utf-8-sig", newline="") as f:
    w = csv.DictWriter(f, fieldnames=["file", "bytes", "sha256"])
    w.writeheader(); w.writerows(rows)
with (ROOT / "SHA256SUMS.csv").open("w", encoding="utf-8-sig", newline="") as f:
    w = csv.writer(f); w.writerow(["sha256", "file"])
    for r in rows: w.writerow([r["sha256"], r["file"]])
print("manifest files:", len(rows))
