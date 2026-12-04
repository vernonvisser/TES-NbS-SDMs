#******************************************************************************
### Inputs: climate stacks, grid template, species selection
#******************************************************************************

#' Path under the repository root.
rp <- function(cfg, ...) file.path(cfg$root, ...)

#' One row per climate stack file the pipeline uses: simulation number (the
#' row of scenario_names.csv, i.e. the n in env_stack<n>), warming level, path.
#' Simulations from cfg$drop_models are excluded (design Q7).
stack_table <- function(cfg, scenario_file) {
  sc <- utils::read.csv(scenario_file, stringsAsFactors = FALSE)
  sc$sim <- seq_len(nrow(sc))
  drop <- grepl(paste(cfg$drop_models, collapse = "|"), sc$scenario)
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
#' NOTE: flags currently come from the v1 species list; the corrected flags
#' (register A9, A10; WCVP, design Q9) replace this when those targets exist.
eligible_species <- function(cfg) {
  sc <- utils::read.csv(rp(cfg, cfg$species_file), stringsAsFactors = FALSE)
  sc$sp <- gsub(" ", "_", sc$name)
  sc <- sc[!duplicated(sc$sp), ]
  nat <- as.logical(sc$native_afr); nat[is.na(nat)] <- FALSE
  pool <- nat | sc$NbS_afforestation %in% 1 | sc$NbS_agroforestry %in% 1
  sp <- sc$sp[pool]
  sp[file.exists(rp(cfg, cfg$occ_dir, paste0(sp, ".csv")))]
}

#' Ten species spanning the range of buffer size and presence count, for the
#' timing step (design section 7, step 1). Deterministic.
timing_species <- function(cfg, n = 10) {
  q  <- utils::read.csv(rp(cfg, cfg$quality_file), stringsAsFactors = FALSE)
  q  <- q[q$species %in% eligible_species(cfg) & q$num_pres >= cfg$min_pres, ]
  ob <- q[order(q$num_back), ]
  op <- q[order(-q$num_pres), ]
  pick <- c(head(ob$species, 2), tail(ob$species, 2), head(op$species, 2))
  rest <- ob$species[!ob$species %in% pick]
  mid  <- rest[round(seq(0.2, 0.8, length.out = n - length(unique(pick))) * length(rest))]
  unique(c(pick, mid))[seq_len(n)]
}
