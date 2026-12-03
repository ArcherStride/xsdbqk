# R2 analysis code (`code/r2`)

Code for the analyses newly estimated in the second revision round and for the
validation reported in the response letter:

| Script | Reproduces |
|---|---|
| `m5_twoway_score_wcb.R`, `m5_run_all.R` | Table S15d — two-way (country × year-month) score wild cluster bootstrap, 21 Table 3 Panel B cells |
| `m5_validate.R` | `validation.txt` — gates V1–V8 (replication, dimension reduction, t\* scale, 500-dataset null simulation) |
| `m6c_estimate.R` | Table S6-9b — 13/13-wave Pew-weighted opinion path (with the Table S23 machinery cross-check) |
| `m6c_build_weighted_panel.R` | the 170-row weighted panel from the Pew `.sav` files (needs `--sav`; microdata are not redistributed) |
| `s8_3_cluster_se.R` | Table S8-3 — country-clustered and two-way-clustered SEs |
| `s24_mdd_tost.py` | Table S24 — MDD(80) and TOST, 84 contrasts |
| `compare_published.py` | PASS/FAIL comparison of every reproduction with the frozen table |
| `run_all.py` | the chain in order |

These files mirror `02_Supplementary/Replication/code/` in the submission package;
the only source-text difference is that usage examples here use `code/r2/` instead
of `code/`. `README.md` in the submission Replication folder documents the data
layer, seeds, tolerances and known limits. S24 uses the archived same-equation
opinion-difference standard errors from S14b Panel C and cross-checks them against
S15b; it no longer uses an independence approximation.

## Inputs

The package expects a data root with this layout (all paths relative):

```text
data/panel/prep_panel_fair.rds              analysis panel (PPML inputs)
data/panel/panel_clean.csv                  country-month trade panel
data/panel/s8/shift_indices.rds             ten aggregation variants
data/panel/s8/form_indices.rds
data/panel/paired_panel_annual.csv          unweighted opinion panel
data/m5/N4_wcb.csv                          deposited country-cluster WCB p values
data/m5/horse_race_country_vs_twoway.csv    deposited Panel B estimates
data/m6c/weighted_panel_170.csv             Pew-weighted opinion panel
data/m6c/weighted_wave_country_year.csv
data/s24/mdd_tost_table.csv                 trade pairwise contrasts
data/s24/Table_S14_hitrate_tests.csv
data/s24/Table_S14b_opinion_2019.csv
data/reference/Table_S15_wcb.csv
data/reference/Table_S15c_inference_map.csv
data/reference/Table_S23_opinion_wcb.csv
data/reference/official_pew_manifest.csv    14-row .sav manifest (no microdata)
```

The repository working copy ships the same derived inputs in `r2_data/`, so the
expected layout is already complete. The first-round files retain their original
hashes; R2-derived inputs and reference tables are mirrored from
`02_Supplementary/Replication/data/`, with SHA-256 checked in both locations. No
manual assembly is required.

## Run

```bash
python code/r2/run_all.py --data r2_data --out r2_out --tables tables/current
```

or individual scripts, e.g.

```bash
Rscript code/r2/m5_run_all.R --data r2_data --out r2_out
Rscript code/r2/m5_validate.R --data r2_data --out r2_out
python  code/r2/compare_published.py --tables tables/current --out r2_out \
        --m5 r2_out --s6 r2_out --s8 r2_out --s24 r2_out --data r2_data
```

Requirements: R 4.6.1 with `fixest` 0.14.2 and `data.table` 1.18.4; Python 3.10+
standard library only. `fwildclusterboot`/`boottest` are deliberately not used — see
the replication README for why and for the validation that replaces them.
