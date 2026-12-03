# Limitations and unresolved items

Scope: version `2.0-r3` of the data/code layer. This version was published on
Zenodo on 8 December 2026 as version DOI `10.5281/zenodo.24979090`, under concept
DOI `10.5281/zenodo.24442918`.

1. Inclusion and valence were additionally coded for the 100-event sample by one blind second coder: inclusion agreement 99/100 (all 100 reference labels were include and the second coder agreed on 99, so kappa is 0 and uninformative under the degenerate reference margin; PABAK 0.98) and valence agreement 81/100 (kappa 0.7165; PABAK 0.7467, k=4). Original benchmark labels were retained. The design is a single second-coder comparison on a sample drawn from the benchmark, so it cannot estimate false-negative inclusion against an external candidate pool.
2. The audience-specific interpretation is not directly measured. Independent exposure and a coverage-by-magnitude design remain future work.
3. Pew percentages use the official survey weights for all 13 waves and all 170 country-years. The 14 official SAV files are SHA-256-identical to the mirror files used in the analysis; the 2019 topline is compared with Pew's published weighted topline. The weighted horse-race result remains precision-dependent, with GDELT marginal (`p=0.066`) and Phoenix the only significant coefficient (`p=0.001`).
4. Trade inference uses few country clusters. The three-database GDELT import horse-race is marginal under the country-clustered wild-cluster check (`p=0.041`) and implementation-sensitive. Opinion inference is especially limited for Tsinghua (10 clusters), where the single-database WCB `p=0.070` is not significant at 5%.
5. The S15b four-database total-trade joint test does not reject equality (`p=0.1777`); one nominal GDELT–Phoenix pairwise contrast has `p=0.0329` and is not multiplicity-adjusted.
6. GDELT deduplication reduces the total-trade coefficient and precision (V2 `p=0.0636`). Direction remains positive, but the estimates are not invariant.
7. Trade-horse-race VIFs are 1.02–1.15 under the preserved preprocessing route and reach 1.16 under an alternative monthly-CSV shock reconstruction. Low VIFs do not rule out every form of suppression.
8. This GitHub working copy does not include the large raw GDELT file; the complete Zenodo archive includes it and the raw-source reconstruction script. Original Tsinghua expert coding files are not included, while the complete archive includes the public score-table PDF, two-channel extraction materials and the constructed monthly series. Pew raw wave files are not included in either package; current reproduction starts from derived analysis inputs, with the 13-wave official-microdata weighted estimates in Table S6-9b and the 2019 official topline comparison.
9. No independent statistician review was commissioned or is claimed. The repository supplies implementations, seeds and diagnostics.
10. The revision is archived on Zenodo as version DOI `10.5281/zenodo.24979090` under concept DOI `10.5281/zenodo.24442918`; the first-round version DOI `10.5281/zenodo.24442919` remains frozen. The submission-system section, generative-AI fields and final upload order remain author actions and are not asserted by this repository.
11. Generative-AI assistance must be verified and approved by the authors before submission; the disclosure records the activities supported, not an independent scientific review.


---

📡 Signals: [free trading signals — daily picks](https://194-242-56-10.sslip.io/m/gh)
