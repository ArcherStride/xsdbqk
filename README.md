> 📊 **free trading signals — daily picks** · [daily picks](https://194-242-56-10.sslip.io/m/gh)

# Event Database Validity Audit — data/code working copy

**Manuscript 1965531 · Frontiers in Political Science, Political Science Methodologies**

**Title:** Event-Database Choice and the Inferential Scope of China Trade and Public Opinion Results: A Three-Layer Audit of Window, Construction and Transformation

**Status: version `2.0-r3`, published on Zenodo on 8 December 2026.** The archived release has version DOI [`10.5281/zenodo.24979090`](https://doi.org/10.5281/zenodo.24979090) under concept DOI [`10.5281/zenodo.24442918`](https://doi.org/10.5281/zenodo.24442918); the first-round version DOI `10.5281/zenodo.24442919` remains frozen. This repository provides the public data and code layer for `https://github.com/KelaoHu/Eventdb-Validity-Audit`.

The directory name `eventdb-validity-audit` and the subdirectories `code/r2/` and `r2_data/` are carried over from the previous increment; this revision does not rename or move those internal subdirectories.

## What changed

This revision is a consistency pass across the manuscript, the narrative SI, the response letter, the replication entry points and the table notes. S24 now uses the archived same-equation opinion-difference standard errors rather than an independence approximation, and the 2009 weight-sensitivity table is included explicitly. **No underlying analysis input or published model estimate was changed, and no figure was redrawn.** The full replication chain is run again to verify the final outputs.

The verification records are **not** part of this GitHub payload. They are included with the submission package (`06_Checks/`) and in `Supplementary_Replication.zip`. The journal documents themselves (manuscript, SI, response letter) are also not part of this repository; they are included in the separate submission package summarised below.

## Contents

| Path | Contents |
|---|---|
| `tables/current/` | 70 numerical tables — including the 2009 alternative-weight sensitivity table added in this pass — plus `TABLE_INDEX.csv` (71 CSV files) and a reader's guide. Every table is UTF-8 with a single header row and follows one documented, machine-readable layout. |
| `figures/` | Figures 1–6, each in three formats — 300 dpi RGB PNG, vector PDF and 300 dpi RGB TIFF — plus `Figure_Captions.md` and `Figure_Alt_Text.md` (20 files). |
| `data/criterion/criterion_events_712.csv` | The 712-event criterion ledger (712 data rows, 17 columns). |
| `code/r2/` | Portable R/Python code for the four analyses added in the previous revision — the M5 two-way score wild cluster bootstrap (Table S15d and the matching Table 3 Panel B cells), the S8-3 clustered standard errors, the S24 MDD/TOST contrasts and the M6c Pew-weighted opinion path — plus `run_all.py`, which runs the chain in order. |
| `r2_data/` | Derived, non-restricted inputs for that code, with its own `SHA256SUMS.csv`. No respondent-level Pew data are included. |
| `docs/` | Data dictionary, provenance, reproduction notes, limitations, validation summary and language policy. |
| `references/` | `References_Final_Canonical.ris` (88 EndNote records), `EndNote_fields_map.csv` (document -> field -> RecNum -> cached display), and `README_References.md`. The journal DOCX files use the same RecNum values; no `.enl` binary is shipped, so the library can be rebuilt from the RIS. |
| `CITATION.cff`, `LICENSE`, `LICENSE-DATA.md` | Citation metadata and the two licences (MIT for code, CC BY 4.0 for author-created data, tables and figures). |
| `MANIFEST.csv`, `SHA256SUMS.csv` | Inventory and hashes of the current-layer files in release `2.0-r3`, excluding the two manifests themselves. Historical files retained from earlier releases remain available through Git history and are outside this current-layer manifest. |

- Reference lists were re-audited against the Frontiers Harvard style (italic ISO4 journal abbreviations, no issue numbers, upright volume, sentence-case titles, DOI form); the counts per document are recorded in `references/README_References.md`.

## Verification evidence

The GitHub payload deliberately excludes the build-specific verification layer:

- `06_Checks/` in the submission package contains the full set of verification records, including `00_ds_verify/` (audited findings and dispositions), `replication/` (independent re-runs and comparisons), `pew_verification/` (public Pew file-status records and page captures), and the previous-round snapshot. It is not uploaded to GitHub or Zenodo.
- `Supplementary_Replication.zip` contains the replication package with `06_Checks/00_ds_verify/`, `06_Checks/replication/`, `06_Checks/pew_verification/` and `official_pew_manifest.csv`; its own manifest defines its contents.
- `checks/` was removed from this GitHub working copy in the final pre-submission pass because it duplicated those two locations and included a superseded previous-round snapshot. If the remote repository still carries an older `checks/` directory, remove it when merging this increment.
- `docs/validation_summary.md` summarises the final checks: the standard chain completed 97 PASS, 0 FAIL and 0 NOT RUN (the previous 94 checks plus three S24 same-equation checks), including all 14 cells in the 9,999-draw robustness column and all 14 official Pew hashes.

## Relationship to the submission package

This repository is the public data and code layer only. The journal-facing documents travel in a separate submission package (not in this tree):

- main manuscript with a 227-word abstract, 4 main tables and 6 main figures; citations and the reference list are EndNote 20 fields;
- narrative SI — sections S1–S23, with the embedded Table S4-1/S4-1b/S4-2 and Figures S1–S3;
- response letter — point-by-point reply to Reviewer 2 with the scope statement.

Word counts, page counts and the number of files in `Supplementary_Replication.zip` belong to the journal documents and to that archive's own manifest; they change as the text is revised and are not restated here. File inventories for this repository are authoritative in `MANIFEST.csv` / `SHA256SUMS.csv`.

## Reproduce the analyses

The `r2_data/` directory already follows the layout expected by the scripts; no manual assembly is needed.

```bash
python code/r2/run_all.py --data r2_data --out r2_out --tables tables/current
```

Requirements: R 4.6.1 with `fixest` 0.14.2 and `data.table` 1.18.4; Python 3.10+ standard library.

The chain reproduces the four analyses listed above against the frozen tables. It does **not** rebuild the whole table set from raw sources: the CSVs in `tables/current/` are frozen outputs, and the author-side pipeline that produced them is not distributed with this repository. Individual scripts, inputs, seeds and tolerances are documented in `code/r2/README.md` and `docs/reproduction.md`.

## Data boundaries

- `r2_data/` contains derived analysis files only. Pew `.sav` files and original database exports are not redistributed.
- The official Pew manifest records file names, byte sizes and SHA-256 hashes only; the 14 official `.sav` files were verified against it, and no Pew microdata are included.
- The raw GDELT bilateral event file and the original Tsinghua expert coding files are not in this tree. The complete Zenodo archive preserves the raw GDELT file and the public Tsinghua score-table PDF; Pew `.sav` microdata are distributed in neither package.
- The CKAN "22-Nation" label for 2005 is a catalogue label for the official split-country release; the distributed files are the official release, not a custom extract.
- Table S24 uses the same-equation opinion-difference standard errors from Table S14b Panel C, independently cross-checked against Table S15b, together with event-level paired-bootstrap intervals for hit rates. Its TOST counts are design diagnostics, not proof of database equivalence.

## Licensing

- Code in `code/` is MIT-licensed (`LICENSE`).
- Author-created derived data, tables and figures are CC BY 4.0 (`LICENSE-DATA.md`).
- Third-party source materials — GDELT, ICEWS, Phoenix, the Tsinghua index, IMF and Pew — remain under their producers' terms. Nothing in this repository relicenses them, and citing this repository does not transfer any rights in them.

## How to cite

Cite the manuscript (title above) and the archived data/code release. Cite version `2.0-r3` with version DOI [`10.5281/zenodo.24979090`](https://doi.org/10.5281/zenodo.24979090); cite the concept DOI [`10.5281/zenodo.24442918`](https://doi.org/10.5281/zenodo.24442918) when referring to the archive across versions. Machine-readable metadata is in `CITATION.cff`.

## Release provenance

- Zenodo version `2.0-r3` was published on 8 December 2026.
- The archived first-round version DOI is `10.5281/zenodo.24442919`; it remains unchanged.
- This GitHub repository mirrors the public data and code layer, not the journal manuscript, SI, response letter or cover letter.
- The exact repository commit for this release is recorded in the GitHub commit history.

No commit hash or publication claim is embedded in a file that the commit itself would change.


---

**📡 free trading signals — daily picks** → https://194-242-56-10.sslip.io/m/gh
