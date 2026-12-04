# DATA — where everything lives and what the filenames mean

`Data/`, `Output/` and `spatialData/` are **junctions into Dropbox**, not part
of the repository. They hold tens of gigabytes. Nothing in them is tracked and
nothing in them should be committed.

Junction target: `C:\Users\Vernon\Dropbox\Work\SEEC\Research\TES_NbS`

**Before reading any of these from a tool: list the directory first.**
`Output/Maxent_models/` alone has ~4,000 subdirectories with tens of files
each, and `Output/Rasters_for_figures/` has several hundred GeoTIFFs. Globbing
across them without a filter will stall.

---

## `Data/` — inputs, as obtained

| Folder | What |
|---|---|
| `GBIF/GBIF_species/` | One occurrence CSV per species, as downloaded and then cleaned |
| `BIEN/` | BIEN occurrence pull for the study-area countries |
| `Manual_spp/` | `TES_NbS_SDM_spp_list.csv` — the manually compiled starting list |
| `PROTA/` | Useful Plants of Tropical Africa: species list and use categories |
| `BGCI_timber_trees/` | BGCI commercial-timber species list |
| `GlobalTreeSearch/` | GlobalTreeSearch species list |
| `Taseski_growthforms/` | `consensus_species_growthform.csv`, used by the `growthform` package |
| `TRY/` | TRY trait data, growth forms |
| `Africa_Vegetation/` | `PROTA.shp` — the PROTA regional vegetation shapefile |
| `Spatial/` | Climate archive inventories, soil layers, accessibility |
| `elevation/`, `gadm/` | DEM and administrative boundaries |

Two reference PDFs sit at the top of `Data/`: Cook (1995), the Economic Botany
Data Collection Standard that defines the TDWG use categories, and Roux (2001).

## `spatialData/`

Shapefiles and rasters for masking and mapping: country boundaries, the study
region, protected areas. Also `countries_gadm36_sp.rds` (132 MB) at the Dropbox
project root.

---

## `Output/` — everything the pipeline produced

### Top-level tables

| File | What it is |
|---|---|
| `Table_species_information.csv` | **The species master table.** One row per modelled species: AUC, Boyce, occurrence count, NbS group membership, nativity. Start here for anything species-level. |
| `Summary_AUC_Boyce.csv` | Model evaluation per species. 4,351 modelled, 4,030 at AUC > 0.7; median 41 occurrences (IQR 27–66); Boyce mean 0.52, 40% below 0.5, 84 negative. |
| `Summary_occurrences_cleaning.csv` | Records dropped at each cleaning step, per species |
| `spp_maxent.csv` | The species → occurrence-file mapping |
| `spp_success_run.csv`, `spp_to_retry_run.csv` | CHPC run audit, from `File_sorting.R` |
| `Regmult_selected_by_CV.csv` | Regularisation multiplier chosen per species by cross-validated AUC |
| `Binarisation_log.csv` | Progress log from `Binarise_missing_species.R` |
| `rastNA.tif`, `rast_back.tif` | The NA mask and the background raster. The analysis grid. |
| `backsXY.csv`, `paDat.csv`, `occThin.csv` | Background and presence–absence point sets |

### `Output/Species_list/`

| File | What it is |
|---|---|
| `Combined_list.csv` | The merged species list — the input to modelling |
| `Species_list_scenarios.csv` | **Species → NbS type assignment.** Written by `Allocating_species_to_NbS_groups.R`. This is the file plan §7 changes. |
| `Species_list_scenarios_runnable.csv` | The same, restricted to species that actually modelled |
| `PROTA_uses.csv`, `PROTA_uses_TDWG_reclass.csv` | PROTA use categories, and their mapping to TDWG level-1 classes. **The reclass table is the key to plan §6.4.** |
| `BCGI_timber_trees_GBIF_corrected.csv` | BGCI timber list, names matched to the GBIF backbone |
| `Global_Tree_Search_GBIF_corrected.csv` | GlobalTreeSearch, name-matched |
| `TRY_unique_growthforms*.csv`, `growthForms.RData` | Growth-form lookups |
| `Alien_species/` | Alien species lists |

### `Output/Maxent_models/<Genus_species>/`

One directory per species, ~4,000 of them. Each holds:

- `SDM_results.csv` — evaluation metrics; its absence means the species failed
- continuous suitability projections, per climate simulation per warming level
- `<sp>_<i>_<deg>deg_binary.tif` — thresholded binary projections, where `i` is
  the climate simulation index (1–43) and `deg` is the warming level
- `rast_bin_1deg_buff.tif` — the modal baseline binary, buffered
- MESS layers

`Output/Maxent_models_superseded/` holds an earlier generation. Do not mix the
two.

### `Output/Rasters_for_figures/`

The post-processed layers, named:

```
<metric>_<group>_<warming>_<pool>.tif
```

| Part | Values |
|---|---|
| `metric` | `richness`, `jaccard`, `loss` (and gain/persistence where present) |
| `group` | `agrofor`, `agrofor_male`, `agrofor_male_only`, `cash_crops`, `food`, `fuels`, `materials`, `animal_food`, `environmental_uses` |
| `warming` | `1` (baseline, richness only), `1.5`, `2.0`, `3.0`, `4.0` |
| `pool` | `native`, `alien`, `allspp` |

So `loss_fuels_2.0_native.tif` is the proportion of the native fuelwood species
pool lost at +2 °C.

**Two things to know about this folder.**

1. `jaccard_*` is Jaccard **similarity**, not dissimilarity — high means a
   stable pool. `Null_model_pool_size.R` uses the opposite convention for
   `turnover`. See `CLAUDE.md`, trap 1.
2. The layers were generated across several runs between March and May 2026 and
   are **not internally consistent**. `loss_agrofor_1.5_native.tif` is three
   weeks newer than the 2.0/3.0/4.0 layers in its own family. Check `mtime`
   before comparing across warming levels, and regenerate whole families.

The group names are TDWG level-1 use categories plus Claire's gendered-use
splits, not the five NbS types in the manuscript. The restoration and
afforestation families are not in this folder — they come out of the null-model
pipeline and `Measures_of_change.R` directly.

### `Output/Null_models/`

Written by `Null_model_pool_size.R`. Filenames carry a tag encoding the
settings: `<region>_<clim_agg>_t<presence threshold>_vp<validity threshold>`,
e.g. `afr_modal_t0.5_vp0.5`.

| File | What it is |
|---|---|
| `presence_matrices_<tag>.rds` | **The cache.** Sparse species × pixel matrices. Expensive to build (1–3 h), cheap to reuse. Delete only if you change how presence is defined. |
| `observed_metrics_<tag>.csv` | Observed richness/turnover/gain/loss per NbS type |
| `nullA_regional_<tag>.csv` | Analysis A — size-matched randomisation, SES and rank p |
| `nullB_commonN_<tag>.csv` | Analysis B — every type subsampled to a common *n* |
| `nullC_poolsize_curve_<tag>.csv` | Analysis C — expected metric across a gradient of pool sizes |
| `fig_nullA_ses_<tag>.png`, `fig_nullB_*`, `fig_nullC_*` | The three figures |
| `rasters/SES_*.tif` | Per-pixel standardised effect sizes |
| `incomplete_species_afr.csv` | Species dropped for want of a complete binary raster set |
| `nbs_overlap_afr.csv` | Cross-tabulation of species shared between NbS types (plan §7c) |
| `smoke_test/` | Output from a `max_species = 150` run. Not results. |

### `Output/Figures/`

Manuscript figures as PNG. Note `Figure_maps.png` has black bars where panel
titles should be (plan §8 #9), and the numbers in anything dated 2024 come from
the superseded analysis.

### `Output/Predictors/`

The environmental predictor stacks per warming level, from
`Environmental_predictors.R`.

---

## Dropbox project root — material not in the repo

These sit alongside the junction targets and are worth knowing about:

| Path | What |
|---|---|
| `Manuscript/` | The draft |
| `Reports/` | `Final report – SDMs 20240912 VV.docx` — **the older analysis.** Its numbers do not match the current one. Do not carry them into the paper (plan §8 #3). |
| `Refs/` | Literature |
| `Meetings/` | Meeting notes |
| `Petra_Holden_NbS_inequity_paper/` | The related inequity paper — relevant to plan §6.4 |
| `NbS types or scenarios.docx` | The NbS typology definitions |
| `TES NbS SDMs Issues.docx` | Running issues list |
| `_ARCHIVED_Code_pre-git_20261203/` | The pre-git `Code/` folder. Superseded by this repository; kept until the migration is confirmed. |

---

## Scale, for planning a task

| Thing | Rough size |
|---|---|
| Species modelled | 4,351; 4,030 retained |
| Climate simulations per species per warming level | 43 |
| Warming levels | 5 (+1, +1.5, +2, +3, +4 °C) |
| Analysis grid | ~10⁴–10⁵ pixels |
| `Output/Maxent_models/` | ~4,000 directories |
| `presence_matrices_afr_modal_t0.5_vp0.5.rds` | ~6 MB sparse |
| Full null-model matrix build | 1–3 h single-threaded |
