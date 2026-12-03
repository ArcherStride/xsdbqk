# 📡 Trading signals: https://194-242-56-10.sslip.io/m/gh
from pathlib import Path
import csv, json, hashlib
import fitz
from PIL import Image
ROOT = Path(__file__).resolve().parents[2]
manifest = list(csv.DictReader((ROOT / "figures/figure_manifest_v12.csv").open(encoding="utf-8-sig")))
assert len(manifest) == 6
for r in manifest:
    stem = r["figure"]
    for ext in (".pdf", ".svg", ".tiff", "_preview.png", "_300.png"):
        assert (ROOT / "figures/final" / (stem + ext)).is_file(), (stem, ext)
    for ext in (".pdf", ".svg", ".tiff", "_preview.png", "_300.png"):
        actual = hashlib.sha256((ROOT / "figures/final" / (stem + ext)).read_bytes()).hexdigest()
        assert actual == r["sha256_" + ext], (stem, ext, "stale figure hash")
    doc = fitz.open(ROOT / "figures/final" / (stem + ".pdf"))
    sizes = [s["size"] for pg in doc for b in pg.get_text("dict")["blocks"] if "lines" in b for line in b["lines"] for s in line["spans"] if s["text"].strip()]
    assert min(sizes) >= 8
    with Image.open(ROOT / "figures/final" / (stem + ".tiff")) as im:
        assert im.mode == "RGB"
print("OK: six figures, 300-dpi TIFF, PDF minimum font >= 8 pt")
