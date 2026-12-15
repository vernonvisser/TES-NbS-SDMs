#******************************************************************************
### Occurrence acquisition and cleaning (design Q5, Q8, Q11, Q12)
#******************************************************************************
# Replaces v1's GBIF_occ_download.R, BIEN_occurrences.R and
# Occurrence_data_cleaning.R, with the v1 bugs fixed:
#   A11  BIEN and GBIF names reconciled to one GBIF accepted species key, so a
#        species is one model, not two.
#   A12  de-duplication keeps one record per coordinate (preferring GBIF), not
#        zero copies of a repeated BIEN record.
#   A13  names matched within kingdom Plantae, exact matches only (no wasps);
#        files named by the accepted GBIF species name.
#   C6   records in sea cells next to land are moved to the nearest land cell,
#        as v1 intended (its snapping never ran).
#   C7   year >= 1950 (v1's `> 1950` dropped 1950); undated records are a
#        setting (`keep_undated`), counted either way.
#
# Two GBIF downloads (Q5, revised 2026-12-08): every candidate species within
# the study extent, and a global download for planting-pool candidates only
# (needed for the Q11 truncation diagnostic). Both as SIMPLE_PARQUET.
# Cultivated records are kept and flagged (Q8); LIVING_SPECIMEN is excluded.
#
# Credentials: GBIF_USER, GBIF_PWD, GBIF_EMAIL from .Renviron (never stored).
# Submitting a download also needs SDM_GBIF_SUBMIT=yes in the environment, so
# a plain tar_make() can never start one by accident.
#
# Settings live in occ_config(), separate from pipeline_config(), so changing
# them does not invalidate the SDM targets.
#******************************************************************************

occ_config <- function() {
  list(
    root            = normalizePath("..", winslash = "/"),
    raw_dir         = "C:/sdm_v2/raw",            # downloads (local disk)
    out_dir         = "C:/sdm_v2/occurrences",    # cleaned per-species files
    candidates_file = "Output/Species_list/Combined_list.csv",
    prota_file      = "Output/Species_list/PROTA_spp.csv",
    bgci_file       = "Output/Species_list/BCGI_timber_trees_GBIF_corrected.csv",
    rastNA          = "Output/rastNA.tif",
    urban_file      = "Data/Spatial/ne_50m_urban_areas.shp",
    extent_wkt      = "POLYGON((10 -36,52 -36,52 -4,10 -4,10 -36))",  # rastNA extent
    basis           = c("PRESERVED_SPECIMEN", "HUMAN_OBSERVATION",
                        "OBSERVATION", "MACHINE_OBSERVATION"),     # no LIVING_SPECIMEN
    bien_countries  = c("South Africa", "Angola", "Zambia", "Malawi", "Mozambique",
                        "Zimbabwe", "Botswana", "Namibia", "Lesotho", "Swaziland",
                        "Madagascar"),          # Madagascar records still fit models (Q12)
    min_year        = 1950,
    keep_undated    = FALSE,
    max_uncert_m    = 28000,                    # ~ one 0.25 deg cell
    cultivated_means  = c("MANAGED"),           # GBIF establishmentMeans
    cultivated_degree = c("CULTIVATED", "CAPTIVE", "RELEASED"),  # degreeOfEstablishment
    write_min_cells = 25,                       # = pipeline_config()$min_pres
    batch_size      = 250
  )
}

orp <- function(oc, ...) file.path(oc$root, ...)

## ---------------------------------------------------------------------------
## Candidates and names
## ---------------------------------------------------------------------------

#' Candidate names (v1 combined list) with a planting flag: in PROTA (agroforestry)
#' or the BGCI timber-tree list (afforestation). The flag only decides which
#' species get the global download; pool membership is decided later (A9, Q9).
occ_candidates <- function(oc) {
  cl <- utils::read.csv(orp(oc, oc$candidates_file), stringsAsFactors = FALSE)
  nm <- sort(unique(trimws(cl$name[!is.na(cl$name) & cl$name != ""])))
  prota <- utils::read.csv(orp(oc, oc$prota_file), stringsAsFactors = FALSE)
  bgci  <- utils::read.csv(orp(oc, oc$bgci_file), stringsAsFactors = FALSE)
  plant <- unique(c(prota$GBIFSpecies, prota$Taxon, bgci$canonicalName,
                    if ("species" %in% names(bgci)) bgci$species))
  data.frame(name = nm, planting = nm %in% plant, stringsAsFactors = FALSE)
}

#' Match names to the GBIF backbone within Plantae (A13). Kept: exact matches
#' at species rank or below, accepted or synonym; the model unit is the
#' accepted species (speciesKey / species), so synonyms merge (A11).
#' Everything else is kept in the table with a reason, for review.
match_names <- function(names, chunk = 1000) {
  names <- unique(names[!is.na(names) & names != ""])
  idx <- split(seq_along(names), ceiling(seq_along(names) / chunk))
  res <- lapply(idx, function(i) {
    for (a in 1:3) {
      r <- tryCatch(rgbif::name_backbone_checklist(
             data.frame(name = names[i], kingdom = "Plantae")), error = function(e) NULL)
      if (!is.null(r)) break
      Sys.sleep(10 * a)
    }
    if (is.null(r)) stop("GBIF name matching failed after 3 attempts")
    r <- as.data.frame(r)
    get <- function(v) if (v %in% names(r)) r[[v]] else rep(NA, nrow(r))
    data.frame(name = names[i], matchType = get("matchType"), rank = get("rank"),
               status = get("status"), kingdom = get("kingdom"),
               usageKey = get("usageKey"), speciesKey = get("speciesKey"),
               species = get("species"), stringsAsFactors = FALSE)
  })
  m <- do.call(rbind, res)
  ok_rank <- m$rank %in% c("SPECIES", "SUBSPECIES", "VARIETY", "FORM")
  ok_stat <- m$status %in% c("ACCEPTED", "SYNONYM", "HOMOTYPIC_SYNONYM",
                             "HETEROTYPIC_SYNONYM", "PROPARTE_SYNONYM")
  m$reason <- ifelse(!m$kingdom %in% "Plantae", "not_plantae",
              ifelse(!m$matchType %in% "EXACT", paste0("match_", tolower(m$matchType)),
              ifelse(!ok_rank, "higher_rank",
              ifelse(!ok_stat, paste0("status_", tolower(m$status)),
              ifelse(is.na(m$speciesKey), "no_species_key", "ok")))))
  m$keep <- m$reason == "ok"
  rownames(m) <- NULL
  m
}

## ---------------------------------------------------------------------------
## GBIF downloads (frozen after the first run)
## ---------------------------------------------------------------------------

gbif_submit <- function(keys, scope, oc) {
  if (!identical(Sys.getenv("SDM_GBIF_SUBMIT"), "yes"))
    stop("GBIF download not submitted: set SDM_GBIF_SUBMIT=yes to submit (", scope, ")")
  cred <- trimws(Sys.getenv(c("GBIF_USER", "GBIF_PWD", "GBIF_EMAIL")))  # CRLF .Renviron
  if (any(cred == "")) stop("GBIF_USER, GBIF_PWD and GBIF_EMAIL must be set in .Renviron")
  keys <- sort(unique(stats::na.omit(keys)))
  preds <- list(
    rgbif::pred_in("speciesKey", keys),
    rgbif::pred_in("basisOfRecord", oc$basis),
    rgbif::pred("hasCoordinate", TRUE),
    rgbif::pred("hasGeospatialIssue", FALSE),
    rgbif::pred("occurrenceStatus", "PRESENT"),
    rgbif::pred_or(rgbif::pred_gte("year", oc$min_year), rgbif::pred_isnull("year")))
  if (scope == "extent") preds <- c(preds, list(rgbif::pred_within(oc$extent_wkt)))
  d <- do.call(rgbif::occ_download,
               c(preds, list(format = "SIMPLE_PARQUET", user = cred[[1]],
                             pwd = cred[[2]], email = cred[[3]])))
  list(key = as.character(d), scope = scope, n_keys = length(keys),
       submitted = format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
}

#' Wait for a submitted download, fetch and unzip it; record DOI and citation.
#' Returns the directory holding the Parquet files.
gbif_fetch <- function(sub, oc) {
  dir <- file.path(oc$raw_dir, paste0("gbif_", sub$scope))
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  rgbif::occ_download_wait(sub$key, status_ping = 120, quiet = TRUE)
  z <- rgbif::occ_download_get(sub$key, path = dir, overwrite = TRUE)
  ex <- file.path(dir, sub$key)
  utils::unzip(z, exdir = ex)
  meta <- rgbif::occ_download_meta(sub$key)
  writeLines(c(paste("key:", sub$key), paste("doi:", meta$doi),
               paste("records:", meta$totalRecords),
               paste("citation: GBIF.org (", format(Sys.Date(), "%d %B %Y"),
                     ") GBIF Occurrence Download https://doi.org/", meta$doi, sep = "")),
             file.path(dir, "download_info.txt"))
  pq <- list.files(ex, pattern = "parquet$", full.names = TRUE, include.dirs = TRUE)
  if (!length(pq)) stop("no Parquet output found in ", ex)
  pq[1]
}

## ---------------------------------------------------------------------------
## BIEN (frozen after the first run)
## ---------------------------------------------------------------------------

#' BIEN records for the study countries, cultivated included and flagged (Q8),
#' native and introduced records both (natives.only = FALSE). Records BIEN took
#' from GBIF are dropped, since the GBIF download already holds them.
#' Each country is saved to raw/bien_countries/ as it finishes, so a failed or
#' interrupted run only redoes the countries not yet saved.
bien_download <- function(oc) {
  cdir <- file.path(oc$raw_dir, "bien_countries")
  dir.create(cdir, recursive = TRUE, showWarnings = FALSE)
  keep_cols <- c("scrubbed_species_binomial", "latitude", "longitude",
                 "date_collected", "datasource", "dataset",
                 "is_cultivated_observation", "observation_type", "query_country")
  parts <- lapply(oc$bien_countries, function(ct) {
    f <- file.path(cdir, paste0(gsub("[^A-Za-z]", "_", ct), ".parquet"))
    if (file.exists(f)) return(as.data.frame(arrow::read_parquet(f)))
    r <- NULL
    for (a in 1:5) {
      r <- tryCatch(BIEN::BIEN_occurrence_country(country = ct, cultivated = TRUE,
                                                  natives.only = FALSE,
                                                  observation.type = TRUE),
                    error = function(e) NULL)
      if (is.data.frame(r) && nrow(r) > 0) break  # empty = failed query
      r <- NULL
      Sys.sleep(60 * a)
    }
    if (is.null(r)) stop("BIEN download failed for ", ct)
    r$query_country <- ct
    r <- r[, intersect(keep_cols, names(r)), drop = FALSE]
    r$date_collected <- as.character(r$date_collected)
    arrow::write_parquet(r, f)
    message(format(Sys.time()), " BIEN ", ct, ": ", nrow(r), " records")
    r
  })
  cols <- Reduce(intersect, lapply(parts, names))
  b <- do.call(rbind, lapply(parts, function(p) p[, cols, drop = FALSE]))
  b <- b[!is.na(b$scrubbed_species_binomial) & !is.na(b$latitude) &
           !b$datasource %in% "GBIF", ]
  f <- file.path(oc$raw_dir, "bien.parquet")
  arrow::write_parquet(b, f)
  f
}

## ---------------------------------------------------------------------------
## Cleaning, in batches of species
## ---------------------------------------------------------------------------

#' One row per accepted species key, with its planting flag (any candidate
#' name mapping to it is a planting candidate).
occ_species_table <- function(cand_names, candidates) {
  ok <- cand_names[cand_names$keep, ]
  ok$planting <- candidates$planting[match(ok$name, candidates$name)] %in% TRUE
  sp <- stats::aggregate(planting ~ speciesKey + species, ok, any)
  sp <- sp[order(sp$speciesKey), ]
  sp <- sp[!duplicated(sp$speciesKey), ]
  rownames(sp) <- NULL
  sp
}

#' Batches of species for the cleaning branches.
occ_batches <- function(occ_species, oc) {
  b <- split(occ_species, ceiling(seq_len(nrow(occ_species)) / oc$batch_size))
  lapply(b, function(d) { rownames(d) <- NULL; d })
}

#' Read GBIF records for some species keys from a downloaded Parquet dataset,
#' with the columns the cleaning needs (lower-case GBIF names).
read_gbif <- function(dir, keys) {
  if (is.null(dir) || !length(keys)) return(NULL)
  # GBIF's SIMPLE_PARQUET holds thousands of part-files, some 0 bytes, which
  # arrow refuses to open; read only the non-empty parts.
  fs <- list.files(dir, full.names = TRUE, recursive = TRUE)
  fs <- fs[file.size(fs) > 0]
  ds <- arrow::open_dataset(fs, format = "parquet")
  nm <- tolower(names(ds))
  want <- c("gbifid", "specieskey", "decimallatitude", "decimallongitude",
            "coordinateuncertaintyinmeters", "year", "basisofrecord",
            "establishmentmeans", "degreeofestablishment")
  cols <- names(ds)[nm %in% want]
  kcol <- names(ds)[nm == "specieskey"]
  x <- dplyr::collect(dplyr::select(
         dplyr::filter(ds, .data[[kcol]] %in% keys), dplyr::all_of(cols)))
  x <- as.data.frame(x); names(x) <- tolower(names(x))
  x
}

#' Clean all species in one batch. Returns a summary row per species and the
#' per-cell record counts within the study extent (for the target-group
#' raster). Writes <species>.csv for species with >= write_min_cells cells in
#' the extent, and for every planting candidate (global records, Q11).
clean_batch <- function(batch, gbif_extent, gbif_global, bien_file, bien_names, oc) {
  dir.create(oc$out_dir, recursive = TRUE, showWarnings = FALSE)
  tpl   <- terra::rast(orp(oc, oc$rastNA))
  urban <- sf::st_read(orp(oc, oc$urban_file), quiet = TRUE)
  gx <- read_gbif(gbif_extent, batch$speciesKey[!batch$planting])
  gg <- read_gbif(gbif_global, batch$speciesKey[batch$planting])
  parts <- Filter(function(d) !is.null(d) && nrow(d), list(gx, gg))
  g <- if (length(parts) == 2) {
    common <- intersect(names(gx), names(gg)); rbind(gx[, common], gg[, common])
  } else if (length(parts) == 1) parts[[1]] else
    data.frame(specieskey = numeric(0))
  bien <- if (!is.null(bien_file)) as.data.frame(arrow::read_parquet(bien_file)) else NULL
  if (!is.null(bien)) {
    bn <- bien_names[bien_names$keep, ]
    bien$specieskey <- bn$speciesKey[match(bien$scrubbed_species_binomial, bn$name)]
    bien <- bien[bien$specieskey %in% batch$speciesKey, ]
  }
  cell_counts <- integer(0)
  rows <- lapply(seq_len(nrow(batch)), function(i) {
    k <- batch$speciesKey[i]
    r <- assemble_records(g[g$specieskey == k, , drop = FALSE],
                          if (!is.null(bien)) bien[bien$specieskey == k, , drop = FALSE], oc)
    cl <- clean_records(r, tpl, urban, oc)
    ext <- cl$records[cl$records$in_extent, ]
    cells <- terra::cellFromXY(tpl, cbind(ext$lon, ext$lat))
    tab <- table(cells)
    cell_counts <<- c(cell_counts, stats::setNames(as.integer(tab), names(tab)))
    n_cells <- length(unique(cells))
    n_cells_wild <- length(unique(cells[!ext$cultivated]))
    file <- NA_character_
    if (n_cells >= oc$write_min_cells || batch$planting[i]) {
      file <- file.path(oc$out_dir, paste0(gsub(" ", "_", batch$species[i]), ".csv"))
      utils::write.csv(cl$records, file, row.names = FALSE)
    }
    data.frame(species = batch$species[i], speciesKey = k, planting = batch$planting[i],
               t(cl$counts), n_cells_extent = n_cells, n_cells_wild = n_cells_wild,
               n_cultivated = sum(cl$records$cultivated), file = file)
  })
  cc <- tapply(cell_counts, names(cell_counts), sum)
  list(summary = do.call(rbind, rows),
       cell_counts = data.frame(cell = as.integer(names(cc)), n = as.integer(cc)))
}

#' One table per species from GBIF and BIEN records, with a cultivated flag.
assemble_records <- function(g, b, oc) {
  out <- list()
  if (!is.null(g) && nrow(g)) {
    em <- toupper(if ("establishmentmeans" %in% names(g)) g$establishmentmeans else NA)
    de <- toupper(if ("degreeofestablishment" %in% names(g)) g$degreeofestablishment else NA)
    out$g <- data.frame(
      id = as.character(g$gbifid), source = "GBIF",
      lon = as.numeric(g$decimallongitude), lat = as.numeric(g$decimallatitude),
      year = as.integer(g$year),
      uncert = as.numeric(g$coordinateuncertaintyinmeters),
      cultivated = em %in% oc$cultivated_means | de %in% oc$cultivated_degree)
  }
  if (!is.null(b) && nrow(b)) {
    yr <- suppressWarnings(as.integer(substr(as.character(b$date_collected), 1, 4)))
    out$b <- data.frame(
      id = paste0("BIEN", seq_len(nrow(b))), source = "BIEN",
      lon = as.numeric(b$longitude), lat = as.numeric(b$latitude),
      year = yr, uncert = NA_real_,
      cultivated = b$is_cultivated_observation %in% c(1, TRUE, "1"))
  }
  if (!length(out)) return(data.frame(id = character(), source = character(),
    lon = numeric(), lat = numeric(), year = integer(), uncert = numeric(),
    cultivated = logical()))
  do.call(rbind, out)
}

#' Cleaning steps in order, counting records left after each.
clean_records <- function(r, tpl, urban, oc) {
  n <- c(raw = nrow(r))
  r <- r[is.finite(r$lon) & is.finite(r$lat) & !(r$lon == 0 & r$lat == 0) &
           abs(r$lat) <= 90 & abs(r$lon) <= 180, ]
  n["coords"] <- nrow(r)
  # year (C7): >= min_year; undated kept only if keep_undated
  undated <- is.na(r$year)
  n["undated"] <- sum(undated)
  r <- r[(!undated & r$year >= oc$min_year) | (undated & oc$keep_undated), ]
  n["year"] <- nrow(r)
  # uncertainty and quarter-degree rounding (v1 rules)
  r <- r[is.na(r$uncert) | r$uncert < oc$max_uncert_m, ]
  q <- c(0, 0.25, 0.5, 0.75)
  r <- r[!((r$lon - floor(r$lon)) %in% q | (r$lat - floor(r$lat)) %in% q), ]
  n["precision"] <- nrow(r)
  # study extent: snap sea points next to land (C6), drop the rest of the sea
  r$in_extent <- !is.na(terra::cellFromXY(tpl, cbind(r$lon, r$lat)))
  if (any(r$in_extent)) {
    i  <- which(r$in_extent)
    cl <- terra::cellFromXY(tpl, cbind(r$lon[i], r$lat[i]))
    v  <- terra::values(tpl)[, 1]
    sea <- is.na(v[cl])
    if (any(sea)) {
      adj <- terra::adjacent(tpl, cl[sea], directions = "queen")
      new <- apply(adj, 1, function(a) { a <- a[!is.na(a) & !is.na(v[a])]
        if (length(a)) a[1] else NA_real_ })   # first land neighbour
      new <- as.numeric(new)                    # all-NA would be logical
      xy  <- terra::xyFromCell(tpl, new)
      j   <- i[sea]
      r$lon[j] <- ifelse(is.na(new), r$lon[j], xy[, 1])
      r$lat[j] <- ifelse(is.na(new), r$lat[j], xy[, 2])
      drop <- j[is.na(new)]
      if (length(drop)) r <- r[-drop, ]
    }
  }
  n["land"] <- nrow(r)
  # de-duplicate (A12): one record per coordinate and cultivated status,
  # preferring GBIF
  r <- r[order(r$source != "GBIF"), ]
  r <- r[!duplicated(r[, c("lon", "lat", "cultivated")]), ]
  n["dedup"] <- nrow(r)
  # CoordinateCleaner (v1 tests)
  if (nrow(r)) {
    r$species <- "sp"
    f <- tryCatch(CoordinateCleaner::clean_coordinates(
           r, lon = "lon", lat = "lat", species = "species",
           tests = c("capitals", "centroids", "equal", "gbif", "institutions", "urban"),
           urban_ref = urban, value = "flagged", verbose = FALSE),
         error = function(e) tryCatch(CoordinateCleaner::clean_coordinates(
           r, lon = "lon", lat = "lat", species = "species",
           tests = c("capitals", "centroids", "equal", "gbif", "institutions"),
           value = "flagged", verbose = FALSE), error = function(e) rep(TRUE, nrow(r))))
    r <- r[f, ]; r$species <- NULL
  }
  n["coordcleaner"] <- nrow(r)
  list(records = r, counts = n)
}

## ---------------------------------------------------------------------------
## Outputs
## ---------------------------------------------------------------------------

#' Target-group raster (design Q10): cleaned records per land cell, summed over
#' every candidate species.
make_rast_back <- function(cell_counts, oc) {
  tpl <- terra::rast(orp(oc, oc$rastNA))
  r <- tpl; terra::values(r) <- NA
  v <- rep(0, terra::ncell(tpl)); v[is.na(terra::values(tpl)[, 1])] <- NA
  cc <- stats::aggregate(n ~ cell, cell_counts, sum)
  cc <- cc[!is.na(v[cc$cell]), ]
  v[cc$cell] <- cc$n
  terra::values(r) <- v
  f <- file.path(dirname(oc$out_dir), "rast_back.tif")
  terra::writeRaster(r, f, overwrite = TRUE)
  f
}
