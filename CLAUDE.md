# TES_NbS_SDMs

Species distribution models for the plant species underpinning nature-based
solutions (NbS) in southern Africa, and the post-processing that turns them
into option-space, turnover and null-model results for a manuscript in
preparation.

**Read `docs/manuscript-review-and-plan.md` before proposing analysis work.**
It is the authoritative plan: what the paper claims, what a reviewer will
attack, which analyses are still outstanding, and in what order. Section 10 is
the sequenced plan; section 12 is what to do first.

## Repository layout

This repo holds **code only**. The data lives in Dropbox and is wired in with
Windows directory junctions:

```
Code/                analysis scripts (tracked)
docs/                the plan (tracked)
Data/                junction -> Dropbox (NOT tracked)
Output/              junction -> Dropbox (NOT tracked)
spatialData/         junction -> Dropbox (NOT tracked)
```

Junction target: `C:\Users\Vernon\Dropbox\Work\SEEC\Research\TES_NbS`

**After a fresh clone the junctions do not exist** — git cannot carry
filesystem links. Recreate them before running anything (see README.md).
Without them every relative path in the scripts resolves to nothing.

Never move this repo back into Dropbox. Dropbox syncing `.git` internals is
what produced the `conflicted copy` scripts that made it impossible to tell
which version was canonical.

## Running things

The SDMs themselves are **done** and will not be re-run. ~4,000 species were
fitted on the CHPC; `Output/Maxent_models/` holds the binary and continuous
projections at +1, +1.5, +2, +3 and +4 °C, 43 climate simulations each. All
remaining work is post-processing of those rasters.

Working directory matters, and is not consistent between scripts:

| Script | Run from | Why |
|---|---|---|
| `Code/Null_model_pool_size.R` | repo root | `CFG$proj_root = "."`, reads `Output/...` |
| `Code/Null_model_pool_size_tests.R` | `Code/` | line 13 is `source("Null_model_pool_size.R")`, a bare filename |

The null model caches species × pixel matrices to
`Output/Null_models/presence_matrices_<tag>.rds`. The build is the only slow
step (~1–3 h single-threaded for the full species set) and the tag encodes
region, climate aggregation, presence threshold and validity threshold — **not**
the NbS groupings, which are applied afterwards as indices into the loaded
matrix. So changing the species groupings (section 7 of the plan) is cheap to
re-run; changing how presence is defined is not. Set `max_species = 150` in
`CFG` for a smoke test first.

## Known issues to be aware of

- **`get_jaccard()` in `Get_measures_of_change.R` returns Jaccard SIMILARITY**,
  not dissimilarity, despite its name. Nothing downstream subtracts it from 1,
  so every `jaccard_*.tif` in `Output/Rasters_for_figures` is similarity: high
  = stable pool, low = high turnover. `Null_model_pool_size.R` treats
  `turnover` as dissimilarity. Check which convention the manuscript uses
  before comparing any numbers across the two.
- Outputs in `Output/Rasters_for_figures` were generated across several runs
  between March and May 2026 and are not internally consistent — e.g.
  `loss_agrofor_1.5_native.tif` is three weeks newer than the 2.0/3.0/4.0
  layers in its own family. Regenerate a whole family rather than one layer.
- `CFG$clim_agg = "single"` is unsafe: per the script's own comment, the
  MESS-masking step names output files by loop index rather than climate
  simulation number, so simulation identity is scrambled. `"modal"` (the
  default) aggregates over all simulations and is immune.
- Model quality is uneven: 4,030 species passed AUC > 0.7, but 40% have
  Boyce < 0.5 and 84 are negative. Sensitivity analyses on this are outstanding
  (plan §5.3).

## Conventions

- Don't commit rasters, `.rds`, or anything under `Data/`, `Output/` or
  `spatialData/`. `.gitignore` enforces this; don't weaken it.
- `Code/Admin/` (grant applications, CVs, signed MOUs) is deliberately excluded
  from the repo and must stay out.
- Line endings are LF in the repository (`.gitattributes`), because the CHPC
  and Google Cloud runs are Linux.
- Commit `b708007` is the unmodified import of the original Dropbox folder.
  Anything deleted during cleanup is recoverable from it.
