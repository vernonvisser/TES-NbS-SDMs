###############################################################################
#  Null models for species-pool size in the TES-NbS analysis
#  ---------------------------------------------------------------------------
#  Purpose
#    The five NbS types differ enormously in the number of species available
#    (e.g. restoration n ~ 2287 on the mainland vs afforestation-alien n ~ 34).
#    Turnover, persistence, gain and loss proportions all depend on pool size
#    for purely combinatorial reasons, so the raw among-type comparison is not
#    interpretable. This script separates the pool-size effect from any real
#    ecological difference among NbS types, using the binary rasters that have
#    already been produced. No SDMs are refitted.
#
#  Three complementary analyses
#    A. SIZE-MATCHED RANDOMISATION (the inferential one)
#       For each NbS type of size n, draw many random species sets of the same
#       size n from a reference pool, recompute every metric per pixel, and
#       express the observed value as a standardised effect size (SES) and a
#       rank-based p against that null. Optionally the random sets are matched
#       to the observed set on occurrence count and/or range size, so the null
#       controls for data quantity and commonness as well as size.
#
#    B. COMMON-n RAREFACTION (the descriptive one)
#       Subsample every NbS type down to the same n (default = smallest pool)
#       from its OWN species list, and compare the resulting distributions.
#       This is the "honest at a glance" version of Figure_bars_scatter.
#
#    C. POOL-SIZE RESPONSE CURVE (the diagnostic one)
#       Draw random sets across a gradient of n from the reference pool and
#       plot the expected metric against n, with the five observed NbS types
#       overlaid. This single figure shows a reader exactly how much of the
#       among-type pattern is pool size.
#
#  Outputs (under Output/Null_models/)
#    presence_matrices_<region>.rds     cached species x pixel matrices
#    observed_metrics_<region>.csv      observed regional means per type/level
#    nullA_regional_<region>.csv        obs, null mean/sd, SES, p per type/level
#    nullA_ses_<...>.tif                per-pixel SES rasters
#    nullB_commonN_<region>.csv         rarefied draws per type/level
#    nullC_poolsize_curve_<region>.csv  expected metric vs pool size
#    fig_nullA_ses.png / fig_nullB_commonN.png / fig_nullC_poolsize.png
#
#  Requirements
#    terra, Matrix, dplyr, tidyr, stringr, purrr, ggplot2
#    optional: furrr + future (parallel matrix building), rworldmap (region masks)
#
#  Runtime
#    Stage 1 (building the matrices) is the only slow part: it reads
#    n_species x 5 warming levels multi-layer rasters. Expect roughly 1-3 hours
#    single-threaded for ~4000 species, much less with furrr. It is cached, so
#    you pay it once. Stages A-C then take minutes.
#
#  Run from the project root (the directory containing Output/ and Code/).
#
#  V Visser / TES-NbS. Reviewed draft: see TES_NbS_manuscript_review_and_plan.md
###############################################################################


###############################################################################
## 0. CONFIGURATION -----------------------------------------------------------
###############################################################################

CFG <- list(

  ## ---- paths -------------------------------------------------------------
  proj_root      = ".",
  model_dir      = "Output/Maxent_models",
  rastNA_path    = "Output/rastNA.tif",
  spp_info_path  = "Output/Table_species_information.csv",       # AUC-filtered spp
  spp_scen_path  = "Output/Species_list/Species_list_scenarios.csv",
  out_dir        = "Output/Null_models",

  ## ---- what to analyse ---------------------------------------------------
  region         = "afr",              # "afr" (mainland) or "mdg" (Madagascar)
  deg_baseline   = "1",                # file token for baseline
  deg_future     = c("1.5", "2.0", "3.0", "4.0"),
  n_clim_sims    = 43,                 # number of climate simulations per species

  ## ---- how to collapse the 43 climate simulations ------------------------
  # "modal"  : species present in a pixel if >= pres_thresh of the valid
  #            simulations predict presence (0.5 = simple majority). This
  #            matches get_spp_rich_with_var() in Get_measures_of_change.R.
  # "single" : use one simulation only (set clim_sim). Use this to repeat the
  #            whole analysis per simulation if you want climate uncertainty
  #            propagated through the null model.
  #            CAUTION: in mask_by_mess_to_files() (Get_measures_of_change.R)
  #            the output file is named with the LOOP INDEX i, not the climate
  #            simulation number, and the input files are in list.files()
  #            alphabetical order (1, 10, 11, ... 19, 2, 20, ...). So
  #            "<sp>_2_2.0deg_binary.tif" is simulation 10, not simulation 2,
  #            and the mapping is only consistent across species that have all
  #            43 files. Aggregating over all simulations ("modal") is immune
  #            to this; "single" is not. Fix the naming before using "single".
  clim_agg       = "modal",
  pres_thresh    = 0.5,
  clim_sim       = 1L,
  # A pixel is valid if >= this PROPORTION of the simulations available at that
  # warming level are non-NA. Proportional, not a fixed count, because fewer
  # GCMs reach the higher levels: baseline and +1.5 have 43 simulations, +2 and
  # +3 have 26, +4 has 18. The old fixed 22L could never be met at +4, so every
  # pixel was invalid there and all +4 results were spurious.
  min_sim_valid_prop = 0.5,

  # TRUE  : a species that is NA in a pixel (outside its 500 km buffer, or
  #         MESS-masked) is treated as ABSENT, i.e. simply not an option there.
  #         This is the option-space interpretation and matches how richness is
  #         currently computed (NAs set to 0 in get_spp_rich*).
  # FALSE : NAs are dropped per pixel, as in get_jaccard()/get_loss() etc. The
  #         effective pool then varies by pixel, which is itself a confound.
  #         Setting FALSE roughly doubles memory and is provided so you can show
  #         the choice does not drive the result.
  na_as_absent   = TRUE,

  ## ---- null model settings ------------------------------------------------
  n_perm_A       = 999,                # randomisations for the SES null
  n_perm_B       = 999,                # draws for common-n rarefaction
  n_perm_C       = 200,                # draws per point on the pool-size curve
  chunk_size     = 100L,               # draws evaluated per matrix product

  # Reference pool for null A / C:
  #   "all"    - every modelled species with a complete set of rasters
  #   "native" - only species native to the region (sensible when you want the
  #              null for restoration/native types to be biologically plausible)
  reference_pool = "all",

  # Covariates to match random draws on. NULL = size-matched only.
  # Any subset of: "n_occ" (occurrence count), "range_size" (baseline pixels
  # occupied), "growth_form" (if a growth_form column is supplied).
  # Report BOTH the unmatched and the matched null: the first tests pool size
  # alone, the second tests whether NbS pools differ beyond size + commonness.
  match_vars     = c("n_occ", "range_size"),
  match_nbins    = 5L,                 # quantile bins per numeric matching var

  # Model-quality sensitivity filter (plan section 5.3). NULL = keep every
  # species. Otherwise a list with any of:
  #   min_boyce : drop species whose mean CV Boyce index is below this
  #   min_back  : drop species with fewer background points than this (a proxy
  #               for a small 500 km buffer / narrow range at 0.25 deg)
  # Applied to the NbS lists AND the reference pool after the cached matrices
  # are loaded, so it never triggers a rebuild. Outputs get a "_q..." suffix.
  # Per-species quality comes from quality_file, built on first use from each
  # species' SDM_results.csv (a few minutes) and cached.
  quality_filter = NULL,               # e.g. list(min_boyce = 0.5)
  quality_file   = "Output/Species_model_quality.csv",

  # Pool sizes for the response curve (null C)
  curve_sizes    = c(5, 10, 20, 34, 50, 75, 100, 150, 250, 500, 1000, 2000),

  ## ---- misc ---------------------------------------------------------------
  seed           = 20260910L,
  n_workers      = max(1L, parallel::detectCores() - 1L),
  use_furrr      = TRUE,
  max_species    = Inf,                # set e.g. 150 for a fast smoke test
  write_rasters  = TRUE,
  make_figures   = TRUE,
  verbose        = TRUE
)

## Metrics carried through everything. Keep these names consistent with the
## manuscript: "turnover" is Jaccard DISSIMILARITY here. Note that
## get_jaccard() in Get_measures_of_change.R returns SIMILARITY despite its
## name and despite the manuscript describing it as dissimilarity -- check
## which one went into Figure_maps.png before you compare numbers.
METRICS <- c("rich_bsl", "rich_fut", "rich_chg_rel", "turnover",
             "persistence", "loss_prop", "gain_prop", "gain_minus_loss")


###############################################################################
## 1. SMALL HELPERS -----------------------------------------------------------
###############################################################################

msg <- function(...) if (isTRUE(getOption("nullmodel.verbose", TRUE))) {
  cat(format(Sys.time(), "[%H:%M:%S] "), ..., "\n", sep = "")
}

`%||%` <- function(a, b) if (is.null(a)) b else a

safe_div <- function(num, den) {
  out <- num / den
  out[!is.finite(out)] <- NA_real_
  out
}

ensure_dir <- function(p) if (!dir.exists(p)) dir.create(p, recursive = TRUE)

deg_label <- function(d) paste0("+", d, "C")


###############################################################################
## 2. METRIC ENGINE -----------------------------------------------------------
##    Pure Matrix/base R. Everything downstream is built from three per-pixel
##    counts, so a "draw" costs one sparse matrix product rather than any
##    raster I/O.
##
##      b = number of species present at baseline
##      f = number present at the future level
##      p = number present at BOTH (persisting)
##
##    and, when na_as_absent = FALSE,
##      v = number of species actually evaluated in that pixel (effective pool)
###############################################################################

#' Build a sparse nspp x ndraw selection matrix from a list of index vectors
make_sel <- function(draw_list, nspp) {
  nd <- length(draw_list)
  lens <- lengths(draw_list)
  Matrix::sparseMatrix(
    i    = unlist(draw_list, use.names = FALSE),
    j    = rep.int(seq_len(nd), lens),
    x    = 1,
    dims = c(nspp, nd)
  )
}

#' Per-pixel counts for a set of draws.
#' @param mats list with sparse matrices B, Fu, BF (and optionally V), each
#'   npix x nspp, numeric 0/1.
#' @param draw_list list of integer vectors of species column indices.
#' @return list of npix x ndraw dense matrices: b, f, p (and v).
count_draws <- function(mats, draw_list) {
  sel <- make_sel(draw_list, ncol(mats$B))
  out <- list(
    b = as.matrix(mats$B  %*% sel),
    f = as.matrix(mats$Fu %*% sel),
    p = as.matrix(mats$BF %*% sel)
  )
  if (!is.null(mats$V)) out$v <- as.matrix(mats$V %*% sel)
  out
}

#' Convert counts to the eight reported metrics.
#' Accepts vectors or matrices; returns a list with the same shape.
metrics_from_counts <- function(b, f, p) {
  union_bf <- b + f - p
  out <- list(
    rich_bsl        = b,
    rich_fut        = f,
    rich_chg_rel    = safe_div(f - b, b),
    turnover        = 1 - safe_div(p, union_bf),
    persistence     = safe_div(p, b),
    loss_prop       = safe_div(b - p, b),
    gain_prop       = safe_div(f - p, b)
  )
  out$gain_minus_loss <- out$gain_prop - out$loss_prop
  # turnover is undefined where nothing is present in either period
  out$turnover[union_bf == 0] <- NA_real_
  out[METRICS]
}

#' Observed metrics for one species set.
observed_metrics <- function(mats, idx) {
  cnt <- count_draws(mats, list(idx))
  m <- metrics_from_counts(drop(cnt$b), drop(cnt$f), drop(cnt$p))
  lapply(m, as.numeric)
}

#' Streaming accumulator so we never hold n_perm x npix matrices in memory.
new_accumulator <- function(npix) {
  z <- function() rep(0, npix)
  list(n = z(), s = z(), ss = z(), ge = z(), le = z())
}

acc_update <- function(acc, x, obs) {
  # x: npix x ndraw matrix of null values; obs: length-npix observed vector
  ok <- !is.na(x)
  x0 <- x; x0[!ok] <- 0
  acc$n  <- acc$n  + rowSums(ok)
  acc$s  <- acc$s  + rowSums(x0)
  acc$ss <- acc$ss + rowSums(x0^2)
  acc$ge <- acc$ge + rowSums(ok & (x >= obs))
  acc$le <- acc$le + rowSums(ok & (x <= obs))
  acc
}

acc_finalise <- function(acc, obs) {
  n    <- acc$n
  mean <- safe_div(acc$s, n)
  var  <- safe_div(acc$ss - safe_div(acc$s^2, n), pmax(n - 1, 1))
  sd   <- sqrt(pmax(var, 0))
  ses  <- safe_div(obs - mean, sd)
  # two-sided rank-based p, (r + 1) / (n + 1)
  p_hi <- safe_div(acc$ge + 1, n + 1)
  p_lo <- safe_div(acc$le + 1, n + 1)
  p    <- pmin(1, 2 * pmin(p_hi, p_lo))
  ses[!is.finite(ses)] <- NA_real_
  list(obs = obs, null_mean = mean, null_sd = sd, ses = ses, p = p, n_null = n)
}


###############################################################################
## 3. SPECIES LISTS -----------------------------------------------------------
###############################################################################

#' Read the scenario table and build the five NbS species lists for a region.
#' Reproduces the definitions in Measures_of_change.R:
#'   afforestation / agroforestry x native / alien, plus restoration = natives.
#' "alien" means "not native to this region", so a mainland species is alien in
#' the Madagascar analysis and vice versa.
build_nbs_lists <- function(cfg) {
  scen <- utils::read.csv(file.path(cfg$proj_root, cfg$spp_scen_path),
                          stringsAsFactors = FALSE)
  info <- utils::read.csv(file.path(cfg$proj_root, cfg$spp_info_path),
                          stringsAsFactors = FALSE)

  if (!"file_name" %in% names(scen)) {
    scen$file_name <- gsub(" ", "_", scen$name, fixed = TRUE)
  }
  info$file_name <- gsub(" ", "_", info$species, fixed = TRUE)

  # one row per species in each table before merging
  scen <- scen[!duplicated(scen$file_name), , drop = FALSE]
  info <- info[!duplicated(info$file_name), , drop = FALSE]

  # keep only species that passed the AUC filter and are in the scenario table
  scen <- scen[scen$file_name %in% info$file_name, , drop = FALSE]
  scen <- merge(scen,
                info[, c("file_name", "num_occ_nodup", "auc")],
                by = "file_name", all.x = TRUE)
  names(scen)[names(scen) == "num_occ_nodup"] <- "n_occ"

  nat_col <- if (cfg$region == "mdg") "native_mdg" else "native_afr"
  if (!nat_col %in% names(scen)) {
    stop("Column '", nat_col, "' not found in ", cfg$spp_scen_path)
  }
  native <- scen[[nat_col]]
  native[is.na(native)] <- FALSE          # unresolved POWO name -> treat as alien
  scen$native <- as.logical(native)

  lists <- list(
    `Afforestation (alien)`  = scen$file_name[scen$NbS_afforestation == 1 & !scen$native],
    `Afforestation (native)` = scen$file_name[scen$NbS_afforestation == 1 &  scen$native],
    `Agroforestry (alien)`   = scen$file_name[scen$NbS_agroforestry  == 1 & !scen$native],
    `Agroforestry (native)`  = scen$file_name[scen$NbS_agroforestry  == 1 &  scen$native],
    `Restoration (native)`   = scen$file_name[scen$native]
  )
  lists <- lapply(lists, function(x) sort(unique(stats::na.omit(x))))

  # NbS types are NOT mutually exclusive: a commercial timber species can also
  # be in PROTA. Report the overlap -- it belongs in Table 1.
  overlap <- outer(seq_along(lists), seq_along(lists),
                   Vectorize(function(i, j) length(intersect(lists[[i]], lists[[j]]))))
  dimnames(overlap) <- list(names(lists), names(lists))

  list(lists = lists, table = scen, overlap = overlap)
}


###############################################################################
## 4. BUILDING THE PRESENCE MATRICES ------------------------------------------
###############################################################################

#' Read one species' binary rasters at one warming level and collapse the
#' climate simulations to a single presence/validity vector over valid pixels.
read_species_level <- function(sp, deg, cfg, cells_valid) {
  dir_sp <- file.path(cfg$proj_root, cfg$model_dir, sp)
  sims   <- seq_len(cfg$n_clim_sims)
  paths  <- file.path(dir_sp, sprintf("%s_%d_%sdeg_binary.tif", sp, sims, deg))
  ok     <- file.exists(paths)
  if (!any(ok)) return(NULL)

  if (identical(cfg$clim_agg, "single")) {
    keep <- which(sims == cfg$clim_sim & ok)
    if (!length(keep)) return(NULL)
    paths <- paths[keep]
  } else {
    paths <- paths[ok]
  }

  v <- terra::values(terra::rast(paths))[cells_valid, , drop = FALSE]

  n_val  <- rowSums(!is.na(v))
  n_pres <- rowSums(v == 1, na.rm = TRUE)

  if (identical(cfg$clim_agg, "single")) {
    valid <- n_val >= 1L
    pres  <- valid & n_pres >= 1L
  } else {
    valid <- n_val >= max(1L, ceiling(cfg$min_sim_valid_prop * ncol(v)))
    pres  <- valid & (safe_div(n_pres, n_val) >= cfg$pres_thresh)
  }
  pres[is.na(pres)] <- FALSE

  list(pres  = which(pres),
       valid = which(valid),
       n_sim = ncol(v))
}

#' Build, for one species, the presence/validity indices at baseline and every
#' future level. Returns NULL if the species is incomplete.
read_species_all_levels <- function(sp, cfg, cells_valid) {
  levs <- c(cfg$deg_baseline, cfg$deg_future)
  res  <- vector("list", length(levs))
  names(res) <- levs
  for (d in levs) {
    r <- read_species_level(sp, d, cfg, cells_valid)
    if (is.null(r)) return(NULL)
    res[[d]] <- r
  }
  res
}

#' Assemble sparse npix x nspp matrices, one set per warming level.
#' Cached to Output/Null_models/presence_matrices_<region>[_<tag>].rds
build_presence_matrices <- function(cfg, species, cells_valid, npix,
                                    cache_file, force = FALSE) {

  if (!force && file.exists(cache_file)) {
    msg("Loading cached presence matrices: ", cache_file)
    obj <- readRDS(cache_file)
    # obj$species holds only the species that survived the build; species with
    # incomplete rasters were dropped. Compare against what was REQUESTED.
    # Caches written before obj$requested existed fall back to the
    # incomplete_species csv written alongside them.
    requested <- obj$requested
    if (is.null(requested)) {
      inc_file <- file.path(cfg$proj_root, cfg$out_dir,
                            paste0("incomplete_species_", cfg$region, ".csv"))
      inc <- if (file.exists(inc_file)) utils::read.csv(inc_file)$species else character(0)
      requested <- sort(union(obj$species, inc))
    }
    if (identical(sort(requested), sort(species))) return(obj)
    msg("  cached species set differs from requested -- rebuilding")
  }

  msg("Building presence matrices for ", length(species), " species ",
      "(", length(cfg$deg_future) + 1, " warming levels x ",
      cfg$n_clim_sims, " climate simulations). This is the slow step.")

  requested_species <- species
  worker <- function(sp) read_species_all_levels(sp, cfg, cells_valid)

  if (isTRUE(cfg$use_furrr) &&
      requireNamespace("furrr", quietly = TRUE) &&
      requireNamespace("future", quietly = TRUE)) {
    future::plan(future::multisession, workers = cfg$n_workers)
    on.exit(try(future::plan(future::sequential), silent = TRUE), add = TRUE)
    raw <- furrr::future_map(species, worker,
                             .options = furrr::furrr_options(seed = TRUE),
                             .progress = TRUE)
  } else {
    raw <- vector("list", length(species))
    for (i in seq_along(species)) {
      raw[[i]] <- worker(species[i])
      if (i %% 100 == 0) msg("  ", i, " / ", length(species))
    }
  }
  names(raw) <- species

  incomplete <- species[vapply(raw, is.null, logical(1))]
  if (length(incomplete)) {
    msg("  dropped ", length(incomplete), " species with incomplete rasters")
    utils::write.csv(data.frame(species = incomplete),
                     file.path(cfg$proj_root, cfg$out_dir,
                               paste0("incomplete_species_", cfg$region, ".csv")),
                     row.names = FALSE)
  }
  raw     <- raw[!vapply(raw, is.null, logical(1))]
  species <- names(raw)
  nspp    <- length(species)
  if (!nspp) stop("No species with a complete set of binary rasters.")

  # Diagnostic: species that do not have the full set of climate simulations.
  # These are the ones for which the scenario-number mislabelling in
  # mask_by_mess_to_files() shifts, so their "clim_scen_i" layers are not the
  # same simulation as everyone else's. Harmless under clim_agg = "modal";
  # fatal under "single".
  # The expected count differs by level (fewer GCMs reach +3/+4), so compare
  # each species to the maximum seen at that level, not to n_clim_sims.
  n_sim_mat <- t(vapply(raw, function(x) vapply(x, function(z) z$n_sim, 1L),
                        integer(length(raw[[1]]))))
  n_sim_exp <- apply(n_sim_mat, 2, max)
  is_short  <- rowSums(sweep(n_sim_mat, 2, n_sim_exp, "<")) > 0
  short     <- species[is_short]
  if (length(short)) {
    msg("  WARNING: ", length(short), " species have fewer climate ",
        "simulations than other species at one or more levels ",
        "(see incomplete_sims csv)")
    utils::write.csv(data.frame(species = short, n_sim_mat[short, , drop = FALSE],
                                check.names = FALSE),
                     file.path(cfg$proj_root, cfg$out_dir,
                               paste0("incomplete_sims_", cfg$region, ".csv")),
                     row.names = FALSE)
  }

  levs <- c(cfg$deg_baseline, cfg$deg_future)

  # triplet builder: for each level, i = pixel, j = species
  sparse_from <- function(getter, lev) {
    idx <- lapply(raw, function(x) getter(x[[lev]]))
    Matrix::sparseMatrix(
      i    = unlist(idx, use.names = FALSE),
      j    = rep.int(seq_len(nspp), lengths(idx)),
      x    = 1,
      dims = c(npix, nspp)
    )
  }

  P <- lapply(levs, function(l) sparse_from(function(z) z$pres, l))
  names(P) <- levs
  V <- NULL
  if (!isTRUE(cfg$na_as_absent)) {
    V <- lapply(levs, function(l) sparse_from(function(z) z$valid, l))
    names(V) <- levs
  }

  obj <- list(species     = species,
              requested   = requested_species,
              levels      = levs,
              baseline    = cfg$deg_baseline,
              P           = P,
              V           = V,
              cells_valid = cells_valid,
              npix        = npix,
              cfg         = cfg[c("region", "clim_agg", "pres_thresh",
                                  "clim_sim", "min_sim_valid_prop",
                                  "na_as_absent")])
  saveRDS(obj, cache_file, compress = "xz")
  msg("Saved ", cache_file)
  obj
}

#' Assemble the B / Fu / BF (/ V) matrices for one future level.
#' Under na_as_absent = FALSE these are restricted to pixels where a species
#' was evaluated at BOTH baseline and the future level, exactly as the pairwise
#' functions in Get_measures_of_change.R do.
level_matrices <- function(pm, deg_fut) {
  B  <- pm$P[[pm$baseline]]
  Fu <- pm$P[[deg_fut]]
  if (!is.null(pm$V)) {
    Vb <- pm$V[[pm$baseline]] * pm$V[[deg_fut]]   # valid in both
    B  <- B  * Vb
    Fu <- Fu * Vb
    list(B = Matrix::drop0(B), Fu = Matrix::drop0(Fu),
         BF = Matrix::drop0(B * Fu), V = Matrix::drop0(Vb))
  } else {
    list(B = B, Fu = Fu, BF = Matrix::drop0(B * Fu), V = NULL)
  }
}


###############################################################################
## 5. DRAWING RANDOM SPECIES SETS ---------------------------------------------
###############################################################################

#' Build matching strata from a data frame of species covariates.
#' Numeric variables are cut into quantile bins; factors used as-is.
make_strata <- function(covars, vars, nbins) {
  if (!length(vars)) return(rep("all", nrow(covars)))
  parts <- lapply(vars, function(v) {
    x <- covars[[v]]
    if (is.null(x)) stop("Matching variable '", v, "' not found.")
    if (is.numeric(x)) {
      br <- stats::quantile(x, probs = seq(0, 1, length.out = nbins + 1),
                            na.rm = TRUE, type = 7)
      br <- unique(br)
      if (length(br) < 3) return(rep("1", length(x)))
      as.character(cut(x, breaks = br, include.lowest = TRUE, labels = FALSE))
    } else {
      x <- as.character(x); x[is.na(x)] <- "NA"; x
    }
  })
  do.call(paste, c(parts, list(sep = "|")))
}

#' Draw `n_perm` random species sets matched to `obs_idx`.
#' If strata is NULL, this is a plain size-matched draw.
#' Species in the observed set are NOT excluded from the reference pool: the
#' null is "a set of this size and composition drawn from the regional flora",
#' and excluding them would bias the null away from the observed value.
draw_random_sets <- function(obs_idx, pool_idx, n_perm, strata = NULL) {
  n <- length(obs_idx)
  if (is.null(strata)) {
    return(replicate(n_perm, sample(pool_idx, n, replace = FALSE),
                     simplify = FALSE))
  }
  want  <- table(strata[obs_idx])
  avail <- split(pool_idx, strata[pool_idx])

  lapply(seq_len(n_perm), function(k) {
    got <- integer(0)
    short <- 0L
    for (s in names(want)) {
      cand <- avail[[s]]
      need <- as.integer(want[[s]])
      if (is.null(cand) || !length(cand)) { short <- short + need; next }
      take <- min(need, length(cand))
      got  <- c(got, if (take == 1L) cand[sample.int(length(cand), 1L)]
                     else sample(cand, take, replace = FALSE))
      short <- short + (need - take)
    }
    if (short > 0L) {                    # top up from anywhere in the pool
      rest <- setdiff(pool_idx, got)
      if (length(rest)) got <- c(got, sample(rest, min(short, length(rest))))
    }
    got
  })
}


###############################################################################
## 6. NULL MODEL A: SIZE-MATCHED RANDOMISATION --------------------------------
###############################################################################

#' Per-pixel SES for one NbS type at one warming level.
null_model_A <- function(mats, obs_idx, pool_idx, cfg, strata = NULL) {

  obs <- observed_metrics(mats, obs_idx)
  npix <- nrow(mats$B)

  accs <- lapply(METRICS, function(m) new_accumulator(npix))
  names(accs) <- METRICS

  draws <- draw_random_sets(obs_idx, pool_idx, cfg$n_perm_A, strata)
  chunks <- split(seq_along(draws),
                  ceiling(seq_along(draws) / cfg$chunk_size))

  for (ch in chunks) {
    cnt <- count_draws(mats, draws[ch])
    nm  <- metrics_from_counts(cnt$b, cnt$f, cnt$p)
    for (m in METRICS) accs[[m]] <- acc_update(accs[[m]], nm[[m]], obs[[m]])
    rm(cnt, nm)
  }

  res <- lapply(METRICS, function(m) acc_finalise(accs[[m]], obs[[m]]))
  names(res) <- METRICS
  res
}

#' Regional summary of a null_model_A result: the numbers that go in the paper.
summarise_null_A <- function(res, nbs, deg, n_spp, matched) {
  do.call(rbind, lapply(METRICS, function(m) {
    r <- res[[m]]
    data.frame(
      nbs_type   = nbs,
      warming    = deg,
      n_species  = n_spp,
      matched    = matched,
      metric     = m,
      obs_mean   = mean(r$obs,       na.rm = TRUE),
      obs_sd     = stats::sd(r$obs,  na.rm = TRUE),
      null_mean  = mean(r$null_mean, na.rm = TRUE),
      null_sd    = mean(r$null_sd,   na.rm = TRUE),
      ses_mean   = mean(r$ses,       na.rm = TRUE),
      ses_median = stats::median(r$ses, na.rm = TRUE),
      # fraction of pixels where the observed value is beyond the null
      prop_pix_sig_hi = mean(r$ses >  1.96, na.rm = TRUE),
      prop_pix_sig_lo = mean(r$ses < -1.96, na.rm = TRUE),
      stringsAsFactors = FALSE
    )
  }))
}


###############################################################################
## 7. NULL MODEL B: COMMON-n RAREFACTION --------------------------------------
###############################################################################

#' Subsample every NbS type to the same n from its OWN pool and return the
#' regional mean of each metric for every draw.
null_model_B <- function(mats, nbs_idx_list, n_common, cfg) {
  out <- list()
  for (nbs in names(nbs_idx_list)) {
    idx <- nbs_idx_list[[nbs]]
    if (length(idx) < n_common) {
      msg("  ", nbs, ": pool (", length(idx), ") < n_common (", n_common,
          ") -- using the full pool")
      draws <- list(idx)
    } else {
      draws <- replicate(cfg$n_perm_B,
                         sample(idx, n_common, replace = FALSE),
                         simplify = FALSE)
    }
    chunks <- split(seq_along(draws), ceiling(seq_along(draws) / cfg$chunk_size))
    rows <- list()
    for (ch in chunks) {
      cnt <- count_draws(mats, draws[ch])
      nm  <- metrics_from_counts(cnt$b, cnt$f, cnt$p)
      # regional mean per draw
      rows[[length(rows) + 1]] <- do.call(rbind, lapply(METRICS, function(m) {
        data.frame(nbs_type = nbs, metric = m,
                   draw = ch,
                   value = colMeans(nm[[m]], na.rm = TRUE),
                   stringsAsFactors = FALSE)
      }))
    }
    out[[nbs]] <- do.call(rbind, rows)
  }
  do.call(rbind, out)
}


###############################################################################
## 8. NULL MODEL C: POOL-SIZE RESPONSE CURVE ----------------------------------
###############################################################################

null_model_C <- function(mats, pool_idx, sizes, cfg) {
  sizes <- sizes[sizes <= length(pool_idx)]
  out <- list()
  for (n in sizes) {
    draws <- replicate(cfg$n_perm_C, sample(pool_idx, n, replace = FALSE),
                       simplify = FALSE)
    chunks <- split(seq_along(draws), ceiling(seq_along(draws) / cfg$chunk_size))
    vals <- list()
    for (ch in chunks) {
      cnt <- count_draws(mats, draws[ch])
      nm  <- metrics_from_counts(cnt$b, cnt$f, cnt$p)
      vals[[length(vals) + 1]] <- do.call(rbind, lapply(METRICS, function(m) {
        data.frame(metric = m, value = colMeans(nm[[m]], na.rm = TRUE),
                   stringsAsFactors = FALSE)
      }))
    }
    vals <- do.call(rbind, vals)
    agg <- do.call(rbind, lapply(split(vals, vals$metric), function(d) {
      data.frame(pool_size = n, metric = d$metric[1],
                 mean = mean(d$value, na.rm = TRUE),
                 lwr  = stats::quantile(d$value, 0.025, na.rm = TRUE),
                 upr  = stats::quantile(d$value, 0.975, na.rm = TRUE),
                 stringsAsFactors = FALSE)
    }))
    out[[as.character(n)]] <- agg
    msg("  pool size ", n, " done")
  }
  do.call(rbind, out)
}


###############################################################################
## 9. FIGURES -----------------------------------------------------------------
###############################################################################

fig_poolsize_curve <- function(curve, observed, out_png,
                               show = c("turnover", "persistence",
                                        "loss_prop", "gain_prop")) {
  if (!requireNamespace("ggplot2", quietly = TRUE)) return(invisible(NULL))
  cu <- curve[curve$metric %in% show, ]
  ob <- observed[observed$metric %in% show, ]
  p <- ggplot2::ggplot(cu, ggplot2::aes(pool_size, mean)) +
    ggplot2::geom_ribbon(ggplot2::aes(ymin = lwr, ymax = upr),
                         fill = "grey80", alpha = 0.7) +
    ggplot2::geom_line(colour = "grey30") +
    ggplot2::geom_point(data = ob,
                        ggplot2::aes(x = n_species, y = obs_mean,
                                     colour = nbs_type), size = 2.6) +
    ggplot2::scale_x_log10() +
    ggplot2::facet_wrap(~metric, scales = "free_y") +
    ggplot2::labs(
      x = "Number of species in pool (log scale)",
      y = "Regional mean",
      colour = "NbS type",
      title = "Observed NbS values against the expectation for a random pool of the same size",
      subtitle = "Grey band = 95% of random draws from the reference pool"
    ) +
    ggplot2::guides(colour = ggplot2::guide_legend(nrow = 2, byrow = TRUE)) +
    ggplot2::theme_bw(base_size = 11) +
    ggplot2::theme(legend.position = "bottom")
  ggplot2::ggsave(out_png, p, width = 9, height = 6.5, dpi = 300)
  invisible(p)
}

fig_common_n <- function(rareB, n_common, out_png,
                         show = c("turnover", "persistence",
                                  "loss_prop", "gain_prop")) {
  if (!requireNamespace("ggplot2", quietly = TRUE)) return(invisible(NULL))
  d <- rareB[rareB$metric %in% show, ]
  p <- ggplot2::ggplot(d, ggplot2::aes(nbs_type, value)) +
    ggplot2::geom_violin(fill = "grey85", colour = NA) +
    ggplot2::stat_summary(fun = mean, geom = "point", size = 2) +
    ggplot2::facet_wrap(~metric, scales = "free_y") +
    ggplot2::coord_flip() +
    ggplot2::labs(
      x = NULL, y = "Regional mean",
      title = paste0("NbS types compared at a common pool size (n = ", n_common, ")"),
      subtitle = "Each violin is the distribution over random subsamples of that type's own species list"
    ) +
    ggplot2::theme_bw(base_size = 11)
  ggplot2::ggsave(out_png, p, width = 9, height = 6, dpi = 300)
  invisible(p)
}

fig_ses <- function(summ, out_png,
                    show = c("turnover", "persistence", "loss_prop", "gain_prop")) {
  if (!requireNamespace("ggplot2", quietly = TRUE)) return(invisible(NULL))
  d <- summ[summ$metric %in% show, ]
  p <- ggplot2::ggplot(d, ggplot2::aes(warming, ses_mean,
                                       colour = nbs_type, group = nbs_type)) +
    ggplot2::geom_hline(yintercept = 0, colour = "grey50") +
    ggplot2::geom_hline(yintercept = c(-1.96, 1.96), linetype = 2,
                        colour = "grey50") +
    ggplot2::geom_line() + ggplot2::geom_point(size = 2) +
    ggplot2::facet_grid(metric ~ matched, scales = "free_y") +
    ggplot2::labs(
      x = "Global warming level", y = "Standardised effect size (pixel mean)",
      colour = "NbS type",
      title = "Departure of each NbS type from a size-matched random pool",
      subtitle = "Values inside the dashed lines are indistinguishable from a random species set of the same size"
    ) +
    ggplot2::theme_bw(base_size = 11) +
    ggplot2::theme(legend.position = "bottom")
  ggplot2::ggsave(out_png, p, width = 9, height = 8, dpi = 300)
  invisible(p)
}


###############################################################################
## 10. MAIN -------------------------------------------------------------------
###############################################################################

#' Per-species model quality (mean CV AUC and Boyce, presence and background
#' counts) from each species' SDM_results.csv. Cached to cfg$quality_file.
load_model_quality <- function(cfg, species) {
  qf <- file.path(cfg$proj_root, cfg$quality_file)
  if (file.exists(qf)) {
    q <- utils::read.csv(qf, stringsAsFactors = FALSE)
    if (all(species %in% q$species)) return(q)
    msg("  quality table is missing some species -- rebuilding")
  }
  msg("Building model-quality table from SDM_results.csv (one-off) ...")
  rows <- lapply(species, function(s) {
    p <- file.path(cfg$proj_root, cfg$model_dir, s, "SDM_results.csv")
    x <- tryCatch(utils::read.csv(p), error = function(e) NULL)
    if (is.null(x) || !nrow(x)) {
      return(data.frame(species = s, num_pres = NA, num_back = NA,
                        auc = NA, boyce = NA))
    }
    data.frame(species = s,
               num_pres = stats::median(x$num_pres, na.rm = TRUE),
               num_back = stats::median(x$num_back, na.rm = TRUE),
               auc      = mean(x$auc,   na.rm = TRUE),
               boyce    = mean(x$boyce, na.rm = TRUE))
  })
  q <- do.call(rbind, rows)
  utils::write.csv(q, qf, row.names = FALSE)
  msg("Saved ", qf)
  q
}

#' Species that fail cfg$quality_filter. Species with unknown quality fail.
quality_fails <- function(cfg, species) {
  qf <- cfg$quality_filter
  if (is.null(qf) || !length(qf)) return(character(0))
  q <- load_model_quality(cfg, species)
  q <- q[match(species, q$species), ]
  bad <- rep(FALSE, length(species))
  if (!is.null(qf$min_boyce)) bad <- bad | is.na(q$boyce)    | q$boyce    < qf$min_boyce
  if (!is.null(qf$min_back))  bad <- bad | is.na(q$num_back) | q$num_back < qf$min_back
  species[bad]
}

quality_tag <- function(cfg) {
  qf <- cfg$quality_filter
  if (is.null(qf) || !length(qf)) return("")
  paste0("_q", if (!is.null(qf$min_boyce)) paste0("B", qf$min_boyce) else "",
         if (!is.null(qf$min_back)) paste0("N", qf$min_back) else "")
}

main <- function(cfg = CFG, force_rebuild = FALSE) {

  set.seed(cfg$seed)
  options(nullmodel.verbose = isTRUE(cfg$verbose))
  for (p in c("terra", "Matrix")) {
    if (!requireNamespace(p, quietly = TRUE)) stop("Package '", p, "' is required.")
  }
  out_dir <- file.path(cfg$proj_root, cfg$out_dir)
  ensure_dir(out_dir)
  ensure_dir(file.path(out_dir, "rasters"))

  ## -- 10.1 template raster and valid pixels --------------------------------
  rastNA <- terra::rast(file.path(cfg$proj_root, cfg$rastNA_path))
  cells_valid <- which(!is.na(terra::values(rastNA)[, 1]))

  # restrict to the region (mainland vs Madagascar), as in Measures_of_change.R
  if (requireNamespace("rworldmap", quietly = TRUE) &&
      requireNamespace("sf", quietly = TRUE)) {
    # countriesLow is a lazy-loaded dataset, not a namespace object
    cl_env <- new.env()
    utils::data("countriesLow", package = "rworldmap", envir = cl_env)
    cl <- cl_env$countriesLow
    cl <- sf::st_as_sf(cl)
    shp <- if (cfg$region == "mdg") {
      cl[!is.na(cl$ISO_A3) & cl$ISO_A3 == "MDG", ]
    } else {
      cl[!is.na(cl$continent) & cl$continent == "Africa" &
         cl$GEO3 != "Western Indian Ocean", ]
    }
    reg_mask <- terra::rasterize(terra::vect(shp), rastNA)
    cells_valid <- intersect(cells_valid, which(!is.na(terra::values(reg_mask)[, 1])))
  } else {
    msg("rworldmap/sf not available -- using the full extent of rastNA. ",
        "Region masking is OFF, so mainland and Madagascar are pooled.")
  }
  npix <- length(cells_valid)
  msg("Region '", cfg$region, "': ", npix, " pixels")

  ## -- 10.2 species lists ---------------------------------------------------
  nbs <- build_nbs_lists(cfg)
  msg("NbS pool sizes: ",
      paste(names(nbs$lists), lengths(nbs$lists), sep = "=", collapse = ", "))
  utils::write.csv(as.data.frame(nbs$overlap),
                   file.path(out_dir, paste0("nbs_overlap_", cfg$region, ".csv")))

  ## reference pool for the null
  pool_species <- if (identical(cfg$reference_pool, "native")) {
    nbs$table$file_name[nbs$table$native]
  } else {
    nbs$table$file_name
  }
  pool_species <- sort(unique(pool_species))

  ## every species we need a matrix column for
  species <- sort(unique(c(unlist(nbs$lists, use.names = FALSE), pool_species)))
  if (is.finite(cfg$max_species)) {
    species <- species[seq_len(min(length(species), cfg$max_species))]
    msg("SMOKE TEST: restricted to ", length(species), " species")
  }

  ## -- 10.3 presence matrices (cached) --------------------------------------
  # the tag encodes every setting that changes the contents of the matrices,
  # so a cache is never silently reused after you change how presence is defined
  tag <- paste0(cfg$region, "_", cfg$clim_agg,
                if (identical(cfg$clim_agg, "single")) paste0(cfg$clim_sim) else
                  paste0("_t", cfg$pres_thresh, "_vp", cfg$min_sim_valid_prop),
                if (!cfg$na_as_absent) "_naDrop" else "")
  cache_file <- file.path(out_dir, paste0("presence_matrices_", tag, ".rds"))
  pm <- build_presence_matrices(cfg, species, cells_valid, npix,
                                cache_file, force = force_rebuild)

  # The cache tag is fixed above; everything written from here on also carries
  # the quality-filter suffix, so filtered runs never overwrite the main run.
  qtag <- quality_tag(cfg)
  dropped_q <- quality_fails(cfg, pm$species)
  if (nzchar(qtag)) {
    msg("Quality filter ", qtag, ": dropping ", length(dropped_q), " of ",
        length(pm$species), " species from NbS lists and reference pool")
    utils::write.csv(data.frame(species = dropped_q),
                     file.path(out_dir, paste0("quality_dropped_", tag, qtag, ".csv")),
                     row.names = FALSE)
  }
  tag <- paste0(tag, qtag)
  keep_sp <- setdiff(pm$species, dropped_q)

  sp_index <- stats::setNames(seq_along(pm$species), pm$species)
  nbs_idx  <- lapply(nbs$lists, function(v) unname(sp_index[v[v %in% keep_sp]]))
  nbs_idx  <- nbs_idx[lengths(nbs_idx) >= 2]
  pool_idx <- unname(sp_index[pool_species[pool_species %in% keep_sp]])
  msg("NbS pool sizes used: ",
      paste(names(nbs_idx), lengths(nbs_idx), sep = "=", collapse = ", "))
  msg("Reference pool: ", length(pool_idx), " species")

  ## -- 10.4 covariates for matched draws ------------------------------------
  covars <- data.frame(
    file_name = pm$species,
    n_occ = nbs$table$n_occ[match(pm$species, nbs$table$file_name)],
    stringsAsFactors = FALSE
  )
  covars$range_size <- Matrix::colSums(pm$P[[pm$baseline]])
  if ("growth_form" %in% names(nbs$table)) {
    covars$growth_form <- nbs$table$growth_form[match(pm$species, nbs$table$file_name)]
  }
  mvars <- intersect(cfg$match_vars %||% character(0), names(covars))
  strata <- if (length(mvars)) make_strata(covars, mvars, cfg$match_nbins) else NULL

  ## -- 10.5 run null A over types and warming levels ------------------------
  summ_rows <- list()
  obs_rows  <- list()

  for (deg in cfg$deg_future) {
    msg("=== warming level +", deg, " C ===")
    mats <- level_matrices(pm, deg)

    for (nm in names(nbs_idx)) {
      idx <- nbs_idx[[nm]]
      msg("  ", nm, " (n = ", length(idx), ")")

      obs <- observed_metrics(mats, idx)
      obs_rows[[length(obs_rows) + 1]] <- do.call(rbind, lapply(METRICS, function(m)
        data.frame(nbs_type = nm, warming = deg, n_species = length(idx),
                   metric = m,
                   obs_mean = mean(obs[[m]], na.rm = TRUE),
                   obs_sd   = stats::sd(obs[[m]], na.rm = TRUE),
                   stringsAsFactors = FALSE)))

      for (matched in c(FALSE, TRUE)) {
        st <- if (matched) strata else NULL
        if (matched && is.null(strata)) next
        res <- null_model_A(mats, idx, pool_idx, cfg, strata = st)
        summ_rows[[length(summ_rows) + 1]] <-
          summarise_null_A(res, nm, deg, length(idx),
                           matched = if (matched) paste0("matched on ",
                                                         paste(mvars, collapse = "+"))
                                     else "size only")

        if (isTRUE(cfg$write_rasters) && !matched) {
          for (m in c("turnover", "persistence", "loss_prop", "gain_prop")) {
            r <- terra::rast(rastNA)
            terra::values(r) <- NA_real_
            r[cells_valid] <- res[[m]]$ses
            fn <- file.path(out_dir, "rasters",
                            sprintf("SES_%s_%s_%s_%s%s.tif", m,
                                    gsub("[^A-Za-z]", "", nm), deg, cfg$region,
                                    qtag))
            terra::writeRaster(r, fn, overwrite = TRUE)
          }
        }
      }
    }
    rm(mats); gc()
  }

  observed <- do.call(rbind, obs_rows)
  summ     <- do.call(rbind, summ_rows)
  utils::write.csv(observed, file.path(out_dir, paste0("observed_metrics_", tag, ".csv")),
                   row.names = FALSE)
  utils::write.csv(summ, file.path(out_dir, paste0("nullA_regional_", tag, ".csv")),
                   row.names = FALSE)

  ## -- 10.6 null B: common-n rarefaction (at the headline warming level) ----
  headline <- if ("2.0" %in% cfg$deg_future) "2.0" else cfg$deg_future[1]
  mats_h   <- level_matrices(pm, headline)
  n_common <- min(lengths(nbs_idx))
  msg("Common-n rarefaction at +", headline, " C, n = ", n_common)
  rareB <- null_model_B(mats_h, nbs_idx, n_common, cfg)
  rareB$warming <- headline
  utils::write.csv(rareB, file.path(out_dir, paste0("nullB_commonN_", tag, ".csv")),
                   row.names = FALSE)

  ## -- 10.7 null C: pool-size response curve --------------------------------
  msg("Pool-size response curve at +", headline, " C")
  curve <- null_model_C(mats_h, pool_idx, cfg$curve_sizes, cfg)
  curve$warming <- headline
  utils::write.csv(curve, file.path(out_dir, paste0("nullC_poolsize_curve_", tag, ".csv")),
                   row.names = FALSE)

  ## -- 10.8 figures ---------------------------------------------------------
  if (isTRUE(cfg$make_figures)) {
    fig_poolsize_curve(curve, observed[observed$warming == headline, ],
                       file.path(out_dir, paste0("fig_nullC_poolsize_", tag, ".png")))
    fig_common_n(rareB, n_common,
                 file.path(out_dir, paste0("fig_nullB_commonN_", tag, ".png")))
    fig_ses(summ, file.path(out_dir, paste0("fig_nullA_ses_", tag, ".png")))
  }

  msg("Done. Outputs in ", out_dir)
  invisible(list(observed = observed, nullA = summ, nullB = rareB, nullC = curve,
                 pm = pm, nbs = nbs))
}


###############################################################################
## 11. HOW TO REPORT THIS IN THE PAPER ----------------------------------------
###############################################################################
#
# Methods paragraph (adapt):
#
#   "Because the five NbS types differ by two orders of magnitude in the number
#    of candidate species available (Table 1), and because compositional
#    metrics computed on small species pools have both different expected
#    values and much larger variance than those computed on large pools, we
#    compared each NbS type against a size-matched null. For each NbS type and
#    warming level we drew 999 random species sets of the same size from the
#    pool of all NNNN modelled species and recomputed every metric in each
#    pixel. Observed values are reported as standardised effect sizes,
#    SES = (obs - mean_null) / sd_null, with a two-sided rank-based p. We
#    repeated the randomisation with draws stratified by occurrence-count and
#    range-size quintiles, so that the null additionally controls for
#    differences among NbS pools in data quantity and species commonness. To
#    visualise the pool-size effect directly we also subsampled every NbS type
#    to a common pool size (n = 34, the smallest pool) and computed the
#    expected value of each metric across a gradient of random pool sizes."
#
# Results, then, are one of three stories, and you should say plainly which:
#
#   1. |SES| small for all types  -> the among-type differences in
#      Figure_bars_scatter are a pool-size artefact. This is a legitimate and
#      publishable finding: it says the choice of NbS type does not by itself
#      determine climatic stability, and it redirects the paper towards the
#      spatial results (which are unaffected, because within a type the pool is
#      constant across pixels).
#
#   2. SES large and consistent for some types -> you have a real difference,
#      now properly demonstrated, and it is a much stronger claim than before.
#
#   3. SES large for the unmatched null but small for the matched null -> the
#      difference is driven by aliens being data-poor and narrow-ranged rather
#      than by anything about being alien. Also an interesting result, and one
#      that ties directly into the niche-truncation issue (section 5.2 of the
#      review).
#
# Note that the SPATIAL patterns (which pixels are stable) are not affected by
# pool size in the same way, because pool size is constant across pixels within
# a type. The per-pixel SES rasters written by this script are still worth
# showing, because they identify places where a type is more or less stable
# than a random set of the same size would be there.
#
###############################################################################

if (!isTRUE(getOption("nullmodel.skip_run"))) {
  main()
}
