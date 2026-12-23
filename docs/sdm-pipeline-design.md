# SDM pipeline v2: design

Status: draft, 2026-12-04; updated 2026-12-20. All design questions decided
(section 8). Built: occurrence and status stages, timing run and pilot
(section 7, steps 1-2); the full run (step 3) is next. The full list of v1 bugs is in
[`v1-bug-register.md`](v1-bug-register.md).

## 1. Why rebuild

The existing ~4,000 models cannot be defended as they stand. The two errors
with the largest effect on the paper's numbers, both found in the bug review
(`v1-bug-register.md` A1, A2):

- **Change at +2, +3 and +4 °C compares different climate models.** Binary
  files are numbered by position per warming level, and the simulation sets
  differ between levels, so the baseline of one simulation is compared with the
  future of another. Turnover and loss jump artificially between +1.5 and +2 °C.
- **243 analysed species are absent everywhere** because their MESS is negative
  in every cell, including 17 % of the alien pools and several key alien
  *Acacia* species.

Other reasons:

- **Regularisation bug.** The final model is fitted with `regmult = reg_param_best`,
  an index (1–5), not the selected value (0.5, 1, 2, 3, 4). Cross-validation chose
  0.5 or 1 for 67% of species × scenarios, so two-thirds of models had their
  regularisation doubled, and 11% were fitted at 5, a value never tested.
- **Threshold/map mismatch.** Binarisation thresholds come from the CV models at the
  selected value, but are applied to maps from the fitted (different) value.
- **Selection noise.** The chosen multiplier differs between climate stacks for 92%
  of species, adding between-scenario variation unrelated to climate.
- **Broken climate inputs.** The seven HadGEM2-ES stacks have scrambled monthly
  precipitation, so bio13–bio19 are wrong in 7 of 43 simulations (Q7).
- **Missing +2 °C projections.** The +2 °C projection is guarded by
  `length(env_files_b) > 3`, the same test as +3 °C (it should be `> 2`). The
  16 simulations that reach +2 °C but not +3 °C were never projected at +2 °C,
  so v1 has 26 of the 42 available +2 °C simulations.
- **Clamping inconsistency.** Baseline projections are clamped, future ones are
  not, and MESS is only computed against the baseline (Q4).
- **Incomplete, inconsistent outputs.** 487 species were never binarised (a loop
  stopped and was not resumed); 5 have damaged files; figure rasters come from
  several runs; MESS masking names files by loop index, scrambling simulation
  identity.

The old models are kept unchanged in `Output/Maxent_models/` as the comparison
for a "results are robust to the corrected pipeline" sensitivity analysis.

## 2. Platform

- Runs locally on the laptop (16 cores, 31 GB RAM) with
  [`targets`](https://docs.ropensci.org/targets/) and `crew` for parallel
  workers. The CHPC is not available.
- **The targets store and all intermediate files live on local disk, not
  Dropbox** (proposed: `C:/sdm_v2/`). Dropbox syncing thousands of
  changing files is what produced the conflicted copies. Only final products
  are copied to Dropbox (`Output/v2/`).
- Inputs are read from the existing Dropbox data (occurrences, predictor stacks,
  `rastNA.tif`, `rast_back.tif`) and tracked as file targets, so a changed input
  invalidates exactly what depends on it.
- 12 `crew` workers by default, leaving cores free. Keep the laptop plugged in
  and stop it sleeping; an interrupted run resumes with `tar_make()`.

## 3. Modelling decisions

Decided (fixes):

| Item | Decision |
|---|---|
| Final-model multiplier | the selected **value**: `reg_params[best]` |
| Tuning | once per species, **pooled over all baseline stacks** (Q1). Selection is sequential (Q13): keep the multipliers whose mean OR10 on the spatial test folds is within one SE of the lowest; among those, take the highest multiplier whose mean test AUC is within one SE of the best. AICc selection is a pilot-only sensitivity check |
| Minimum presences | **25** (after de-duplication to one per cell). v1 used 20 (Q2) |
| Occurrences | **fresh GBIF and BIEN download**, cleaned by the corrected cleaning targets (Q5, Q8) |
| Background | target-group background without replacement: every cell in the buffer with ≥ 1 target-group record, once (Q10) |
| Truncation diagnostic | per alien species, share of its global climatic range covered by its study-area records (Q11) |
| Packages | pinned with `renv` (Q6) |
| Study region | **mainland only**; Madagascar is out of the paper (Q12) |
| Agroforestry pool | PROTA membership (names correctly mapped to GBIF, register A9), **all growth forms**: herbaceous crops are agroforestry components. Growth form is recorded per species for reporting, not used as a filter |
| Climate simulations | HadGEM2-ES dropped (Q7) and the 15 members the data providers rate "bad" dropped (Q16): **21 / 21 / 21 / 11 / 10** at +1 / 1.5 / 2 / 3 / 4 °C |
| +2 °C projections | every retained simulation that reaches +2 °C (21; 35 before Q16), not 26 |
| Clamping | clamp = TRUE for every projection (Q4) |
| MESS | computed per stack × warming level within the projection domain; MESS < 0 is a separate "novel" state, never counted as loss (Q4); Accessibility never included (register A2) |
| Projection domain | the species' accessible area: land cells within the 500 km calibration buffer, at every warming level; NA outside (Q4, revised 2026-12-08) |
| Pairing across levels | by simulation number, carried in layer names, never by position (register A1) |
| Land mask | every projection masked by the v2 template (register A14): cells with **≥ 25 % land** and every predictor defined (Q15) |
| Soil and Accessibility layers | **rebuilt from the 1 km sources by area-weighted mean** onto the 0.25° grid; v1's bilinear resampling left 79 mostly-land coastal cells NA (Q15) |
| Buffer | geodesic 500 km (`sf_use_s2(TRUE)`, distance in metres), not 4.48° planar (C2) |
| Fold check | 50 km spatial blocks, trying 5, then 4, then 3 folds; every fold must hold ≥ 5 presences, for every species, not only those with > 25 presences (B3, Q14). The fold count used is recorded per species; a species that fails all three is reported, never cross-validated on random folds |
| Per-species state | each species runs in its own target, so nothing carries over between species (B7) |
| Quality checks | per species: layer counts per level, share of cells with MESS ≥ 0 at baseline (fail if 0), non-empty binary maps; failures listed in one table |
| Multiplier grid | **`c(0.5, 1, 2, 4, 8)` for the full run** (coarsened 2026-12-17, Q13); the pilot used `c(0.5, 1, 1.5, 2, 3, 4, 6, 8)`. The timing run used `c(0.25, 0.5, 1, 2, 3, 4)` and AUC selection picked 0.25 for every species. Kept after the pilot: 57 % pick 8 because the CV surface is flat, and the AICc comparison shows the choice does not change pooled results (Q13) |
| Threshold | max sensitivity + specificity, from CV at the selected multiplier, applied to final models fitted with that same multiplier |
| Variable importance | baseline stack only, 10 permutations |

Kept from v1 (unchanged unless revisited):

- Maxnet, features LQP, `addsamplestobackground = TRUE`.
- Collinearity filter: `covsel`, |r| < 0.7, Accessibility always kept and set to
  0 for projection.
- Spatial CV: `blockCV`, 50 km blocks, 5 folds, falling back to 4 and now
  also to 3, with at least 5 presences per fold (Q14); species that can't be
  split are not modelled (as now).
- MESS from the variables in the model, MESS < 0 masked to NA (now computed
  per projection; see Q4).

## 4. Pipeline

*Updated 2026-12-23 to match `pipeline/_targets.R`.*

The names below are the target names. Occurrences are cleaned in batches of
species; the models run as one dynamic branch per species.

```
OCCURRENCES (Q5, Q8; R/occurrences.R)
  cand_names → occ_species             candidate species and their GBIF keys
        ├─ gbif_extent                 GBIF download, study extent
        ├─ gbif_global                 GBIF download, global (planting candidates)
        └─ bien_raw, bien_names        BIEN download and name matching
        │     frozen after the first run (cue = "never"); a new GBIF request
        │     also needs SDM_GBIF_SUBMIT=yes
  occ_clean (one branch per batch)     → occurrences/<sp>.csv
        ├─ occ_summary                 → occurrence_summary.csv, name_matching.csv
        └─ rast_back_v2                → rast_back.tif, target-group counts (Q10)

NATIVE STATUS AND POOLS (Q9, Q12; R/status.R)
  status_files                         → status/species_status.csv and others

MODELS (R/inputs.R, R/sdm.R)
  cfg, scenario_file → stacks          climate stacks kept (Q7, Q16); layer
        │                              counts checked here
  species ── in ≥ 1 mainland pool (Q12) with an occurrence file;
        │    the full set needs SDM_FULL_RUN=yes
        │  (one branch per species from here)
        ├─ prep         presences, background, covsel variables, CV folds
        ├─ tune         CV over the grid → multiplier, thresholds per simulation
        ├─ proj         21 final models, one per baseline stack; projections
        │               and MESS at every level → cont_*.tif, mess_*.tif
        ├─ bin          threshold and MESS → state_*.tif, bin_*.tif; range change
        └─ summary_row  AUC, Boyce, OR10, presences, background, multiplier,
        │               failed fits, novelty and range change per level
  model_summary                        → model_summary.csv, all species
```

A species that can't be modelled, for example with fewer than 25 presences
(Q2), is skipped at `prep`, passes through the later steps, and appears in
`model_summary.csv` with its status. An error in one species does not stop the
others (`error = "continue"`).

**What re-runs after a change.** Fitting, projection and MESS are one target
(`proj`), so changing any of them repeats all three. Thresholds are calculated
in `tune`, so a new threshold rule re-runs `tune` and everything after it. The
novel-climate rule (MESS < 0) is applied in `bin`, so changing it for the maps
re-runs only `bin` and `summary_row`; the share of novel climate in the summary
is calculated in `proj`. Any change to `pipeline_config()` that alters `cfg`
re-runs every species, so do not edit it while a run is in progress.

**Not built yet: post-processing.** Presence matrices, change measures
(richness, loss, gain, Jaccard *dissimilarity*), the null models (A, B, C, plus
quality-filter sensitivity runs), figures and tables are still to be written
for v2 (section 6; section 7, step 4).

## 5. Output layout

*Updated 2026-12-23 to match what the pipeline writes.*

One multi-layer GeoTIFF per species, warming level and product, on local disk
(`cfg$out_dir`):

```
C:/sdm_v2/
  species/<sp>/
    cont_<level>.tif     continuous suitability (cloglog, clamped)
    mess_<level>.tif     MESS; < 0 = novel climate (excludes Accessibility)
    state_<level>.tif    0 = unsuitable, 1 = suitable, 2 = novel (MESS < 0)
    bin_<level>.tif      0 / 1 as in state; novel cells are NA
  _targets/              targets store (see below)
  model_summary.csv      one row per species, written when the run ends
```

`<level>` is 1.0 (the baseline), 1.5, 2.0, 3.0 or 4.0, so each species has 20
files. Cells outside the species' accessible area are NA in every product (Q4).

**Layers** are named by simulation number (`sim_01` … `sim_43`), keeping the
original numbering of `Output/Predictors/env_stack<n>`. The numbers of dropped
simulations (HadGEM2-ES, Q7; members rated unsuitable, Q16) are simply absent.
Match layers across levels by name, never by position. There are
21 / 21 / 21 / 11 / 10 layers at the five levels. `stack_table()` checks these
counts against `cfg$expected_sims` before any species is modelled and stops the
run if they differ. A simulation whose model fit failed keeps its layer, filled
with NA, and is counted in `failed_fits` in the summary.

This replaces ~310 single-layer files per species, cuts I/O, and makes
simulation identity explicit, which removes the loop-index naming bug by
construction.

**In the targets store, not in the species folders:** presences, background
and folds (`prep`), the tuning results, chosen multiplier and thresholds
(`tune`), and the per-species statistics (`summary_row`). Read them with
`targets::tar_read()`. The fitted maxnet models are not saved; they can be
refitted from `prep` and `tune`.

**Cautions:**

- The rasters are written as a side effect, not tracked as file targets.
  `targets` will not notice if one is deleted or changed by hand.
- `species/` can hold folders from earlier runs. Take the species list from
  `model_summary.csv` (`status == "ok"`), not from the folder names. Known
  leftovers from the pilot: *Dorotheanthus bellidiformis* and
  *Galenia africana*, which are not in the current pool.
- Until the full run ends, `model_summary.csv` is the one from an earlier run.
- **To do after the full run:** copy the final products to Dropbox
  (`Output/v2/`, section 2). The pipeline has no step for this, and until it is
  done the local disk holds the only copy.

## 6. Post-processing changes carried over

- Presence/validity: modal across simulations, presence threshold 0.5, validity as
  a **proportion** (≥ 50%) of the simulations available at each level.
- Turnover is Jaccard **dissimilarity** everywhere, named as such.
- The null model reads the new presence matrices; the model-quality filter
  (`min_boyce`, `min_back`) becomes a target parameter.

## 7. Build order

1. **SDM function and timing.** Write the per-species functions and time 10
   species chosen for size (smallest and largest buffers, most presences).
   This gives minutes per species and decides whether the laptop is enough
   (rough guess: 1–5 min per species per core, so ~0.5–2 days on 12 workers).
2. **Pilot.** ~150 species, stratified by chosen multiplier, number of presences
   and Boyce, through the whole pipeline. Compare with v1 (range change, turnover,
   NbS summaries). This is the manuscript's sensitivity analysis.

   **Tuning-subset check.** The pilot also decides whether the full run can
   select the multiplier on a subset of baseline stacks instead of all 36
   (Q1). Tuning is about 93 % of compute, and pooled tuning asks the same
   question 36 times on the same presences, background and folds. Only the
   climate values differ, and they are 36 downscalings of the same baseline
   period. Not decided; the pilot provides the evidence.
   - **Subset.** 12 baseline stacks, fixed in `pipeline_config()` before the
     pilot runs, chosen to cover every GCM and every RCM among the 36 stacks.
     Never chosen per species or after seeing results.
   - **Comparison.** Pilot species are tuned on all 36 stacks as specified.
     The selection rule (Q13) is then re-applied to the CV table restricted to
     the 12 subset stacks. This needs no extra fits. Report: the share of
     species whose selected multiplier agrees; for those that disagree, the
     difference in pooled CV OR10, AUC and Boyce, and in baseline range size
     and range change at +2 and +4 °C.
   - **Adopt if** the multiplier agrees for ≥ 95 % of pilot species and the
     disagreements make no material difference to range change. Otherwise,
     keep all 36 stacks.
   - **If adopted.** Only selection uses the subset. The other 24 stacks
     still get CV at the selected multiplier, because each stack's threshold
     comes from its CV folds (Threshold, §3). Every stack still gets a final
     model and projections. On the Q13 grid that is 12 × 8 × 5 + 24 × 5 = 600
     CV fits per species instead of 1,440 (about 2.4× less tuning). The
     methods text is one sentence plus the agreement statistic.
   - **Result (pilot, 2026-12-08): not adopted.** The subset picked the same
     multiplier as all 36 stacks for 128 of 150 species (85 %), short of the
     95 % bar, so the full run tunes on all 36. The disagreements make almost
     no difference: re-projecting the 22 species at the subset's multiplier
     changes the pilot's mean lost and novel shares by ≤ 0.3 percentage points
     at +2/+3/+4 °C (median per-species difference about 1 point). The
     shortfall reflects a flat CV surface (Q13), not a poor subset, but the
     rule was fixed before the pilot and is kept.

   **Switch to v2 occurrences (2026-12-15).** The pilot above ran on v1's
   cleaned occurrence files and target-group raster as stand-ins. The SDM
   targets now read the v2 occurrence stage (Q5): `cfg$occ_dir` and
   `cfg$rast_back` point to `C:/sdm_v2/`, and re-cleaning re-runs the models.
   - **Names.** Pool flags still come from the v1 species list (until Q9 and
     A9), mapped to GBIF accepted names, so synonyms are modelled once.
   - **Pilot list frozen** in `pipeline/pilot_species.csv` (the 150 species
     selected on 2026-12-07). Re-drawing it would have kept only 39 species,
     because the stratified draw shifts with any change in the eligible set.
     All 150 have a v2 file with ≥ 25 cells; two are renamed
     (*Dorotheanthus bellidiformis* → *Cleretum bellidiforme*, *Galenia
     africana* → *Aizoon africanum*).
   - **Wild records only** (`cfg$fit_cultivated = FALSE`): cultivated-flagged
     records are left out of fitting (main analysis; planting models are a Q8 sensitivity test).
     Only 977 cleaned records are flagged, so the effect is negligible.
   - The pilot summary on v1 occurrences is kept as
     `C:/sdm_v2/model_summary_pilot_v1occ.csv`. Re-running the pilot on v2
     data gives the data effect on the same 150 species.

   **Result (pilot on v2 occurrences, 2026-12-17).** Same 150 species, same
   pipeline, run on the revised cleaning (Q8) and rebuilt predictors (Q15).
   All 150 fitted and passed the checks. Summary kept as
   `C:/sdm_v2/model_summary_pilot_v2occ.csv`.

   | Median per species | v1 occurrences | v2 occurrences |
   |---|---|---|
   | Presence cells | 56.5 | 108 |
   | Background points | 3,003 | 4,199 |
   | Accessible-area cells | 4,395 | 5,653 |
   | CV AUC | 0.844 | 0.882 |
   | CV Boyce | 0.745 | 0.848 |
   | CV OR10 | 0.139 | 0.129 |
   | Lost share at +2 °C | 0.112 | 0.139 |
   | Gained share at +2 °C | 0.036 | 0.045 |

   - **Fewer weak models:** Boyce < 0.5 for 3 species (17 before), AUC < 0.7
     for 3 (11 before). Part of this is that CV scores rise with more data.
   - **The selected multiplier moved for 89 of 148 species** (the two renamed
     species not compared; r = 0.33 between runs). The CV surface is flat
     (Q13), so small data changes shift the optimum.
   - **Range change shifts.** Per-species correlation between runs: lost share
     at +2 °C r = 0.74, gained r = 0.56. Data changes alone move results this
     much, which is why the v1 comparison must separate data growth from
     pipeline effects (Q5 consequences).
   - **Compute: 384 core-hours** (43.5 h wall on 10 workers); tuning is 97 %.
     Median 1.6 h per species, maximum 18 h. Time per species fits
     presences^0.8 × background^1.0 (log-log, R² = 0.99).
3. **Full run.** All species in at least one mainland pool (Q12). 8,760
   species reach 25 cells after the revised cleaning and the both-coordinates
   rounding rule (8,588 under the either rule, 8,086 under v1 cleaning); those
   that are neither mainland natives nor planting candidates drop out,
   leaving **7,174** (Q9).
   **Compute estimate (2026-12-17): about 9,800 core-hours (≈ 34 days on 12
   workers)** for all 8,588, from the pilot timing model above (median 51
   cells, so about 0.5 h per species; background count predicted from
   presences, so rough). That is about twice the Q5 estimate. Recompute once
   the pool is known (Q9); the tuning-subset rule above was the main lever
   and was not adopted. The coarser multiplier grid (Q13, 2026-12-17) cuts
   this by roughly 3,000 core-hours. Scaled to the 7,174 pool species, the
   estimate is about 5,700 core-hours (≈ 20 days on 12 workers), still rough.
   *Pre-launch check (2026-12-20).* `pool_species()` lists 7,616 species: the
   7,174 plus 442 planting candidates whose occurrence file is written whatever
   their cell count; `sdm_prep()` skips those as `too_few_presences` at no
   cost. Only the model targets are outdated (the Q13 grid change), not the
   occurrence or status stages. A smoke test outside the store on full-run
   settings (`aicc_check = FALSE`, 0.5/1/2/4/8 grid) ran three species end
   to end with no failed fits: *Morella spathulata* (30 presences, 5.5 min),
   *Reseda lutea* (51, 11 min), *Moringa oleifera* (110 presences, 7,773
   background, 66 min). Outputs average about 5 MB per species (pilot), so
   ~36 GB for the full run on C: (476 GB free). To launch: set
   `species_set = "all"` and `aicc_check = FALSE` in `pipeline_config()`, and
   `SDM_FULL_RUN=yes`.
   *First launch stopped (2026-12-21).* The run launched 2026-12-20 13:33 was
   stopped after 21 h and 370 of 7,616 species, when the data providers'
   model ratings arrived (Q16). Its 348 species folders were deleted; its log
   is kept as `C:/sdm_v2/full_run_aborted_2026-12-21.log`. With 21 instead of
   36 baseline stacks, tuning and fitting shrink by about 40 %: roughly
   3,300 core-hours (≈ 12 days on 10 workers), still rough.
4. **Post-processing and figures** from the new outputs only.

## 8. Questions and decisions

### Q1. Which stack(s) to tune on — decided: pooled

One multiplier per species, chosen from the CV results pooled over all
baseline stacks × folds, then used for every stack's final model and
threshold. This removes the stack-to-stack selection noise. The selection
criterion was originally mean CV AUC; it is now the sequential OR10 → AUC rule
in Q13. With the 6-value grid this was 36 stacks × 6 multipliers × 5 folds =
1,080 CV fits per species (against 1,075 in v1); the 8-value grid in Q13 makes
it 1,440.

### Q2. Minimum presences — decided: 25

All modelled species already have ≥ 20 presences (the v1 cut-off). Raising it to
25 drops 770 of 4,030 species (19%). Those species have Boyce < 0.5 in 53% of
cases against 16% for the rest, so this removes the weakest models. Effect on
the NbS pools:

| Pool | Species | < 25 presences | Kept |
|---|---|---|---|
| Afforestation (alien) | 34 | 6 | 28 |
| Afforestation (native) | 48 | 6 | 42 |
| Agroforestry (alien) | 13 | 0 | 13 |
| Agroforestry (native) | 138 | 6 | 132 |
| Restoration (native) | 3,254 | 567 | 2,687 |

The small alien pools lose few species, so the comparison between pools
survives. Report the cut-off and the numbers dropped in the methods.

**Option for later (not decided, 2026-12-21): ensembles of small models for
10–24 cells.** After the v2 re-clean, 4,827 mainland pool species have 10–24
cells and are not modelled (`pipeline/coverage_gaps.R`). They are mostly
range-restricted: 64 % of unmodelled species are recorded in a single WGSRPD
unit, against 20 % of modelled ones. They are concentrated in the Cape, where
only 39 % of the 13,489 restoration species recorded in Cape Provinces are
modelled. Ensembles of small models (ESM; Lomba et al. 2010, *Biol. Conserv.*;
Breiner et al. 2015, *Methods Ecol. Evol.*) fit many two-variable models and
average them weighted by their evaluation score. That avoids overfitting with
few points, and the method is reasonably supported down to about 10
occurrences. If adopted:

- Keep it as a **separate tier**: a different model class, not merged into the
  ≥ 25 set. Report the main results with and without it.
- It revisits this decision (Q2), so it needs the user's go-ahead and a
  revised entry here, covering the variable pairs, the weighting metric,
  evaluation with few points, thresholds and MESS.
- Consider it only **after the ≥ 25-cell full run is done**. It concerns
  different species and is cheap to fit, so it does not affect that run.
- Raw occurrences alone were considered and rejected for the change analyses:
  they carry no future projection.

### Q3. Do the 43 baseline stacks differ — checked: yes, but they are not 43 independent climates

- The 43 stacks are 24 GCM–RCM pairs, 21 run under RCP4.5 and 22 under RCP8.5.
  The baseline is each run's +1 °C warming-level window, so the same model
  under the two RCPs gives two baselines from nearly the same period.
- No two stacks are identical. Soils and Accessibility are identical in all 43;
  only the 26 climate layers differ.
- A model's RCP4.5 and RCP8.5 baselines are nearly the same: mean per-layer
  correlation 0.996, mean absolute difference 0.05 spatial SDs. Different
  GCM–RCM pairs differ about three times as much (r 0.986, 0.14 SDs; up to
  0.55 SDs).
- So there are roughly 24 distinct baselines. Fitting one model per stack is
  justified. Summaries across simulations should not treat the 43 as
  independent; consider weighting each GCM–RCM pair equally.

### Q4. Clamping for future projections — decided: clamp everywhere, MESS per projection, accessible-area domain (revised 2026-12-08)

v1 clamps the baseline projection but not the future ones. Two problems:

1. **Inconsistency creates spurious change.** Wherever a predictor falls outside
   its training range, baseline and future are predicted differently even if
   the climate there did not change. Part of the projected "change" is then an
   artefact of the clamping rule.
2. **Novel future climates are never masked.** MESS is computed against the
   baseline stack only and that mask is applied to every warming level. So
   unclamped maxnet extrapolation (quadratic and product features can run away)
   enters the +3 and +4 °C maps without any mask. This is worst exactly where
   the paper's headline results are.

Decided: clamp = TRUE for every projection. MESS is computed for each stack ×
warming level, against that stack's training data (presences and background),
from the same predictors the model uses (excluding Accessibility, which is
fixed at 0). MESS < 0 is masked to NA in that projection only. Each species'
`model_summary.csv` reports the share of its baseline range that is novel at
each level, as a diagnostic. An unclamped comparison, if a reviewer asks for
one, means re-running only the projection target.

**Revised 2026-12-08 after the pilot: accessible-area domain, three states.**
The pilot projected every species over the whole mainland study region. Far
from the 500 km calibration buffer the model meets climates it never saw, so
MESS masked a median 13 % of the predicted baseline range at +1 °C (> 50 % for
18 % of species). At +4 °C a median 48 % of the baseline range was masked, and
because masked cells counted as absent, the median "range retained" of 49 %
was mostly novelty, not loss. Unsuitable climate and climate outside the
model's experience are different claims, and only the first is loss.

Decided:
1. **Domain.** Each species is projected only within its accessible area
   (Barve et al. 2011): land cells within `buffer_m` (500 km) of the nearest
   presence, the same buffer used for calibration, at every warming level. No
   extra dispersal allowance: 500 km already exceeds plausible dispersal by
   2100 for almost all species. Cells outside the domain are NA.
2. **Three states** within the domain, per projection: analog-unsuitable (0),
   analog-suitable (1), novel (2, MESS < 0). Written as `state_<level>.tif`;
   `bin_<level>.tif` keeps 1/0 with novel cells NA.
3. **Range change** is measured against each simulation's baseline
   analog-suitable range (paired by simulation number) and split into
   retained, lost (still analog, now unsuitable) and novel (outcome unknown),
   plus gains. Novel cells are never counted as loss.
4. **Novelty is reported as a result** (share of each species' baseline range,
   and of each NbS pool, facing novel climate at each level), not hidden in
   range loss.
5. Post-processing (turnover, option space, null models) treats novel and
   out-of-domain cells as unknown/absent consistently; to be specified when
   those targets are written.

### Q5. Occurrence data — decided (revised): fresh download

Originally "keep the current cleaned set"; revised after the bug review found
errors in the cleaning and the species list (register A9–A13). The pipeline
downloads afresh and runs the corrected cleaning:

- **GBIF: two downloads** (revised 2026-12-08). (1) Every candidate species,
  **within the study extent** (the `rastNA` bounding box). (2) **Global**, for
  planting candidates only (names in PROTA or the BGCI timber-tree list), which
  Q11 needs. v1's single global download was 112 million records (12.6 GB
  zipped); global records of the other species are never used. Both use
  `SIMPLE_PARQUET`, `occurrenceStatus = PRESENT`, the v1 basis-of-record list
  (no `LIVING_SPECIMEN`), no geospatial issues, and year ≥ 1950 or undated.
  Names are matched to GBIF backbone keys **within kingdom Plantae**, exact
  matches only, accepted or synonym; the model unit is the accepted species
  key, so synonyms merge (A11, A13). Fuzzy, higher-rank and doubtful matches
  go to `name_matching.csv` for review. Download DOIs are stored for the
  citation. Credentials: `GBIF_USER`, `GBIF_PWD`, `GBIF_EMAIL` in `.Renviron`,
  set by you; the pipeline never stores them. Submission also needs
  `SDM_GBIF_SUBMIT=yes`, so a plain `tar_make()` cannot start a download.
- **BIEN**: as v1 (by country, Madagascar included for fitting, Q12) but with `cultivated = TRUE`
  and `natives.only = FALSE`, so cultivated and introduced records come back, flagged by `is_cultivated_observation` (Q8). Records BIEN took from GBIF are dropped.
- **Name reconciliation** before merging GBIF and BIEN, so one species is one
  model (A11); **deduplication** keeps one record per coordinate, preferring
  GBIF (A12).
- The download targets run once and are then frozen (`cue = "never"`), so a
  rebuild never re-downloads by accident. The species set will change somewhat.
- **Cleaning** (`pipeline/R/occurrences.R`), per species, in this order, with
  counts after each step in `occurrence_summary.csv`: valid non-zero
  coordinates; year ≥ 1950 (C7; undated dropped unless `keep_undated`, and
  counted); uncertainty < 28 km (v1) and not both coordinates on a quarter
  degree (v1 dropped either; changed 2026-12-18, see below); in the study extent, sea points next to land moved to the nearest land
  cell and other sea points dropped (C6); one record per coordinate and
  cultivated status, preferring GBIF (A12); CoordinateCleaner capitals,
  centroids, equal, gbif, institutions, urban (v1). GBIF records are flagged
  cultivated from `establishmentMeans = MANAGED` or
  `degreeOfEstablishment` cultivated/captive/released.
- **Written**: `occurrences/<species>.csv` for species with ≥ 25 cells in the
  extent, and for every planting candidate (global records, `in_extent`
  column). The target-group raster (Q10) is rebuilt from all cleaned
  in-extent records of every candidate species.

**Result (download 2026-12-09, cleaning 2026-12-10).** GBIF extent download
3.41 M records (DOI 10.15468/dl.zpshh3), global planting download 20.3 M
(10.15468/dl.qtragw); BIEN 1.27 M, of which 125 k not sourced from GBIF.
28,416 accepted species (422 synonyms merged, 261 names rejected for review).
Cleaning: 23.8 M raw → 10.1 M kept; 2.5 M undated records dropped. **8,086
species have ≥ 25 cells in the extent**, against 4,802 with > 20 in v1.

The gain is new data, not a pipeline artefact (checked 2026-12-15 against
v1's cleaned files and its raw 2023 download):

| v2-qualifying species | n |
|---|---|
| Modelled in v1 | 4,625 |
| Below v1's 20-cell threshold (median 14 cells in v1, 34 in v2) | 3,180 |
| ≥ 20 cells in v1 but not modelled | 189 |
| Not in v1's list or 0 v1 records | 92 |

158 v1-modelled species fall below 25 cells in v2. For a sample of the 3,180,
only 18 % of v2 records were in v1's cleaned files. The new records are
mainly **BODATSA** (SANBI's herbarium database; GBIF publication date June
2026, none of its records in v1's download, 96 % dated before 2023) and
**iNaturalist** growth (about two-thirds of its records for these species
are absent from v1's download, both new observations and older ones that
have appeared since). BIEN adds little: on GBIF records alone 3,157 of the
3,180 still qualify. Unmatched v1 names account for 20 species at most.

Consequences:
- **BODATSA coordinates are quarter-degree-square centroids** (x.125, x.375,
  …; no uncertainty recorded). They pass the rounding filter and fall in
  exactly the right cell of the 0.25° grid, which is aligned on whole
  degrees. Harmless at this resolution; state it in the methods, and it
  rules out a finer grid without dropping them.
- **The restoration pool roughly doubles.** Restoration is every species
  native to the mainland, aliens excluded (Q12; confirmed 2026-12-15), so it
  takes every native among the 8,086. The exact size waits on WCVP status
  (Q9). The planting pools are fixed lists and barely change.
- **Compute roughly doubles** against the ~2,500 core-hours estimated from the
  pilot (§7), to perhaps 2–3 weeks on 12 workers. Recompute once the pool is
  known. *Superseded 2026-12-17:* the pilot on v2 occurrences puts it at about
  9,800 core-hours (§7, step 3).
- **The v1 comparison mixes the corrected pipeline with about three years of
  new data.** To isolate the pipeline effect, compare on the 4,625 species
  both versions model, and report the data growth separately. It is a methods
  point in its own right: BODATSA substantially improves South African
  coverage.

### Q6. Packages — decided: `renv`

`renv.lock` in the repo root, created once the pipeline runs. The current
library is R 4.4.0 with terra 1.8.60, maxnet 0.1.4, blockCV 3.1.4,
covsel 1.0.0. These reproduce the CHPC (R 4.2.0) fits exactly: five species
refitted on 2026-12-04 matched the CHPC AUC, Boyce and thresholds to four
decimal places.

**Done (2026-12-18), lockfile only.** `renv.lock` records the library the
pipeline actually runs on: R 4.4.0 and 179 packages, from the 23 the pipeline
uses (found by `renv::dependencies("pipeline")` plus the `targets` package
lists). It was written with `renv::snapshot(packages = …)` and the project is
**not** activated (no `.Rprofile`, no project library), so nothing was
reinstalled before the full run. To rebuild elsewhere: `renv::restore()` in a
fresh R 4.4.0. covsel comes from GitHub (N-SDM/covsel) and rWCVPdata from
matildabrown.r-universe.dev; both sources are in the lockfile. Re-snapshot if
a package is added.

### Q7. HadGEM2-ES precipitation variables are wrong — decided: drop HadGEM2-ES

All seven stacks driven by MOHC-HadGEM2-ES (stacks 7, 8, 13, 16, 17, 34, 35)
have broken precipitation-seasonality variables at every warming level.
Relative to the other 36 stacks (+1 °C, medians over Africa):

| Variable | HadGEM2-ES ÷ others |
|---|---|
| bio17, precipitation of driest quarter | 12.4× |
| bio19, precipitation of coldest quarter | 9.9× |
| bio18, warmest quarter | 2.3× |
| bio13, wettest month | 2.1× |
| bio16, wettest quarter | 1.9× |
| bio14, driest month | 1.4× |
| bio15, precipitation seasonality | 0.83× |

Temperature variables and annual totals agree with the other stacks.

The cause is in the downloaded data, not our code. CSAG's monthly PRCPTOT
climatology for HadGEM2-ES (`Data/Spatial/Nbs-climate-data/month/`) has no
seasonal cycle: for SMHI-RCA4 × HadGEM2-ES under RCP4.5 the monthly medians run
274, 112, 254, 62, 150, 8, 128, 131, 12, 180, 67, 266 mm, summing to about 1,640 mm,
twice the annual total. The same RCM driven by CanESM2 gives a normal cycle
summing to 666 mm. HadGEM2-ES uses a 360-day calendar; mis-binning days into
months when the climatology was built would produce this. `dismo::biovars()`
then derives bio13–bio19 from the scrambled months.

v1 is affected too: 7 of 43 simulations at baseline (and 4 of 18 at +4 °C) were
fitted and projected with these values.

Decided: drop the seven HadGEM2-ES stacks. The pipeline excludes any stack whose
`global_model` in `Output/Predictors/scenario_names.csv` matches `HadGEM2-ES`,
via a named configuration value rather than hard-coded stack numbers. That
leaves 20 GCM–RCM pairs and 36 / 36 / 35 / 22 / 14 simulations at
+1 / 1.5 / 2 / 3 / 4 °C. The methods should say the model was dropped and why.

Rebuilding the monthly climatology from CSAG's daily data with the 360-day
calendar handled correctly remains possible later. Asking CSAG whether a
corrected file exists costs nothing and is worth doing before the paper is
submitted.

### Q8. Occurrence cleaning and cultivated records — decided

Decided: the corrected cleaning runs on the fresh download (Q5). Cultivated and
plantation records are **kept and flagged** with a `cultivated` column, not
removed. Botanic-garden records (`LIVING_SPECIMEN`) stay excluded, as in v1:
they reflect garden care, not planting conditions.

**Separate models for species in both a restoration pool and a planting pool —
revised 2026-12-19: sensitivity analysis only.** The main analysis uses the
wild model for every species in every pool. Planting models on wild +
cultivated records are fitted for the dual-use species that pass the
minimum-gain rule, and planting-pool results are compared with and without
them (reasons and numbers under "Result" below). Originally decided: yes, in
the main analysis, from BIEN and iNaturalist cultivated records with a
minimum-gain rule. The idea: restoration means where a species persists unaided, so fit on
wild records; afforestation/agroforestry means where it can be grown, so fit on
wild + cultivated records. 154 mainland (and 44 Madagascar, now out of scope:
Q12) species are native
(restoration) and also in an afforestation or agroforestry pool.

The obstacle is data. GBIF almost never flags cultivation: for *Acacia mearnsii*,
*Pinus patula*, *Eucalyptus grandis*, *Vachellia karroo*, *Moringa oleifera* and
*Prunus africana* in the study area, `degreeOfEstablishment` is empty and
`establishmentMeans` says only native/introduced. Most records are iNaturalist
research-grade, which **excludes cultivated plants by definition**; *Eucalyptus
grandis* has only 68 GBIF records in the whole study area. So GBIF cannot supply
a cultivated set, and separate models built from GBIF flags would barely differ.

Cultivated records do exist in two places:
- **BIEN** flags them (`is_cultivated_observation`), and the v1 download excluded
  them by default.
- **iNaturalist "casual" observations** marked captive/cultivated are public but
  are never exported to GBIF; they can be pulled from the iNaturalist API.

Proposal: build the cultivated set from those two sources; fit a separate
planting model only for dual-use species whose cultivated records add a
meaningful number of new cells (e.g. ≥ 10 cells or ≥ 10 % more), and reuse the
wild model otherwise. Decide after the download, when the numbers are known.

**Result (iNaturalist download 2026-12-18; decision 2026-12-19).** The dual-use
species are the 225 modelled species (≥ 25 wild cells) that are mainland
natives (Q9) and in an afforestation or agroforestry pool. GBIF and BIEN flag
only 26 cultivated records for them, so the cultivated set is essentially
iNaturalist. The API (`captive=true`, study-extent bounding box, one request a
second) returned 13,976 observations. 222 species matched an iNaturalist taxon
(9 of them through an iNaturalist synonym, e.g. *Ximenia caffra* → *X. afra*)
and 3 matched none. Obscured observations (169) and those with positional
accuracy ≥ 28 km (51) are dropped. Files: `C:/sdm_v2/inat_cultivated_records.csv`,
`inat_cultivated_summary.csv`, `dual_use_cultivated_gain.csv`.

Gain = cells with a cultivated record and no wild record:

| New cells | Species |
|---|---|
| 0 | 76 |
| ≥ 1 | 149 (median gain 2) |
| ≥ 10 | 38 |
| ≥ 10 cells or ≥ 10 % (the proposed rule) | **40** |
| ≥ 10 cells and ≥ 10 % | 16 |

The largest gains are garden and street trees: *Vachellia xanthophloea* +105
cells on 247 wild (+43 %), *Kigelia africana* +74, *Vachellia sieberiana* +53,
*Phoenix reclinata* +37, *Trichilia dregeana* +35.

Why sensitivity only:
- iNaturalist cultivated records are mostly gardens, parks and street trees:
  watered, sheltered, in urban heat islands. A model on them describes where a
  species can be kept alive with care, not where planting at scale would
  succeed, which is the same reason `LIVING_SPECIMEN` is excluded above.
- The cultivated records are urban, but the target-group background (Q10) is
  built from wild records only, so a planting model could learn urban climate
  rather than plantable climate. A matching background would need cultivated
  records for every species.
- Watered garden trees are less climate-limited, so their records would make
  planting suitability look more tolerant of warming.
- Which species qualify depends on iNaturalist popularity, so a pool would mix
  planting and wild models on non-biological grounds.
- For most of the 40 the gain is 10–30 cells on wild ranges of 100–600 cells.

**Sensitivity test:** planting models for the 40 species, same settings as the
main run; planting-pool results recomputed with them in place of the wild
models. iNaturalist records are cited as such (no GBIF DOI), with licences
checked before any data release. The 40 fits are separate from the full run,
and the occurrence files the full run reads do not include iNaturalist records.

**Cleaning revised after review (2026-12-15).** A step-by-step review of the
first cleaning run (scores and evidence in the session record) led to these
changes, all in `clean_records()`:
- **Order:** coordinates → year → precision → de-duplication →
  CoordinateCleaner → snapping. CoordinateCleaner now sees the original
  coordinates; before, it ran on records already moved to cell centres.
- **No urban test.** It is not a CoordinateCleaner default. It removed 9.5 %
  of study-area records (89 % of everything CoordinateCleaner removed), mostly
  real records around Cape Town, Durban and Pretoria. The tests are capitals,
  centroids, equal, gbif and institutions. Records outside the extent (global
  planting records, Q11) also get the sea test, against Natural Earth 50 m
  land cached in `C:/sdm_v2/predictors/ne_50m_land/`.
- **Failures are reported.** Each test runs on its own; one that errors keeps
  the records, and is recorded as a target warning and in `cc_status` in the summary.
  Before, a failure silently kept every record.
- **Snapping (C6, with Q15).** A record in the extent whose cell is not in
  the template moves to the nearest valid cell among its 8 neighbours,
  measured to the cell edge. A record on land (1 km Accessibility pixel)
  always moves. A record in the sea moves only if within 10 km, else it is
  dropped as a coordinate error. Before, every record in an NA cell moved to
  the *first* valid neighbour in scan order, land records included.
- **Locality keywords are a review flag, not an exclusion.** `cult_keyword`
  marks records whose GBIF locality mentions a garden, cultivation,
  planting, plantation, nursery, arboretum, botanic, campus, orchard or
  street tree. In a 500-species sample most hits were wild herbarium records
  described relative to a place ("near Lowveld Botanic Garden", "edge of
  pine plantation"), so the flag does not feed `cultivated`. It is kept for
  the planting-model work and for review.
- Unchanged: uncertainty < 28 km, year ≥ 1950.

**Rounding filter: both coordinates, not either (decided 2026-12-18).** Of
3.25 M GBIF extent records passing the year and uncertainty filters, the v1
rule (either coordinate on .00/.25/.50/.75) dropped 55,281 (1.7%); requiring
both drops 9,497 (0.3%). The 45,784 with one coordinate on a quarter are 96%
herbarium specimens whose other coordinate mostly has 5–6 decimals: whole-
minute georeferences (00, 15, 30 or 45′ is a quarter degree; about 13% of
minute-precision records), precise to ~2 km, which is fine on the 0.25° grid.
Records rounded to a quarter-degree grid have both coordinates rounded and are
still dropped; BODATSA's x.125 centroids pass under either rule.

*Result of the re-clean (run 3, 2026-12-19; 2.1 h wall, no errors).* Against
run 2 (either rule): 145,198 more records pass the precision step and 76,587
more survive to the end (12.92 M in all). 8,223 species gain cells (median
+1, 18,532 cells in all) and none lose any. 172 species cross the 25-cell
threshold upwards, none downwards, so 8,760 species are eligible (8,588
before); 111 of the 172 enter a pool (110 restoration, 2 agroforestry, 1
afforestation). Run 2's summary is kept as `occurrence_summary_run2.csv`.

**BIEN Namibia (checked 2026-12-18): no refetch.** BIEN returned 101 Namibian
records against 16,483 for Botswana, but the pipeline keeps only records BIEN
did not take from GBIF, and those are in line with the neighbours (Namibia 88,
Botswana 140, Angola 64, Zimbabwe 410). A fuller Namibian return would be
almost all GBIF-sourced and dropped.

On the same 500 species (two random batches) against the first run: 58,195
records kept against 41,256, 14,533 study-area cells against 13,731, and 157
species with ≥ 25 cells against 152. Snapping moved 1,051 land and 152 sea
records and dropped 133.

### Q9. Native/alien status — decided: WCVP, regional main analysis, per-pixel sensitivity

Decided: fix the agroforestry flag (A9) and the failed-lookup default (A10). The
~40 species with no POWO record are being checked by hand.

The regional definition exists for the restoration pools (native to the
mainland or to Madagascar, assuming dispersal across the mainland study
region). Its side effect on the planting pools, counted on the current list
(3,962 species):

| Pool | Labelled alien | Actually native to the other region |
|---|---|---|
| Mainland afforestation | 34 | 9 (Madagascar natives) |
| Mainland agroforestry | 13 | 3 |
| Madagascar afforestation | 65 | **40** (mainland natives) |
| Madagascar agroforestry | 116 | **106** (mainland natives) |

(The table is v1 context; Q12 has since taken Madagascar out of scope.)

So the Madagascar alien planting pools are mostly mainland African natives. On
the mainland side the effect is small, and partly misclassification: of the
"Madagascar natives", *Tamarindus indica*, *Dichrostachys cinerea* and
*Euphorbia tirucalli* are native to mainland Africa too (an A10-type lookup
error).

**Decided:** native status comes from WCVP for both the main analysis and the
sensitivity test; the POWO API lookups are dropped.

**How it works.**

1. *Names.* `wcvp_match_names()` matches each species to a WCVP accepted name
   (exact, then fuzzy; synonyms resolved). Unmatched, multiply-matched and
   fuzzy-only names are written to a review table for manual checking. This
   replaces POWO's unchecked first search hit (A10).
2. *Regional status (main analysis).* Native to the mainland = native (not
   introduced, extinct or doubtful) in any mainland level-3 unit inside the
   study extent. (Madagascar status is no longer needed: Q12.) Same concept as
   v1, but limited to the units actually inside the extent rather than four
   whole TDWG level-2 regions.
3. *Per-pixel status (sensitivity).* Level-3 polygons rasterised to the 0.25°
   grid (coastal pixels take the majority unit); a species × unit native table;
   a fixed unit-adjacency list. A species counts toward restoration in a pixel
   only if the pixel's unit is one of its native units or a neighbour of one
   (neighbour steps: a parameter, 0 or 1; default 1). Applied to the
   null-model presence matrices as one element-wise multiplication.
4. *Fallback.* Accepted names with no WCVP distribution keep the regional
   status from the species list and are listed in the review table.

Packages: `rWCVP` (CRAN) and `rWCVPdata` (authors' R-universe repository,
a few hundred MB), pinned in `renv` and installed with your approval when the
pipeline is built. The WCVP version is recorded for the citation.

Background on the source: the World
Checklist of Vascular Plants (WCVP), the expert-curated dataset behind POWO,
downloadable in bulk with the `rWCVP` / `rWCVPdata` packages. It gives native
and introduced status per TDWG level-3 "botanical country" (South Africa split
into Cape Provinces, KwaZulu-Natal, Free State and Northern Provinces; most other
units are countries; about 30 units in the study area). Advantages: offline and
reproducible (no POWO API, no Cloudflare), proper name matching
(`wcvp_match_names()`), and it fixes A10 at the source. Limitation: level-3
units are coarse, so native at the unit level is not native in every pixel.

The regional definition stays the main analysis, on the assumption that species
can disperse across the mainland study region; the per-pixel version tests
whether restoration results depend on counting species far outside their
native units.

**Result (built 2026-12-17; `pipeline/R/status.R`, target `status_files`).**
WCVP version 16 (4 June 2026), rWCVP 1.3.1, rWCVPdata 0.8.0. Outputs in
`C:/sdm_v2/status/`. It covers all 28,416 occurrence-stage species keys (GBIF
accepted species).

*Name matching.* `wcvp_match_names()` took 2.3 h on this set: each fuzzy query
scans all 1.4 M WCVP names. It also matched across genera (algae and mosses
onto unrelated flowering plants, e.g. *Nitella mucronata* → *Hirtella
mucronata*). The same logic now runs as table lookups (2 min) against WCVP
species-rank names that resolve to an accepted taxon. Steps, in order:

| Step | Species |
|---|---|
| Exact | 27,357 |
| Exact, ignoring the hybrid sign (GBIF writes *Citrus limon* for *Citrus × limon*) | 53 |
| Exact on another name GBIF merged into the species | 22 |
| Manual override, genus spelling variants (`pipeline/status_overrides.csv`, e.g. *Stadmania* → *Stadtmannia*) | 8 |
| Exact after WCVP's respelling of *caffer* epithets (*caffra* → *afra*) | 41 |
| Fuzzy, edit distance ≤ 2, same genus and same first two epithet letters | 146 |
| Unmatched (mostly bryophytes and algae, which WCVP does not cover) or ambiguous | 770 |

- The epithet-prefix rule rejects near-homonyms such as *Salicornia pillansii* → *S. pallasii*.
- Homonyms are resolved to the one candidate recorded in the study area (20 species).
- Every distance-2 fuzzy match left was checked by eye. All are spelling or gender variants of the same name.
- Fuzzy, ambiguous and unmatched names are listed in `status_review.csv`.

*Status source.* WCVP gives the status for 27,653 species (34 of them through
record names and 12 through the concept table, below). The v1 fallback
(step 4) is used for 25, and 738 have no status. A species with no status is in
no pool.

*Pools*, among the 8,760 species with ≥ 25 wild cells after the run-3 re-clean (Q5):

| Pool | Species |
|---|---|
| In at least one pool | 7,174 |
| Restoration (mainland native) | 7,091 |
| Agroforestry | 209 (199 native, 10 alien) |
| Afforestation | 148 (68 native, 79 alien, 1 no status) |

(After the Fiji fix of 2026-12-19, below. On the run-2 occurrences (8,588 eligible): 7,063, 6,981, 207, 147; before the Fiji fix: 7,070, 6,990, and 70 / 76 afforestation natives / aliens.)

- 152 eligible species have no status (147 on run 2). Almost all are bryophytes, so they drop out of the pools correctly.
- Across all candidates, 296 species are flagged for agroforestry and 310 for afforestation.

*Against the v1 flags* (4,244 v1 species that map to a v2 species):
- Native status agrees for 4,173.
- 63 move from alien to native. Most are the A10 lookup failures, e.g. *Securidaca longipedunculata*, *Dichrostachys cinerea*, *Harpephyllum caffrum*, *Croton sylvaticus*, *Grewia bicolor*.
- 8 move from native to alien: *Morus alba*, *Sonchus asper*, *Solanum chrysotrichum* (WCVP records them introduced), *Persicaria lapathifolia* and *Berula erecta* (introduced per WCVP, disputed in floras), *Arthropteris monocarpa* (no WCVP route to an African taxon), and *Terminalia catappa* and *Nephrolepis cordifolia* (native only in Fiji among the units once counted; see the Fiji fix).
- All 159 v1 agroforestry species keep the flag, and 23 more gain it. That gives 182 of the 183 expected under A9; the missing one is *Pouteria adolfi-friedericii*, which matches no candidate name.
- All 90 v1 afforestation species keep the flag, plus 2.

*Not recorded in the study area.* For 912 eligible species, WCVP records the
taxon matched to the GBIF name neither native nor introduced in any study unit.
- 785 occur mainly in Madagascar, outside the Q12 scope.
- 127 have ≥ 25 mainland cells. Most are garden or plantation aliens with no WCVP introduced record (*Vinca major*, *Plumeria rubra*, *Pinus pinaster*). They stay not native and are flagged `wcvp_not_in_study_area` in the review table.
- Some are African natives filed by WCVP under other names. The two layers below handle them.

*Status describes the modelled species concept (decided 2026-12-18).* The model
unit is the GBIF accepted species (Q5), and GBIF merges several names into it.
Status is therefore assessed on the same names, in three layers. Their union
gives the WCVP taxa whose distributions set the species' status and native
units.

1. **The matched name.** The WCVP taxon matched to the GBIF accepted name (as above).
2. **Record names.** Target `record_names_tbl` collects the names under which the species' records inside the study extent are filed: GBIF's matched `scientificname` with authorship, and BIEN's scrubbed name. Each name with ≥ 5 records is matched to WCVP at any rank.
   - Authorship decides between homonyms. For example, "*Xylopia parviflora* (A.Rich.) Benth." resolves to *X. longipetala*, not to the South American *X. parviflora* Spruce.
   - An infraspecific name that WCVP lacks, mostly autonyms, falls back to its species.
   - These taxa count only if the matched name is native, or if at least half (`record_share` = 0.5) of the species' resolved records are filed under names WCVP treats as mainland natives.
   - The majority rule stops a few stray names from flipping an alien. With "any record name" instead, *Solanum nigrum* turned native through 8 of 1,472 records filed as *S. humile*, and *Achyranthes aspera* through one forma.
   - 34 species are native through this layer (`native_via = "record_names"`), e.g.:

     | Species | Share | WCVP taxa |
     |---|---|---|
     | *Xylopia parviflora* | 100% | *X. longipetala*, *X. holtzii* |
     | *Senegalia polyacantha* | 67% | subsp. *campylacantha* |
     | *Pteridium aquilinum* | 74% | *P. capense*, *P. centrali-africanum* |
     | *Gymnosporia acuminata* | 99% | *Maytenus acuminata* |
     | *Microcos heterotricha* | 100% | *Grewia transzambesica* |
     | *Salicornia pillansii* | 100% | *Sarcocornia pillansii* |

     The rest are southern African natives whose GBIF name had no WCVP status, e.g. *Coccinia palmata* (filed as *C. mackenii*), several *Erica* and *Bijlia*.
   - `record_names.csv` lists every name, its count and its WCVP taxon.
3. **Concept table, residual cases.** Used where nearly all records carry a GBIF name that WCVP applies to a non-African taxon, so the records cannot show the African concept. `pipeline/status_concepts.csv` holds 12 species (18 rows: ids checked against names when the target runs).
   - A row needs both of the following. Checked on maps 2026-12-18 for the medium-confidence rows (`C:/sdm_v2/status/maps/`).
     - WCVP's own synonymy (an infraspecific, synonym or illegitimate name) links the GBIF name to the African taxon.
     - The records fall in that taxon's native range.

| GBIF name | WCVP taxa of the African populations | Confidence |
|---|---|---|
| *Phyllanthus reticulatus* | *P. polyspermus* | high |
| *Asplenium theciferum* | *A. concinnum* | high |
| *Polystachya concreta* | *P. mauritiana* | high |
| *Azolla pinnata* | *A. africana* | high |
| *Potamogeton octandrus* | *P. parvifolius* | high |
| *Athyrium scandicinum* | *A. newtonii* | high |
| *Anisopappus chinensis* | *A. africanus*, *A. buchwaldii* | high |
| *Didymochlaena truncatula* | *D. dimidiata*, *D. spinulosa* | high |
| *Hibiscus trionum* | *H. tridactylites* | high |
| *Ptisana fraxinea* | *P. sorbifolia* (two-thirds of records are Malagasy) | medium |
| *Rubus apetalus* | *R. adolfi-friederici*, *R. exsuccus* | medium |
| *Barleria prionitis* | *B. ameliae*, *B. delagoensis*, *B. prionitoides*, *B. tanzaniana* | medium |

Left as WCVP has them:
- *Arthropteris monocarpa* (WCVP: Réunion only);
- *Ophioglossum vulgatum* (47% of records under *O. sarcophyllum*, below the majority);
- *Suaeda fruticosa*, *Ranunculus trichophyllus*, *Persicaria meisneriana*, *Tetraena decumbens* (no link to an African taxon);
- *Ficus microcarpa*, which stays alien: its records carry the Asian author, L.f.

Native status is only ever added by layers 2 and 3, never removed. This is
the A10 lesson: no default to alien.

`record_name_alien_taxon` flags 14 native species in the review table
(*Sorghum bicolor*, *Lablab purpureus*, *Olea europaea* and others). Among the
names of each, at least one taxon is recorded by WCVP only as introduced. That
usually means a cultivated form or a merged alien.

Effect on the planting pools: *Senegalia polyacantha* and *Xylopia parviflora*
(both agroforestry) are native. Agroforestry is 197 native and 10 alien.

Methods sentence: "Native status was assessed for the same taxon concept as
the model: the WCVP taxa of all names under which at least half of a
species' study-area records were filed (matched with authorship), plus, for
12 species whose records all carry a name WCVP applies to a non-African
taxon, the WCVP taxa of the African populations (Supplementary Table Sx)."

*Per-pixel inputs.*
- `tdwg_l3_units.tif`: each cell takes the unit containing its centre; cells whose centre is in the sea take the nearest unit. This replaces the "majority unit" rule above and differs only on the coast.
- `native_units.csv`: species × native unit.
- `unit_adjacency.csv`: units whose cells touch on the 0.25° grid (queen case).

*Fiji fix (2026-12-19).* With planar geometry (s2 off), WGSRPD's Fiji polygon
crosses the antimeridian and became a band round the globe: it took 89 grid
cells along 16.875° S, and because Fiji is not in the excluded region 29 it
counted as a mainland unit. Any species native to Fiji was therefore a
"mainland native": 40 species, all Pacific or Asian (*Terminalia catappa*,
*Casuarina equisetifolia*, *Pongamia pinnata*, *Pandanus tectorius*,
*Cordyline fruticosa*, …), 9 of them eligible. `study_units()` now keeps only
WGSRPD level-1 region 2 (Africa) before assigning cells; the grid holds 22
units (CPV is the Caprivi Strip, not Cape Verde). Restoration fell from 6,990
to 6,981 and afforestation natives from 70 to 68; the dual-use set fell from
227 to 225.

*Selection.* `pool_species()` builds the full-run species list from this table.
The `all` species set also needs `SDM_FULL_RUN=yes`. The timing and pilot
selections still use the v1 flags they were made with (`eligible_species()`).

### Q10. Background sampling — decided: target-group background, no replacement

Every cell in the species' 500 km buffer that holds at least one record of any
study species (target-group background; Phillips et al. 2009) is used once.
Because v1 drew as many points as there are buffer cells, sampling "without
replacement" means exactly this; the weights no longer matter. Accessibility
stays in the model as the second bias correction, and the methods say so
(register B1, B2).

**Sensitivity test (pilot species only): uniform background.** Every cell in the
buffer, recorded or not, used once. It differs from the main analysis in a
single respect, the target-group restriction, so it shows directly how much the
bias correction drives the projections. It is the same code with the
"≥ 1 record" filter off, so it costs only the refits of the ~150 pilot species.

### Q11. Niche truncation — decided: diagnostic, not global models

Models are fitted on study-area records only, as before: the CSAG projections
cover Africa only, so global fitting would need a different climate source and
a different study design. Instead, a truncation diagnostic per alien species:

1. Take its **global** records (the fresh GBIF download is global).
2. Extract a small set of global bioclimatic variables at global and at
   study-area records. **Source decided: CHELSA bioclim** (1981–2010
   climatologies), aggregated to a coarse resolution; a one-off download,
   cached outside Dropbox like the other pipeline inputs.
3. Truncation index = share of the global climatic range (e.g. the volume of
   the global records' climate hull, or per-variable range overlap) covered by
   the study-area records.
4. Report it per species, and re-run the NbS comparisons excluding the most
   truncated aliens (e.g. index < 0.5) to show whether they drive the result.

### Q12. Madagascar — decided: mainland only

The paper covers mainland Africa within the study extent. Madagascar may become
a later companion analysis.

Why: in v1, the 412 species native only to Madagascar were the worst-modelled
group (Boyce < 0.5 for 59 %, against 21 % for mainland-only natives; median 702
background cells against 2,695, because an island's buffer is mostly sea).
"Alien" in Madagascar's planting pools mostly meant mainland African natives
(106 of 116 agroforestry, 40 of 65 afforestation). And a second region doubled
every pool, null model, table and figure, on small pools. Madagascar is 733 of
10,932 grid cells (6.7 %).

What it means for the pipeline:
- **Which species are modelled.** A species is modelled if it belongs to at
  least one *mainland* pool: mainland restoration (native to the mainland), or
  mainland afforestation or agroforestry. Species whose only role was in a
  Madagascar pool are not modelled. That removes most of the 412
  Madagascar-only natives (about 11 of them stay, because they are in a
  mainland planting pool as non-natives).
- **Which records are used.** All study-extent records, Madagascar's
  included, are used to fit each modelled species. For species that occur in
  both regions they are real information about the niche, and dropping them
  would add truncation.
- **What is reported.** Every result, null model, table and figure uses the
  mainland mask (the existing `region = "afr"` mask: African mainland, Western
  Indian Ocean excluded). Projections still cover the full grid; they are
  masked at the reporting step only.
- **Native status.** "Native" means native to the mainland (WCVP, Q9). A
  Madagascar native in a mainland planting pool is non-native on the
  mainland, which is now the correct reading, not a crossover artefact.
  Madagascar-specific native status, the Madagascar pools and `region = "mdg"`
  are no longer used.
- Dual-use species (Q8) are counted on the mainland only (154 in v1).

### Q13. Multiplier selection criterion — decided: OR10 then AUC, each within one SE

**Problem.** In the 10-species timing run (build step 1, 2026-12-04), selection
by highest mean CV AUC picked the smallest multiplier in the grid (0.25) for
all 8 species that were fitted. *Oxalis eckloniana* (27 presences) scored CV
AUC 0.98 with CV Boyce 0.16, which is a sign of overfitting. With background
points rather than absences, AUC partly reflects how widespread the species is
relative to the study area, and it tends to reward complex models (Lobo et al.
2008; Jiménez-Valverde 2012).

**Decision.**
1. For each multiplier, compute on every stack × spatial test fold:
   - **OR10**: the omission rate on the test presences at the 10th-percentile
     training-presence threshold. The threshold is the predicted value that
     10 % of the fold's training presences fall below.
   - **Test AUC**, as now.
   Pool by taking the mean over all baseline stacks × folds (Q1).
2. Keep the multipliers whose **mean OR10 is within one standard error of the
   lowest** mean OR10. The SE is that of the lowest-OR10 multiplier, computed
   across folds after averaging over stacks within each fold.
3. Among those, find the highest mean test AUC. Take the **highest multiplier
   whose mean test AUC is within one standard error of that best value** (SE
   computed the same way).
   This "one-standard-error rule" (Breiman et al. 1984; Hastie et al., *The
   Elements of Statistical Learning*) prefers the simpler model when scores are
   indistinguishable. It is applied at both steps.

   *Revised 2026-12-06.* Step 2 first read "keep the multipliers with the lowest
   mean OR10", expecting ties to be common because a fold's OR10 only takes a
   few values with about 6 test presences. Averaging over 36 stacks makes the
   means continuous, so exact ties almost never happen and the AUC step never
   ran. On *Oxalis eckloniana* that rule picked 8, the top of the grid, on noise:
   mean OR10 ranged 0.20–0.28 across multipliers against SEs of 0.07–0.15. With
   the tolerance, all eight multipliers pass step 2 and step 3 picks 4, close to
   the AICc choice (3) and the CV Boyce peak (3).
4. **Grid** `c(0.5, 1, 1.5, 2, 3, 4, 6, 8)`, extended upward from the timing-run
   grid. After the pilot, extend it further if many species pick 8, and drop
   low values if almost none pick 0.5.
5. **Sensitivity (pilot only).** Also select by AICc (Warren & Seifert 2011),
   computed on full-data fits per baseline stack, with the number of non-zero
   coefficients as *k*. AICc is NA where *k* ≥ n − 1. Report how often the two
   rules agree, and how much range change and turnover differ between them.
   AICc is not the main rule for three reasons. It ignores the spatial blocks
   and so the spatial autocorrelation they control for. It measures fit, not
   predictive or transfer performance (Velasco & González-Salazar 2019). And it
   is undefined for lightly regularised models of species with 25–40 presences,
   because LQP on 14 variables allows up to about 119 parameters, which quietly
   forces simpler models for small species.

**Why this rule.**
- Radosavljevic & Anderson (2014) showed that, with spatially independent test
  data, omission rates detect overfitting that test AUC misses. They recommend
  tuning on them with spatial partitions, which is the blockCV setup used here.
- OR10 followed by validation AUC is the sequential criterion used as the
  worked example in ENMeval (Muscarella et al. 2014; Kass et al. 2021), and it
  is widely used in Maxent studies.
- The paper's results are projections to +4 °C. Over-complex Maxent models
  transfer poorly to new climates (Warren et al. 2014; Moreno-Amat et al. 2015;
  Merow et al. 2014; Yates et al. 2018). This is the main argument against
  selecting on AUC alone, and for the one-SE preference for simplicity.
- The best multiplier varies by species and is often above the default (Anderson
  & Gonzalez 2011; Shcheglovitova & Anderson 2013), which supports per-species
  tuning and a grid that reaches well above 1.

**Cost.** 8 multipliers instead of 6 adds a third to tuning. Tuning was 93 % of
the timing run's compute, with an extrapolated full run of about 1,800
core-hours on the old grid. Tuning on a fixed subset of baseline stacks would
offset this; that is a separate decision, not taken here. The pilot tests it
(§7, tuning-subset check).

**Threshold.** Unchanged: max sensitivity + specificity from CV at the selected
multiplier. OR10 is used only to select the multiplier.

**References** (from memory, so check volumes and pages before they go into the
manuscript):
Anderson & Gonzalez 2011, *Ecol. Model.*; Breiman et al. 1984, *Classification
and Regression Trees*; Hastie, Tibshirani & Friedman, *The Elements of
Statistical Learning*; Jiménez-Valverde 2012, *Global Ecol. Biogeogr.*;
Kass et al. 2021, *Methods Ecol. Evol.*; Lobo et al. 2008, *Global Ecol.
Biogeogr.*; Merow et al. 2014, *Ecography*; Moreno-Amat et al. 2015, *Ecol.
Model.*; Muscarella et al. 2014, *Methods Ecol. Evol.*; Radosavljevic &
Anderson 2014, *J. Biogeogr.*; Shcheglovitova & Anderson 2013, *Ecol. Model.*;
Velasco & González-Salazar 2019, *Ecol. Inform.*; Warren & Seifert 2011, *Ecol.
Appl.*; Warren et al. 2014, *Divers. Distrib.*; Yates et al. 2018, *Trends
Ecol. Evol.*

**Pilot result (2026-12-08): rule kept, grid capped at 8, no averaging.**

- **Selected multipliers** (150 species): 0.5: 3, 1: 5, 1.5: 2, 2: 8, 3: 12,
  4: 20, 6: 15, 8: 85. 57 % pick the top of the grid.
- **Why.** The CV surface is flat. Across the whole grid, mean test AUC varies
  by a median 0.024, about one SE (median 0.019); for 41 % of species the
  range is smaller than its SE. On a flat surface "the highest multiplier
  within one SE" goes to the top of whatever grid is used, so extending the
  grid upward would move the pile-up rather than resolve it. The grid is
  therefore not extended.
- **AICc** agrees with the main rule for 9 % of species and centres on 2-3.
  Re-projecting the 136 species where it differs (`pipeline/sens_multiplier.R`,
  accessible-area domain, Q4) changes the pilot's mean lost share by about one
  percentage point (+4 °C: 0.228 vs 0.240) and the novel share by less
  (0.333 vs 0.335). Per species the median difference is 2-3 points; about
  one species in eight changes its +3/+4 °C lost share by > 0.10, and
  baseline range size varies by -24 % to +26 % (10th-90th percentile).
- **Decision.** Pooled and pixel-level results, which are what the paper
  claims, do not depend on the multiplier choice, so the main rule stands and
  no averaging across multipliers is used. Single-species maps carry the
  caveat. The AICc comparison goes in the supplement. `aicc_check` is
  switched off for the full run.

**Grid coarsened to `c(0.5, 1, 2, 4, 8)` for the full run (decided
2026-12-17).** Prompted by the compute estimate (§7, step 3: ~9,800
core-hours, tuning 97 %). Checked on the pilot rerun on v2 occurrences, with
no new tuning: the rule was re-applied to the CV table restricted to the five
values, and species whose choice differs were re-projected
(`pipeline/sens_regmult_band.R`, `C:/sdm_v2/sens_band.csv`).
- **Flat surface, again.** A median species has 4-5 of the 8 multipliers
  tied under the rule (all 8 for 28 species); across the grid CV AUC varies
  by a median 0.018 and OR10 by 0.04.
- **Coarse grid.** Same choice for 79 % of species, within a factor of 2 for
  all (it moves one step down: 1.5 → 1, 3 → 2, 6 → 4). CV AUC loss ≤ 0.002.
  Re-projecting the 31 that differ: no share changes by > 0.1 (max lost
  difference 0.08 at +4 °C); pilot means move ≤ 0.1 points; rank correlation
  ≥ 0.996; baseline range size 0.83-1.10×.
- **Opposite end of the tied set** (lowest instead of highest tied
  multiplier, 146 species): pilot means move ≤ 1.1 points for lost, ≤ 0.5
  for novel, and gains rise by 1.4-1.6 points; rank r 0.90-0.96. Per species
  it matters: at +4 °C 20 % change their lost share by > 0.10 (max 0.42),
  baseline range size 0.78-1.34× (10th-90th percentile), and the difference
  grows with the multiplier jump (ρ = 0.57). This confirms the AICc finding:
  pool-level results are robust, single-species results carry the caveat.
- **Saving.** About a third of tuning, roughly 3,000 core-hours (less than
  3/8 because the slow low multipliers stay).
- **Defence.** The grid was chosen after seeing pilot results, but it is the
  natural doubling spacing over the same range, and its cost in results is
  measured above. The selection rule is unchanged.

### Q14. Species that can't be split into spatial folds — decided: fall back to 3 folds, ≥ 5 presences per fold

**Problem.** In the timing run, 2 of the 3 species with fewer than 30
presences failed fold assignment (5 folds, else 4, each with ≥ 6 presences).
A check of fold assignment alone across all 3,523 eligible species (v1
occurrences, the pipeline's buffer, target-group background, 50 km blocks and
seed; 2026-12-06) found:

| Outcome (≥ 6 presences per fold) | Species | Presences, median (range) |
|---|---|---|
| fewer than 25 presences | 631 | not modelled (Q2) |
| 5 folds | 2,117 | 61 (32–472) |
| 4 folds | 569 | 32 (25–48) |
| 3 folds | 203 | 25 (25–35) |
| fails at 3 folds | 3 | 25 |

So the v1 rule would drop 206 of 2,892 species (7 %). The losses are not
random: 204 are native species in the restoration pool, and species with an
occurrence centroid in the southwestern Cape (west of 25° E, south of 30° S)
fail at 12.3 %, against 5.6 % elsewhere. Dropping them would bias the
restoration results against small-range Cape species, the ones most likely to
lose climatic suitability. The 3 that fail at 3 folds (*Acridocarpus
natalitius*, *Ehrharta delicatula*, *Solanum goetzei*) each have 5 presences
in their smallest fold.

**Decision.**
- Fall back to **3 folds** with the same 50 km blocks, and lower the per-fold
  minimum from 6 to **5** presences. Every species with ≥ 25 presences then
  gets spatial-block CV; none is dropped at this step on the v1 occurrences.
- The fold count used is recorded in `model_summary.csv`. The sensitivity
  analysis repeats the main results without the 3-fold species.
- Not adopted: smaller blocks or random folds as a fallback. Blocks should be
  at least as large as the residual spatial autocorrelation (Roberts et al.
  2017; Valavi et al. 2019), and random folds overstate performance (Hijmans
  2012). Either would give the failing species more optimistic CV scores than
  the rest. Jackknife (leave-one-out; Pearson et al. 2007; Shcheglovitova &
  Anderson 2013) is the established small-sample alternative but is not
  needed now that 3 folds works for every species.
- The 6-per-fold minimum was a project choice, not a literature value; 5 keeps
  every test fold large enough for OR10 (Q13) to take more than two values.

**Recheck** with the fresh occurrences (Q5): if species fail at 3 folds there,
they are reported and the jackknife fallback is reconsidered.

**References** (from memory, check before the manuscript): Hijmans 2012,
*Ecology*; Pearson et al. 2007, *J. Biogeogr.*; Roberts et al. 2017,
*Ecography*; Shcheglovitova & Anderson 2013, *Ecol. Model.*; Valavi et al.
2019, *Methods Ecol. Evol.*

### Q15. Coastal gaps in the soil and Accessibility layers — decided: rebuild by area-weighted mean, ≥ 25 % land (2026-12-15)

**Problem.** The climate layers cover every cell of the grid, sea included, so
the v1 land mask (`Output/rastNA.tif`, NA wherever any layer is NA) was set by
the soil and Accessibility layers alone. `Code/Environmental_predictors.R`
put SoilGrids on the 0.25° grid with a bilinear `resample()`, and
Accessibility with `aggregate()` and then a bilinear `resample()`. Going from
1 km to 0.25°, bilinear resampling reads only the few source pixels nearest
each cell centre, so a mostly-land cell became NA whenever those pixels were
sea, a lake or masked. The occurrence-cleaning review found 79 South African
coastal cells, median land share 0.91, outside every model domain. Their
records were snapped to a neighbouring cell (C6).

**Decision.**
- `pipeline/build_predictors.R` rebuilds the four SoilGrids layers and
  Accessibility from their 1 km sources by area-weighted mean onto the
  climate grid. Accessibility is Weiss et al. (2018) v1.0, the same source as
  v1, downloaded clipped to the extent with `malariaAtlas`. Its exact
  30-arcsecond grid aggregates by a factor of 30; SoilGrids uses GDAL
  `average` resampling. Values barely change where v1 had them: r = 0.9997
  for soil pH, 0.996 for Accessibility.
- **Land = at least 25 % land**, with the land share taken as the share of
  1 km Accessibility pixels with data. Accessibility is defined on all land,
  towns included, whereas SoilGrids masks urban areas. A 50 % (majority)
  rule was tried first and rejected: it left out the Cape Peninsula (land
  share 0.49), Cape Town / Table Bay (0.30), Kogelberg (0.33) and the
  Agulhas coast (0.34), which in a 500-species sample held about 15 % of
  study-area records, so they would have been moved to a neighbouring
  cell. At 25 % these cells keep their own climate and records. Cells under
  25 % land stay out; their records are snapped (C6).
- Land cells with no SoilGrids data at all (27, e.g. salt pans) take the mean
  of neighbouring cells, iterated.
- Climate layers are copied unchanged. The v2 stacks and template go to
  `C:/sdm_v2/predictors/`; v1's `Output/Predictors` and `rastNA.tif` are not
  touched.

**Result.** The template goes from 10,932 to 11,519 valid cells: 587 added and
none lost. Of the added cells, 264 were NA in v1 because of Accessibility
alone, 190 because of soil alone and 133 because of both. 193 of them are
entirely land, mostly lake and pan shores inland. (At 50 % the count was
11,395; by nearest country those 463 were Mozambique 85, Madagascar 80,
South Africa 78, Tanzania 49, Angola 40, others 131.) 259 cells with some
land but < 25 % stay out.

**Consequence.** The template feeds occurrence snapping, the target-group
raster and every model domain, so the occurrence cleaning, `rast_back` and the
whole pilot chain re-run. v1-vs-v2 comparisons have to note that the v2 domain
is 5 % larger.

**Reference.** Weiss, D.J. et al. 2018. A global map of travel time to cities
to assess inequalities in accessibility in 2015. *Nature* 553: 333–336.

### Q16. Climate ensemble members rated unsuitable — decided: drop them (2026-12-21)

The CSAG dataset providers rated each bias-corrected ensemble member for
modelling (`docs/tables-bias-corrected-dataset_nov2026.xlsx`, sheet "Table 2
updated", column G, "Status for modelling purposes"; the plain "Table 2"
sheet lists only the good members). All 43 simulations in
`scenario_names.csv` match a row on scenario name and RCP. 15 are rated
"bad", every one for both RCPs where both exist:

| Ensemble member (RCM-GCM) | Simulations |
|---|---|
| CCCma-CanRCM4.r2 - CCCma-CanESM2 | 1, 2 |
| SMHI-RCA4.v1 - CCCma-CanESM2 | 22, 23 |
| SMHI-RCA4.v1 - CSIRO-Mk3-6-0 | 26, 27 |
| SMHI-RCA4.v1 - IPSL-CM5A-MR | 30, 31 |
| SMHI-RCA4.v1 - MIROC5 | 32, 33 |
| SMHI-RCA4.v1 - NorESM1-M | 38, 39 |
| SMHI-RCA4.v1 - GFDL-ESM2M | 40, 41 |
| UQAM-CRCM5.v1 - CCCma-CanESM2 | 42 |

**Decision.** Drop them (`drop_scenarios` in `pipeline_config()`, exact
scenario names). The providers rate the seven HadGEM2-ES members "good", but
they stay dropped: Q7 is a fault in our derived stacks (scrambled monthly
precipitation), not in the model, and they can come back only if the stacks
are rebuilt. Retained: 21 / 21 / 21 / 11 / 10 simulations at +1 / 1.5 / 2 /
3 / 4 °C, covering 6 RCMs and 5 GCMs at baseline (12 RCM-GCM pairs).

**Why it needed a restart, not a filter.** Fits, thresholds and projections
are per simulation, so bad layers could be dropped afterwards, but the
multiplier is chosen on cross-validation pooled over every baseline stack
(Q1); keeping the bad stacks would leave every multiplier tuned partly on
climates the providers say not to use. Dropping them also removes about
40 % of the compute.

**Consequences.** +3 and +4 °C now rest on 11 and 10 simulations (22 and 14
before), so their ensemble spread is less well sampled; report the counts per
level. The v1 models used all 43 simulations, so the v1-vs-v2 sensitivity
comparison also differs in ensemble membership; compare on the shared
members where it matters.
