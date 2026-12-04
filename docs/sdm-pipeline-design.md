# SDM pipeline v2: design

Status: draft, 2026-12-04. All design questions decided (section 8). Nothing
here is built yet. Nothing here is built yet. The full list of v1 bugs is in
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
| Tuning | once per species, **pooled over all baseline stacks**: the multiplier with the highest mean CV AUC across every stack × fold (Q1) |
| Minimum presences | **25** (after de-duplication to one per cell). v1 used 20 (Q2) |
| Occurrences | **fresh GBIF and BIEN download**, cleaned by the corrected cleaning targets (Q5, Q8) |
| Background | target-group background without replacement: every cell in the buffer with ≥ 1 target-group record, once (Q10) |
| Truncation diagnostic | per alien species, share of its global climatic range covered by its study-area records (Q11) |
| Packages | pinned with `renv` (Q6) |
| Study region | **mainland only**; Madagascar is out of the paper (Q12) |
| Agroforestry pool | PROTA membership (names correctly mapped to GBIF, register A9), **all growth forms**: herbaceous crops are agroforestry components. Growth form is recorded per species for reporting, not used as a filter |
| Climate simulations | HadGEM2-ES dropped: 36 / 36 / 35 / 22 / 14 at +1 / 1.5 / 2 / 3 / 4 °C (Q7) |
| +2 °C projections | every simulation that reaches +2 °C (35), not 26 |
| Clamping | clamp = TRUE for every projection (Q4) |
| MESS | computed per stack × warming level, MESS < 0 masked to NA in that projection (Q4); Accessibility never included (register A2) |
| Pairing across levels | by simulation number, carried in layer names, never by position (register A1) |
| Land mask | every projection masked by `rastNA` (register A14) |
| Buffer | geodesic 500 km (`sf_use_s2(TRUE)`, distance in metres), not 4.48° planar (C2) |
| Fold check | ≥ 6 presences per fold for every species, not only those with > 25 presences; a species that fails is reported, not silently cross-validated on fewer folds (B3) |
| Per-species state | each species runs in its own target, so nothing carries over between species (B7) |
| Quality checks | per species: layer counts per level, share of cells with MESS ≥ 0 at baseline (fail if 0), non-empty binary maps; failures listed in one table |
| Multiplier grid | `c(0.25, 0.5, 1, 2, 3, 4)`; 0.5 was the most common choice, so the grid is extended below it |
| Threshold | max sensitivity + specificity, from CV at the selected multiplier, applied to final models fitted with that same multiplier |
| Variable importance | baseline stack only, 10 permutations |

Kept from v1 (unchanged unless revisited):

- Maxnet, features LQP, `addsamplestobackground = TRUE`.
- Collinearity filter: `covsel`, |r| < 0.7, Accessibility always kept and set to
  0 for projection.
- Spatial CV: `blockCV`, 50 km blocks, 5 folds, falling back to 4; species that
  can't be split are not modelled (as now).
- MESS from the variables in the model, MESS < 0 masked to NA (now computed
  per projection; see Q4).

## 4. Pipeline

One dynamic branch per species. Every per-species output is a file target.

```
occurrence acquisition (Q5, Q8)
  gbif_download (global) ─┐
  bien_download ──────────┼→ clean_occurrences → occurrences/<sp>.csv
  (cultivated sources, Q8)┘     (+ cultivated flag column)
        │  downloads cached once; cue = "never" after the first run so a
        │  rebuild never re-downloads by accident
inputs (file targets)
  occurrences/<sp>.csv, predictors/*.tif, rastNA, rast_back, species table
        │
species_list ── species in ≥ 1 mainland pool (Q12), with ≥ 25 presences
        │  (pattern = map(species_list))
        ├─ prep_<sp>        presences, background, covsel vars, CV folds   (.rds)
        ├─ tune_<sp>        CV over the grid → chosen multiplier, CV table (.rds)
        ├─ fit_<sp>         36 final models, one per baseline stack        (.rds)
        ├─ project_<sp>     continuous maps                                (.tif)
        ├─ mess_<sp>        MESS per stack × warming level                 (.tif)
        └─ binary_<sp>      threshold + MESS mask                          (.tif)
        │
quality_table           AUC, Boyce, n presences, n background, chosen multiplier
presence_matrices       species × pixel, per warming level (null model input)
change_measures         richness, loss, gain, Jaccard *dissimilarity*
null_models             A, B, C, plus quality-filter sensitivity runs
figures, tables
```

`tune` and `fit` are separate targets so a change to the threshold rule or the
MESS rule re-runs only what follows, not the model fits.

## 5. Output layout

One multi-layer GeoTIFF per species, warming level and product, with layers named
by simulation number (`sim_01` … `sim_43`, keeping the original numbering of
`Output/Predictors/env_stack<n>`, so the dropped HadGEM2-ES numbers are simply
absent):

```
C:/sdm_v2/species/<sp>/
  cont_1.0.tif   cont_1.5.tif   cont_2.0.tif   cont_3.0.tif   cont_4.0.tif
  mess_1.0.tif   mess_1.5.tif   …
  bin_1.0.tif    bin_1.5.tif    …
  tuning.csv     model_summary.csv
```

This replaces ~310 single-layer files per species with ~17, cuts I/O, and makes
simulation identity explicit, which removes the loop-index naming bug by
construction. Layer counts per level are expected to be 36 / 36 / 35 / 22 / 14.
The pipeline checks these counts and fails loudly if a species falls short.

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
3. **Full run.** All species.
4. **Post-processing and figures** from the new outputs only.

## 8. Questions and decisions

### Q1. Which stack(s) to tune on — decided: pooled

One multiplier per species, chosen by mean CV AUC over all baseline stacks ×
folds, then used for every stack's final model and threshold. Cost is close to
v1's (36 stacks × 6 multipliers × 5 folds = 1,080 CV fits per species, against
1,075 in v1), and it removes the stack-to-stack selection noise.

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

### Q4. Clamping for future projections — decided: clamp everywhere, MESS per projection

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

### Q5. Occurrence data — decided (revised): fresh download

Originally "keep the current cleaned set"; revised after the bug review found
errors in the cleaning and the species list (register A9–A13). The pipeline
downloads afresh and runs the corrected cleaning:

- **GBIF**: one `occ_download()` for all species, **global** (no country filter;
  needed for Q11), names matched to GBIF taxon keys **within kingdom Plantae**
  and only exact or accepted-synonym matches (A13). The download DOI is stored
  for the citation. Needs a GBIF account: set `GBIF_USER`, `GBIF_PWD`,
  `GBIF_EMAIL` in `~/.Renviron` yourself; the pipeline never stores them.
- **BIEN**: as v1 (by country) but with `cultivated = TRUE` so cultivated
  records come back with BIEN's `is_cultivated_observation` flag (Q8).
- **Name reconciliation** before merging GBIF and BIEN, so one species is one
  model (A11); **deduplication** keeps one record per coordinate, preferring
  GBIF (A12).
- The download targets run once and are then frozen (`cue = "never"`), so a
  rebuild never re-downloads by accident. The species set will change somewhat.

### Q6. Packages — decided: `renv`

`renv.lock` in the repo root, created once the pipeline runs. The current
library is R 4.4.0 with terra 1.8.60, maxnet 0.1.4, blockCV 3.1.4,
covsel 1.0.0. These reproduce the CHPC (R 4.2.0) fits exactly: five species
refitted on 2026-12-04 matched the CHPC AUC, Boyce and thresholds to four
decimal places.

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
decided: yes, from BIEN and iNaturalist cultivated records, with a minimum-gain
rule (proposal below; the exact cut-off is set once the download shows the
numbers).** The idea: restoration means where a species persists unaided, so fit on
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
