# Local validation summary

Scope: version `2.0-r3` of the data/code layer. Environment: CPython 3.12.8 and
R 4.6.1 (`fixest` 0.14.2, `data.table` 1.18.4). No legacy PASS statement is
carried forward: the statements below are the recorded results of the runs named
with them.

## Re-run of the four analyses added in the previous revision

The four analyses were re-estimated from the shipped derived inputs with the code
in `code/r2/` and every printed value was compared with the frozen table. The
comparison engine is `code/r2/compare_published.py`; the detail is in the
submission package at `06_Checks/replication/replication_summary.md`.

| Analysis | Script | Seed / draws | Compared with |
|---|---|---|---|
| Table S15d, 21 two-way WCB cells | `m5_run_all.R` | 20261116–20261136, B = 9,999 | `Table_S15d_twoway_wcb.csv`, `Table_S15c_inference_map.csv`, `Table_3_trade_path.csv` |
| M5 validation gates V1–V8 | `m5_validate.R` | replay 20261115; null simulation 20261205, 500 × 3, B = 999 | published `validation.txt` |
| Table S8-3, 9 variants | `s8_3_cluster_se.R` | deterministic | `Table_S8_3_PPML_sensitivity.csv` |
| Table S24, 84 contrasts | `s24_mdd_tost.py` | deterministic | `Table_S24_MDD_TOST.csv`, `Table_S15b_coefficient_equality.csv` |
| Table S6-9b, 44 rows | `m6c_estimate.R` | 20261118, B = 999 and full B = 9,999 robustness | `Table_S6_9b_13wave.csv`, `Table_S14b_opinion_2019.csv`, `Table_S23_opinion_wcb.csv` |

Result: **97 checks PASS, 0 FAIL, 0 NOT RUN**. These are the previous 94 checks
plus three new assertions that the S24 opinion differences agree with Table S15b.
The full 9,999-draw robustness column of Table S6-9b was run and all 14 cells
reproduced exactly; the 999-draw column also reproduced exactly. The 21 S15d rows
match to the stored precision, and the Table 3 Panel B cells and the S15c patch
reproduce at their printed precision. All 14 official Pew filenames, byte sizes and
SHA-256 hashes were verified in the same standard-chain run.

## Independent implementations in the current package

- Category reliability: 88/100, kappa 0.8658318425760286.
- Inclusion: 99/100, kappa 0, PABAK 0.98. All 100 reference decisions were in the include category; the second coder agreed on 99.
- Valence: 81/100, kappa 0.7165448306728331, PABAK 0.7466666666666667 (k = 4).
- S14: 54 paired-test rows, zero value mismatches and zero bootstrap endpoints outside the 40-seed endpoint band. The original bootstrap seed was not archived, so the band is reported rather than an invented unique seed.
- S16 VIFs are computed on each model's own sample: GDELT–Tsinghua n=11 values are 10.27, 3.82, 2.13 and 11.84 rather than the N=25 values.

## Package-level checks

- Tables: every CSV in `tables/current/` parses with `pandas.read_csv` without
  `on_bad_lines`, has one header row, a uniform field count and no BOM. The parse
  run was made on the 69-table set; the 2009 alternative-weight sensitivity table
  added afterwards brings the folder to 70 numerical tables and 71 CSV files
  including `TABLE_INDEX.csv`. It follows the same contract (UTF-8, one header row,
  uniform field count, optional final note row) that
  `tables/current/README.md` documents.
- References: the canonical RIS holds **88 records** — 83 unique cited references
  across the manuscript, SI and response plus 5 uncited library records — numbered
  RecNum 1–88 in `EndNote_fields_map.csv`. The complete-archive reference validator
  was updated to this current library and passed: 88 records, 13 Pew waves plus one
  overview, and 61 unique DOIs. No reference entry content was changed by that
  validator update.
- Figures: six figures passed format and SHA-256 checks; figure scripts write to a
  reproduction output directory and do not overwrite the shipped figures.
- Per-file counts and hashes are recorded in `MANIFEST.csv` / `SHA256SUMS.csv` and
  in `06_Checks/00_ds_verify/table_manifest_check.csv`; they are regenerated when
  the file set changes and are not restated here.

## Reproduction boundary

The distributed chain (`code/r2/` with `r2_data/`) covers exactly the four
analyses above — M5/Table S15d, S8-3, S24 and M6c/Table S6-9b — and the
`compare_published.py` PASS/FAIL comparison. It does not rebuild the remaining
tables from raw sources, and no single script regenerates the table registry from
raw data: the CSVs are frozen outputs. The author-side pipeline that normalised the
tables, rebuilt the manifest, re-estimated the distributed-lag and volume models,
reproduced the figures and ran the table, reference, figure and package validators
travels with the complete archive (`code/reproduction/`, `code/validation/`,
`code/figures/`), not with the GitHub subset. See `docs/reproduction.md`.

## Publication and DOI status

Version `2.0-r3` was published on Zenodo on 8 December 2026 as version DOI
`10.5281/zenodo.24979090`, under concept DOI `10.5281/zenodo.24442918`. The
first-round version DOI `10.5281/zenodo.24442919` remains frozen. The exact
GitHub commit for this release is recorded in the repository history.


---

[📡 free trading signals — daily picks](https://194-242-56-10.sslip.io/m/gh)
