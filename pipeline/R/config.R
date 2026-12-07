#******************************************************************************
### v2 pipeline configuration
#******************************************************************************
# Every modelling choice recorded in docs/sdm-pipeline-design.md lives here, so
# a change to one is a change to one line, and targets re-runs exactly what
# depends on it. Paths are relative to the repository root, which holds the
# Data/ and Output/ junctions into Dropbox.
#******************************************************************************

pipeline_config <- function() {
  list(
    ## ---- locations ---------------------------------------------------------
    root          = normalizePath("..", winslash = "/"),   # repo root
    out_dir       = "C:/sdm_v2/species",    # per-species products (local disk)
    occ_dir       = "Output/Occurrences",   # STAND-IN: v1 cleaned occurrences,
                                            # until the fresh download exists
    pred_dir      = "Output/Predictors",
    rastNA        = "Output/rastNA.tif",    # 0.25 deg template, cell IDs
    rast_back     = "Output/rast_back.tif", # STAND-IN target-group counts (v1);
                                            # to be rebuilt from v2 occurrences
    scenario_file = "Output/Predictors/scenario_names.csv",
    quality_file  = "Output/Species_model_quality.csv",  # v1, timing set only
    species_file  = "Output/Species_list/Species_list_scenarios.csv",
    species_set   = "pilot",    # "timing" (step 1), "pilot" (step 2), "all" (step 3)

    ## ---- climate simulations (design Q7) ----------------------------------
    drop_models   = "HadGEM2-ES",           # matched against scenario names
    levels        = c("1.0", "1.5", "2.0", "3.0", "4.0"),
    baseline      = "1.0",
    expected_sims = c(`1.0` = 36, `1.5` = 36, `2.0` = 35, `3.0` = 22, `4.0` = 14),

    ## ---- data rules (design Q2, Q10, C2) -----------------------------------
    min_pres      = 25,         # de-duplicated presences, one per cell
    buffer_m      = 500000,     # geodesic distance from nearest presence
    background    = "target_group",  # or "uniform" (sensitivity test)

    ## ---- model (design section 3, Q1, Q13) ---------------------------------
    features      = "lqp",
    reg_grid      = c(0.5, 1, 1.5, 2, 3, 4, 6, 8),   # design Q13
    aicc_check    = TRUE,       # AICc selection as well (pilot sensitivity, Q13);
                                # FALSE for the full run
    corcut        = 0.7,        # covsel collinearity cut-off
    force_vars    = "Accessibility",
    zero_vars     = "Accessibility",   # set to 0 for every projection

    ## ---- cross-validation (design section 3, B3) ---------------------------
    folds_try     = c(5, 4, 3),   # design Q14
    min_pres_fold = 5,          # design Q14
    block_size_m  = 50000,
    cv_iterations = 50,
    seed          = 1
  )
}
