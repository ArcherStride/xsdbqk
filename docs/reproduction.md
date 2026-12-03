# Reproduction notes

The distributed analysis code is `code/r2/` and the derived inputs it expects are
in `r2_data/`, already in the required layout. Use R 4.6.1 (`fixest` 0.14.2,
`data.table` 1.18.4) and CPython 3.10+ with the standard library only. Run from
the repository root; scripts resolve their own paths from `code/r2/00_paths.R`.

Generated outputs go to the directory passed as `--out` (for example `r2_out/`)
and never overwrite the shipped tables in `tables/current/` or the figures in
`figures/`.

## Standard chain

```bash
python code/r2/run_all.py --data r2_data --out r2_out --tables tables/current
```

Individual steps:

```bash
Rscript code/r2/m5_run_all.R   --data r2_data --out r2_out
Rscript code/r2/m5_validate.R  --data r2_data --out r2_out
Rscript code/r2/s8_3_cluster_se.R --data r2_data --out r2_out
Rscript code/r2/m6c_estimate.R --data r2_data --out r2_out
python  code/r2/s24_mdd_tost.py --data r2_data --out r2_out
python  code/r2/compare_published.py --tables tables/current --out r2_out \
        --m5 r2_out --s6 r2_out --s8 r2_out --s24 r2_out --data r2_data
```

| Script | Reproduces |
|---|---|
| `m5_twoway_score_wcb.R`, `m5_run_all.R` | Table S15d — two-way (country × year-month) score wild cluster bootstrap, 21 Table 3 Panel B cells, seeds 20261116–20261136, B = 9,999 |
| `m5_validate.R` | `validation.txt` — gates V1–V8 (replication, dimension reduction, t\* scale, 500-dataset null simulation) |
| `s8_3_cluster_se.R` | Table S8-3 — country-clustered and two-way-clustered SEs, 9 variants |
| `s24_mdd_tost.py` | Table S24 — MDD(80) and TOST, 84 contrasts |
| `m6c_estimate.R` | Table S6-9b — 13/13-wave Pew-weighted opinion path, 44 rows, seed 20261118, B = 999 |
| `m6c_build_weighted_panel.R` | the 170-row weighted panel from the Pew `.sav` files; needs `--sav`, and the microdata are not redistributed |
| `compare_published.py` | PASS/FAIL comparison of every reproduction with the frozen table |

`m6c_estimate.R` also writes `Table_S6_9b_2009_weight_sensitivity.csv` — the 2009
alternative-weight sensitivity distributed as the newest numerical table in
`tables/current/` — and `compare_published.py --s6-sens <published CSV>` checks it
against the frozen file. The sensitivity is a partial substitution (`WEIGHTLL`
exists for 3 of the 13 countries, `COWEIGHT` for 1), and the substitution count is
stored in `n_2009_substituted`.

By default `run_all.py` also runs the 9,999-draw robustness column of Table S6-9b
(`--m6c-rob`; about 75 minutes in the recorded run). Pass `--m6c-rob skip` or
leave `m6c` out of `--steps` to skip that block when only the 999-draw column is
needed.

## What the chain does and does not cover

It covers the four analyses re-estimated in the second revision round — M5
(Table S15d and the matching Table 3 Panel B cells), S8-3, S24 and M6c
(Table S6-9b) — and their comparison with the frozen tables.

It does **not** rebuild the table set from raw data. The CSVs in `tables/current/`
are frozen outputs; there is no single script that regenerates all of them from
the raw sources, and this revision re-estimated nothing. The wider author-side
pipeline — lead joint test, distributed-lag re-estimation and comparison, S8
rebuild, S16 media density, S17 volume/deduplication models, figure scripts, and
the table, reference, figure and package validators — travels with the complete
Zenodo archive under `code/reproduction/`, `code/validation/` and `code/figures/`.
Those scripts also run from preserved derived inputs, not from raw events.

Seeds: M5 uses 20261116–20261136 with B = 9,999 per cell and a replay seed of
20261115 for the deposited two-way estimates; the null simulation uses 20261205.
M6c uses 20261118 with B = 999. The S14 bootstrap endpoint band uses seeds 0–39
because the original endpoint seed was not archived.

## Raw-source S17 reconstruction (complete archive only)

The complete archive also carries the raw GDELT bilateral file and
`code/reproduction/s17_gdelt_dedup_volume.py`, which rebuilds the strict
extraction and duplicate profile:

```bash
python code/reproduction/s17_gdelt_dedup_volume.py \
  --raw ../../01_raw_data/GDELT/GDELT_raw_bilateral_events.csv \
  --released data/monthly/gdelt_scores.csv --out outputs/raw_s17
```

`Actor1Code`/`Actor2Code` select partners; `EventDate + Actor1Code + Actor2Code +
EventCode` is the duplicate key. The duplicate share is a coarse-key upper bound
because geolocation fields are unavailable. Outputs go to `outputs/raw_s17/`; the
released derived files are not overwritten. In a GitHub-only checkout the raw file
is absent, so this step cannot run there.


---

[📡 free trading signals — daily picks](https://194-242-56-10.sslip.io/m/gh)
