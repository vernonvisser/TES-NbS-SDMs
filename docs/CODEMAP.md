# CODEMAP — what each script is, and whether it is still alive

`Code/` is partly a working analysis and partly a historical record. This file
separates the two. **Before editing or running anything, check its status
here.**

Status key:

| | |
|---|---|
| **LIVE** | Current. Edit this one. |
| **HISTORICAL** | Produced an output that still exists and is still used. Do not edit — editing it breaks the provenance of that output. Supersede it with a new script instead. |
| **DEAD** | Superseded, abandoned, or belongs to another project. Candidate for `Code/Deprecated/`. |
| **UTILITY** | A function library or helper, sourced by others. |

Everything runs from the **repository root** unless stated otherwise.

---

## 0. The v2 pipeline (`pipeline/`)

The SDMs are being rebuilt as v2 (`docs/sdm-pipeline-design.md`). v2 is a
`targets` pipeline in `pipeline/`, **run from that folder**
(`targets::tar_make()`); its store and per-species outputs live on local disk
at `C:/sdm_v2/`, never in Dropbox. Everything in §1 below is v1 and is kept
for provenance and the v1-vs-v2 comparison.

| File | Status | What it is |
|---|---|---|
| `pipeline/_targets.R` | **LIVE** | Target definitions: one dynamic branch per species through prep → tune → fit/project/MESS (accessible area) → three-state binary → summary. Currently at build step 2 (150-species pilot; `species_set` in config). |
| `pipeline/_targets.yaml` | **LIVE** | Puts the store at `C:/sdm_v2/_targets`. |
| `pipeline/R/config.R` | **LIVE** | Every modelling setting from the design doc. Occurrences and target-group raster from the v2 occurrence stage; predictor stacks and template from `build_predictors.R`; pool flags still from the v1 species list. |
| `pipeline/R/inputs.R` | **LIVE** | Climate-stack table (HadGEM2-ES dropped, counts checked), grid template, full-run species from the WCVP status table (`pool_species`), v1-flag eligibility kept for the timing and pilot selections, timing-set and pilot selection, 12-stack tuning subset. |
| `pipeline/R/sdm.R` | **LIVE** | Per-species steps. |
| `pipeline/R/mess.R` | **LIVE** | Vectorised MESS (same definition as dismo / v1 `MESS.R`). |
| `pipeline/R/occurrences.R` | **LIVE** | Occurrence stage (design Q5, Q8): GBIF name matching within Plantae, two GBIF downloads (study extent; global for planting candidates) and BIEN, cleaning with v1 bugs A11–A13, C6, C7 fixed (revised 2026-12-15: CoordinateCleaner before snapping, no urban test, nearest-cell snapping on the v2 template, locality keyword review flag), cultivated flag, target-group raster. Settings in `occ_config()`. Replaces v1 `GBIF_occ_download.R`, `BIEN_occurrences.R`, `Occurrence_data_cleaning.R`. |
| `pipeline/R/eval_dismo.R` | **UTILITY** | Copy of v1 `Code/functions_dismo.R` (AUC, thresholds, Boyce), so the pipeline is self-contained. |
| `pipeline/sens_multiplier.R` | **LIVE** | Pilot sensitivity (design Q13, §7): re-projects pilot species at the AICc and 12-stack-subset multipliers where they differ from the main rule, reading the targets store without rebuilding; writes `C:/sdm_v2/sens_multiplier.csv`. |
| `pipeline/R/status.R` | **LIVE** | Native status and pool flags (design Q9, Q12): matches every occurrence-stage species to WCVP (exact, hybrid sign, synonyms, `pipeline/status_overrides.csv`, *caffer* respelling, same-genus fuzzy), mainland native status from WCVP distributions for the modelled species concept (matched name; the names its study-area records are filed under, matched with authorship, when most are native; residual rows from `pipeline/status_concepts.csv`) with v1 fallback, corrected agroforestry (PROTA) and afforestation (BGCI) flags, per-pixel unit raster, native-unit table and unit adjacency. Targets `record_names_tbl` (record names from the raw GBIF and BIEN downloads) and `status_files`; writes `C:/sdm_v2/status/`, including `record_names.csv`. |
| `pipeline/status_overrides.csv` | **LIVE** | Hand-checked GBIF → WCVP name overrides for genus spelling variants, read by `R/status.R`. |
| `pipeline/status_concepts.csv` | **LIVE** | Residual concept overrides (design Q9): GBIF names whose records nearly all carry a name WCVP applies to a non-African taxon, mapped to the WCVP plant_name_ids of the African populations, with confidence and reason; read by `R/status.R`. |
| `pipeline/sens_regmult_band.R` | **LIVE** | Pilot sensitivity (design Q13): re-projects pilot species at the lowest multiplier in the one-SE tied set and at the choice on a coarse 0.5/1/2/4/8 grid, where they differ from the selected one; reads the targets store without rebuilding; writes `C:/sdm_v2/sens_band.csv`. |
| `pipeline/coverage_gaps.R` | **LIVE** | Diagnostic: where the mainland pool species below 25 cells (not modelled) are recorded. Reads the raw GBIF extent and global downloads with the cheap cleaning rules only, the status table and the occurrence summary; writes per-cell, per-WGSRPD-unit and per-species coverage tables and `coverage_maps.png` to `C:/sdm_v2/coverage/`. |
| `pipeline/build_predictors.R` | **LIVE** (run once) | Design Q15: rebuilds the SoilGrids and Accessibility layers from 1 km sources by area-weighted mean, writes v2 copies of every climate stack and the v2 template (cells ≥ 25 % land) to `C:/sdm_v2/predictors/`. Downloads Accessibility 2015 with `malariaAtlas` if missing. Run from `pipeline/`, outside `targets`. |
| `pipeline/pilot_species.csv` | **LIVE** | The 150 pilot species, frozen as selected on 2026-12-07 (design §7), so pilot results stay comparable; mapped to v2 accepted names when read. |

## 1. The v1 pipeline, in order

This is the order things actually happened. Steps 1–5 are complete and are not
being re-run; v2 replaces them.

```
  1. Species lists      GBIF_species_list.R, Petra_spp.R, PROTA.R,
                        BIEN_occurrences.R  ->  Combined_species_list.R
                                            ->  Output/Species_list/Combined_list.csv
  2. Occurrences        GBIF_occ_download.R -> Occurrence_data_cleaning.R
                                            ->  Data/GBIF/GBIF_species/
  3. Predictors         Download_climate_data.R -> Environmental_predictors.R
                                            ->  Output/Predictors/
  4. Fit the SDMs       TES_NbS_SDMs_CHPC_run.R  (on the CHPC, via sdms.qsub)
                                            ->  Output/Maxent_models/<species>/
  5. Binarise           Binary_predictions.R, Binarise_missing_species.R
                                            ->  <species>_<i>_<deg>deg_binary.tif
  6. Group species      Allocating_species_to_NbS_groups.R
                                            ->  Output/Species_list/Species_list_scenarios.csv
  7. Measures of change Measures_of_change.R  (driver)
                        Get_measures_of_change.R (functions)
                                            ->  Output/Rasters_for_figures/
  8. Null models        Null_model_pool_size.R
                                            ->  Output/Null_models/
  9. Figures            Figures.R           ->  Output/Figures/
```

Steps 6–9 are where the remaining manuscript work sits.

---

## 2. Species lists and traits

| Script | Status | Notes |
|---|---|---|
| `GBIF_species_list.R` | HISTORICAL | Pulls the plant species list for the 11 study-area countries from GBIF. **Contains a hard-coded GBIF password — see `docs/SECURITY.md`.** |
| `GBIF_occ_download.R` | HISTORICAL | Requests the occurrence download from GBIF. **Also contains the hard-coded password.** |
| `BIEN_occurrences.R` | HISTORICAL | Adds BIEN occurrences for the study-area countries. Only non-GBIF records are kept. |
| `PROTA.R` | HISTORICAL | Reads the PROTA shapefile and extracts the useful-plants list for the study region. Uses `rgdal`/`raster` and a hard-coded `C:/Users/Admin/...` path — will not run as-is. |
| `Petra_spp.R` | HISTORICAL | Checks Petra's manual species list against the GBIF backbone. Uses `../Data/...`, so it expects to be run from `Code/`. |
| `Combined_species_list.R` | HISTORICAL | Merges the manual, PROTA, GBIF study-area and BIEN lists into `Output/Species_list/Combined_list.csv`. This is the species list everything downstream uses. |
| `Allocating_species_to_NbS_groups.R` | **LIVE** | Assigns species to the five NbS types using POWO nativity (via `kewr`), PROTA membership and the BGCI timber list. **This is where plan §7 changes land** — growth-form filter, country-level nativity, reporting type overlap. Writes `Output/Species_list/Species_list_scenarios.csv`. |
| `Allocating_growth_forms_to_species.R` | **LIVE**, unused | Looks up growth forms from the Taseski consensus dataset via the `growthform` package. Written but never wired into the pipeline. Plan §7(a) needs it. Note it runs `devtools::install_github()` at the top — remove that before running unattended. |

## 3. Occurrences and predictors

| Script | Status | Notes |
|---|---|---|
| `Occurrence_data_cleaning.R` | HISTORICAL | `CoordinateCleaner` pass, plus removal of occurrences with no environmental data (using `Output/rastNA.tif`). Writes `Output/Summary_occurrences_cleaning.csv`. |
| `Download_climate_data.R` | HISTORICAL | Scrapes the CORDEX/E2O climate archive for RCP4.5 and RCP8.5 monthly means. The inventories it reads are in `Data/Spatial/Nbs-climate-data/`. |
| `Environmental_predictors.R` | HISTORICAL | Builds the predictor stacks for +1, +1.5, +2, +3, +4 °C from the climate archive plus soil and accessibility layers. Writes `Output/Predictors/`. Source of truth for how many predictors there actually are — the manuscript and the report disagree (plan §8 #5). |
| `MESS.R` | UTILITY | `.messi2()` / MESS implementation lifted from `dismo`, used for the novel-climate masking. Not called directly. |
| `sampleRast.R` | UTILITY | Area- and value-weighted sampling from a `SpatRaster`. Used for background/target-group sampling. |
| `prepPara.R` | UTILITY, DEAD | Builds MaxEnt (Java) parameter strings. Belongs to the old `dismo`/MaxEnt-jar approach, superseded by `maxnet`. |
| `functions_dismo.R` | UTILITY, DEAD | Helper functions for the old `dismo` workflow. Same reason. |

## 4. Fitting the SDMs (complete — do not re-run)

| Script | Status | Notes |
|---|---|---|
| `TES_NbS_SDMs_CHPC_run.R` | **LIVE** (as the record) | The consolidated CHPC script. Replaces `TES_NbS_SDMs_CHPC1.R` … `CHPC21.R`, which differed only in the species-loop start index. Driven by the `SDM_START`, `SDM_END` and `SDM_SKIP_RUN_FILTER` environment variables. |
| `sdms.qsub` | **LIVE** | The consolidated PBS job script. Replaces `sdms1.qsub` … `sdms20.qsub`. Header comments record the three resource profiles the originals used, and the fact that `sdms16.qsub` ran `CHPC1.R` rather than `CHPC16.R` — the qsub index and the script index had drifted apart. |
| `TES_NbS_SDMs_CHPC1.R` … `CHPC21.R` | DEAD | 21 near-identical copies. Superseded by `TES_NbS_SDMs_CHPC_run.R`. Kept only until the consolidated script has been confirmed to reproduce one species exactly. |
| `sdms1.qsub` … `sdms20.qsub`, `sdms_chatgpt.qsub` | DEAD | Superseded by `sdms.qsub`. |
| `TES_NbS_SDMs_CHPC.R`, `_20240412.R`, `_20250106.R`, `_tile.R` | DEAD | Earlier generations of the CHPC script. |
| `TES_NbS_SDMs_GoogleCloud1.R` | DEAD | The Google Cloud attempt. `Google_Cloud/startup.sh` goes with it. |
| `TES_NbS_SDMs_Toby.R` | DEAD | Toby's variant. |
| `TES_NbS_SDMs_rerun_attempt.R` | DEAD | An abandoned re-run. |
| `TES_NbS_SDM_protocol.R` | HISTORICAL | The long-form protocol the CHPC scripts were derived from — covsel variable selection, blockCV spatial blocks, maxnet fitting, regularisation-multiplier selection, Boyce and AUC evaluation, MESS. **Read this to understand what the models actually do.** The `.Rmd` version at the Dropbox project root is deprecated. |
| `File_sorting.R` | HISTORICAL | Audits which species ran, partially ran, or failed on the CHPC. Writes `Output/spp_success_run.csv` and `spp_to_retry_run.csv`. Useful if you need to establish what was actually fitted. |

## 5. Post-processing — the live work

| Script | Status | Notes |
|---|---|---|
| `Get_measures_of_change.R` | **UTILITY, LIVE** | The function library: `get_bin_stack_clim_scens()`, `get_jaccard()`, richness, gain/loss/persistence. Sourced by most of the scripts below. **`get_jaccard()` returns similarity, not dissimilarity** — see `CLAUDE.md`, trap 1. |
| `Binary_predictions.R` | HISTORICAL | The original thresholding of continuous predictions into binaries. |
| `Binarise_missing_species.R` | **LIVE** | Resumable binarisation for species that are missing a complete set of binary rasters. Exists because the original loop had no error handling, was run in chunks by hand, and stopped at species 2509 on 2025-11-10 — so species 2509–2999 were never binarised and were silently dropped from everything downstream. Logs to `Output/Binarisation_log.csv`. |
| `Measures_of_change.R` | **LIVE** | The current driver for richness / turnover / gain / loss across NbS types and warming levels. Writes `Output/Rasters_for_figures/`. Contains leftover code from another project (the Keta hub / ssp370 blocks) — plan §8 #10. |
| `Measures_of_change_202512.R` | **LIVE**, newer | A shorter December-2025 variant of the above. Check which of the two produced a given raster family before trusting its vintage. |
| `Measures_of_change (… conflicted copy 2025-05-20).R` | DEAD | Dropbox conflict artefact. |
| `Measures_of_change (… conflicted copy 2025-10-11).R` | DEAD | Dropbox conflict artefact. |
| `Null_model_pool_size.R` | **LIVE** | The pool-size null model (plan §5.1): size-matched randomisation (A), fixed-*n* comparison (B), pool-size gradient (C). Run from the repo root. §11 of the script carries draft Methods text. Already run once — see `docs/STATUS.md`. |
| `Null_model_pool_size_tests.R` | **LIVE** | Unit tests for the metric engine, on synthetic data. **Run from `Code/`.** Every line should print `TRUE`. |
| `Claire_NbS_scenarios.R` | **LIVE** | Claire's gendered-use scenarios — the `agrofor_male`, `agrofor_male_only`, `cash_crops` and TDWG use-category raster families in `Output/Rasters_for_figures/`. This is the existing start on plan §6.4. |
| `Claire_NbS_scenarios_nat_alien_combined.R` | **LIVE**, newer | The `*_allspp` variant of the same, combining native and alien pools. |
| `Jaccard.R` | DEAD | Superseded by `Get_measures_of_change.R`. 52 kB of mostly duplicated plotting. |
| `Richness.R` | DEAD | Superseded by `Measures_of_change.R`. |
| `Richness_vs_Jaccard.R` | DEAD | One-off scatter of richness change against turnover. |

## 6. Figures

| Script | Status | Notes |
|---|---|---|
| `Figures.R` | **LIVE** | The current figure script: maps, bivariate persistence × gain/loss, bar-scatter. Writes `Output/Figures/`. 60 kB and not sectioned — find the figure by its output filename. |
| `Figures_messy.R` | DEAD | The earlier draft of `Figures.R`. |
| `Unsure_some_plotting_stuff.R` | DEAD | Byte-identical to the deprecated `Fig_maps_persist_rich_thresholds.R`. A duplicate, `Unsure_some_plotting_stuff2.R`, was dropped during cleanup. |
| `Instagram_mapping.R` | DEAD, unrelated | A `rayshader` DEM render of South Africa. Nothing to do with this project. |

## 7. Not code

| File | Notes |
|---|---|
| `Code and Data Workflow for TES-NbS SDMs.pptx` | The workflow diagram. Worth opening once. |
| `R_scripts_and_qsubs.xlsx` | The old manual index of which script went with which qsub. Superseded by this file. |
| `CHPC_files_to_transfer.docx`, `Google_Cloud_files_to_transfer.docx` | Transfer checklists for the HPC runs. |
| `Code/Deprecated/` | Earlier generations, kept for provenance. Nothing in there should be run. |
| `Code/Admin/` | **Excluded from the repository** — grant applications, CVs, signed MOUs. Must stay out. |

---

## Cleanup still outstanding

Plan §8 #10 asks for a clean, runnable repository before the Zenodo deposit.
What remains:

- [ ] Confirm `TES_NbS_SDMs_CHPC_run.R` reproduces one species identically to
      the numbered script it replaced, then move `CHPC1.R`–`CHPC21.R`,
      `sdms1.qsub`–`sdms20.qsub` and `sdms_chatgpt.qsub` to `Code/Deprecated/`.
- [ ] Move the two `conflicted copy` files, `Jaccard.R`, `Richness.R`,
      `Richness_vs_Jaccard.R`, `Figures_messy.R`,
      `Unsure_some_plotting_stuff.R` and `Instagram_mapping.R` to
      `Code/Deprecated/` (or delete `Instagram_mapping.R` — it is a different
      project).
- [ ] Strip the Keta hub / ssp370 blocks from `Measures_of_change.R`.
- [ ] Resolve `Measures_of_change.R` vs `Measures_of_change_202512.R` — one of
      them should be canonical.
- [ ] Remove the hard-coded GBIF credentials (`docs/SECURITY.md`).
- [ ] Remove `devtools::install_github()` from the top of
      `Allocating_growth_forms_to_species.R`.
