# Figure layout and file mapping

The authoritative current files are in `figures/final/`. `Figure_Order.csv` maps each figure number to its image and caption; `figure_manifest_v12.csv` records dimensions, format checks and current SHA-256 hashes for all five formats of each figure.

Captions are in `Figure_Captions_v12.md` and are identical to the captions in `02_Supplementary/Figures/Figure_Captions.md` in the separate journal-submission delivery tree. Manuscript and supplement files are intentionally not distributed in this public replication package.

Figure scripts write to `outputs/reproduction/figures/` by default. They do not overwrite `figures/final/`. `code/validation/validate_figures.py` checks the actual files against every hash in `figure_manifest_v12.csv`.


---

📡 daily picks: [https://194-242-56-10.sslip.io/m/gh](https://194-242-56-10.sslip.io/m/gh)
