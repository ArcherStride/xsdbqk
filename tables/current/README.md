# Tables_R2 — reader's guide (70 numerical tables + TABLE_INDEX.csv)

This folder is the revised Supplementary Data Sheet. It contains **71 CSV files**:
**70 numerical tables** (`Table_*.csv`) plus `TABLE_INDEX.csv` (70 rows). The
manuscript and SI cite table IDs for numbered tables and filenames for documented
filename-cited tables (`S5-detail`, `S19-summary`, S5-5, S5-6, S6-7a/b/c and S7b).

Two supporting files are distributed with the replication package rather than in
this folder:

- `Data/criterion_events_712.csv` — the 712-event criterion ledger
  behind Tables 1, S5-3, S14 and S24 (712 data rows plus header).
- `06_Checks/official_pew_manifest.csv` — the 14-row official Pew file manifest.

## Machine-readable format (all 70 tables)

Every `Table_*.csv` follows one contract:

1. **UTF-8 without BOM**, `\n` line endings, comma-separated.
2. **One header row, as line 1.** No title line, panel preamble or comment block
   precedes it. Table IDs and titles live in `TABLE_INDEX.csv`.
3. **Every data row has exactly as many fields as the header.** There are no
   ragged rows and no blank lines.
4. **A table-level note, when present (48 of the 70 tables), is the final row.**
   Its first cell is the only non-empty cell and begins with `# Notes: `. The
   remaining cells are empty, so the row has the header's field count. Per-row
   notes stay in `note` columns and are ordinary data.
5. Numbers are stored as text exactly as estimated; the cleaning step did not
   round, reformat or recompute any value.

### How to read a table

The following recipe works for **all 70 tables** and removes the single note row:

```python
import pandas as pd

df = pd.read_csv(path)                       # parses every file; no on_bad_lines
df = df[~df.iloc[:, 0].fillna("").astype(str).str.startswith("#")]
```

`pd.read_csv(path)` on its own also parses every file without error; the note row
then appears as one extra record whose first cell starts with `#`. The first
column is used for the filter because a note row is the only record whose first
cell begins with `#`.

**Do not use `comment="#"`.** Some data cells contain `#` inside URLs
(`Table_S5_3b_source_audit_eventlevel.csv`), and the pandas `comment` option
would truncate those lines.

## Table IDs

`TABLE_INDEX.csv` has four columns (`file`, `table_id`, `short_title`, `bytes`)
and 70 rows with 70 unique full IDs: `1`–`4`; `S3-1`; `S4-1`, `S4-1b`, `S4-2`;
`S5-1`, `S5-detail`, `S5-3`, `S5-3b`, `S5-4`–`S5-6`; `S6-1`–`S6-6`, `S6-5b`,
`S6-7a`–`S6-7c`, `S6-8`, `S6-9`, `S6-9b`, `S6-9b-sens`, `S6-10`, `S6-11`; `S7`,
`S7b`, `S7c`; `S8-1`–`S8-3`; `S9-1`, `S9-1R`, `S9-2`, `S9-2b`, `S9-3`; `S11-1`,
`S11-2a`–`S11-2d`, `S11-3`–`S11-5`; `S12-1`, `S12-2`; `S13-1`, `S13-2`;
`S14`, `S14b`; `S15`, `S15b`–`S15d`; `S16`–`S24`.

Three files are companion tables that carry no separate display number:

- `S5-detail` = `Table_S5_Intercoder_detail.csv` — the 100-event category detail that
  accompanies Table S5-1.
- `S19-summary` = `Table_S19_summary.csv` — the family-level summary of Table S19.
- `S6-9b-sens` = `Table_S6_9b_2009_weight_sensitivity.csv` — the 2009 alternative-weight
  sensitivity that accompanies Table S6-9b (22 data rows: 11 models × `WEIGHTLL` and
  `COWEIGHT`).

Each keeps a documented companion label so that every file has a unique key. Their
status is **COMPANION**: the SI cites `S5-detail` and `S19-summary` by filename and
refers to the 2009 sensitivity through Table S6-9b, and none of the three receives a
separate display number.

`06_Checks/00_ds_verify/table_manifest_check.csv` in the replication package gives
the machine-checked view: one row per file with its table id, parse status, row and
column counts, byte size and SHA-256.

## Structural cases

- **Table S6-8** (`Table_S6_8_events.csv`) was three panels of different widths
  (6, 5 and 4 columns). It is now one long table with a `panel` column
  (`A` = negative-event FE regression, `B` = signal-cost gradient,
  `C` = interaction effects), 7 data rows and 11 columns. Column meanings:
  `beta`/`se`/`p` are the coefficient, standard error and p-value; `n` is the
  regression N where the panel reports it; `nonzero_obs_out_of_170` is Panel B's
  count of non-zero observations; `p_gdelt`/`p_icews`/`p_phoenix` are Panel C's
  per-database p-values; `direction_consistency` is Panel A's country-count
  description. No value was altered.
- **Table S7** (`Table_S7_Country_correlations.csv`) drops four internal legacy
  columns (`Old_S7_Pearson`, `Old_S7_Spearman`, `Diff_old_minus_meanSpearman`,
  `Old_value_status`) and keeps the 12 current result columns. The removed
  columns documented the withdrawal of unreproducible submitted values; they are
  not results. All retained numeric cells are unchanged.
- **Table 3** (`Table_3_trade_path.csv`) keeps its three panel label rows
  (`Panel A.`, `Panel B.`, `Panel C.`) inside the table: 15 data rows = 12
  estimate rows + 3 panel labels, with the label rows padded to the five-column
  width. Panel A/B/C remain the manuscript's layout.
- **Table S15c** has 29 data rows, of which 21 are the `B01`–`B21` rows that map
  one-to-one to Table S15d.
- **Table S6-9** has 14 data rows: seven `unweighted (published panel calibre)`
  rows and seven `weighted (Pew survey weights, official microdata)` rows. The
  `sample` column states which is which; no unweighted row is labelled as
  CKAN-weighted.

## Note conventions and substantive pointers

- **Table S6-9b** has 44 data rows (model × weighting version × database) and no
  table-level note. The 2009 alternative-weight sensitivity is a **partial
  substitution** (`WEIGHTLL` exists for 3 of the 13 countries, `COWEIGHT` for 1),
  documented in the replication package README and produced by
  `m6c_estimate.R` with the substitution count stored in `n_2009_substituted`. It
  is shipped here as the companion file `Table_S6_9b_2009_weight_sensitivity.csv`
  (22 data rows, 10 columns, no table-level note; a copy for comparison until the
  full master rebuild replaces it).
- **Table S15d** reports the two-way score wild cluster bootstrap for the 21
  Table 3 Panel B coefficients. `p_wcb_twoway` is the reported bootstrap p-value;
  `p_wcr_twoway` is a scale diagnostic only, not the primary p. The note records
  that the independent-multiplier three-term variance approximation was rejected
  as over-dispersed (`var(t*) = 1.26–3.47`), so no p-value is reported from it.
  Table S15c carries the same `p_wcb_twoway`, `wcb_mcse_twoway` and
  `p_wcr_twoway` fields for the same 21 rows; the two files agree exactly.
- **Table S15** keeps its own note, including the three-database GDELT import
  horse race at `p = 0.041` (country-clustered bootstrap), read as close to the
  5 per cent threshold; that note was not removed.
- **Table S24**: `mdd80` is a detectability statement only — the smallest
  difference the design would detect at 80 per cent power — and is **not** an
  equivalence claim. Equivalence is assessed only by the three `tost_p_*`
  columns. For the three opinion contrasts the difference and its same-equation
  SE come from the coefficient-equality test of the baseline three-database model
  (Table S14b panel C, the same test as Table S15b `D_pairwise_opinion`,
  `horse_3db`), so no covariance approximation is used and the `p` column is left
  blank because the nominal p is in Table S14b; for the hit-rate contrasts the SE
  is implied by the paired bootstrap 95 per cent CI half-width and the pairs are
  event-level, so country clustering is not incorporated. One trade contrast
  (ICEWS − Phoenix, total trade) sits exactly on the middle-margin boundary
  (`p = 0.0500`) and is not counted as equivalent.
- **Tables S19 and S9-2b** state that excluding 2025 also removes the 2025
  tariff-war trade shock, so the remote-talk before/after change is not a
  same-specification net decomposition. This is a scope caveat, not a new
  estimate.
- **Table S17** and **Table S4-1** report different totals (8,691,325 strict
  bilateral CHN-25 GDELT rows vs 8,946,603 source-coverage events). Table S17's
  note records that the difference is scope (strict bilateral filter vs
  source-coverage count), not an alternative estimate of the same quantity.
- **Table S5-1** reports Cohen's kappa for the 100 double-coded event **category
  labels**. Inclusion and valence were not part of that double coding: they were
  blind-tested on a separate 100-event sample (Tables S5-5 and S5-6), and because
  every reference event in that sample is included, the inclusion column there is
  a false-positive check only.
- **Table 1**'s note assigns the drop-tie rate to the text and Table S14 only.
  Figure 2A plots the conservative and half-credit rules for all four
  instruments; drop-tie rates condition on the index having moved and are neither
  plotted there nor tabulated in Table 1.
- **Table S5-3** records the narrow source calibre as 521 = 410 MFA + 50 China
  Daily + 32 gov.cn + 29 Xinhua. The event-level ledger (Table S5-3b) has 32
  gov.cn rows and 521 `cn_primary_source_narrow = Yes`; a previously quoted 522
  (equivalent to gov.cn 33) is not reproduced from that ledger.
- **Table S6-9** and **Table S6-2** retain the Pew provenance statement: the 14
  official SAV files downloaded on 2026-12-05 are SHA-256-identical to the
  archived mirror SAVs (`official_pew_manifest.csv`, `identical_sha256 = YES`).
  The weighted estimates therefore use official Pew microdata and Pew survey
  weights.

## Codes that remain in the data files

Internal review identifiers and working shorthand were removed from the data
files. The codes below are kept because they are machine fields or provenance
labels; they are defined here so that every table can be read without the
internal record:

- **`full_submitted`** (sample column, Tables S14 and S24) — the full sample as
  submitted: every hit-rate-eligible event pair before the common-window
  restriction. Pair counts differ by comparison (278 GDELT–ICEWS, 179 with
  Phoenix, 142 with Tsinghua, 100 Phoenix–Tsinghua). It contrasts with
  `common201903` (common window January 2002–March 2019) and `fair_coverage`
  (each database scored within its own coverage). The manuscript calls this the
  full sample; it is not the 712-row event ledger.
- **`E1a`, `E2a`, `E4a`, `E4b`** (test/term column, Tables S18 and S6-8) — codes
  for the secondary-test families: `E1a` = shock × any-event indicator;
  `E2a` = actor-level signal gradient (`n_gov`, `n_state`, `n_third` event
  counts; the monotonicity F rows are explicitly not estimated); `E4a` = shock ×
  positive-event indicator; `E4b` = shock × conflict-event indicator. The suffix
  is the variant number within the family. `E1b` was not estimated because its
  gate, `E1a`, was not significant.
- **`calibre`** (column in Table S7c; also used in the notes to Tables 1, S13
  and S6-9) — the coverage/specification basis of a row, not a quality ranking:
  `full` = each database's own full coverage, `fair` = fair-coverage window or
  subsample. In Table S6-9, `unweighted (published panel calibre)` means the
  unweighted panel used in the published version, as opposed to the
  survey-weighted panel.

## Official Pew manifest

The official Pew manifest is not a numbered SI table. It is shipped with the
replication package as `06_Checks/official_pew_manifest.csv`. It has 14 SAV rows (the 2005 wave is split
into an 11-country and a 6-country file), `identical_sha256 = YES` on all 14
rows, and records the official and mirror SHA-256 values side by side. No SAV or
ZIP microdata are redistributed.

## Verification

- 70 tables, 71 CSV files, `TABLE_INDEX.csv` 70 rows; no missing or orphan files.
- All 70 tables parse with `pandas.read_csv` without `on_bad_lines`; all 70 also
  parse after the documented note-row filter with the expected data-row count.
- All 70 files have a uniform field count on every row and no BOM.
- Key row counts: S15d 21; S6-9b 44; S6-9b-sens 22 (11 models x 2 weights);
  S6-9 14 (7 unweighted + 7 weighted);
  S15c 29 (21 B rows); S24 84 (27 trade + 3 opinion + 54 hit-rate); S8-3 9;
  S4-1b 36; S6-8 7 (3 panels); Table 2 9; Table 3 15 (12 estimates + 3 panel
  labels).
- `Table_2_robustness_map.csv` was regenerated from the manuscript's revised
  Table 2: 9 data rows, covering the cross-database rows, the Phoenix
  distributed-lag imports and the Tsinghua exports.
- `Table_3_trade_path.csv` has 12 estimate rows in three panels (Panel A 3,
  Panel B 6, Panel C 3, of which two are cumulative summary rows) plus three
  panel label rows and a quoted `# Notes` row; its note points Panel B two-way
  inference to Table S15d (`p_wcb_twoway`; `p_wcr_twoway` is a scale diagnostic
  only), matching the Table 3 note in the manuscript.
- `criterion_events_712.csv` has 712 data rows (713 lines including the header)
  and 17 columns; `official_pew_manifest.csv` has 14 rows and 14 unique SAV file
  names, all `YES`.

## Regenerating this folder

The normalisation, index rebuild and integrity report were produced by scripts that
remain in the author's working area; they are not redistributed with the submission
package. The machine-checked result of that pipeline travels with the replication
package as `06_Checks/00_ds_verify/table_manifest_check.csv`: one row per CSV with
parse status, BOM flag, row and column counts, byte size and SHA-256. Every table is
stored as UTF-8 without BOM, so the check can be re-run after any table edit by
re-hashing the CSV files.
