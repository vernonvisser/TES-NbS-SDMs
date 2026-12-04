---
description: Trace a number in the manuscript back to the file and script that produced it, and say whether it is still true
argument-hint: "<the number or claim, e.g. '4030 species' or 'turnover 10-20%'>"
---

Audit this number or claim: **$ARGUMENTS**

The manuscript, the 2024 report and the current analysis disagree in at least
ten places (plan §8). Each disagreement costs credibility if a co-author or
reviewer finds it first. Your job is to establish what the number actually is,
from the files, and whether what is written is right.

## Method

1. **Find where the number is asserted.** Check the draft, the report in
   `Output/..`/Dropbox `Reports/`, and `docs/manuscript-review-and-plan.md` §8,
   which already lists the known discrepancies — the answer may be there.

2. **Find the file that holds the truth.** `docs/DATA.md` maps claims to
   source files. Usually one of:
   - species counts, AUC, Boyce, occurrences → `Output/Table_species_information.csv`,
     `Output/Summary_AUC_Boyce.csv`
   - NbS type membership and overlap → `Output/Species_list/Species_list_scenarios.csv`,
     `Output/Null_models/nbs_overlap_afr.csv`
   - richness / turnover / gain / loss → `Output/Rasters_for_figures/`,
     `Output/Null_models/observed_metrics_*.csv`
   - cleaning attrition → `Output/Summary_occurrences_cleaning.csv`

3. **Compute it, don't estimate it.** Write a short R snippet and run it.
   Report the figure you computed and the file it came from.

4. **Check the vintage.** Three things routinely make a correct-looking number
   wrong here:
   - It came from the **2024 report**, which used 2,960 species, GBIF only,
     MaxEnt, +2 °C only, no Boyce and no MESS. Different analysis entirely.
   - It predates the **binarisation fix** — species 2509–2999 were missing, so
     anything computed before 2026-12-04 is on an incomplete species set. Check
     `Output/Binarisation_log.csv`.
   - It mixes the **two turnover conventions**. `jaccard_*.tif` is similarity;
     `turnover` in the null model is dissimilarity.
   Also check file mtimes within a raster family — they are not internally
   consistent (`docs/DATA.md`).

5. **Watch the known traps.** "4,030 species with >20 occurrences" is wrong:
   4,351 were modelled and 4,030 is the count after the AUC > 0.7 filter. The
   >20-occurrence count is larger. Table 1's columns do not sum to 4,030.

## Output

Report in four lines:

- **Asserted:** what the text says, and where.
- **Actual:** what you computed, and from which file.
- **Verdict:** correct / wrong / can't tell yet, and why.
- **Fix:** the exact replacement wording, if it is wrong.

If the number cannot be established from the files, say so plainly rather than
reporting the closest thing you found.
