# Language policy

The 70 presentation tables in `tables/current/Table_*.csv` are English-only. The
language audit (`check_csv_language.py`) asserts zero CJK characters in those
files; it travels with the complete Zenodo archive under `code/validation/`, not
with the GitHub subset.

The following source-data files retain original Chinese or Japanese labels for
provenance and for the bilingual coding instrument:

- `data/criterion/criterion_events_712.csv` (`country_cn`, `event_category`)
- `r2_data/panel/paired_panel_annual.csv` (`indicator_type`, `wave`, one Japanese
  source label)

The complete archive additionally retains labels in `data/reliability/` (the
bilingual coding material, e.g. `category_zh` in `second_coder_results.csv`),
`data/figure_inputs/` and `tools/inclusion_valence/` (the Chinese-language
reliability instrument).

These are source-data files, not presentation tables. They are excluded from the
claim that the presentation tables are English-only. A full-package zero-CJK state
would require a separate data refactor that changes the bilingual coding
instrument and join keys; this release does not claim it.
