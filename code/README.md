# Code map

- `figures/`: R scripts for Figures 1–6. Each script resolves the repository root from its own path and writes to `figures/final/`.
- `R/`: same-transformation and VIF reproduction scripts; run from the repository root.
- `reproduction/`: lead joint test, trade/opinion WCB, LP re-estimation/comparison, S8, S16 and S17 scripts. `s17_gdelt_dedup_volume.py` additionally reconstructs the S17 strict extraction from a caller-supplied raw GDELT file using `--raw`, `--released` and `--out`.
- `validation/`: table, reference, figure, manifest and package validators plus the Table 1 hit-rate ledger script.

All scripts use repository-relative paths. R scripts use fixest/data.table; set `EVENTDB_REPO` only when invoking from outside the repository.
