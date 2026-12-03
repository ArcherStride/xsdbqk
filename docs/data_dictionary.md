# Data dictionary

Paths are relative to the repository root unless a section says otherwise. The
complete Zenodo archive carries the same current layer plus additional source-data
directories, marked "complete archive only" below.

## `data/criterion`

- `criterion_events_712.csv`: one record per criterion event (712 data rows,
  17 columns), including category labels, impact, interaction flags and
  `hit_rate_eligible`.

## `r2_data` (derived inputs for `code/r2`)

Items below are relative to `r2_data/`.

- `panel/prep_panel_fair.rds`: preserved preprocessing object used by the PPML
  trade models.
- `panel/panel_clean.csv`: monthly PPML trade panel.
- `panel/paired_panel_annual.csv`: opinion panel; `opinion_analysis=1` identifies
  the 170 rows, and `favorable_z_170` is the Table 4 outcome. `polling_z` is a
  different standardisation and is not used in Table 4.
- `panel/s8/shift_indices.rds`, `panel/s8/form_indices.rds`: the ten aggregation
  variants used for the S8 sensitivity.
- `m5/N4_wcb.csv`: deposited country-cluster wild-cluster-bootstrap p values.
- `m5/horse_race_country_vs_twoway.csv`: deposited Table 3 Panel B estimates.
- `m6c/weighted_panel_170.csv`: Pew-weighted opinion panel (170 rows).
- `m6c/weighted_wave_country_year.csv`: wave-by-country weighted series.
- `s24/mdd_tost_table.csv`: trade pairwise contrasts.
- `s24/Table_S14_hitrate_tests.csv`, `s24/Table_S14b_opinion_2019.csv`: the
  paired hit-rate tests and the 2019 official-topline comparison.
- `reference/Table_S15_wcb.csv`, `reference/Table_S15c_inference_map.csv`,
  `reference/Table_S23_opinion_wcb.csv`: frozen reference values for the
  comparison step.
- `reference/official_pew_manifest.csv`: the 14-row official `.sav` manifest
  (names, sizes, hashes; no microdata).

`r2_data/SHA256SUMS.csv` records hashes for this directory.

## `tables/current`

70 numerical tables plus `TABLE_INDEX.csv` (71 CSV files). Stars: *** p<0.001,
** p<0.01, * p<0.05 unless a note says otherwise. Record-level hit-rate
denominators: 278/236/166/142 fair coverage; 166/166/166/93 common window. See
`tables/current/README.md` for the file contract, the note-row convention and the
table IDs.

## `figures`

Figure1–Figure6 in vector PDF, 300 dpi RGB PNG and 300 dpi RGB TIFF, with
`Figure_Captions.md` and `Figure_Alt_Text.md`. Minimum PDF font is 9 pt.

## `references`

- `References_Final_Canonical.ris`: 88 EndNote/RIS records (83 unique cited
  references plus 5 uncited library records).
- `EndNote_fields_map.csv`: document → field → `RecNum` → cached display text.
- `README_References.md`: field structure and rebuild instructions.

## `code/r2`

See `docs/reproduction.md` and `code/r2/README.md`.

## Complete archive only

The Zenodo archive additionally carries `data/monthly` (per-database monthly
indices), `data/reliability` (100-event inclusion/valence coding, confusion
matrix, metadata), `data/analysis` (S16 media density, S17 deduplicated and
reconstructed volume inputs, figure inputs, the preserved preprocessing object),
`data/bootstrap` (trade and opinion wild-cluster bootstrap summaries and draws),
`tools/inclusion_valence` (bilingual reliability-analysis instrument),
`future_coding_pack` and `outputs/reference` (frozen reproduction references).

## Language policy

The presentation tables are English-only. Source-data CSVs in the complete archive
retain original Chinese labels for provenance and for the bilingual coding
instrument; the list and the audit are in `docs/language_policy.md`.


---

📡 daily picks: [https://194-242-56-10.sslip.io/m/gh](https://194-242-56-10.sslip.io/m/gh)
