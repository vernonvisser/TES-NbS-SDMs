---
description: Run or re-run the pool-size null model, with the pre-flight checks that stop it producing stale results
argument-hint: "[smoke | full]  (default: ask)"
---

Run the pool-size null model (`Code/Null_model_pool_size.R`, plan §5.1).

This is a long job and it has one failure mode that produces plausible-looking
wrong answers, so work through the pre-flight before starting anything.

## Pre-flight — do not skip

1. **Check the binarisation gap.** Read `Output/Binarisation_log.csv` and
   `Output/Null_models/incomplete_species_afr.csv`. Species 2509–2999 were
   never binarised in the original run; `Code/Binarise_missing_species.R`
   closes that gap and is slow (~29 min per species). If it has not finished,
   say so and ask whether to proceed on the incomplete set or wait — do not
   silently run on incomplete data.

2. **Check the cache against it.** The cache is
   `Output/Null_models/presence_matrices_<tag>.rds`. Its filename tag encodes
   region, climate aggregation and thresholds — but **not which species were
   available**. So if binarisation has added species since the cache was built,
   the cache is stale and a re-run will silently reuse it. Compare the cache's
   mtime against `Output/Binarisation_log.csv`. If the cache is older, it must
   be deleted and rebuilt (1–3 h) — tell the user the cost before doing it.

3. **Check the config.** In the `CFG` block at the top of the script, confirm
   `clim_agg = "modal"`. `"single"` scrambles climate-simulation identity (see
   `CLAUDE.md`, trap 3) and must not be used.

4. **Run the unit tests.** From `Code/`:
   ```
   Rscript Null_model_pool_size_tests.R
   ```
   Every line must print `TRUE`. If any does not, stop and report it.

## Running

Working directory is the **repository root** (`CFG$proj_root = "."`).

- `smoke` — set `max_species = 150` in `CFG`, run, confirm the three analyses
  complete and write to `Output/Null_models/smoke_test/`. Minutes, not hours.
- `full` — `max_species = Inf`. Hours. Report the expected duration before
  starting and check the user wants it in the foreground.

```r
source("Code/Null_model_pool_size.R")
```

## Afterwards

Report, briefly:

- Which of the three analyses produced output: A (`nullA_regional_*`),
  B (`nullB_commonN_*`), C (`nullC_poolsize_curve_*`).
- The headline from A: for each NbS type, the standardised effect size and
  whether it is distinguishable from the size-matched null. This is the result
  that determines whether the manuscript's among-type comparison survives —
  §11 of the script sets out the three ways it can come out.
- Any species dropped, from `incomplete_species_afr.csv`.
- Remember that `turnover` here is **dissimilarity**, the opposite convention
  to the `jaccard_*.tif` rasters. Do not compare the two without converting.

Then update `docs/STATUS.md` phase 2 step 4 with what was run and when.
