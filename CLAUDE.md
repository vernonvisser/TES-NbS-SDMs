# TES_NbS_SDMs

Species distribution models for the ~4,000 plant species underpinning
nature-based solutions (NbS) in southern Africa, and the post-processing that
turns them into option-space, turnover and null-model results for a manuscript
in preparation.

**Before proposing or doing any analysis work, read
[`docs/manuscript-review-and-plan.md`](docs/manuscript-review-and-plan.md).**
It is the authoritative plan: what the paper claims, what a reviewer will
attack, which analyses are outstanding, and in what order. §10 is the sequenced
plan; §12 is what to do first. Do not propose an analysis that contradicts it
without saying so explicitly.

| If you need | Read |
|---|---|
| What each script is, which are dead | [`docs/CODEMAP.md`](docs/CODEMAP.md) |
| Where the data and outputs live, file naming | [`docs/DATA.md`](docs/DATA.md) |
| What's done, what's outstanding, decisions taken | [`docs/STATUS.md`](docs/STATUS.md) |
| What a term means in this project | [`docs/GLOSSARY.md`](docs/GLOSSARY.md) |
| Credential incident, release checklist | [`docs/SECURITY.md`](docs/SECURITY.md) |

---

## Hard rules

1. **The SDMs are being rebuilt as v2; the v1 models are frozen.** The ~4,000
   v1 models fitted on the CHPC (`Output/Maxent_models/`) have errors that
   change the results (`docs/v1-bug-register.md`). They are rebuilt with a
   corrected `targets` pipeline run locally, as specified in
   [`docs/sdm-pipeline-design.md`](docs/sdm-pipeline-design.md), which records
   every modelling decision. Rules for this:
   - **Follow the design doc.** Don't change a modelling decision it records
     (tuning, thresholds, background, clamping, MESS, simulations, occurrence
     sources, native status) without asking and updating the doc.
   - **Never modify or refit the v1 models.** They are the comparison for the
     "robust to the corrected pipeline" sensitivity analysis. v2 writes to its
     own locations (targets store on local disk, final products in
     `Output/v2/`), never into `Output/Maxent_models/`.
   - **Build in the order the design doc gives:** time ~10 species, then the
     ~150-species pilot, then the full run. Don't launch the full run (days
     of compute) without the user's go-ahead.
   - v1 post-processing is still useful for diagnosing v1, but any number
     destined for the paper comes from v2.
2. **Never commit anything under `Data/`, `Output/` or `spatialData/`.** They
   are junctions into Dropbox holding tens of GB of rasters. `.gitignore`
   stops git walking into them — do not weaken it, and do not "fix" it by
   adding negation patterns.
3. **Never commit `Code/Admin/`** (grant applications, CVs, signed MOUs). It is
   excluded deliberately and must stay out.
4. **No credentials in tracked files, ever.** See `docs/SECURITY.md` — a live
   GBIF password was committed once already. Credentials go in `.Renviron`
   (gitignored) and are read with `Sys.getenv()`.
5. **Do not delete or overwrite anything in `Output/`** without being asked.
   Those rasters represent months of compute and are not reproducible in a
   session. Write new results to a new filename; if a family must be
   regenerated, regenerate the *whole* family (see trap 2 below).
6. **Don't rewrite old scripts to be tidy.** Most of `Code/` is a historical
   record of how the outputs were produced. Changing a script that generated an
   existing output silently breaks the provenance of that output. Add new
   scripts; leave the old ones alone unless explicitly asked.

---

## Running things

The project is R. Open `TES_NbS_SDMs.Rproj` in RStudio, or from a shell:

```bash
Rscript Code/<script>.R          # non-interactive
R --slave -f Code/<script>.R     # what the CHPC jobs use
```

If `Rscript` is not on PATH on Windows it is usually at
`C:\Program Files\R\R-<version>\bin\Rscript.exe`.

**Working directory is not consistent between scripts.** Getting it wrong
produces "file not found" on a path that plainly exists:

| Script | Run from | Why |
|---|---|---|
| `Code/Null_model_pool_size.R` | **repo root** | `CFG$proj_root = "."`, reads `Output/...` |
| `Code/Null_model_pool_size_tests.R` | **`Code/`** | line 13 is `source("Null_model_pool_size.R")`, a bare filename |
| Everything else | **repo root** | paths are `Code/...`, `Data/...`, `Output/...` |

Most scripts use `pacman::p_load()`, so a missing package installs itself on
first run rather than erroring. That is convenient and also means a typo in a
package name hangs rather than fails.

### The null model specifically

```r
source("Code/Null_model_pool_size.R")   # from the repo root
```

It caches species × pixel matrices to
`Output/Null_models/presence_matrices_<tag>.rds`. Building them is the only
slow step (~1–3 h single-threaded for the full set, less with `furrr`) and it
is cached, so you pay it once. The tag encodes region, climate aggregation,
presence threshold and validity threshold — **not** the NbS groupings, which
are applied afterwards as indices into the loaded matrix. So re-running with
different species groupings (plan §7) is cheap; changing how presence is
defined is not.

Set `max_species = 150` in the `CFG` block for a smoke test before committing
to a full run. Run `Code/Null_model_pool_size_tests.R` (from `Code/`) after any
edit to the metric or null-model functions — every line should print `TRUE`.

---

## Traps

These have each cost real time. Check them before trusting a number.

1. **`get_jaccard()` in `Get_measures_of_change.R` returns Jaccard
   SIMILARITY, not dissimilarity**, despite the name. Nothing downstream
   subtracts it from 1, so every `jaccard_*.tif` in `Output/Rasters_for_figures`
   is similarity: high = stable pool, low = high turnover.
   `Null_model_pool_size.R` treats `turnover` as *dissimilarity*. The two are
   on opposite conventions — check which the manuscript uses before comparing
   any numbers across them.
2. **`Output/Rasters_for_figures` is not internally consistent.** Layers were
   generated across several runs between March and May 2026; e.g.
   `loss_agrofor_1.5_native.tif` is three weeks newer than the 2.0/3.0/4.0
   layers in its own family. Regenerate a whole family, never one layer.
3. **`CFG$clim_agg = "single"` is unsafe.** Per the script's own comment, the
   MESS-masking step names output files by loop index rather than climate
   simulation number, so simulation identity is scrambled. `"modal"` (the
   default) aggregates over all 43 simulations and is immune. Do not switch to
   `"single"` to make something faster.
4. **Species 2509–2999 were missing their binary rasters.** The original
   binarisation loop had no error handling, was run in chunks by hand, and
   stopped at species 2509 (*Microchloa caffra*) on 2025-11-10. Any result
   produced before `Code/Binarise_missing_species.R` was run silently excluded
   those species. Check `Output/Binarisation_log.csv` and
   `Output/Null_models/incomplete_species_afr.csv` before comparing old and new
   numbers.
5. **Model quality is uneven.** 4,030 species passed AUC > 0.7, but 40% have
   Boyce < 0.5, 16% below 0.3, and 84 are negative — worse than random. The AUC
   filter is not a quality guarantee. Sensitivity analyses are outstanding
   (plan §5.3).
6. **Pool sizes differ by two orders of magnitude** between NbS types
   (restoration ≈ 2,287 vs afforestation-alien ≈ 34). Any raw comparison of
   turnover/gain/loss proportions across types is confounded. Use the null-model
   standardised effect sizes (plan §5.1), not the raw proportions.

---

## Conventions

- **Line endings are LF** in the repository (`.gitattributes`), because the
  CHPC and Google Cloud runs are Linux.
- Scripts use base-R assignment (`=`) and `pacman::p_load()`. Match the
  surrounding style rather than imposing tidyverse idioms.
- New analysis scripts go in `Code/`, carry a header comment block saying what
  they do, what they read and what they write, and are listed in
  `docs/CODEMAP.md` in the same commit.
- Anything genuinely superseded moves to `Code/Deprecated/` rather than being
  deleted, so the provenance chain stays intact.
- Commit messages: imperative, one line, naming the plan section where there is
  one, e.g. `Add Boyce sensitivity analysis (plan §5.3)`.

## Repository layout

Code only. The data lives in Dropbox and is wired in with directory junctions:

```
Code/                analysis scripts (tracked)
Code/Deprecated/     superseded scripts, kept for provenance (tracked)
docs/                plan and reference documentation (tracked)
.claude/             Claude Code settings, commands, agents (tracked)
Data/                junction -> Dropbox (NOT tracked)
Output/              junction -> Dropbox (NOT tracked)
spatialData/         junction -> Dropbox (NOT tracked)
```

Junction target: `C:\Users\Vernon\Dropbox\Work\SEEC\Research\TES_NbS`

**After a fresh clone the junctions do not exist** — git cannot carry
filesystem links. Recreate them before running anything (see `README.md`).
Without them every relative path resolves to nothing, and scripts fail in
confusing ways rather than cleanly.

**Never move this repo back into Dropbox.** Dropbox syncing `.git` internals is
what produced the `conflicted copy` scripts that made it impossible to tell
which version was canonical.

Commit `b708007` is the unmodified import of the original Dropbox folder.
Anything deleted during cleanup is recoverable from it.
