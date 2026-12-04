#******************************************************************************
### TES-NbS SDM pipeline v2
#******************************************************************************
# Specification: docs/sdm-pipeline-design.md. Run from this folder:
#   setwd("pipeline"); targets::tar_make()
# The store lives on local disk (see _targets.yaml), never in Dropbox.
#
# Current stage: build step 1 (timing). The species list is the 10-species
# timing set and occurrences are the v1 cleaned files (STAND-IN; see
# R/config.R). The occurrence download, WCVP status, corrected flags,
# post-processing and null models are added as later stages.
#******************************************************************************

library(targets)
library(tarchetypes)

tar_option_set(
  packages   = c("terra", "sf", "maxnet", "blockCV", "covsel"),
  format     = "rds",
  memory     = "transient",
  garbage_collection = TRUE,
  error      = "continue",
  controller = crew::crew_controller_local(
    workers = as.integer(Sys.getenv("SDM_WORKERS", "10")),
    seconds_idle = 60)
)

tar_source("R")

list(
  tar_target(cfg, pipeline_config()),
  tar_target(scenario_file, rp(cfg, cfg$scenario_file), format = "file"),
  tar_target(stacks, stack_table(cfg, scenario_file)),

  tar_target(species, timing_species(cfg)),

  tar_target(prep, sdm_prep(species, cfg, stacks),
             pattern = map(species), iteration = "list"),
  tar_target(tune, sdm_tune(prep, cfg, stacks),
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
