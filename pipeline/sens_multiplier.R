#******************************************************************************
### Pilot sensitivity: does the multiplier choice change the projections?
#******************************************************************************
# Design Q13 (AICc sensitivity) and section 7 (tuning-subset check).
# Re-projects pilot species at an alternative multiplier -- the AICc choice,
# and the 12-stack-subset choice -- wherever it differs from the main rule,
# using the same accessible-area domain and three-state rules (Q4), and
# compares retained / lost / novel / gained shares with the main run.
#
# Reads:  the targets store (prep, tune, cfg, stacks) -- read only; never
#         rebuilds anything.
# Writes: C:/sdm_v2/sens_<rule>/<species>/ rasters,
#         C:/sdm_v2/sens_multiplier.csv (one row per species x rule x level).
#
# Run from pipeline/:  Rscript sens_multiplier.R
#******************************************************************************

suppressMessages(library(targets))
tar_source("R")
cfg    <- tar_read(cfg)
stacks <- tar_read(stacks)
prep   <- tar_read(prep)
tune   <- tar_read(tune)
main   <- read.csv(file.path(dirname(cfg$out_dir), "model_summary.csv"))
names(prep) <- vapply(prep, `[[`, "", "species")
names(tune) <- vapply(tune, `[[`, "", "species")

#' The tune object as if `m` had been selected: thresholds and CV metrics at m.
retune <- function(t, m) {
  cv  <- t$cv[t$cv$regmult == m, ]
  thr <- stats::aggregate(thr ~ sim, cv, mean, na.rm = TRUE)
  b   <- t$by_regmult[t$by_regmult$regmult == m, ]
  t$regmult <- m; t$auc <- b$auc; t$boyce <- b$boyce; t$or10 <- b$or10
  t$thresholds <- stats::setNames(thr$thr, thr$sim)
  t
}

jobs <- do.call(rbind, lapply(c("aicc", "subset"), function(rule) {
  col <- paste0("regmult_", rule)
  d <- main[!is.na(main[[col]]) & main[[col]] != main$regmult, ]
  if (nrow(d)) data.frame(species = d$species, rule = rule, m = d[[col]]) else NULL
}))
cat(nrow(jobs), "re-projections:", paste(names(table(jobs$rule)), table(jobs$rule), collapse = ", "), "\n")

run_one <- function(k) {
  j <- jobs[k, ]
  c2 <- cfg; c2$out_dir <- file.path(dirname(cfg$out_dir), paste0("sens_", j$rule))
  t2 <- retune(tune[[j$species]], j$m)
  out <- tryCatch({
    pr <- sdm_fit_project(prep[[j$species]], t2, c2, stacks)
    bn <- sdm_binary(pr, t2, c2, stacks)
    data.frame(species = j$species, rule = j$rule, regmult = j$m, level = c2$levels,
               present = bn$present, retained = bn$retained, lost = bn$lost,
               novel = bn$novel, gained = bn$gained, error = NA)
  }, error = function(e) data.frame(species = j$species, rule = j$rule,
                                    regmult = j$m, level = NA, present = NA,
                                    retained = NA, lost = NA, novel = NA,
                                    gained = NA, error = conditionMessage(e)))
  out
}

workers <- as.integer(Sys.getenv("SDM_WORKERS", "12"))
cl <- parallel::makeCluster(workers)
parallel::clusterEvalQ(cl, { suppressMessages({ library(terra); library(maxnet) }); NULL })
parallel::clusterExport(cl, c("jobs", "cfg", "stacks", "prep", "tune", "retune",
                              ls(pattern = "^(sdm_|domain_|mess_|write_|sim_|load_|stack_|fit_|skip|rp)")))
res <- parallel::parLapplyLB(cl, seq_len(nrow(jobs)), run_one)
parallel::stopCluster(cl)

res <- do.call(rbind, res)
f <- file.path(dirname(cfg$out_dir), "sens_multiplier.csv")
utils::write.csv(res, f, row.names = FALSE)
cat("written", f, "; errors:", sum(!is.na(res$error)), "\n")
