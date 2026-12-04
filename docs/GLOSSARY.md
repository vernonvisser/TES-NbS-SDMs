# GLOSSARY

Terms as this project uses them. Several differ from their ordinary meaning in
the SDM literature, and two of them differ between scripts in this repository.

---

## The framing

**Option space** — the number of climatically suitable candidate species
available in a location for a given NbS type. The paper's central construct
(plan §3). *Not* species richness in the ecological sense: it measures the
practitioner's menu, not community assembly. In code and filenames it is still
called `richness`; in the manuscript it should be called option space.

**NbS type** — one of the five groupings species are assigned to:
restoration, afforestation (native), afforestation (alien), agroforestry
(native), agroforestry (alien). Assigned by
`Allocating_species_to_NbS_groups.R`. They are **not mutually exclusive** — a
commercial timber species that is also in PROTA appears in more than one (plan
§7c; counts in `Output/Null_models/nbs_overlap_afr.csv`).

**Warming level** — global mean warming above pre-industrial: +1 °C (treated
as the baseline/contemporary condition), +1.5, +2, +3, +4 °C. Note the baseline
is +1 °C, not 0; filenames use `1` for it and `1.5`/`2.0`/`3.0`/`4.0` for the
futures. The analysis is framed by warming level rather than by RCP-year
combination.

**Implementation domain** — the land where a given NbS type could actually be
done (cropland for agroforestry, non-forest non-protected land for
afforestation, and so on). Masking to it is plan §6.2 and is not yet applied —
so current maps include agroforestry option space in the Namib.

**Decision space** — the number of NbS types retaining viable option space in a
pixel. Where two types overlap, that is a *planning conflict*, not an
ecological trade-off: a pixel cannot be both afforested and restored.

---

## The metrics

**Persistence** — the proportion of the baseline species pool still suitable in
a pixel at a given warming level.

**Loss** — species suitable at baseline and not at the warming level. Framed in
the manuscript as *species that would no longer be recommended for new
plantings*, not species that will die: established stands persist, and
cultivated species are managed.

**Gain** — species suitable at the warming level and not at baseline. Under the
option-space framing these are species that *could be planted*, which is why
the full-dispersal assumption is a feature here rather than a caveat — in NbS,
humans do the dispersing.

**Turnover** — compositional change in the candidate pool. ⚠️ **The two
pipelines use opposite conventions:**

| Source | Convention |
|---|---|
| `get_jaccard()` in `Get_measures_of_change.R`, and every `jaccard_*.tif` in `Output/Rasters_for_figures` | Jaccard **similarity**. High = stable pool. The function name is misleading and nothing downstream subtracts it from 1. |
| `turnover` in `Null_model_pool_size.R` | **Dissimilarity**. High = high turnover. |

Always establish which one a number came from before comparing or reporting it.

**SES (standardised effect size)** — the observed metric expressed against the
size-matched null distribution, from `null_model_A`. This, not the raw
proportion, is what supports a claim that one NbS type turns over more than
another, because pool sizes differ by two orders of magnitude.

---

## Model fitting and evaluation

**maxnet** — the R implementation of Maxent used for the final models. Earlier
generations of the code used the Java MaxEnt via `dismo` (`prepPara.R`,
`functions_dismo.R`); those are dead.

**covsel** — the variable-selection step that reduces the predictor set per
species before fitting.

**blockCV** — spatial block cross-validation, used for held-out evaluation and
for selecting the regularisation multiplier
(`Output/Regmult_selected_by_CV.csv`).

**AUC** — area under the ROC curve. The retention filter was AUC > 0.7, giving
4,030 species from 4,351 modelled. On presence–background data AUC is a weak
discriminator of model quality, which is why Boyce matters.

**Boyce index** — a presence-only evaluation metric; correlates predicted
suitability with observed presence frequency. Computed for every species and
**never reported**. Mean 0.52, median 0.56; 40% of retained species fall below
0.5, 16% below 0.3, and 84 are negative — i.e. worse than random. Plan §5.3.

**MESS (multivariate environmental similarity surface)** — flags pixels whose
future climate lies outside the range the model was fitted on. Computed per
species per scenario, used for masking, never reported. The masked area grows
with warming level and masked pixels cannot register gains, so it interacts
with the results (plan §5.3).

**Stacked SDM** — summing thresholded per-species binaries into a richness
surface. Systematically over-predicts richness, which is one reason to present
option space as a relative quantity.

**Modal binary** — the per-species presence agreed by a majority of the 43
climate simulations at a given warming level. `CFG$clim_agg = "modal"`. The
alternative, `"single"`, is unsafe — see `CLAUDE.md`, trap 3.

**Accessibility** — a predictor included to absorb sampling bias, then set to
zero at prediction time (the Baker et al. correction). Means predictions are
made under maximally-accessible conditions everywhere (plan §5.4).

**Target-group background** — background points drawn from the occurrence
records of related taxa rather than at random, to match the sampling bias in
the presences.

**Niche truncation** — the problem that southern African occurrences of alien
species (*Eucalyptus*, *Pinus*, *Acacia mearnsii*) capture only a slice of the
species' global realised niche, and reflect planting history rather than
climatic limits. Makes the fitted niche too narrow and over-predicts both loss
and gain. Plan §5.2 — and the alien types are exactly where the most extreme
results sit.

---

## Data sources

**POWO** — Plants of the World Online (Kew). Source of nativity. Currently read
at TDWG level 2, which is too coarse: a species native only to Cameroon counts
as "native" for restoration in Cape fynbos. Plan §7b wants country-level.

**PROTA** — Plant Resources of Tropical Africa. Source of the useful-plants
list and of the use categories. Includes herbs and vegetables, not only woody
species — which is why the "agroforestry" class as constructed is closer to
"useful plants" (plan §7a).

**TDWG level-1 use categories** — the Economic Botany Data Collection Standard
classes (Cook 1995): food, fuels, medicines, materials, animal food,
environmental uses, social uses, bee plants, poisons. PROTA uses are mapped to
them in `Output/Species_list/PROTA_uses_TDWG_reclass.csv`. The basis of
service-specific option space (plan §6.4).

**BGCI** — Botanic Gardens Conservation International. Source of the commercial
timber species list.

**BIEN** — Botanical Information and Ecology Network. Occurrence records
supplementing GBIF; only non-GBIF records are kept.

**GBIF** — Global Biodiversity Information Facility. The primary occurrence
source.

**Taseski growth forms** — the consensus growth-form dataset behind the
`growthform` R package, in `Data/Taseski_growthforms/`.

---

## Infrastructure

**CHPC** — the South African Centre for High Performance Computing, where the
SDMs were fitted. Jobs submitted with PBS (`sdms.qsub`); project code
`CBBI1675`; working directory `/mnt/lustre/users/vvisser/TES_NbS`.

**Junction** — a Windows filesystem link. `Data/`, `Output/` and `spatialData/`
in this repository are junctions into the Dropbox project folder. Git does not
carry them; they must be recreated after a clone (see `README.md`).

**The tag** — the suffix on null-model output filenames,
`<region>_<clim_agg>_t<presence threshold>_vp<validity threshold>`, e.g.
`afr_modal_t0.5_vp0.5`. It encodes the settings that determine the cached
presence matrices — but **not** which species were available, which is why the
cache has to be deleted by hand after the binarisation gap closes.
