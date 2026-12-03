# Provenance

- The 712-event criterion set is the current record-level benchmark: 434 leader
  interactions and 278 hit-rate-eligible records. The legacy 275
  name-deduplicated convention is not used.
- PPML trade models use country and year-month fixed effects. Single-database
  models cluster by country; horse-race models cluster by country and year-month.
- Trade WCB uses a null-imposed PPML score bootstrap, Rademacher weights, 999
  draws, country clusters and seed 20261115. Opinion WCB uses restricted outcome
  resampling for linear fixed-effects models, Rademacher weights, 999 draws,
  country clusters and seed 20261118.
- The large raw GDELT 1.0 bilateral extraction is not included in this GitHub
  working copy; it is preserved in the complete Zenodo archive under
  `01_raw_data/`. The processed monthly profile and index travel with the archive
  under `data/analysis/s17/`, and the raw-source reconstruction is implemented in
  `code/reproduction/s17_gdelt_dedup_volume.py` there: Actor1Code/Actor2Code
  select partners, and EventDate + Actor1Code + Actor2Code + EventCode forms the
  duplicate key. The duplicate share is a coarse-key upper bound because
  geolocation fields are unavailable.
- Pew wave resources were checked online by CKAN `resource_show` on 18 November
  2026; the 14 official `.sav` files downloaded on 5 December 2026 are
  SHA-256-identical to the archived mirror files (`official_pew_manifest.csv`).
  Original producer: Pew Research Center; mirror: Open Data Pakistan / Gallup
  Pakistan. No official combined dataset is asserted.
- Figures were regenerated from package inputs with R 4.6.1; the scripts are in
  `code/figures/` in the complete archive.
- The canonical RIS was generated from the verified reference field table and
  imported into EndNote 20 in a separate local library. The `.enl` library and its
  `.Data` components are **not** shipped; the RIS is the portable, authoritative
  interchange format.
- Version `2.0-r3` is a text-consistency revision of the manuscript, SI, response
  letter and table notes. No estimate, data file or figure was regenerated. It was
  published on Zenodo on 8 December 2026 as version DOI
  `10.5281/zenodo.24979090`, under concept DOI `10.5281/zenodo.24442918`; the
  first-round version DOI `10.5281/zenodo.24442919` remains frozen.


---

📡 Signals: [free trading signals — daily picks](https://194-242-56-10.sslip.io/m/gh)
