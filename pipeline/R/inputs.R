#******************************************************************************
### Inputs: climate stacks, grid template, species selection
#******************************************************************************

#' Path under the repository root; absolute paths (the v2 products on local
#' disk, C:/sdm_v2/...) are returned unchanged.
rp <- function(cfg, ...) {
  p <- file.path(...)
  ifelse(grepl("^([A-Za-z]:|/)", p), p, file.path(cfg$root, p))
}

#' Species-list names (v1, underscored) to the GBIF accepted species of the v2
#' occurrence stage (design Q5: synonyms merged, register A11, A13). NA where
#' the name was rejected. `nm` is the cand_names target.
to_v2 <- function(sp, nm) {
  k <- nm[nm$keep, ]
  gsub(" ", "_", k$species[match(gsub("_", " ", sp), k$name)])
}

#' One row per climate stack file the pipeline uses: simulation number (the
#' row of scenario_names.csv, i.e. the n in env_stack<n>), warming level, path.
#' Simulations from cfg$drop_models (design Q7) and cfg$drop_scenarios (Q16)
#' are excluded.
stack_table <- function(cfg, scenario_file) {
  sc <- utils::read.csv(scenario_file, stringsAsFactors = FALSE)
  sc$sim <- seq_len(nrow(sc))
  drop <- grepl(paste(cfg$drop_models, collapse = "|"), sc$scenario) |
    sc$scenario %in% cfg$drop_scenarios
  rows <- lapply(cfg$levels, function(l) {
    col  <- paste0("temp_", l)
    keep <- sc$sim[!drop & !is.na(sc[[col]])]
    data.frame(sim = keep, level = l,
               file = rp(cfg, cfg$pred_dir, sprintf("env_stack%d_%s.tif", keep, l)),
               stringsAsFactors = FALSE)
  })
  st <- do.call(rbind, rows)
  st <- st[file.exists(st$file), ]
  n  <- table(factor(st$level, levels = cfg$levels))
  bad <- n != cfg$expected_sims[names(n)]
  if (any(bad)) stop("Unexpected simulation counts: ",
                     paste(names(n)[bad], n[bad], sep = "=", collapse = ", "))
  st
}

#' The 0.25 deg template and its land cells.
load_template <- function(cfg) {
  r <- terra::rast(rp(cfg, cfg$rastNA))
  list(r = r, valid = which(!is.na(terra::values(r)[, 1])))
}

#' Species eligible for v2 (design Q12, Q2): in at least one mainland pool
#' (native to the mainland, or flagged for afforestation or agroforestry), with
#' an occurrence file. The presence threshold is applied in sdm_prep(), after
#' de-duplication to cells.
#' Pool flags from the status_files target (WCVP native status and corrected
#' PROTA / BGCI flags, design Q9; register A9, A10). Used for the full run.
pool_species <- function(cfg, status_files) {
  st <- utils::read.csv(status_files[basename(status_files) == "species_status.csv"],
                        stringsAsFactors = FALSE)
  sp <- sort(unique(gsub(" ", "_", st$species[st$in_pool])))
  sp[file.exists(rp(cfg, cfg$occ_dir, paste0(sp, ".csv")))]
}

#' As pool_species(), but with the v1 species-list flags mapped to v2 names.
#' Kept unchanged because the timing and pilot selections (made 2026-12-07)
#' used it; not for new selections (v1 flags carry register A9, A10).
eligible_species <- function(cfg, nm) {
  sc <- utils::read.csv(rp(cfg, cfg$species_file), stringsAsFactors = FALSE)
  sc$sp <- gsub(" ", "_", sc$name)
  sc <- sc[!duplicated(sc$sp), ]
  nat <- as.logical(sc$native_afr); nat[is.na(nat)] <- FALSE
  pool <- nat | sc$NbS_afforestation %in% 1 | sc$NbS_agroforestry %in% 1
  sp <- unique(stats::na.omit(to_v2(sc$sp[pool], nm)))
  sp[file.exists(rp(cfg, cfg$occ_dir, paste0(sp, ".csv")))]
}

#' Ten species spanning the range of buffer size and presence count, for the
#' timing step (design section 7, step 1). Deterministic.
timing_species <- function(cfg, nm, n = 10) {
  q  <- utils::read.csv(rp(cfg, cfg$quality_file), stringsAsFactors = FALSE)
  q$species <- to_v2(q$species, nm); q <- q[!duplicated(q$species), ]
  q  <- q[q$species %in% eligible_species(cfg, nm) & q$num_pres >= cfg$min_pres, ]
  ob <- q[order(q$num_back), ]
  op <- q[order(-q$num_pres), ]
  pick <- c(head(ob$species, 2), tail(ob$species, 2), head(op$species, 2))
  rest <- ob$species[!ob$species %in% pick]
  mid  <- rest[round(seq(0.2, 0.8, length.out = n - length(unique(pick))) * length(rest))]
  unique(c(pick, mid))[seq_len(n)]
}

#' Pilot species (design section 7, step 2): ~n species stratified by
#' presence count and v1 Boyce (tercile x tercile), plus up to `per_pool` from
#' each small NbS pool so every pool the paper reports is represented.
#' v1's chosen multiplier is not used as a stratum: v1 indexed regmult wrongly
#' (register A3), so its values are not the multipliers actually fitted.
#' Deterministic (cfg$seed).
#' The selection was made once (2026-12-07, on the v1 occurrence files) and is
#' frozen in pilot_species.csv, so pilot results stay comparable across
#' pipeline changes; `pilot_file` maps that list to v2 accepted names. Without
#' a file, the stratified selection below runs afresh.
pilot_species <- function(cfg, nm, pilot_file = NULL, n = 150, per_pool = 6) {
  if (!is.null(pilot_file)) {
    sp <- to_v2(utils::read.csv(pilot_file, stringsAsFactors = FALSE)$species, nm)
    sp <- unique(stats::na.omit(sp))
    return(sort(sp[file.exists(rp(cfg, cfg$occ_dir, paste0(sp, ".csv")))]))
  }
  q  <- utils::read.csv(rp(cfg, cfg$quality_file), stringsAsFactors = FALSE)
  q$species <- to_v2(q$species, nm); q <- q[!duplicated(q$species), ]
  q  <- q[q$species %in% eligible_species(cfg, nm) & q$num_pres >= cfg$min_pres, ]
  sc <- utils::read.csv(rp(cfg, cfg$species_file), stringsAsFactors = FALSE)
  sc$sp <- to_v2(gsub(" ", "_", sc$name), nm); sc <- sc[!duplicated(sc$sp), ]
  sc <- sc[sc$sp %in% q$species, ]
  nat <- as.logical(sc$native_afr) %in% TRUE
  pools <- list(
    afforestation_alien = sc$sp[sc$NbS_afforestation %in% 1 & !nat],
    afforestation_native = sc$sp[sc$NbS_afforestation %in% 1 & nat],
    agroforestry_alien  = sc$sp[sc$NbS_agroforestry %in% 1 & !nat],
    agroforestry_native = sc$sp[sc$NbS_agroforestry %in% 1 & nat])
  set.seed(cfg$seed)
  pick <- unique(unlist(lapply(pools, function(p)
    if (length(p) <= per_pool) p else sample(sort(p), per_pool))))
  tert <- function(x) cut(x, stats::quantile(x, c(0, 1/3, 2/3, 1), na.rm = TRUE),
                          include.lowest = TRUE, labels = FALSE)
  q$stratum <- paste(tert(q$num_pres), tert(q$boyce))
  rest <- q[!q$species %in% pick & !is.na(q$boyce), ]
  rest <- rest[order(rest$species), ]
  per  <- ceiling((n - length(pick)) / length(unique(rest$stratum)))
  more <- unlist(lapply(split(rest$species, rest$stratum), function(s)
    if (length(s) <= per) s else sample(s, per)))
  sort(unique(c(pick, more)))[seq_len(min(n, length(unique(c(pick, more)))))]
}

#' The fixed 12-stack tuning subset (design section 7, tuning-subset check):
#' baseline stacks chosen to cover every driving GCM and every RCM, one stack
#' per GCM-RCM pair, RCP8.5 preferred (the two RCP baselines of a pair are
#' near-identical). Greedy cover in file order, then filled to n with the
#' pairs whose GCM is least represented. Depends only on the scenario file, so
#' it is fixed before any result exists.
tune_subset_sims <- function(cfg, scenario_file, stacks, n = 12) {
  sc <- utils::read.csv(scenario_file, stringsAsFactors = FALSE)
  sc$sim <- seq_len(nrow(sc))
  # scenario = "<RCM>-<GCM>"; column global_model holds the RCM, regional_model the GCM
  sc$rcm <- sc$global_model; sc$gcm <- sc$regional_model
  sc <- sc[sc$sim %in% stacks$sim[stacks$level == cfg$baseline], ]
  sc <- sc[order(sc$rcp != "rcp85", sc$sim), ]
  sc <- sc[!duplicated(paste(sc$rcm, sc$gcm)), ]
  sc <- sc[order(sc$sim), ]
  chosen <- integer(0)
  repeat {
    cov <- sc[sc$sim %in% chosen, ]
    gain <- (!sc$gcm %in% cov$gcm) + (!sc$rcm %in% cov$rcm)
    gain[sc$sim %in% chosen] <- 0
    if (max(gain) == 0) break
    chosen <- c(chosen, sc$sim[which.max(gain)])
  }
  while (length(chosen) < n) {
    left <- sc[!sc$sim %in% chosen, ]
    used <- table(factor(sc$gcm[sc$sim %in% chosen], levels = unique(sc$gcm)))
    left <- left[order(used[left$gcm], left$sim), ]
    chosen <- c(chosen, left$sim[1])
  }
  sort(chosen)
}
