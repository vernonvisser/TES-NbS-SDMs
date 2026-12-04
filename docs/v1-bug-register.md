# v1 bug register

Compiled 2026-12-04 from a line-by-line review of the v1 code (model fitting,
predictor preparation, occurrences and species lists, post-processing), checked
against the real files in Dropbox. Companion to `sdm-pipeline-design.md`, which
says how v2 handles each item.

**Verification.** "Confirmed" means shown on the real data or by reproducing the
code's output exactly. One SDM (*Abrus aureus*, baseline simulation 1) was
rebuilt from scratch and matched the stored map to within 3e-8, so the
model-fitting findings come from real runs, not only from reading the code.

**Severity.** *Results*: changes numbers in the paper. *Methods*: the methods
text is wrong or incomplete. *Minor*: negligible.

## A. Errors that change the headline results

| # | Bug | Where | Affects | Status |
|---|---|---|---|---|
| A1 | **Baseline and future compared across different climate simulations.** `mask_by_mess_to_files()` numbers output files by position in `list.files()` order, separately per warming level. The baseline and future simulation sets differ (43 vs 26 vs 18), so `k_1deg_binary` and `k_<deg>_binary` hold different simulations. In *Strychnos cocculoides*, index 6 is simulation 14 at baseline and simulation 15 at +2 °C. Mismatched: 21 of 26 pairs at +2 and +3 °C, all 18 at +4 °C; +1.5 °C unaffected. Between-model bias is counted as climate change: e.g. *Rhoicissus* at +2 °C, Jaccard similarity 0.39 instead of 0.61, loss 0.47 instead of 0.31. Produces an artificial jump in turnover and loss between +1.5 and +2 °C. | `Get_measures_of_change.R:177`, used at 593–617, 1003–1027 | every loss, gain, persistence and Jaccard raster at +2, +3, +4 °C, including `Output/Rasters_for_figures`. Richness (a per-level sum) and the null model (aggregates within a level) are not affected | Confirmed |
| A2 | **258 species have MESS negative in every cell, so their binary maps are entirely NA.** An earlier script version included Accessibility in MESS after it had been set to 0, which is below every training minimum. Covers the batch *Abrahamia*–*Galium* (run 25–30 Mar 2025). These species count as absent everywhere in richness and the null model, and silently drop out of turnover. **243 are in the current analysis**: 17 % of Afforestation (alien) and Agroforestry (alien), 6–7 % of the native pools. Includes *Acacia mearnsii*, *A. dealbata*, *A. melanoxylon*, *A. cyclops*, *A. decurrens*. | MESS from `TES_NbS_SDMs_CHPC_tile.R:574`-era code; masking at `Get_measures_of_change.R:101` | richness, turnover, null model | Confirmed |
| A3 | **Regularisation multiplier passed as an index.** `regmult = reg_param_best` (1–5) instead of `reg_params[best]`. Two-thirds of final models over-regularised; 11 % fitted at 5, never tested. If a whole multiplier failed in CV, the index also shifts. | `TES_NbS_SDMs_CHPC_run.R` final `maxnet()` call | all models | Confirmed |
| A4 | **Thresholds and maps from different models.** Follows from A3: the threshold comes from CV at the selected multiplier, the map from the fitted one. | as A3 | all binary maps | Confirmed |
| A5 | **HadGEM2-ES precipitation scrambled.** CSAG monthly PRCPTOT for HadGEM2-ES has no seasonal cycle and sums to 2.2–2.3× annual (360-day calendar), so bio13–bio19 are wrong (bio17 12×). TX/TN and pet are fine. | input data | 7 of 43 simulations (4 of 18 at +4 °C) | Confirmed |
| A6 | **+2 °C projections missing for 16 simulations.** Guarded by `length(env_files_b) > 3`, the +3 °C test. | `TES_NbS_SDMs_CHPC_run.R`, +2 °C block | +2 °C uses 26 of 42 simulations | Confirmed |
| A7 | **Clamping differs between baseline and future, and Accessibility makes it worse.** Baseline clamp = TRUE, future clamp = FALSE. Accessibility is set to 0 for projection, below its training minimum (0.001), so the baseline clamps it up to the minimum while the futures use the raw 0. It enters LQP models through product terms, so maps change where climate does not (for *Abrus*, up to +0.10 in cloglog and +0.5 % of cells above threshold; ±0.19 and +10 % at regmult 1). | `TES_NbS_SDMs_CHPC_run.R` predict calls | every change measure | Confirmed |
| A8 | **MESS computed against the baseline only** and that one mask applied to all warming levels; future extrapolation (unclamped, A7) is never masked. | `TES_NbS_SDMs_CHPC_run.R:756`; `Get_measures_of_change.R:98, 183–186` | +3 and +4 °C most | Confirmed |
| A9 | **Agroforestry flag misses 22 species.** `recode()` reads names as old values; the mapping is built backwards, so PROTA names are never converted to GBIF names. Missed: *Vachellia karroo*, *V. tortilis*, *V. erioloba*, *V. xanthophloea*, *V. sieberiana*, *V. gerrardii*, *Senegalia mellifera*, *S. polyacantha*, *Prunus africana* and others. Correct count 183, file has 161. | `Allocating_species_to_NbS_groups.R:47–50` | Agroforestry (native) mostly | Confirmed |
| A10 | **Failed POWO lookup becomes "alien".** Both native flags start FALSE and stay FALSE when POWO returns nothing; only the first hit is used and never checked. 296 AUC species are FALSE/FALSE; 40 have no POWO record. Several are clearly native (*Securidaca longipedunculata* and *Trema orientalis*, both in Agroforestry (alien); *Vachellia gerrardii*, *Zanthoxylum chalybaeum*). Duplicate names get opposite status. | `Allocating_species_to_NbS_groups.R:200–228` | native/alien split | Confirmed (code); species list inferred from data, POWO API not reachable |
| A11 | **Same species modelled twice** under BIEN (TNRS) and GBIF names: 12 AUC-passing pairs (*Maytenus*/*Gymnosporia undata*, *Galenia*/*Aizoon africanum*, *Dorotheanthus*/*Cleretum*, …). Each model sees part of the data; pools double-count. | `Occurrence_data_cleaning.R:29–33, 70` | richness, pools | Confirmed |
| A12 | **Deduplication deletes every copy of a repeated BIEN record** (`filter(source == "GBIF" \| n() == 1)`), not all but one. BIEN-only species lose a median 43 % of records (up to 96 %). | `Occurrence_data_cleaning.R:107–110` | BIEN-dependent species (many Madagascan) | Confirmed |
| A13 | **68 modelled species are in no NbS group.** Model folders are named from GBIF's `species` column, the scenarios table from `Combined_list`; 77 names don't match (68 AUC-passing). Includes 4 *Ammophila* **wasps** that passed AUC: name matching ignored kingdom. | `GBIF_occ_download.R:78–82` | restoration pool, species counts, `rast_back` | Confirmed |
| A14 | **Predictions in 265 coastal cells outside the land mask.** Climate layers cover the sea; only soils and Accessibility carried a mask, and setting Accessibility to 0 fills it. Binary maps keep up to 168 of these cells. | `Environmental_predictors.R:345–361`; `TES_NbS_SDMs_CHPC_run.R` Accessibility assignment | any sum not masked by `rastNA` | Confirmed |

## B. Errors that change model fitting (smaller or less certain effect on results)

| # | Bug | Where | Status |
|---|---|---|---|
| B1 | **Background sampled with replacement** from raw record counts × cell area. 37 % of cells have weight 0; the top 10 % of cells hold 84 % of the weight. *Abrus aureus*: 689 points on 194 cells, one cell 39 times. `num_back` (median 3,111) counts duplicates. | `sampleRast.R:1, 35`; `rast_back` from `TES_NbS_SDM_protocol.R:620–642` | Confirmed |
| B2 | **Bias corrected twice**: target-group background (B1) plus Accessibility as a forced covariate set to 0. Not wrong in itself, but undocumented. | `TES_NbS_SDMs_CHPC_run.R:433` | Confirmed |
| B3 | **No fold-quality check for species with ≤ 25 presences** (jackknife disabled). Three species had a fold with zero presences, which aborted the remaining folds: *Morella humilis* (CV on 1 fold), *Bulbostylis abortiva* (2), *Protea aurea* (4). | `TES_NbS_SDMs_CHPC_run.R:479, 517` | Confirmed |
| B4 | **All occurrences outside the study rectangle discarded**, although the GBIF downloads on disk are global (e.g. *Pinus radiata* 38,584 → 121 records). This is the niche-truncation problem of plan §5.2; the global data needed to fix it already exist. | `Occurrence_data_cleaning.R:160–164` | Confirmed |
| B5 | **Plantation and cultivated records kept** for aliens: no `establishmentMeans`/cultivated filter. | `GBIF_occ_download.R`, cleaning | Confirmed |
| B6 | **"Alien" means "not native to this region"**: `alien_afr` includes 366 Madagascar natives; `alien_mdg` includes 2,371 mainland natives. `native_afr` means native to any of four TDWG regions, including West-Central and East Tropical Africa. | `Measures_of_change.R:116, 122`; `Allocating_species_to_NbS_groups.R:238–241` | Confirmed |
| B7 | Variables (`fold_IDs`, `sb`, `do_not_run`) persist from the previous species; can mis-assign folds if a later `cv_spatial` fails. No sign in the outputs checked. | `TES_NbS_SDMs_CHPC_run.R:449–505` | Suspected |
| B8 | AUC ties in reg-param selection give two rows per simulation; `match()` takes the first. | `Get_measures_of_change.R:82` | Suspected |
| B9 | `raster::modal` ties are random by default where MESS leaves an even number of simulations. | `get_spp_rich*` | Suspected |

## C. Methods text

| # | Item | Where |
|---|---|---|
| C1 | Background is not "30,000 points": n = cells in the buffer (median 3,111, range 432–10,466), sampled with replacement (B1). | |
| C2 | The "500 km" buffer is 4.48° planar (s2 off): ~499 km N–S but ~405–460 km E–W in the study area. | `TES_NbS_SDMs_CHPC_run.R`, `st_buffer` |
| C3 | Units: temperatures in Kelvin; PRCPTOT mm/yr; pet_tho mean monthly mm/month; SoilGrids pH × 10; Accessibility in minutes. | predictor stacks |
| C4 | `scenario_names.csv` has `global_model` and `regional_model` swapped (GCM is in `regional_model`). No current code groups by them. | `Download_climate_data.R:133–138` |
| C5 | Accessibility is in every model but flagged as used only when covsel kept it (338 species show NA); flags written only for the first simulation. | `TES_NbS_SDMs_CHPC_run.R:733` |
| C6 | Coastal snapping of points never runs (`ncol(adjacent(..., pairs = TRUE)) < 1` is never true); points in the sea are dropped, not moved. | `Occurrence_data_cleaning.R:131` |
| C7 | `year > 1950` drops 1950 and all undated records (4.9 % of BIEN). | `Occurrence_data_cleaning.R:202` |
| C8 | Permutation importance normalised by its sum (negative values distort it) and computed in-sample. | `TES_NbS_SDMs_CHPC_run.R:874` |

## D. Figures (`Figures.R`)

`Figures.R` reads file names that are no longer in `Output/Rasters_for_figures`,
so it cannot have produced figures from the current rasters. It also has its own
errors:

- Loss and gain for every group read the restoration file name (lines 98, 114),
  so native and alien panels share one numerator.
- Richness 0 is set to NA and dropped (lines 50, 57, 374), removing total loss
  and new colonisation from every summary and biasing change upward.
- "Temperature change" subtracts one GCM's baseline from another GCM's +2 °C
  (lines 345–351).
- `rich_chg_prop` is defined twice, inconsistently (lines 66, 375, 381); the
  scenario maps threshold the wrong one (lines 905–927).
- `cut(gain_loss, c(-1, 0, 1.1))` gives NA where gain − loss ≥ 1.1 (line 444).

## E. Already recorded elsewhere

- `get_jaccard()` returns similarity, not dissimilarity (CLAUDE.md).
- 487 species never binarised; 5 damaged outputs (refitted 2026-12-04).
- `SDM_folds_results.csv` grew quadratically through read-and-append (fixed in
  the working copy; no effect on thresholds).
- Figure rasters come from several runs.
- `CFG$clim_agg = "single"` in the null model is unsafe (A1 is the reason).
