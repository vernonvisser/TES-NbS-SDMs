#******************************************************************************
### Per-species SDM steps
#******************************************************************************
# prep -> tune -> fit_project -> binary, one dynamic branch per species.
# Every step returns a list with $species and $status; a step whose input
# status is not "ok" passes the status through, so a failed species is
# reported, never silently dropped.
#
# Decisions implemented here are documented in docs/sdm-pipeline-design.md;
# the register numbers (A1, B3, ...) refer to docs/v1-bug-register.md.
#******************************************************************************

skip <- function(x) list(species = x$species, status = x$status)

#' Values of a stack at given cells, as a data frame.
stack_values <- function(file, cells) {
  as.data.frame(terra::rast(file)[cells])
}

#' Fit maxnet; NULL if it fails or selects no features.
fit_maxnet <- function(p, data, regmult, features) {
  m <- tryCatch(
    maxnet::maxnet(p = p, data = data,
                   f = maxnet::maxnet.formula(p, data, classes = features),
                   regmult = regmult, addsamplestobackground = TRUE),
    error = function(e) NULL)
  if (is.null(m) || length(m$betas) == 0) NULL else m
}

#' 10th-percentile training-presence threshold, as ENMeval's calc.10p: the
#' value that 10 % of training presences fall below.
thr_10p <- function(train_pres) {
  s <- sort(train_pres, decreasing = TRUE)
  n <- length(s)
  s[if (n < 10) floor(n * 0.9) else ceiling(n * 0.9)]
}

#' Rank AUC, max-sens+spec threshold, Boyce and OR10 for one test fold.
eval_fold <- function(pred, obs, train_pres) {
  p <- pred[obs == 1]; a <- pred[obs == 0]
  e <- evalu8(p = p, a = a)
  c(auc = e$auc, thr = unname(threshold(e, stat = "spec_sens")),
    boyce = evalContBoyce(pres = p, contrast = a),
    or10 = mean(p < thr_10p(train_pres)))
}

#' Multiplier selection (design Q13): keep the multipliers whose mean OR10 is
#' within one SE of the lowest; among those, take the highest multiplier whose
#' mean AUC is within one SE of the best. `cv` has one row per stack x
#' multiplier x fold. SEs are across folds, after averaging over stacks within
#' each fold.
select_regmult <- function(cv) {
  per_fold <- stats::aggregate(cbind(auc, or10) ~ regmult + fold, cv, mean,
                               na.action = stats::na.pass, na.rm = TRUE)
  by_m <- do.call(rbind, lapply(split(per_fold, per_fold$regmult), function(d) {
    data.frame(regmult = d$regmult[1],
               or10 = mean(d$or10, na.rm = TRUE),
               or10_se = stats::sd(d$or10, na.rm = TRUE) / sqrt(sum(!is.na(d$or10))),
               auc = mean(d$auc, na.rm = TRUE),
               auc_se = stats::sd(d$auc, na.rm = TRUE) / sqrt(sum(!is.na(d$auc))))
  }))
  boyce <- stats::aggregate(boyce ~ regmult, cv, mean,
                            na.action = stats::na.pass, na.rm = TRUE)
  by_m$boyce <- boyce$boyce[match(by_m$regmult, boyce$regmult)]
  by_m <- by_m[order(by_m$regmult), ]
  ok <- by_m[!is.na(by_m$or10) & !is.na(by_m$auc), ]
  if (nrow(ok) == 0) return(list(best = NA, by_regmult = by_m))
  se0  <- function(x) ifelse(is.na(x), 0, x)
  low  <- ok[which.min(ok$or10), ]                        # step 2
  tied <- ok[ok$or10 <= low$or10 + se0(low$or10_se) + 1e-9, ]
  top  <- tied[which.max(tied$auc), ]                     # step 3
  keep <- tied[tied$auc >= top$auc - se0(top$auc_se) - 1e-9, ]
  by_m$selected <- by_m$regmult == max(keep$regmult)
  list(best = max(keep$regmult), by_regmult = by_m)
}

#' AICc of a maxnet fit (Warren & Seifert 2011), as ENMeval: raw output
#' normalised over presences + background, k = non-zero coefficients,
#' NA where k >= n - 1. Pilot sensitivity only (design Q13).
aicc_maxnet <- function(mod, env, pres_abs) {
  if (is.null(mod)) return(NA_real_)
  raw <- predict(mod, env, type = "exponential")[, 1]
  raw <- raw / sum(raw)
  ll  <- sum(log(raw[pres_abs == 1]))
  k   <- length(mod$betas); n <- sum(pres_abs == 1)
  if (k >= n - 1) return(NA_real_)
  2 * k - 2 * ll + 2 * k * (k + 1) / (n - k - 1)
}

## ---------------------------------------------------------------------------
## 1. Preparation: presences, buffer, background, variables, folds
## ---------------------------------------------------------------------------
sdm_prep <- function(species, cfg, stacks) {
  out <- list(species = species, status = "ok")
  tpl <- load_template(cfg)
  occ <- utils::read.csv(rp(cfg, cfg$occ_dir, paste0(species, ".csv")))
  if (!isTRUE(cfg$fit_cultivated) && !is.null(occ$cultivated))
    occ <- occ[!occ$cultivated %in% TRUE, ]

  # presences: one per land cell
  cells <- terra::cellFromXY(tpl$r, cbind(occ$lon, occ$lat))
  pres  <- sort(unique(cells[!is.na(cells) & cells %in% tpl$valid]))
  out$n_pres <- length(pres)
  if (length(pres) < cfg$min_pres) { out$status <- "too_few_presences"; return(out) }

  # geodesic buffer: land cells within buffer_m of the nearest presence (C2)
  pts  <- terra::vect(terra::xyFromCell(tpl$r, pres), crs = terra::crs(tpl$r))
  dist <- terra::values(terra::distance(tpl$r, pts))[, 1]
  buff <- tpl$valid[dist[tpl$valid] <= cfg$buffer_m]

  # background: each eligible cell once (design Q10)
  back <- setdiff(buff, pres)
  if (cfg$background == "target_group") {
    tg   <- terra::values(terra::rast(rp(cfg, cfg$rast_back)))[, 1]
    back <- back[!is.na(tg[back]) & tg[back] > 0]
  }
  out$n_back <- length(back)

  pa <- data.frame(cell = c(pres, back),
                   pres_abs = rep(c(1L, 0L), c(length(pres), length(back))))

  # variables: covsel on the first baseline stack, Accessibility forced
  base <- stacks[stacks$level == cfg$baseline, ]
  env1 <- stack_values(base$file[1], pa$cell)
  ok   <- stats::complete.cases(env1)
  pa   <- pa[ok, ]; env1 <- env1[ok, , drop = FALSE]
  filt <- covsel::covsel.filteralgo(covdata = env1, pa = pa$pres_abs,
                                    corcut = cfg$corcut)
  out$vars <- union(names(filt), cfg$force_vars)

  # spatial blocks; every fold must hold >= min_pres_fold presences (B3)
  xy <- terra::xyFromCell(tpl$r, pa$cell)
  pa_sf <- sf::st_as_sf(data.frame(pres_abs = pa$pres_abs, x = xy[, 1], y = xy[, 2]),
                        coords = c("x", "y"), crs = 4326)
  r_cv <- terra::rast(base$file[1])[[out$vars[1]]]
  folds <- NULL
  for (k in cfg$folds_try) {
    sb <- tryCatch(suppressMessages(
      blockCV::cv_spatial(x = pa_sf, column = "pres_abs", r = r_cv, k = k,
                          size = cfg$block_size_m, selection = "random",
                          iteration = cfg$cv_iterations, biomod2 = FALSE,
                          progress = FALSE, report = FALSE, plot = FALSE,
                          seed = cfg$seed)),
      error = function(e) NULL)
    if (is.null(sb)) next
    per_fold <- tabulate(sb$folds_ids[pa$pres_abs == 1], nbins = k)
    if (all(per_fold >= cfg$min_pres_fold)) { folds <- sb$folds_ids; break }
  }
  if (is.null(folds)) { out$status <- "folds_failed"; return(out) }
  pa$fold <- folds
  out$n_folds <- length(unique(folds))
  out$pa <- pa
  out
}

## ---------------------------------------------------------------------------
## 2. Tuning: one multiplier per species, pooled over all baseline stacks (Q1)
## ---------------------------------------------------------------------------
sdm_tune <- function(prep, cfg, stacks, subset_sims = NULL) {
  if (prep$status != "ok") return(skip(prep))
  pa   <- prep$pa
  base <- stacks[stacks$level == cfg$baseline, ]
  na_res <- c(auc = NA, thr = NA, boyce = NA, or10 = NA)
  rows <- list(); aic_rows <- list()
  for (i in seq_len(nrow(base))) {
    env <- stack_values(base$file[i], pa$cell)[, prep$vars, drop = FALSE]
    for (m in cfg$reg_grid) {
      for (f in sort(unique(pa$fold))) {
        tr <- pa$fold != f
        mod <- fit_maxnet(pa$pres_abs[tr], env[tr, , drop = FALSE], m, cfg$features)
        res <- if (is.null(mod)) na_res else tryCatch({
          pr <- predict(mod, env[!tr, , drop = FALSE], type = "cloglog")[, 1]
          tp <- predict(mod, env[tr & pa$pres_abs == 1, , drop = FALSE],
                        type = "cloglog")[, 1]
          eval_fold(pr, pa$pres_abs[!tr], tp)
        }, error = function(e) na_res)
        rows[[length(rows) + 1]] <- data.frame(sim = base$sim[i], regmult = m,
                                               fold = f, t(res))
      }
      if (isTRUE(cfg$aicc_check)) {                       # Q13 sensitivity
        full <- fit_maxnet(pa$pres_abs, env, m, cfg$features)
        aic_rows[[length(aic_rows) + 1]] <- data.frame(
          sim = base$sim[i], regmult = m,
          aicc = aicc_maxnet(full, env, pa$pres_abs))
      }
    }
  }
  cv  <- do.call(rbind, rows)
  sel <- select_regmult(cv)
  best <- sel$best; by_m <- sel$by_regmult
  if (is.na(best))
    return(list(species = prep$species, status = "tuning_failed", cv = cv,
                by_regmult = by_m))

  # AICc choice, pooled: lowest mean AICc over stacks (multipliers with any NA
  # are out, as in ENMeval)
  regmult_aicc <- NA
  if (length(aic_rows)) {
    aic <- do.call(rbind, aic_rows)
    a_m <- stats::aggregate(aicc ~ regmult, aic, mean, na.action = stats::na.pass)
    by_m$aicc <- a_m$aicc[match(by_m$regmult, a_m$regmult)]
    if (any(!is.na(by_m$aicc))) regmult_aicc <- by_m$regmult[which.min(by_m$aicc)]
  }

  # threshold per stack: mean over folds at the chosen multiplier (A4)
  thr <- stats::aggregate(thr ~ sim, cv[cv$regmult == best, ], mean, na.rm = TRUE)
  b <- by_m[by_m$regmult == best, ]
  # tuning-subset check (design section 7): the same rule on the fixed
  # 12-stack subset of the CV table; no extra fits
  regmult_subset <- if (length(subset_sims))
    select_regmult(cv[cv$sim %in% subset_sims, ])$best else NA
  list(species = prep$species, status = "ok", regmult = best,
       regmult_aicc = regmult_aicc, regmult_subset = regmult_subset,
       cv = cv, by_regmult = by_m,
       auc = b$auc, boyce = b$boyce, or10 = b$or10,
       thresholds = stats::setNames(thr$thr, thr$sim))
}

## ---------------------------------------------------------------------------
## 3. Final models, projections and MESS
## ---------------------------------------------------------------------------
#' Write a valid-cells x layers matrix as a multi-layer GeoTIFF on the template.
write_layers <- function(mat, layer_names, file, tpl, datatype = "FLT4S") {
  r <- terra::rast(tpl$r, nlyrs = ncol(mat))
  v <- matrix(NA_real_, terra::ncell(tpl$r), ncol(mat))
  v[tpl$valid, ] <- mat
  terra::values(r) <- v
  names(r) <- layer_names
  terra::writeRaster(r, file, overwrite = TRUE, datatype = datatype,
                     gdal = c("COMPRESS=DEFLATE"))
  file
}

sim_names <- function(sims) sprintf("sim_%02d", sims)

#' Projection domain: the species' accessible area (design Q4, revised
#' 2026-12-08). Land cells within cfg$buffer_m of the nearest presence -- the
#' same buffer used for calibration, applied at every warming level. Repeats
#' the buffer step of sdm_prep() rather than storing it there, so that adding
#' the domain did not invalidate the tuning targets.
domain_cells <- function(tpl, pres, cfg) {
  pts  <- terra::vect(terra::xyFromCell(tpl$r, pres), crs = terra::crs(tpl$r))
  dist <- terra::values(terra::distance(tpl$r, pts))[, 1]
  tpl$valid[dist[tpl$valid] <= cfg$buffer_m]
}

sdm_fit_project <- function(prep, tune, cfg, stacks) {
  if (tune$status != "ok") return(skip(tune))
  pa  <- prep$pa
  tpl <- load_template(cfg)
  dom <- domain_cells(tpl, pa$cell[pa$pres_abs == 1], cfg)
  row <- match(dom, tpl$valid)                     # rows of the valid-cell matrix
  dir <- file.path(cfg$out_dir, prep$species)
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  mess_vars <- setdiff(prep$vars, cfg$zero_vars)   # MESS excludes Accessibility (A2)

  base <- stacks[stacks$level == cfg$baseline, ]
  models <- list(); refs <- list()
  for (i in seq_len(nrow(base))) {
    env <- stack_values(base$file[i], pa$cell)[, prep$vars, drop = FALSE]
    models[[as.character(base$sim[i])]] <-
      fit_maxnet(pa$pres_abs, env, tune$regmult, cfg$features)
    refs[[as.character(base$sim[i])]] <- env[, mess_vars, drop = FALSE]
  }
  failed_fits <- names(models)[vapply(models, is.null, logical(1))]

  files <- list(); novel <- c()
  for (l in cfg$levels) {
    st <- stacks[stacks$level == l, ]
    cont <- mess <- matrix(NA_real_, length(tpl$valid), nrow(st))
    for (j in seq_len(nrow(st))) {
      s <- as.character(st$sim[j])
      if (is.null(models[[s]])) next
      env <- as.data.frame(terra::values(terra::rast(st$file[j]))[dom, prep$vars, drop = FALSE])
      env[cfg$zero_vars] <- 0                         # bias covariate at 0
      ok  <- stats::complete.cases(env)
      cont[row[ok], j] <- predict(models[[s]], env[ok, , drop = FALSE],
                                  type = "cloglog", clamp = TRUE)[, 1]  # Q4
      mess[row[ok], j] <- mess_matrix(env[ok, mess_vars, drop = FALSE], refs[[s]])
    }
    nm <- sim_names(st$sim)
    files[[paste0("cont_", l)]] <- write_layers(cont, nm, file.path(dir, paste0("cont_", l, ".tif")), tpl)
    files[[paste0("mess_", l)]] <- write_layers(mess, nm, file.path(dir, paste0("mess_", l, ".tif")), tpl)
    novel[l] <- mean(mess[row, ] < 0, na.rm = TRUE)   # share of the domain
  }
  list(species = prep$species, status = "ok", files = files,
       failed_fits = failed_fits, novel_share = novel, n_domain = length(dom))
}

## ---------------------------------------------------------------------------
## 4. Binary maps and three states (design Q4, revised 2026-12-08)
## ---------------------------------------------------------------------------
# state_<level>.tif: 0 = analog, unsuitable; 1 = analog, suitable;
#                    2 = novel (MESS < 0); NA = outside the accessible area.
# bin_<level>.tif:   1/0 for analog cells; NA for novel cells and outside.
# Range change is measured against the baseline analog-suitable range, per
# simulation (paired by simulation number, A1), and split into retained, lost
# (still analog, now unsuitable) and novel (outcome unknown). Novel cells are
# never counted as loss.
sdm_binary <- function(proj, tune, cfg, stacks) {
  if (proj$status != "ok") return(skip(proj))
  tpl <- load_template(cfg)
  dir <- file.path(cfg$out_dir, proj$species)
  files <- list(); base_state <- NULL
  m <- list(present = c(), retained = c(), lost = c(), novel = c(), gained = c())
  for (l in cfg$levels) {
    cont <- terra::values(terra::rast(proj$files[[paste0("cont_", l)]]))[tpl$valid, , drop = FALSE]
    mess <- terra::values(terra::rast(proj$files[[paste0("mess_", l)]]))[tpl$valid, , drop = FALSE]
    sims <- as.integer(sub("sim_", "", colnames(cont)))
    thr  <- tune$thresholds[as.character(sims)]
    state <- sweep(cont, 2, thr, ">=") * 1
    state[!is.na(state) & !is.na(mess) & mess < 0] <- 2
    if (l == cfg$baseline) base_state <- state
    bs <- base_state[, colnames(cont), drop = FALSE]
    rng <- pmax(colSums(bs == 1, na.rm = TRUE), 1)
    share <- function(cond) mean(colSums(cond, na.rm = TRUE) / rng)
    m$present[l]  <- mean(colSums(state == 1, na.rm = TRUE))
    m$retained[l] <- share(bs == 1 & state == 1)
    m$lost[l]     <- share(bs == 1 & state == 0)
    m$novel[l]    <- share(bs == 1 & state == 2)
    m$gained[l]   <- share(bs == 0 & state == 1)
    bin <- state; bin[bin == 2] <- NA
    files[[l]] <- write_layers(bin, colnames(cont),
                               file.path(dir, paste0("bin_", l, ".tif")), tpl,
                               datatype = "INT1U")
    files[[paste0("state_", l)]] <- write_layers(state, colnames(cont),
                               file.path(dir, paste0("state_", l, ".tif")), tpl,
                               datatype = "INT1U")
  }
  c(list(species = proj$species, status = "ok", files = files), m)
}

## ---------------------------------------------------------------------------
## 5. Per-species summary and checks
## ---------------------------------------------------------------------------
sdm_summary <- function(prep, tune, proj, bin, cfg) {
  nn <- function(x) if (is.null(x)) NA else x
  d <- data.frame(species = prep$species, status = bin$status,
                  n_pres = nn(prep$n_pres), n_back = nn(prep$n_back),
                  n_folds = nn(prep$n_folds), n_vars = length(prep$vars),
                  n_domain = nn(proj$n_domain),
                  regmult = nn(tune$regmult), cv_auc = nn(tune$auc),
                  cv_boyce = nn(tune$boyce), cv_or10 = nn(tune$or10),
                  regmult_aicc = nn(tune$regmult_aicc),
                  regmult_subset = nn(tune$regmult_subset),
                  failed_fits = length(proj$failed_fits))
  if (bin$status == "ok") {
    for (l in cfg$levels) {
      d[[paste0("novel_domain_", l)]] <- proj$novel_share[[l]]  # share of accessible area
      d[[paste0("present_", l)]]  <- bin$present[[l]]           # analog-suitable cells
      d[[paste0("retained_", l)]] <- bin$retained[[l]]          # shares of baseline range
      d[[paste0("lost_", l)]]     <- bin$lost[[l]]
      d[[paste0("novel_", l)]]    <- bin$novel[[l]]
      d[[paste0("gained_", l)]]   <- bin$gained[[l]]
    }
    d$check <- if (bin$present[[cfg$baseline]] == 0) "empty_baseline"
               else if (proj$novel_share[[cfg$baseline]] >= 1) "all_novel_baseline"
               else if (d$failed_fits > 0) "some_fits_failed" else "pass"
  }
  d
}
