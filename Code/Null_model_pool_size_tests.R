###############################################################################
#  Unit tests for the metric engine in Null_model_pool_size.R
#  ---------------------------------------------------------------------------
#  Runs on synthetic data only: no rasters, no terra, just Matrix + base R.
#  Run it after any edit to the metric or null-model functions.
#
#    Rscript Null_model_pool_size_tests.R
#
#  All lines should report TRUE.
###############################################################################

options(nullmodel.skip_run = TRUE)     # stop the main script from executing
source("Null_model_pool_size.R")

set.seed(1)
ok_all <- TRUE
check <- function(label, ok) {
  ok_all <<- ok_all && isTRUE(ok)
  cat(sprintf("%-58s %s\n", label, isTRUE(ok)))
}

## ---------------------------------------------------------------------------
## synthetic presence data
## ---------------------------------------------------------------------------
npix <- 120; nspp <- 60
Bd <- matrix(rbinom(npix * nspp, 1, 0.25), npix, nspp)
Fd <- Bd
flip <- matrix(runif(npix * nspp) < 0.15, npix, nspp)
Fd[flip] <- 1 - Fd[flip]

mats <- list(B  = Matrix::Matrix(Bd, sparse = TRUE) * 1,
             Fu = Matrix::Matrix(Fd, sparse = TRUE) * 1,
             BF = Matrix::Matrix(Bd * Fd, sparse = TRUE) * 1,
             V  = NULL)

## ---------------------------------------------------------------------------
## 1. the sparse matrix product reproduces brute-force subset row sums
## ---------------------------------------------------------------------------
draws <- list(sample(nspp, 10), sample(nspp, 25), sample(nspp, 3))
cnt <- count_draws(mats, draws)
ok <- TRUE
for (k in seq_along(draws)) {
  S <- draws[[k]]
  ok <- ok &&
    isTRUE(all.equal(as.numeric(cnt$b[, k]), rowSums(Bd[, S, drop = FALSE]))) &&
    isTRUE(all.equal(as.numeric(cnt$f[, k]), rowSums(Fd[, S, drop = FALSE]))) &&
    isTRUE(all.equal(as.numeric(cnt$p[, k]), rowSums((Bd * Fd)[, S, drop = FALSE])))
}
check("count_draws matches brute force", ok)

## ---------------------------------------------------------------------------
## 2. metric identities
## ---------------------------------------------------------------------------
S <- draws[[2]]
b <- rowSums(Bd[, S, drop = FALSE])
f <- rowSums(Fd[, S, drop = FALSE])
p <- rowSums((Bd * Fd)[, S, drop = FALSE])
m <- metrics_from_counts(b, f, p)
check("persistence + loss_prop == 1",
      all.equal(m$persistence + m$loss_prop, rep(1, npix), check.attributes = FALSE))
check("gain_prop - loss_prop == rich_chg_rel",
      all.equal(m$gain_minus_loss, m$rich_chg_rel, check.attributes = FALSE))
check("turnover == 1 - Jaccard similarity",
      all.equal(as.numeric(m$turnover), as.numeric(1 - p / (b + f - p))))

## ---------------------------------------------------------------------------
## 3. degenerate pixels return NA, not Inf / NaN
## ---------------------------------------------------------------------------
m2 <- metrics_from_counts(c(0, 5, 0), c(3, 5, 0), c(0, 4, 0))
check("b = 0 -> persistence/loss NA", is.na(m2$persistence[1]) && is.na(m2$loss_prop[1]))
check("b = 0 but f > 0 -> turnover defined (= 1)",
      isTRUE(all.equal(m2$turnover[1], 1)))
check("empty pixel -> turnover NA", is.na(m2$turnover[3]))

## ---------------------------------------------------------------------------
## 4. observed_metrics agrees with the direct computation
## ---------------------------------------------------------------------------
o <- observed_metrics(mats, S)
check("observed_metrics == direct computation",
      all.equal(o$turnover, as.numeric(m$turnover)))

## ---------------------------------------------------------------------------
## 5. streaming accumulator == exact mean / sd / SES
## ---------------------------------------------------------------------------
obs <- o$turnover
dl  <- replicate(200, sample(nspp, length(S)), simplify = FALSE)
acc <- new_accumulator(npix)
allv <- matrix(NA_real_, npix, length(dl))
for (ch in split(seq_along(dl), ceiling(seq_along(dl) / 37))) {
  cc  <- count_draws(mats, dl[ch])
  nmv <- metrics_from_counts(cc$b, cc$f, cc$p)
  acc <- acc_update(acc, nmv$turnover, obs)
  allv[, ch] <- nmv$turnover
}
fin <- acc_finalise(acc, obs)
em <- apply(allv, 1, mean, na.rm = TRUE)
es <- apply(allv, 1, stats::sd, na.rm = TRUE)
check("accumulator null mean exact", all.equal(fin$null_mean, em, tolerance = 1e-8))
check("accumulator null sd exact",   all.equal(fin$null_sd,   es, tolerance = 1e-8))
check("accumulator SES exact",       all.equal(fin$ses, (obs - em) / es, tolerance = 1e-8))
check("rank-based p in (0, 1]",      all(fin$p > 0 & fin$p <= 1, na.rm = TRUE))

## ---------------------------------------------------------------------------
## 6. the pool-size effect the null model exists to remove is detectable:
##    the sampling variance of a compositional metric shrinks as n grows
## ---------------------------------------------------------------------------
sds <- vapply(c(5, 20, 60), function(n) {
  d  <- replicate(300, sample(nspp, n), simplify = FALSE)
  cc <- count_draws(mats, d)
  stats::sd(colMeans(metrics_from_counts(cc$b, cc$f, cc$p)$turnover, na.rm = TRUE))
}, numeric(1))
check("null sd of turnover decreases with pool size", all(diff(sds) < 0))
cat("    null sd at n = 5, 20, 60:", paste(signif(sds, 3), collapse = ", "), "\n")

## ---------------------------------------------------------------------------
## 7. stratified and unstratified draws
## ---------------------------------------------------------------------------
covars <- data.frame(n_occ = rlnorm(nspp, 3, 1), range_size = colSums(Bd))
st     <- make_strata(covars, c("n_occ", "range_size"), 3)
obsi   <- sample(nspp, 20)
ds     <- draw_random_sets(obsi, seq_len(nspp), 50, st)
check("stratified draws have the right size", all(lengths(ds) == 20))
check("stratified draws preserve strata composition", {
  tw <- table(st[obsi]); tg <- table(st[ds[[1]]])
  isTRUE(all.equal(as.vector(tw[names(tw)]), as.vector(tg[names(tw)])))
})
check("no duplicated species within a draw",
      all(vapply(ds, function(z) !anyDuplicated(z), logical(1))))
du <- draw_random_sets(obsi, seq_len(nspp), 20, NULL)
check("unstratified draws valid",
      all(lengths(du) == 20) &&
      all(vapply(du, function(z) !anyDuplicated(z), logical(1))))

## ---------------------------------------------------------------------------
## 8. level_matrices under both NA conventions
## ---------------------------------------------------------------------------
Vd1 <- matrix(rbinom(npix * nspp, 1, 0.8), npix, nspp)
Vd2 <- matrix(rbinom(npix * nspp, 1, 0.8), npix, nspp)
pmx <- list(baseline = "1",
            P = list(`1`   = Matrix::Matrix(Bd, sparse = TRUE) * 1,
                     `2.0` = Matrix::Matrix(Fd, sparse = TRUE) * 1),
            V = list(`1`   = Matrix::Matrix(Vd1, sparse = TRUE) * 1,
                     `2.0` = Matrix::Matrix(Vd2, sparse = TRUE) * 1))
lm2 <- level_matrices(pmx, "2.0")
Vb  <- Vd1 * Vd2
check("na_as_absent = FALSE: B masked to valid-in-both",
      all.equal(as.matrix(lm2$B), Bd * Vb, check.attributes = FALSE))
check("na_as_absent = FALSE: BF masked to valid-in-both",
      all.equal(as.matrix(lm2$BF), Bd * Fd * Vb, check.attributes = FALSE))
lm3 <- level_matrices(list(baseline = "1", P = pmx$P, V = NULL), "2.0")
check("na_as_absent = TRUE: BF unmasked",
      all.equal(as.matrix(lm3$BF), Bd * Fd, check.attributes = FALSE))

## ---------------------------------------------------------------------------
## 9. end-to-end null_model_A and its summary
## ---------------------------------------------------------------------------
res <- null_model_A(mats, S, seq_len(nspp),
                    modifyList(CFG, list(n_perm_A = 99, chunk_size = 33)),
                    strata = NULL)
sm <- summarise_null_A(res, "test", "2.0", length(S), "size only")
check("summary has one row per metric", nrow(sm) == length(METRICS))
check("all summary SES finite", all(is.finite(sm$ses_mean)))
check("proportions in [0, 1]",
      all(sm$prop_pix_sig_hi >= 0 & sm$prop_pix_sig_hi <= 1) &&
      all(sm$prop_pix_sig_lo >= 0 & sm$prop_pix_sig_lo <= 1))

cat("\n", if (ok_all) "ALL TESTS PASSED" else "SOME TESTS FAILED", "\n", sep = "")
if (!ok_all) quit(status = 1)
