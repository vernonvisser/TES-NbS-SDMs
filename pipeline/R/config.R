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
    occ_dir       = "C:/sdm_v2/occurrences", # v2 cleaned occurrences (design Q5)
    pred_dir      = "C:/sdm_v2/predictors", # v2 stacks: soil and Accessibility
                                            # rebuilt (build_predictors.R)
    rastNA        = "C:/sdm_v2/predictors/template.tif",  # v2 template, cells
                                            # >= 25% land, cell IDs
    rast_back     = "C:/sdm_v2/rast_back.tif", # v2 target-group counts (Q5, Q10)
    scenario_file = "Output/Predictors/scenario_names.csv",
    quality_file  = "Output/Species_model_quality.csv",  # v1, timing set only
    species_file  = "Output/Species_list/Species_list_scenarios.csv",
    species_set   = "all",      # "timing" (step 1), "pilot" (step 2), "all" (step 3)

    ## ---- climate simulations (design Q7) ----------------------------------
    drop_models   = "HadGEM2-ES",           # matched against scenario names (Q7)
    # ensemble members rated "bad" for modelling by the CSAG dataset providers
    # (docs/tables-bias-corrected-dataset_nov2026.xlsx, sheet "Table 2 updated",
    # column G); exact scenario names, both RCPs (design Q16, 2026-12-21)
    drop_scenarios = c("CCCma-CanRCM4.r2-CCCma-CanESM2.r1i1p1",
                       "SMHI-RCA4.v1-CCCma-CanESM2.r1i1p1",
                       "SMHI-RCA4.v1-CSIRO-QCCCE-CSIRO-Mk3-6-0.r1i1p1",
                       "SMHI-RCA4.v1-IPSL-IPSL-CM5A-MR.r1i1p1",
                       "SMHI-RCA4.v1-MIROC-MIROC5.r1i1p1",
                       "SMHI-RCA4.v1-NCC-NorESM1-M.r1i1p1",
                       "SMHI-RCA4.v1-NOAA-GFDL-GFDL-ESM2M.r1i1p1",
                       "UQAM-CRCM5.v1-CCCma-CanESM2.r1i1p1"),
    levels        = c("1.0", "1.5", "2.0", "3.0", "4.0"),
    baseline      = "1.0",
    expected_sims = c(`1.0` = 21, `1.5` = 21, `2.0` = 21, `3.0` = 11, `4.0` = 10),  # Q7, Q16

    ## ---- data rules (design Q2, Q10, C2) -----------------------------------
    min_pres      = 25,         # de-duplicated presences, one per cell
    fit_cultivated = FALSE,     # wild records only; planting models from
                                # cultivated records are a later stage (Q8)
    buffer_m      = 500000,     # geodesic distance from nearest presence
    background    = "target_group",  # or "uniform" (sensitivity test)

    ## ---- model (design section 3, Q1, Q13) ---------------------------------
    features      = "lqp",
    reg_grid      = c(0.5, 1, 2, 4, 8),   # design Q13 (coarse grid, 2026-12-17)
    aicc_check    = FALSE,      # AICc selection as well (pilot sensitivity, Q13);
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
