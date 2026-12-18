#******************************************************************************
### TES-NbS SDM pipeline v2
#******************************************************************************
# Specification: docs/sdm-pipeline-design.md. Run from this folder:
#   setwd("pipeline"); targets::tar_make()
# The store lives on local disk (see _targets.yaml), never in Dropbox.
#
# Current stage: build step 2 (pilot, cfg$species_set). The species list is the
# ~150-species pilot; occurrences and the target-group raster come from the v2
# occurrence stage (R/occurrences.R). WCVP native status and corrected pool
# flags come from the status stage (R/status.R); the full run selects species
# from them. Post-processing and null models are added as later stages.
#******************************************************************************

library(targets)
library(tarchetypes)

# Arrow sizes its thread pool from these (default: one thread per core) in
# every crew worker, which inherits this environment; with 10 workers scanning
# the GBIF Parquet at once, uncapped pools oversubscribe the laptop.
Sys.setenv(OMP_NUM_THREADS = "2", OMP_THREAD_LIMIT = "2")

tar_option_set(
  packages   = c("terra", "sf", "maxnet", "blockCV", "covsel"),
  format     = "rds",
  memory     = "transient",
  garbage_collection = TRUE,
  error      = "continue",
  controller = crew::crew_controller_local(
    workers = as.integer(Sys.getenv("SDM_WORKERS", "10")),
    seconds_idle = 60,
    crashes_max = 10,
    # worker stdout/stderr, so a crashed worker leaves a reason behind
    options_local = crew::crew_options_local(log_directory = "C:/sdm_v2/crew_logs"))
)

tar_source("R")

# Credentials live in .Renviron at the repository root (docs/SECURITY.md); R
# only reads the one in the working directory, which here is pipeline/.
if (file.exists("../.Renviron")) readRenviron("../.Renviron")

## ---- Occurrence stage (design Q5, Q8; R/occurrences.R) ----------------------
# Settings in occ_config(), separate from pipeline_config(). Downloads are
# frozen after the first successful run (cue "never"), and GBIF submission
# also needs SDM_GBIF_SUBMIT=yes. The SDM targets below read its outputs
# (cfg$occ_dir, cfg$rast_back).
occ_pkgs <- c("rgbif", "BIEN", "arrow", "dplyr", "CoordinateCleaner", "terra", "sf")
never    <- tar_cue(mode = "never")
occurrence_targets <- list(
  tar_target(occ_cfg, occ_config()),
  tar_target(occ_candidates_tbl, occ_candidates(occ_cfg)),
  tar_target(cand_names, match_names(occ_candidates_tbl$name),
             packages = occ_pkgs, deployment = "main"),
  tar_target(occ_species, occ_species_table(cand_names, occ_candidates_tbl)),
  tar_target(gbif_sub_extent, gbif_submit(occ_species$speciesKey[!occ_species$planting],
                                          "extent", occ_cfg),
             packages = occ_pkgs, deployment = "main", cue = never),
  tar_target(gbif_sub_global, gbif_submit(occ_species$speciesKey[occ_species$planting],
                                          "global", occ_cfg),
             packages = occ_pkgs, deployment = "main", cue = never),
  tar_target(gbif_extent, gbif_fetch(gbif_sub_extent, occ_cfg), format = "file",
             packages = occ_pkgs, deployment = "main", cue = never),
  tar_target(gbif_global, gbif_fetch(gbif_sub_global, occ_cfg), format = "file",
             packages = occ_pkgs, deployment = "main", cue = never),
  tar_target(bien_raw, bien_download(occ_cfg), format = "file",
             packages = occ_pkgs, deployment = "main", cue = never),
  tar_target(bien_names, match_names(unique(
               arrow::read_parquet(bien_raw, col_select = "scrubbed_species_binomial")[[1]])),
             packages = occ_pkgs, deployment = "main"),
  tar_target(occ_batch, occ_batches(occ_species, occ_cfg), iteration = "list"),
  tar_target(occ_clean, clean_batch(occ_batch, gbif_extent, gbif_global, bien_raw,
                                    bien_names, occ_cfg),
             pattern = map(occ_batch), iteration = "list", packages = occ_pkgs),
  tar_target(occ_summary, {
    f <- file.path(dirname(occ_cfg$out_dir), "occurrence_summary.csv")
    s <- do.call(rbind, lapply(occ_clean, `[[`, "summary"))
    utils::write.csv(s, f, row.names = FALSE)
    nm <- file.path(dirname(occ_cfg$out_dir), "name_matching.csv")
    utils::write.csv(rbind(cbind(list = "candidates", cand_names),
                           cbind(list = "bien", bien_names)), nm, row.names = FALSE)
    c(f, nm)
  }, format = "file"),
  tar_target(rast_back_v2, make_rast_back(
    do.call(rbind, lapply(occ_clean, `[[`, "cell_counts")), occ_cfg),
    format = "file", packages = occ_pkgs)
)

## ---- Native status and pool flags (design Q9, Q12; R/status.R) -------------
# WCVP native status for every occurrence-stage species, corrected PROTA / BGCI
# pool flags, and the per-pixel inputs for the Q9 sensitivity. Writes to
# status_config()$out_dir. The v1 list, PROTA and BGCI files are tracked so an
# edit to any of them re-runs it.
status_targets <- list(
  tar_target(status_overrides, "status_overrides.csv", format = "file"),
  tar_target(status_concepts, "status_concepts.csv", format = "file"),
  tar_target(status_inputs, {
    sc <- status_config()
    srp(unlist(sc[c("v1_list", "prota_spp", "prota_uses", "bgci_file", "rastNA")]))
  }, format = "file"),
  # names the study-area records are filed under (records-based status rule)
  tar_target(record_names_tbl,
             record_names(gbif_extent, gbif_global, bien_raw, bien_names, occ_species,
                          status_config()),
             packages = c("arrow", "dplyr", "terra")),
  tar_target(status_files, {
    status_inputs
    species_status(occ_species, cand_names, record_names_tbl,
                   utils::modifyList(status_config(), list(overrides = status_overrides,
                                                           concepts  = status_concepts)))
  }, format = "file", packages = c("terra", "sf"))
)

list(
  occurrence_targets,
  status_targets,
  tar_target(cfg, pipeline_config()),
  tar_target(scenario_file, rp(cfg, cfg$scenario_file), format = "file"),
  tar_target(stacks, stack_table(cfg, scenario_file)),

  tar_target(tune_subset, tune_subset_sims(cfg, scenario_file, stacks)),
  tar_target(pilot_file, "pilot_species.csv", format = "file"),
  tar_target(species, {
    occ_summary   # species need a v2 occurrence file
    switch(cfg$species_set,
           timing = timing_species(cfg, cand_names),
           pilot  = pilot_species(cfg, cand_names, pilot_file),
           all    = if (identical(Sys.getenv("SDM_FULL_RUN"), "yes"))
                        pool_species(cfg, status_files)
                      else stop("full run needs SDM_FULL_RUN=yes (design section 7)"))
  }),

  # occ_summary and rast_back_v2 are referenced so that re-cleaning or a new
  # target-group raster re-runs the models (the files are read by path).
  tar_target(prep, { occ_summary; rast_back_v2; sdm_prep(species, cfg, stacks) },
             pattern = map(species), iteration = "list"),
  tar_target(tune, sdm_tune(prep, cfg, stacks, tune_subset),
             pattern = map(prep), iteration = "list"),
  tar_target(proj, sdm_fit_project(prep, tune, cfg, stacks),
             pattern = map(prep, tune), iteration = "list"),
  tar_target(bin, sdm_binary(proj, tune, cfg, stacks),
             pattern = map(proj, tune), iteration = "list"),
  tar_target(summary_row, sdm_summary(prep, tune, proj, bin, cfg),
             pattern = map(prep, tune, proj, bin)),

  tar_target(model_summary, {
    dir.create(cfg$out_dir, recursive = TRUE, showWarnings = FALSE)
    f <- file.path(dirname(cfg$out_dir), "model_summary.csv")
    utils::write.csv(summary_row, f, row.names = FALSE)
    f
  }, format = "file")
)
