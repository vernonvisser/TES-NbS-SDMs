---
description: Re-read the plan and report where the work actually stands against it, from the files rather than from STATUS.md
---

Reconcile the plan with reality.

`docs/STATUS.md` is maintained by hand and goes stale. This command checks it
against the filesystem.

## Method

1. Read `docs/manuscript-review-and-plan.md` §10 (the sequenced plan) and
   `docs/STATUS.md`.

2. For each step in phases 1–4, look for the evidence on disk rather than
   trusting the status table:

   | Step | Evidence |
   |---|---|
   | §5.1 null model | `Output/Null_models/nullA_*`, `nullB_*`, `nullC_*` and their mtimes |
   | §5.2 niche truncation | a global GBIF pull for alien species; a per-species truncation index |
   | §5.3 Boyce / occurrence sensitivity | results recomputed on a filtered species subset |
   | §5.3 MESS audit | masked fraction per type per warming level |
   | §6.1 warming gradient | anything using +3 and +4 °C, not only +2 |
   | §6.2 implementation domain | a land-cover or WDPA mask applied |
   | §6.3 species-level correlates | a species-level model of area change |
   | §6.4 service-specific option space | the TDWG-category families in `Output/Rasters_for_figures/` |
   | §7 typology fixes | growth-form filter and country-level nativity in `Code/Allocating_species_to_NbS_groups.R` |
   | §8 inconsistencies | each of the ten items |

3. Check the two gating conditions:
   - **Binarisation** — `Output/Binarisation_log.csv`. Until it is complete,
     everything downstream is provisional.
   - **Vintage** — anything in `Output/` older than the binarisation fix was
     computed on an incomplete species set.

4. Note where the evidence and `STATUS.md` disagree, in both directions —
   work recorded as done that has no output, and work done that is not
   recorded. The second is common here: §6.4 was substantially complete for
   months before anyone noticed.

## Output

- A short table: plan step → recorded state → actual evidence → agree?
- The three things that are genuinely blocking, in order.
- The highest-value piece of work that needs no new data.
- Offer to update `docs/STATUS.md` with the corrections. Do not edit it without
  asking — it carries decisions, not just status.
