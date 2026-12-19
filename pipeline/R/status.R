#******************************************************************************
### Native status and NbS pool membership (design Q9, Q12; register A9, A10)
#******************************************************************************
# Replaces v1's POWO lookups and pool flags:
#   * native status from WCVP (rWCVP / rWCVPdata, offline), matched by name
#     with every match type recorded; no silent default to "alien" (A10);
#   * "native" = native in any mainland TDWG level-3 unit inside the study
#     extent (WGSRPD region 29, Western Indian Ocean, excluded: Q12);
#   * agroforestry = PROTA taxa with at least one recorded use, mapped to GBIF
#     accepted species keys through both PROTA name columns (fixes A9);
#   * afforestation = BGCI timber-tree list, by GBIF species key or name;
#   * status describes the modelled species concept: the matched name, plus
#     the WCVP taxa of the names its study-area records are filed under (when
#     most are native), plus residual concept rows (status_concepts.csv) for
#     GBIF names WCVP applies to a non-African taxon;
#   * per-pixel inputs for the Q9 sensitivity: level-3 unit per grid cell,
#     species x native unit table, unit adjacency.
# The model unit throughout is the GBIF accepted species (occ_species).
# Writes (status_config()$out_dir): species_status.csv, status_review.csv,
#   tdwg_l3_units.tif, native_units.csv, unit_adjacency.csv.
#******************************************************************************

status_config <- function() {
  list(
    out_dir    = "C:/sdm_v2/status",
    v1_list    = "Output/Species_list/Species_list_scenarios.csv",  # fallback only
    prota_spp  = "Output/Species_list/PROTA_spp.csv",
    prota_uses = "Output/Species_list/PROTA_uses.csv",
    bgci_file  = "Output/Species_list/BCGI_timber_trees_GBIF_corrected.csv",
    rastNA     = "C:/sdm_v2/predictors/template.tif",
    excl_l2    = 29,        # Western Indian Ocean (Madagascar etc.), Q12
    max_fuzzy_dist = 2,     # fuzzy WCVP matches used only up to this edit distance
    overrides  = "status_overrides.csv", # GBIF name -> WCVP name; genus spelling variants
    concepts   = "status_concepts.csv",  # residual GBIF name -> WCVP taxa of its African populations
    min_name_records = 5,   # a record name counts toward status from this many study-area records
    record_share = 0.5      # share of resolved records under mainland-native names to make a species native
  )
}

#' Read a project-relative or absolute path.
srp <- function(p) ifelse(grepl("^([A-Za-z]:|/)", p), p, file.path("..", p))

#' Mainland level-3 units in the study extent: units holding the centre of at
#' least one valid grid cell, outside the excluded level-2 region(s). Also
#' returns the unit of every valid cell (cell centre in polygon; cells whose
#' centre falls in the sea take the nearest unit) for the per-pixel version.
study_units <- function(sc) {
  tpl <- terra::rast(sc$rastNA)
  cells <- which(!is.na(terra::values(tpl)[, 1]))
  xy  <- terra::xyFromCell(tpl, cells)
  # Africa only (WGSRPD level 1 = 2). With planar geometry (s2 off) a polygon
  # crossing the antimeridian, such as Fiji, becomes a band round the globe:
  # it took 89 cells along 16.875 S and made Fijian natives "mainland" natives.
  pol <- rWCVPdata::wgsrpd3
  pol <- pol[pol$LEVEL1_COD == 2, ]
  pol <- sf::st_make_valid(pol)
  pts <- sf::st_as_sf(data.frame(xy), coords = c("x", "y"), crs = 4326)
  old <- sf::sf_use_s2(FALSE); on.exit(sf::sf_use_s2(old))
  hit <- sf::st_intersects(pts, pol)
  unit <- vapply(hit, function(i) if (length(i)) pol$LEVEL3_COD[i[1]] else NA_character_, "")
  miss <- is.na(unit)
  if (any(miss)) unit[miss] <- pol$LEVEL3_COD[sf::st_nearest_feature(pts[miss, ], pol)]
  l2 <- pol$LEVEL2_COD[match(unit, pol$LEVEL3_COD)]
  list(cells = data.frame(cell = cells, x = xy[, 1], y = xy[, 2], unit = unit,
                          level2 = l2, mainland = !l2 %in% sc$excl_l2,
                          centre_on_land = !miss),
       mainland_units = sort(unique(unit[!l2 %in% sc$excl_l2])),
       pol = pol[pol$LEVEL3_COD %in% unique(unit), ])
}

#' Match GBIF accepted species names to WCVP species-rank names that resolve
#' to an accepted taxon. In order:
#'   1. exact on the GBIF name, then ignoring the hybrid sign (GBIF writes
#'      "Citrus limon" for WCVP's "Citrus x limon");
#'   2. exact on the other candidate names GBIF merged into the species;
#'   3. a manual override (sc$overrides: spelling variants of the genus name);
#'   4. exact after respelling epithets from "caffer" (caffra, cafra, caffrum,
#'      caffrorum) as WCVP does (afra, afrum, afrorum);
#'   5. fuzzy: edit distance <= sc$max_fuzzy_dist, same genus and same first two
#'      letters of the epithet. Cross-genus hits were mostly algae and
#'      bryophytes (not in WCVP) landing on unrelated vascular plants; the
#'      epithet prefix rejects near-homonyms such as pillansii / pallasii.
#' Among several hits, accepted names win; then, if `region_ids` is given, the
#' one taxon recorded in the study area (homonyms). Names still ambiguous are
#' left unmatched. The same logic as rWCVP::wcvp_match_names(), done as table
#' lookups: that function scans all 1.4 M WCVP names per fuzzy query and took
#' 2.3 h on the candidate set, against 2 min here.
#' Returns one row per name with the match and a review reason.
wcvp_match <- function(sp, syn, sc, region_ids = NULL) {
  wn <- as.data.frame(rWCVPdata::wcvp_names)
  wn <- wn[wn$taxon_rank == "Species" & !is.na(wn$accepted_plant_name_id),
           c("taxon_name", "genus", "taxon_status", "accepted_plant_name_id")]
  wn$key <- gsub("×\\s*", "", wn$taxon_name)   # without the hybrid sign
  wn$ep2 <- substr(sub("^\\S+\\s+", "", wn$key), 1, 2)  # first two letters of the epithet
  by_name <- function(x, col = "taxon_name") {      # WCVP rows for each name in x
    w <- wn[wn[[col]] %in% x, ]
    split(w, factor(w[[col]], levels = unique(x)))[x]
  }
  pick <- function(m) {           # m: WCVP rows for one input name
    if (is.null(m) || !nrow(m)) return(NULL)
    m$by_region <- FALSE
    if (length(unique(m$accepted_plant_name_id)) > 1 && any(m$taxon_status == "Accepted"))
      m <- m[m$taxon_status == "Accepted", , drop = FALSE]
    if (length(unique(m$accepted_plant_name_id)) > 1 && !is.null(region_ids)) {
      r <- m[m$accepted_plant_name_id %in% region_ids, , drop = FALSE]
      if (length(unique(r$accepted_plant_name_id)) == 1) { m <- r; m$by_region <- TRUE }
    }
    if (length(unique(m$accepted_plant_name_id)) > 1) return("ambiguous")
    m[1, ]
  }
  out <- data.frame(species = sp, wcvp_accepted_id = NA_real_, matched_name = NA_character_,
                    match_type = NA_character_, wcvp_status = NA_character_,
                    edit_distance = NA_integer_, review = NA_character_,
                    stringsAsFactors = FALSE)
  amb <- logical(length(sp))
  fill <- function(i, p, type, d = 0L) {
    out$wcvp_accepted_id[i] <<- p$accepted_plant_name_id
    out$matched_name[i]     <<- p$taxon_name
    out$match_type[i]       <<- paste0(type, if (p$by_region) "+region" else "")
    out$wcvp_status[i]      <<- p$taxon_status
    out$edit_distance[i]    <<- d
  }
  try_exact <- function(i, names, type, mark_amb = TRUE, col = "taxon_name") {
    hits <- by_name(names, col)     # names: one per element of i
    for (k in seq_along(i)) {
      if (!is.na(out$wcvp_accepted_id[i[k]]) || amb[i[k]]) next
      p <- pick(hits[[k]])
      if (identical(p, "ambiguous")) { if (mark_amb) amb[i[k]] <<- TRUE }
      else if (is.data.frame(p)) fill(i[k], p, type)
    }
  }
  todo <- function() which(is.na(out$wcvp_accepted_id) & !amb)
  genus   <- sub(" .*", "", sp)
  epithet <- sub("^\\S+\\s+", "", sp)
  # 1. exact on the GBIF accepted name, then ignoring the hybrid sign
  try_exact(seq_along(sp), sp, "exact")
  try_exact(todo(), sp[todo()], "exact_hybrid", col = "key")
  # 2. exact, on other candidate names of the same species
  s2 <- syn[syn$species %in% sp[todo()] & syn$name != syn$species, ]
  if (nrow(s2)) try_exact(match(s2$species, sp), s2$name, "exact_candidate_name",
                         mark_amb = FALSE)   # one ambiguous synonym need not block another
  # 3. manual overrides (genus spelling variants)
  ov <- utils::read.csv(sc$overrides, stringsAsFactors = FALSE)
  ov <- ov[ov$species %in% sp[todo()], ]
  if (nrow(ov)) try_exact(match(ov$species, sp), ov$wcvp_name, "override")
  # 4. caffer -> afer respelling
  cf <- intersect(todo(), grep("^caf", epithet))
  if (length(cf)) try_exact(cf, paste(genus[cf], sub("^caf+", "af", epithet[cf])),
                            "exact_caffer_respelt", col = "key")
  # 5. fuzzy: same genus, same first two letters of the epithet
  for (i in todo()) {
    cand <- wn[wn$genus == genus[i] &
               wn$ep2 == substr(epithet[i], 1, 2), ]
    if (!nrow(cand)) next
    d <- drop(utils::adist(sp[i], cand$key, useBytes = TRUE))
    d[is.na(d)] <- Inf               # names with invalid encodings
    if (min(d) > sc$max_fuzzy_dist) next
    p <- pick(cand[d == min(d), , drop = FALSE])
    if (identical(p, "ambiguous")) amb[i] <- TRUE
    else if (is.data.frame(p)) fill(i, p, "fuzzy_same_genus", as.integer(min(d)))
  }
  out$review <- ifelse(amb, "ambiguous_match",
                ifelse(is.na(out$wcvp_accepted_id), "no_wcvp_match",
                ifelse(grepl("^fuzzy", out$match_type), "fuzzy_match", NA)))
  out
}

#' Names under which each species' records inside the study extent are filed:
#' GBIF's matched scientificname (with authorship) and BIEN's scrubbed
#' binomial, with record counts. Read from the raw downloads (the extent
#' download for wild candidates, the global one, cut to the extent, for
#' planting candidates), as the cleaning stage does. Input to the
#' records-based status rule (design Q9).
record_names <- function(gbif_extent, gbif_global, bien_file, bien_names,
                         occ_species, sc) {
  e <- as.vector(terra::ext(terra::rast(sc$rastNA)))   # xmin, xmax, ymin, ymax
  gb <- function(dir, keys) {
    fs <- list.files(dir, full.names = TRUE, recursive = TRUE)
    ds <- arrow::open_dataset(fs[file.size(fs) > 0], format = "parquet")
    x  <- dplyr::filter(ds, specieskey %in% keys,
                        decimallongitude >= e[1], decimallongitude <= e[2],
                        decimallatitude >= e[3], decimallatitude <= e[4])
    x  <- as.data.frame(dplyr::collect(dplyr::count(x, specieskey, scientificname)))
    data.frame(speciesKey = x$specieskey, source = "GBIF", name = x$scientificname,
               n = x$n, stringsAsFactors = FALSE)
  }
  g <- rbind(gb(gbif_extent, occ_species$speciesKey[!occ_species$planting]),
             gb(gbif_global, occ_species$speciesKey[occ_species$planting]))
  b <- as.data.frame(arrow::read_parquet(bien_file,
         col_select = c("scrubbed_species_binomial", "latitude", "longitude")))
  b <- b[!is.na(b$longitude) & b$longitude >= e[1] & b$longitude <= e[2] &
           !is.na(b$latitude) & b$latitude >= e[3] & b$latitude <= e[4], ]
  bn <- bien_names[bien_names$keep, ]
  b$speciesKey <- bn$speciesKey[match(b$scrubbed_species_binomial, bn$name)]
  b <- b[b$speciesKey %in% occ_species$speciesKey, ]
  bc <- stats::aggregate(list(n = rep(1L, nrow(b))),
                         list(speciesKey = b$speciesKey, name = b$scrubbed_species_binomial), sum)
  rbind(g[!is.na(g$name), ],
        data.frame(speciesKey = bc$speciesKey, source = "BIEN", name = bc$name,
                   n = bc$n, stringsAsFactors = FALSE))
}

#' Canonical part of a scientific name: genus, epithet and, for an
#' infraspecific name, rank and infraspecific epithet; the rest is authorship.
canon_name <- function(x) vapply(strsplit(x, " ", fixed = TRUE), function(w) {
  k <- if (length(w) >= 4 && w[3] %in% c("var.", "subsp.", "f.", "subvar.", "ssp."))
    4 else 2
  paste(w[seq_len(min(k, length(w)))], collapse = " ")
}, "")

#' WCVP taxon for each record name (record_names()). The canonical name is
#' matched to WCVP names of any rank; between homonyms the authorship decides
#' (punctuation and spacing ignored), so e.g. "Xylopia parviflora (A.Rich.)
#' Benth." resolves to X. longipetala, not to the South American X. parviflora
#' Spruce. A name without authorship, or whose authorship matches no candidate,
#' takes the single Accepted candidate if there is one; otherwise it is left
#' unresolved. The taxon is the accepted one, or the record itself where WCVP
#' leaves it Unplaced. Only names with >= sc$min_name_records records count.
record_taxa <- function(rn, sc) {
  rn <- rn[rn$n >= sc$min_name_records, ]
  wn <- as.data.frame(rWCVPdata::wcvp_names)[, c("plant_name_id", "taxon_name",
          "taxon_authors", "taxon_status", "accepted_plant_name_id")]
  wn$target <- ifelse(is.na(wn$accepted_plant_name_id), wn$plant_name_id,
                      wn$accepted_plant_name_id)
  un <- unique(rn[, c("source", "name")])
  un$canon <- canon_name(un$name)
  un$auth  <- ifelse(un$source == "GBIF",
                     trimws(substring(un$name, nchar(un$canon) + 1)), "")
  norm <- function(a) tolower(gsub("[^A-Za-z]", "", ifelse(is.na(a), "", a)))
  cand <- split(wn[wn$taxon_name %in% un$canon, ],
                factor(wn$taxon_name[wn$taxon_name %in% un$canon], levels = unique(un$canon)))
  un$id <- NA_real_; un$how <- NA_character_
  for (i in seq_len(nrow(un))) {
    m <- cand[[un$canon[i]]]
    if (is.null(m) || !nrow(m)) next
    if (length(unique(m$target)) == 1) { un$id[i] <- m$target[1]; un$how[i] <- "name"; next }
    a <- m[norm(m$taxon_authors) == norm(un$auth[i]) & nzchar(norm(un$auth[i])), ]
    if (length(unique(a$target)) == 1) { un$id[i] <- a$target[1]; un$how[i] <- "name+author"; next }
    a <- m[m$taxon_status == "Accepted", ]
    if (length(unique(a$target)) == 1) { un$id[i] <- a$target[1]; un$how[i] <- "accepted_homonym" }
  }
  # an infraspecific name WCVP lacks (mostly autonyms, e.g. "Maytenus acuminata
  # var. acuminata") falls back to its species name
  sp2 <- which(is.na(un$id) & lengths(strsplit(un$canon, " ")) == 4)
  bin <- vapply(strsplit(un$canon[sp2], " "), function(w) paste(w[1:2], collapse = " "), "")
  for (j in seq_along(sp2)) {
    m <- wn[wn$taxon_name == bin[j], ]
    if (length(unique(m$target)) == 1) { un$id[sp2[j]] <- m$target[1]; un$how[sp2[j]] <- "species_of_infraspecific"; next }
    a <- m[m$taxon_status == "Accepted", ]
    if (length(unique(a$target)) == 1) { un$id[sp2[j]] <- a$target[1]; un$how[sp2[j]] <- "species_of_infraspecific" }
  }
  out <- merge(rn, un[, c("source", "name", "id", "how")], by = c("source", "name"))
  out[order(out$speciesKey, -out$n), ]
}

#' WCVP taxa whose distributions give each species' status (design Q9): the
#' union of (1) the taxon matched to the GBIF accepted name, (2) the taxa of
#' the names its study-area records are filed under (record_taxa()), so that
#' status describes the same species concept that is modelled, and (3) for the
#' residual cases where every record carries a name WCVP applies to a
#' non-African taxon, the taxa listed in sc$concepts. Each concept row names a
#' WCVP plant_name_id, checked against its name. Returns (species, id, source).
status_taxa <- function(match, rt, occ_species, units, sc) {
  cp <- utils::read.csv(sc$concepts, stringsAsFactors = FALSE)
  wn <- rWCVPdata::wcvp_names
  bad <- wn$taxon_name[match(cp$wcvp_id, wn$plant_name_id)] != cp$wcvp_name
  if (any(bad %in% c(TRUE, NA)))
    stop("status_concepts.csv: id does not match name for ",
         paste(cp$wcvp_name[bad %in% c(TRUE, NA)], collapse = ", "))
  rt <- rt[!is.na(rt$id), ]
  # record names count only for a species whose resolved study-area records
  # are mostly (>= sc$record_share) filed under names WCVP treats as native
  # to the mainland, or whose matched name is itself native there. Without
  # this, a handful of records filed under a native name (e.g. 8 of 1,472
  # Solanum nigrum records as S. humile) would make an alien native.
  d   <- rWCVPdata::wcvp_distributions
  nat <- unique(d$plant_name_id[d$introduced == 0 & d$extinct == 0 &
                d$location_doubtful == 0 & d$area_code_l3 %in% units$mainland_units])
  sh  <- tapply(ifelse(rt$id %in% nat, rt$n, 0), rt$speciesKey, sum) /
         tapply(rt$n, rt$speciesKey, sum)
  mk  <- occ_species$speciesKey[match(match$species[match$wcvp_accepted_id %in% nat],
                                      occ_species$species)]
  rt$record_share <- as.numeric(sh[as.character(rt$speciesKey)])
  rt  <- rt[rt$record_share >= sc$record_share | rt$speciesKey %in% mk, ]
  ids <- rbind(
    data.frame(species = match$species, id = match$wcvp_accepted_id, source = "match"),
    data.frame(species = occ_species$species[match(rt$speciesKey, occ_species$speciesKey)],
               id = rt$id, source = "records"),
    data.frame(species = cp$species, id = cp$wcvp_id, source = "concept"))
  ids <- ids[!is.na(ids$species), ]
  ids[!duplicated(ids[, c("species", "id")]), ]
}

#' Native status per species from WCVP distributions, regional definition
#' (Q9, step 2): union over the species' status taxa (status_taxa()). Also
#' says which layer made the species native, and flags record-name taxa that
#' WCVP records only as introduced in the mainland units (a possible alien
#' merged into a native species, or the reverse).
wcvp_native <- function(ids, units) {
  d  <- rWCVPdata::wcvp_distributions
  d  <- d[d$plant_name_id %in% ids$id & d$area_code_l3 %in% units$mainland_units, ]
  spp <- unique(ids$species)
  has_any <- unique(ids$species[ids$id %in% rWCVPdata::wcvp_distributions$plant_name_id])
  nat_ids <- unique(d$plant_name_id[d$introduced == 0 & d$extinct == 0 & d$location_doubtful == 0])
  int_ids <- unique(d$plant_name_id[d$introduced == 1])
  count_units <- function(sub, intro) {
    x <- merge(sub, d[d$introduced == intro & (intro == 1 |
                 (d$extinct == 0 & d$location_doubtful == 0)), ],
               by.x = "id", by.y = "plant_name_id")
    x <- unique(x[, c("species", "area_code_l3")])
    as.integer(table(factor(x$species, levels = spp)))
  }
  nat_by <- function(src) spp %in% ids$species[ids$source %in% src & ids$id %in% nat_ids]
  has <- spp %in% has_any
  n_m <- nat_by("match"); n_r <- nat_by(c("match", "records")); n_c <- nat_by(c("match", "records", "concept"))
  alien_rec <- unique(ids$species[ids$source == "records" & ids$id %in% setdiff(int_ids, nat_ids)])
  nn <- count_units(ids, 0); ni <- count_units(ids, 1)
  data.frame(species = spp,
             wcvp_has_distribution = has,
             n_native_units = ifelse(has, nn, NA),
             n_introduced_units = ifelse(has, ni, NA),
             native_wcvp = ifelse(has, nn > 0, NA),
             native_via = ifelse(n_m, "matched_name", ifelse(n_r, "record_names",
                          ifelse(n_c, "concept_table", NA))),
             record_name_alien_taxon = spp %in% alien_rec & nn > 0,
             stringsAsFactors = FALSE)
}

#' Pool membership (mainland pools only, Q12) and final status table.
species_status <- function(occ_species, cand_names, rn, sc) {
  sp <- occ_species        # one row per GBIF species key; a few names share two keys
  k  <- cand_names[cand_names$keep, ]
  syn <- unique(k[, c("name", "species")])
  units <- study_units(sc)
  d0  <- rWCVPdata::wcvp_distributions                 # taxa recorded in the study area
  reg <- unique(d0$plant_name_id[d0$area_code_l3 %in% units$cells$unit])
  m   <- wcvp_match(unique(sp$species), syn, sc, region_ids = reg)
  rt  <- record_taxa(rn, sc)
  ids <- status_taxa(m, rt, occ_species, units, sc)
  nat <- wcvp_native(ids, units)
  st  <- merge(sp[, c("speciesKey", "species", "planting")],
               merge(m, nat, by = "species"), by = "species")
  st  <- st[order(st$speciesKey), ]

  # fallback: v1 regional status where WCVP has no distribution (Q9, step 4)
  v1 <- utils::read.csv(srp(sc$v1_list), stringsAsFactors = FALSE)
  v1$species <- k$species[match(v1$name, k$name)]
  v1 <- v1[!is.na(v1$species) & !is.na(v1$native_afr), ]
  v1n <- tapply(as.logical(v1$native_afr), v1$species, function(x)
    if (length(unique(x)) == 1) x[1] else NA)            # conflicting duplicates: NA
  fb <- unname(v1n[st$species])
  st$native_mainland <- ifelse(!is.na(st$native_wcvp), st$native_wcvp, fb)
  st$status_source <- ifelse(!is.na(st$native_wcvp),
                             ifelse(st$native_via %in% "concept_table", "wcvp_concept", "wcvp"),
                      ifelse(!is.na(fb), "v1_fallback", "none"))

  # agroforestry: PROTA taxa with >= 1 use, through both name columns (A9)
  ps <- utils::read.csv(srp(sc$prota_spp), stringsAsFactors = FALSE)
  pu <- utils::read.csv(srp(sc$prota_uses), stringsAsFactors = FALSE)
  used <- pu$Taxon[rowSums(!is.na(pu[, setdiff(names(pu), c("X", "Taxon"))])) > 0]
  ps <- ps[ps$Taxon %in% used, ]
  agro <- unique(stats::na.omit(c(k$species[match(ps$Taxon, k$name)],
                                  k$species[match(ps$GBIFSpecies, k$name)])))
  # afforestation: BGCI timber trees, by species key or by name
  bg <- utils::read.csv(srp(sc$bgci_file), stringsAsFactors = FALSE)
  aff <- unique(stats::na.omit(c(sp$species[match(bg$speciesKey, sp$speciesKey)],
                                 k$species[match(bg$species, k$name)],
                                 k$species[match(bg$canonicalName, k$name)])))

  st$agroforestry  <- st$species %in% agro
  st$afforestation <- st$species %in% aff
  st$restoration   <- st$native_mainland %in% TRUE
  st$in_pool       <- st$restoration | st$agroforestry | st$afforestation
  st$review[st$native_via %in% "concept_table"] <- "concept_override"
  st$review[st$native_via %in% "record_names"]  <- "native_via_record_names"
  st$review[is.na(st$review) & st$record_name_alien_taxon] <- "record_name_alien_taxon"
  st$review <- ifelse(!is.na(st$review), st$review,
               ifelse(st$status_source == "v1_fallback", "no_wcvp_distribution_v1_used",
               ifelse(st$status_source == "none", "no_status", NA)))
  # A planting species without status is never silently "alien" (A10)
  st$review[is.na(st$review) & (st$agroforestry | st$afforestation) &
              is.na(st$native_mainland)] <- "planting_species_no_status"
  # WCVP records the species neither native nor introduced anywhere in the
  # mainland study units: Madagascar endemics, unrecorded aliens, or a
  # different taxonomic concept from GBIF's. Kept as not native; listed.
  st$review[is.na(st$review) & st$status_source == "wcvp" &
              st$n_native_units %in% 0 & st$n_introduced_units %in% 0] <-
    "wcvp_not_in_study_area"

  dir.create(sc$out_dir, recursive = TRUE, showWarnings = FALSE)
  f1 <- file.path(sc$out_dir, "species_status.csv")
  utils::write.csv(st, f1, row.names = FALSE)
  f2 <- file.path(sc$out_dir, "status_review.csv")
  utils::write.csv(st[!is.na(st$review), ], f2, row.names = FALSE)

  # per-pixel inputs (Q9, step 3)
  tpl <- terra::rast(sc$rastNA)
  lv  <- sort(unique(units$cells$unit))
  r <- terra::rast(tpl); r[units$cells$cell] <- match(units$cells$unit, lv)
  levels(r) <- data.frame(id = seq_along(lv), unit = lv)
  f3 <- file.path(sc$out_dir, "tdwg_l3_units.tif")
  terra::writeRaster(r, f3, overwrite = TRUE, datatype = "INT2U")
  d <- rWCVPdata::wcvp_distributions
  d <- d[d$plant_name_id %in% ids$id & d$introduced == 0 &
           d$extinct == 0 & d$location_doubtful == 0 & d$area_code_l3 %in% lv, ]
  nu <- merge(ids[!is.na(ids$id), c("species", "id")],
              unique(d[, c("plant_name_id", "area_code_l3")]),
              by.x = "id", by.y = "plant_name_id")
  nu <- unique(nu[, c("species", "area_code_l3")])
  f4 <- file.path(sc$out_dir, "native_units.csv")
  utils::write.csv(nu, f4, row.names = FALSE)
  # unit adjacency on the 0.25 deg grid: units whose cells touch (queen case)
  a <- terra::adjacent(tpl, units$cells$cell, directions = "queen", pairs = TRUE)
  u <- units$cells$unit[match(a[, 2], units$cells$cell)]
  adj <- unique(data.frame(unit = units$cells$unit[match(a[, 1], units$cells$cell)],
                           neighbour = u))
  adj <- adj[!is.na(adj$neighbour) & adj$unit != adj$neighbour, ]
  adj <- adj[order(adj$unit, adj$neighbour), ]
  f5 <- file.path(sc$out_dir, "unit_adjacency.csv")
  utils::write.csv(adj, f5, row.names = FALSE)
  f6 <- file.path(sc$out_dir, "record_names.csv")   # record names and their WCVP taxa
  rt$wcvp_name <- rWCVPdata::wcvp_names$taxon_name[match(rt$id, rWCVPdata::wcvp_names$plant_name_id)]
  utils::write.csv(rt, f6, row.names = FALSE)
  c(f1, f2, f3, f4, f5, f6)
}
