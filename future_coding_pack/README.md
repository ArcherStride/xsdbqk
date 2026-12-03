# Future independent inclusion/valence coding pack

This directory supports a future independent reliability audit. It contains no completed new coding and no new reliability result. The original second-coder exercise covered event category. A separate blind inclusion/valence exercise is now also reported: inclusion 99/100 (kappa 0, PABAK 0.98) and valence 81/100 (kappa 0.7165, PABAK 0.7467). This directory is only for future independent coding and contains no additional completed result.

## Blind workflow

1. Give each coder only `Coding_Form_Blank.csv`, `Category_Codebook.csv`, and `Coding_Instructions.md`.
2. Do not give coders `coordinator_only/Coding_Key_DO_NOT_GIVE_TO_CODERS.csv`, the repository taxonomy tables, or the manuscript labels.
3. Two coders complete independent copies of the form. They may consult the cited primary source but not each other's decisions.
4. Return both forms to the coordinator before disagreement discussion.
5. Compare each form with the key using `reliability_analysis_template.R`; report agreement and Cohen's kappa separately for inclusion, valence, and category.
6. Resolve disagreements only after the reliability statistics have been computed. Preserve original forms and adjudication.

## Important design limitation

The supplied 712 events are the existing benchmark. Independent coding of this list can detect false-positive inclusion, valence disagreement, and category disagreement. It cannot estimate false-negative inclusion because the candidate pool from which excluded events would be drawn is not supplied. A full inclusion audit must first construct a documented source-level candidate pool and then sample from included and excluded candidates.

## Variables

- `inclusion_major_bilateral`: 1 if the item meets all stated inclusion conditions and qualifies as a major bilateral event; 0 otherwise.
- `inclusion_reason_if_excluded`: mandatory when inclusion = 0.
- `valence_positive_negative_neutral_mixed`: one of positive, negative, neutral, mixed.
- `category_en`: one of the 17 categories in the codebook.
- `coding_confidence_1_3`: 1 low, 2 medium, 3 high.
- `coder_id`, `coded_at`, `notes`: audit metadata.

No file here should be described as completed coding or as evidence of inclusion/valence reliability.
