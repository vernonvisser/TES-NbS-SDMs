#******************************************************************************
### MESS (Elith et al. 2010), vectorised
#******************************************************************************
# Same definition as dismo::mess and v1's MESS.R (.messi3), which the v1 review
# confirmed: per variable, f = percentage of reference values <= p; similarity
# is 2f for f <= 50, 2(100 - f) for 50 < f < 100, and the scaled distance below
# the minimum / above the maximum at the extremes. MESS is the minimum over
# variables. Negative = outside the reference range (novel).
#******************************************************************************

mess_one <- function(p, ref) {
  ref  <- sort(stats::na.omit(ref))
  minv <- ref[1]; maxv <- ref[length(ref)]
  f    <- 100 * findInterval(p, ref) / length(ref)
  res  <- 2 * f
  i <- f > 50 & f < 100;  res[i] <- 200 - res[i]
  rng  <- maxv - minv
  i <- f == 0;   res[i] <- if (rng > 0) 100 * (p[i] - minv) / rng else 0
  i <- f == 100; res[i] <- if (rng > 0) 100 * (maxv - p[i]) / rng else 0
  res
}

#' MESS for every row of `target` against `ref` (both data frames with the
#' same columns).
mess_matrix <- function(target, ref) {
  vars <- intersect(names(ref), names(target))
  s <- vapply(vars, function(v) mess_one(target[[v]], ref[[v]]),
              numeric(nrow(target)))
  if (is.null(dim(s))) s <- matrix(s, ncol = length(vars))
  do.call(pmin, as.data.frame(s))
}
