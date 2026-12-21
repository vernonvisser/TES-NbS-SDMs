# STATUS — where the work actually stands

Last updated: 2026-12-04.

This file is the running state of the analysis, keyed to the sequenced plan in
[`manuscript-review-and-plan.md`](manuscript-review-and-plan.md) §10. **Update
it in the same commit as the work it describes.** If it disagrees with the
plan, the plan is the intent and this file is the fact.

---

## 🔴 Critical path: the binarisation gap

Everything below depends on this and nothing downstream should be treated as
final until it closes.

The original binarisation loop had no error handling and was run in chunks by
hand. It stopped at species 2509 (*Microchloa caffra*) on 2025-11-10 and was
never resumed, so **species 2509–2999 have no binary rasters** and were
silently dropped from every downstream result.

`Code/Binarise_missing_species.R` was written to close the gap and restarted on
2026-12-04 08:18 (SAST). As of 08:47 it had completed **one** species, in
29.1 minutes (`Output/Binarisation_log.csv`). At that rate ~490 species is
roughly **ten days of wall-clock time**. The script is resumable, so it can be
stopped and restarted, but budget accordingly — or parallelise across species
rather than only within a species, which is where the current `furrr` workers
sit.

**Consequences, which matter:**

- The null-model results currently in `Output/Null_models/` were produced on
  2026-12-03 15:40, i.e. **before** this run started. They exclude the missing
  species.
- The cache `presence_matrices_afr_modal_t0.5_vp0.5.rds` (2026-12-03 15:18) is
  built from the incomplete set. **It must be deleted and rebuilt** once
  binarisation finishes — the tag does not encode species completeness, so a
  re-run will silently reuse the stale cache otherwise.
- `Output/Null_models/incomplete_species_afr.csv` lists what was dropped. It
  should be empty, or close to it, when this is done.
- Anything in `Output/Rasters_for_figures/` predating the fix is also affected.

---

## Phase 1 — decide what the paper is (plan §10, steps 1–3)

| Step | State |
|---|---|
| 1. Adopt the option-space framing (§3) and revised aims/objectives (§4) | **Not done.** Needs co-author agreement before further analysis — it determines what gets computed. |
| 2. Resolve the typology questions (§7): growth-form filter, country-level nativity, type overlap | **Partly.** `nbs_overlap_afr.csv` exists, so (c) is quantified. (a) and (b) are not done; both change `Allocating_species_to_NbS_groups.R`. |
| 3. Fix the internal inconsistencies (§8) and build the species flow diagram | **Not done.** Ten items; none closed. |

## Phase 2 — the analyses that make it defensible (steps 4–7)

| Step | State |
|---|---|
| 4. Rarefaction null model for pool size (§5.1) | **Code complete and run once** (2026-12-03). All three analyses (A, B, C) produced outputs and figures. **But the run predates the binarisation fix, so it must be repeated.** Unit tests in `Null_model_pool_size_tests.R` pass. |
| 5. Boyce and occurrence-count sensitivity analyses (§5.3) | **Not started.** The inputs exist (`Summary_AUC_Boyce.csv`); this is a re-run of the headline results on filtered species subsets. |
| 6. MESS masking audit (§5.3) | **Not started.** MESS layers are computed per species per scenario but have never been reported. Need: masked fraction per type per warming level, and turnover recomputed on a common unmasked pixel set. |
| 7. Niche-truncation index for alien species (§5.2) | **Not started.** Needs a global GBIF pull for the alien species only (~250 entries). |

## Phase 3 — the analyses that make it interesting (steps 8–10)

| Step | State |
|---|---|
| 8. Full warming-gradient figure and threshold statements (§6.1) | **Not started.** The data exist for all five warming levels — this is the cheapest high-value item in the plan. |
| 9. Implementation-domain masking (§6.2) | **Not started.** Needs a land-cover product (ESA WorldCover or Copernicus) plus WDPA. |
| 10. Service-specific option space (§6.4) **or** species-level vulnerability correlates (§6.3) | **§6.4 is substantially done and not yet recognised as such.** `Claire_NbS_scenarios.R` and `Claire_NbS_scenarios_nat_alien_combined.R` have already produced richness, Jaccard and loss rasters for the TDWG use categories — `food`, `fuels`, `materials`, `animal_food`, `environmental_uses`, `cash_crops` — plus Claire's gendered splits `agrofor_male` and `agrofor_male_only`, each at 1.5/2.0/3.0/4.0 °C and for native, alien and all-species pools. See `Output/Rasters_for_figures/`. What is missing is the *framing* and the null-model treatment, not the computation. §6.3 is not started. |

## Phase 4 — write (steps 11–13)

| Step | State |
|---|---|
| 11. Figure list, then write to it | **Not started.** Six main figures proposed; `Output/Figures/` holds the older set, mostly dated 2024 and built on the superseded analysis. |
| 12. Supplement | **Not started.** |
| 13. Clean the repository, mint the Zenodo DOI (§8 #10) | **In progress.** The repository exists and is out of Dropbox. Remaining cleanup is listed at the end of `CODEMAP.md`; the release checklist and the credential problem are in `SECURITY.md`. |

---

## Decisions taken

| Date | Decision |
|---|---|
| 2026-12-03 | Code moved out of Dropbox to a git repository at `C:\Users\Vernon\repos\TES_NbS_SDMs`, with junctions back to the Dropbox data. Commit `b708007` is the unmodified import. |
| 2026-12-03 | 21 near-identical CHPC scripts consolidated into `TES_NbS_SDMs_CHPC_run.R`, driven by `SDM_START`/`SDM_END`/`SDM_SKIP_RUN_FILTER`; 20 qsubs consolidated into `sdms.qsub`. Originals retained until the consolidation is verified against one species. |
| 2026-12-03 | `CFG$clim_agg = "modal"` adopted as the only safe setting; `"single"` scrambles climate-simulation identity. |

## Decisions still open

These are flagged in the plan as needing a co-author conversation, and none has
been settled:

- **Is Madagascar in or out?** Currently handled inconsistently across the
  report, the draft and the code. A mainland-only paper with Madagascar as a
  companion may be stronger (plan §10).
- **Is water security part of the story?** It is in the draft's abstract and
  introduction; nothing in the analysis touches hydrology. Either add a
  water-relevant analysis or remove the framing (plan §10, §9).
- **Ecosystem services: earn the claim or drop it** (plan §4). The §6.4 outputs
  above make "earn it" much cheaper than it looked.
- **Model the 10–24-cell species with ensembles of small models?** These are
  4,827 pool species, mostly Cape endemics. The option would be a separate
  tier, considered after the ≥ 25-cell v2 run finishes. See design doc Q2.
- **Target journal.** Plan §9 recommends writing for *Journal of Applied
  Ecology* or *Ecological Solutions and Evidence* rather than aiming higher and
  being desk-rejected downwards.

---

## If you are picking this up cold

1. Read `manuscript-review-and-plan.md` §1, §3, §4 and §12 — about fifteen
   minutes, and it is the whole argument.
2. Check whether the binarisation above has finished
   (`Output/Binarisation_log.csv`).
3. The single highest-value piece of outstanding work that needs no new data is
   plan §6.1 — the warming-gradient figure and the threshold statements. All
   five warming levels are already computed and only +2 °C is used in the
   draft.
