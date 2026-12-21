#******************************************************************************
### Coverage gaps: where are the pool species that cannot be modelled?
#******************************************************************************
# Diagnostic, not a model stage. Of the ~20,000 mainland pool species with
# records, only those with >= 25 wild cells (pipeline_config()$min_pres) are
# modelled (7,174 after the run-3 re-clean). This maps, per 0.25 deg cell and
# per WGSRPD level-3 unit, how many recorded pool species are modelled, so the
# paper can say where the unmodelled (mostly rare) species are concentrated.
#
# Records: the raw GBIF extent download, with the cheap cleaning rules only
# (basis of record, year >= 1950, uncertainty < 28 km, both-coordinates
# quarter rule, cultivated flags) and no CoordinateCleaner or snapping; records
# must fall in a valid template cell. Cleaned files are not written for
# species under 25 cells, so they cannot be used. BIEN is left out (a small
# share of non-GBIF records). Counts are therefore approximate; the
# check against occurrence_summary.csv is printed.
#
# "Modelled" = n_cells_wild >= 25 in occurrence_summary.csv (the full-run
# eligibility), not "fitted successfully".
#
# Reads:  C:/sdm_v2/raw/gbif_extent (Parquet), status/species_status.csv,
#         occurrence_summary.csv, predictors/template.tif,
#         status/tdwg_l3_units.tif
# Writes: C:/sdm_v2/coverage/coverage_cells.csv, coverage_units.csv,
#         coverage_maps.png, coverage_species.csv
# Run from pipeline/: Rscript coverage_gaps.R
#******************************************************************************

suppressMessages({ library(terra); library(arrow); library(dplyr) })
Sys.setenv(OMP_NUM_THREADS = "2")
source("R/occurrences.R")            # occ_config(), read_gbif()

out <- "C:/sdm_v2/coverage"
dir.create(out, showWarnings = FALSE)
oc  <- occ_config()
min_cells <- 25

## ---- species, pools and modelled flag ----------------------------------------
st <- read.csv("C:/sdm_v2/status/species_status.csv", stringsAsFactors = FALSE)
st <- st[st$in_pool %in% TRUE, ]
sm <- read.csv("C:/sdm_v2/occurrence_summary.csv", stringsAsFactors = FALSE)
st$n_cells_wild <- sm$n_cells_wild[match(st$speciesKey, sm$speciesKey)]
# a species can have several speciesKeys: modelled if its file reached 25 cells
mod_sp <- unique(st$species[st$n_cells_wild %in% min_cells:1e9])
sp <- st[!duplicated(st$species), c("species", "restoration", "agroforestry",
                                    "afforestation", "native_mainland")]
sp$modelled <- sp$species %in% mod_sp
cat("pool species", nrow(sp), "; modelled", sum(sp$modelled), "\n")

## ---- records -> species x cell ------------------------------------------------
tpl <- rast("C:/sdm_v2/predictors/template.tif")
valid <- which(!is.na(values(tpl)[, 1]))
# planting candidates were downloaded globally (gbif_global), the rest for the
# study extent only (gbif_extent); read both, the global one cut to the extent
read_extent <- function(dir, keys) {
  fs <- list.files(dir, full.names = TRUE, recursive = TRUE)
  fs <- fs[file.size(fs) > 0]
  ds <- arrow::open_dataset(fs, format = "parquet")
  e  <- as.vector(ext(tpl))
  x  <- ds |>
    filter(specieskey %in% keys, decimallongitude >= e[1], decimallongitude <= e[2],
           decimallatitude >= e[3], decimallatitude <= e[4]) |>
    select(specieskey, decimallatitude, decimallongitude,
           coordinateuncertaintyinmeters, year, basisofrecord,
           establishmentmeans) |>   # no degreeofestablishment in these downloads
    collect()
  as.data.frame(x)
}
keys <- unique(st$speciesKey)
g <- rbind(read_extent("C:/sdm_v2/raw/gbif_extent/0009656-261203113834103", keys),
           read_extent("C:/sdm_v2/raw/gbif_global/0009657-261203113834103", keys))
cat("raw records", nrow(g), "\n")
g <- g[g$basisofrecord %in% oc$basis, ]
g <- g[!is.na(g$year) & g$year >= oc$min_year, ]
u <- suppressWarnings(as.numeric(g$coordinateuncertaintyinmeters))
g <- g[is.na(u) | u < oc$max_uncert_m, ]
q <- c(0, 0.25, 0.5, 0.75)
lon <- g$decimallongitude; lat <- g$decimallatitude
g <- g[!(((lon - floor(lon)) %in% q) & ((lat - floor(lat)) %in% q)), ]
cult <- toupper(g$establishmentmeans %||% "") %in% oc$cultivated_means |
        toupper(g$degreeofestablishment %||% "") %in% oc$cultivated_degree
g <- g[!cult, ]
# mainland cells only (design Q12): WGSRPD level-2 region 29 (Madagascar and
# the western Indian Ocean islands) is out of the paper
ur <- rast("C:/sdm_v2/status/tdwg_l3_units.tif")
uv <- values(ur)[, 1]
lv <- levels(ur)[[1]]
code <- if (is.data.frame(lv) && nrow(lv)) lv[[2]][match(uv, lv[[1]])] else as.character(uv)
w3 <- rWCVPdata::wgsrpd3
l2 <- w3$LEVEL2_COD[match(code, w3$LEVEL3_COD)]
valid <- valid[!is.na(code[valid]) & !l2[valid] %in% 29]
g$cell <- cellFromXY(tpl, cbind(g$decimallongitude, g$decimallatitude))
g <- g[!is.na(g$cell) & g$cell %in% valid, ]
g$species <- st$species[match(g$specieskey, st$speciesKey)]
sc <- unique(g[, c("species", "cell")])
cat("records kept", nrow(g), "; species x cells", nrow(sc), "\n")

# check against the pipeline's cleaned counts
chk <- aggregate(cell ~ species, sc, length)
chk$pipeline <- sapply(chk$species, function(s) sum(st$n_cells_wild[st$species == s], na.rm = TRUE))
cat("cells per species, this script vs pipeline: r =",
    round(cor(log1p(chk$cell), log1p(chk$pipeline)), 3),
    "; same side of 25:", round(mean((chk$cell >= 25) == (chk$pipeline >= 25)), 3), "\n")

## ---- per cell -----------------------------------------------------------------
sc <- merge(sc, sp, by = "species")
pools <- c("all", "restoration", "agroforestry", "afforestation")
in_pool <- function(d, p) if (p == "all") rep(TRUE, nrow(d)) else d[[p]] %in% TRUE
cells <- data.frame(cell = valid, x = xFromCell(tpl, valid), y = yFromCell(tpl, valid))
for (p in pools) {
  d <- sc[in_pool(sc, p), ]
  a <- tapply(d$species, d$cell, length)
  m <- tapply(d$modelled, d$cell, sum)
  cells[[paste0(p, "_recorded")]] <- as.integer(a[as.character(cells$cell)])
  cells[[paste0(p, "_modelled")]] <- as.integer(m[as.character(cells$cell)])
}
cells[is.na(cells)] <- 0L
for (p in pools) cells[[paste0(p, "_share")]] <-
  ifelse(cells[[paste0(p, "_recorded")]] > 0,
         cells[[paste0(p, "_modelled")]] / cells[[paste0(p, "_recorded")]], NA)
write.csv(cells, file.path(out, "coverage_cells.csv"), row.names = FALSE)

## ---- per WGSRPD unit ------------------------------------------------------------
sc$unit <- code[sc$cell]
nm <- setNames(w3$LEVEL3_NAM, w3$LEVEL3_COD)
units <- do.call(rbind, lapply(split(sc, sc$unit), function(d) {
  r <- data.frame(unit = d$unit[1], name = unname(nm[d$unit[1]]),
                  cells = length(unique(d$cell)))
  for (p in pools) {
    s <- unique(d[in_pool(d, p), c("species", "modelled")])
    r[[paste0(p, "_recorded")]] <- nrow(s)
    r[[paste0(p, "_modelled")]] <- sum(s$modelled)
    r[[paste0(p, "_share")]] <- if (nrow(s)) round(mean(s$modelled), 3) else NA
  }
  r
}))
units <- units[order(units$restoration_share), ]
write.csv(units, file.path(out, "coverage_units.csv"), row.names = FALSE)

# per species: how many units an unmodelled species is recorded in
spu <- aggregate(unit ~ species, unique(sc[, c("species", "unit")]), length)
names(spu)[2] <- "n_units"
spc <- aggregate(cell ~ species, sc, length); names(spc)[2] <- "n_cells_here"
sp2 <- merge(merge(sp, spc, all.x = TRUE), spu, all.x = TRUE)
write.csv(sp2, file.path(out, "coverage_species.csv"), row.names = FALSE)
cat("\nrecorded in one WGSRPD unit only: modelled",
    round(mean(sp2$n_units[sp2$modelled] == 1, na.rm = TRUE), 3),
    "; unmodelled", round(mean(sp2$n_units[!sp2$modelled] == 1, na.rm = TRUE), 3), "\n")

## ---- maps -------------------------------------------------------------------------
# Shares are shown only where enough pool species are recorded for a share to
# mean something (min_n); elsewhere the cell is grey.
to_r <- function(v) { r <- rast(tpl); values(r) <- NA; r[cells$cell] <- v; trim(r) }
land <- to_r(1)
seq_col <- hcl.colors(9, "Blues 3", rev = TRUE)   # one hue, light -> dark
share_map <- function(p, min_n) {
  v <- cells[[paste0(p, "_share")]]
  v[cells[[paste0(p, "_recorded")]] < min_n] <- NA
  v
}
png(file.path(out, "coverage_maps.png"), width = 2700, height = 1750, res = 200)
par(mfrow = c(2, 3), mar = c(1, 1, 3, 6))
panel <- function(v, main, breaks) {
  plot(land, col = "grey90", legend = FALSE, axes = FALSE, box = FALSE, main = main,
       cex.main = 1.05, font.main = 1)
  plot(to_r(v), col = seq_col, breaks = breaks, add = TRUE, axes = FALSE,
       plg = list(cex = 0.8))
}
rb <- c(1, 5, 10, 20, 40, 80, 160, 320, 640, 2000)
sb <- c(0, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 0.95, 1)
panel(ifelse(cells$all_recorded > 0, cells$all_recorded, NA),
      "Pool species recorded per cell", rb)
panel(ifelse(cells$all_recorded - cells$all_modelled > 0,
             cells$all_recorded - cells$all_modelled, NA),
      "Recorded but not modelled (< 25 cells)", rb)
panel(share_map("restoration", 10), "Restoration: share modelled (>= 10 recorded)", sb)
panel(share_map("agroforestry", 3), "Agroforestry: share modelled (>= 3 recorded)", sb)
panel(share_map("afforestation", 3), "Afforestation: share modelled (>= 3 recorded)", sb)
plot.new()
text(0, 0.9, adj = 0, cex = 0.9, paste(
  "Mainland pool species with GBIF records (approximate cleaning).",
  "Modelled = at least 25 wild cells (full-run eligibility).",
  "Grey = no records, or too few recorded species for a share.", sep = "\n"))
dev.off()
cat("\nwritten to", out, "\n")
