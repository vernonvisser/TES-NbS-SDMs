#******************************************************************************
### Pilot sensitivity: does the multiplier choice within the one-SE band matter?
#******************************************************************************
# Design Q13. The CV surface is flat: most pilot species have several
# multipliers that the selection rule cannot tell apart (OR10 within one SE of
# the lowest, then AUC within one SE of the best). The rule takes the highest of
# these. This script re-projects each pilot species at two alternatives,
# wherever they differ from the selected multiplier:
#   band_low -- the lowest multiplier in that tied set (the opposite end of
#               the band the rule chooses from);
#   coarse5  -- the multiplier the same rule picks on the grid 0.5, 1, 2, 4, 8
#               (candidate cheaper grid for the full run).
# Same accessible-area domain and three-state rules (Q4); thresholds and CV
# metrics are those of the alternative multiplier.
#
# Reads:  the targets store (prep, tune, cfg, stacks) -- read only; never
#         rebuilds anything.
# Writes: C:/sdm_v2/sens_<rule>/<species>/ rasters,
#         C:/sdm_v2/sens_band.csv (one row per species x rule x level).
#
# Run from pipeline/:  Rscript sens_regmult_band.R
#   SDM_SENS_N=2 runs only the first two jobs (smoke test).
#******************************************************************************

suppressMessages(library(targets))
tar_source("R")
cfg    <- tar_read(cfg)
stacks <- tar_read(stacks)
prep   <- tar_read(prep)
tune   <- tar_read(tune)
names(prep) <- vapply(prep, `[[`, "", "species")
names(tune) <- vapply(tune, `[[`, "", "species")
coarse_grid <- c(0.5, 1, 2, 4, 8)

#' The tied set of the Q13 rule: multipliers whose OR10 is within one SE of
#' the lowest and whose AUC is within one SE of the best among those.
band <- function(cv) {
  b  <- select_regmult(cv)$by_regmult
  ok <- b[!is.na(b$or10) & !is.na(b$auc), ]
  se0  <- function(x) ifelse(is.na(x), 0, x)
  low  <- ok[which.min(ok$or10), ]
  tied <- ok[ok$or10 <= low$or10 + se0(low$or10_se) + 1e-9, ]
  top  <- tied[which.max(tied$auc), ]
  tied$regmult[tied$auc >= top$auc - se0(top$auc_se) - 1e-9]
}

#' The tune object as if `m` had been selected: thresholds and CV metrics at m.
retune <- function(t, m) {
  cv  <- t$cv[t$cv$regmult == m, ]
  thr <- stats::aggregate(thr ~ sim, cv, mean, na.rm = TRUE)
  b   <- t$by_regmult[t$by_regmult$regmult == m, ]
  t$regmult <- m; t$auc <- b$auc; t$boyce <- b$boyce; t$or10 <- b$or10
  t$thresholds <- stats::setNames(thr$thr, thr$sim)
  t
}

jobs <- do.call(rbind, lapply(tune, function(t) {
  if (t$status != "ok") return(NULL)
  sel <- t$regmult
  b   <- band(t$cv)
  stopifnot(sel == max(b))                         # rule takes the top of the band
  cg  <- select_regmult(t$cv[t$cv$regmult %in% coarse_grid, ])$by_regmult
  cg  <- cg$regmult[cg$selected]
  alt <- c(band_low = min(b), coarse5 = cg)
  alt <- alt[alt != sel]
  if (!length(alt)) return(NULL)
  data.frame(species = t$species, rule = names(alt), m = unname(alt), sel = sel,
             band_n = length(b))
}))
rownames(jobs) <- NULL
n_test <- as.integer(Sys.getenv("SDM_SENS_N", "0"))
if (n_test > 0) jobs <- jobs[seq_len(min(n_test, nrow(jobs))), ]
cat(nrow(jobs), "re-projections:", paste(names(table(jobs$rule)), table(jobs$rule), collapse = ", "), "\n")

run_one <- function(k) {
  j <- jobs[k, ]
  c2 <- cfg; c2$out_dir <- file.path(dirname(cfg$out_dir), paste0("sens_", j$rule))
  t2 <- retune(tune[[j$species]], j$m)
  tryCatch({
    pr <- sdm_fit_project(prep[[j$species]], t2, c2, stacks)
    bn <- sdm_binary(pr, t2, c2, stacks)
    data.frame(species = j$species, rule = j$rule, regmult = j$m, sel = j$sel,
               level = c2$levels, present = bn$present, retained = bn$retained,
               lost = bn$lost, novel = bn$novel, gained = bn$gained,
               cv_auc = t2$auc, cv_boyce = t2$boyce, cv_or10 = t2$or10, error = NA)
  }, error = function(e) data.frame(species = j$species, rule = j$rule,
                                    regmult = j$m, sel = j$sel, level = NA,
                                    present = NA, retained = NA, lost = NA,
                                    novel = NA, gained = NA, cv_auc = NA,
                                    cv_boyce = NA, cv_or10 = NA,
                                    error = conditionMessage(e)))
}

workers <- min(as.integer(Sys.getenv("SDM_WORKERS", "10")), nrow(jobs))
cl <- parallel::makeCluster(workers)
parallel::clusterEvalQ(cl, { suppressMessages({ library(terra); library(maxnet) }); NULL })
parallel::clusterExport(cl, c("jobs", "cfg", "stacks", "prep", "tune", "retune",
                              ls(pattern = "^(sdm_|domain_|mess_|write_|sim_|load_|stack_|fit_|skip|rp)")))
res <- parallel::parLapplyLB(cl, seq_len(nrow(jobs)), run_one)
parallel::stopCluster(cl)

res <- do.call(rbind, res)
f <- file.path(dirname(cfg$out_dir),
               if (n_test > 0) "sens_band_test.csv" else "sens_band.csv")
utils::write.csv(res, f, row.names = FALSE)
cat("written", f, "; errors:", sum(!is.na(res$error)), "\n")
