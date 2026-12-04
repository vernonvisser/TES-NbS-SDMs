---
description: Regenerate a complete family of rasters or a figure, without creating another mixed-vintage set
argument-hint: "<family, e.g. 'loss_fuels_native' or 'Figure_bivar_persist_gainloss'>"
---

Regenerate: **$ARGUMENTS**

## The rule this command exists to enforce

`Output/Rasters_for_figures/` is already internally inconsistent because
individual layers were regenerated one at a time across several runs in 2026.
`loss_agrofor_1.5_native.tif` is three weeks newer than the 2.0/3.0/4.0 layers
it is plotted beside.

**Never regenerate one layer. Regenerate the whole family** — all warming
levels, and all pools if the figure uses more than one.

A family is `<metric>_<group>_*_<pool>` across the warming levels
`1`/`1.5`/`2.0`/`3.0`/`4.0`. See `docs/DATA.md` for the naming scheme.

## Method

1. **Inventory first.** List every file in the family and report their mtimes
   in a small table. This usually reveals the inconsistency and sometimes shows
   the work is unnecessary.

2. **Identify the producing script.** `docs/CODEMAP.md` §5–6:
   - the `agrofor*`, `cash_crops` and TDWG use-category families →
     `Code/Claire_NbS_scenarios.R`, or `..._nat_alien_combined.R` for `_allspp`
   - the main NbS-type families → `Code/Measures_of_change.R` (note there are
     two versions; establish which is canonical before running either)
   - figures → `Code/Figures.R`
   All of them source `Code/Get_measures_of_change.R`.

3. **Check the inputs are current.** If the binary rasters have changed since
   the family was last built — see `Output/Binarisation_log.csv` — the whole
   family is stale, not just the layers with old mtimes.

4. **Do not overwrite in place on the first attempt.** Write to a new
   subdirectory, compare against the existing layers (`terra::global()` on the
   difference, or a quick summary of the distribution), and only then replace.
   The existing rasters are the product of months of compute and are not
   reproducible in a session if something goes wrong.

5. **Confirm before deleting anything.** Ask the user before replacing existing
   files.

## Afterwards

- Report every file written, with its new mtime, and confirm the family is now
  internally consistent.
- Note anything that changed materially against the previous version — a
  figure that looks different is information, not an error to hide.
- If the family feeds a manuscript figure, say which, so the figure gets
  rebuilt too.
