#******************************************************************************
### v2 predictor stacks and grid template (design §2, "Predictor rebuild")
#******************************************************************************
# What: rebuilds the four SoilGrids layers and Accessibility from their 1 km
#   sources by area-weighted averaging onto the 0.25 deg climate grid, defines
#   land as cells with >= 25% land (share of 1 km Accessibility pixels with
#   data), and writes v2 copies of every climate stack with those five layers
#   replaced, plus a new template. Climate layers are copied unchanged.
# Why: v1 put soil on the grid with bilinear resample() and Accessibility with
#   aggregate() then resample(); both sample near the cell centre, so coastal
#   cells that are mostly land came out NA (79 South African coastal cells,
#   including the Agulhas coast), and the template, which is NA wherever any
#   layer is NA, dropped them from every model domain.
# Reads:
#   Output/Predictors/env_stack<n>_<level>.tif   (v1 stacks; climate layers)
#   Data/Spatial/SoilGrids/SoilGrids_{ph,clay,silt,bd}.tif   (1 km sources)
#   Accessibility 2015 v1.0 (Weiss et al. 2018), downloaded once with
#   malariaAtlas::getRaster() into C:/sdm_v2/predictors/raw_accessibility/
# Writes (C:/sdm_v2/predictors/):
#   env_stack<n>_<level>.tif   v2 stacks, same layer names and order as v1,
#                              NA outside the v2 template
#   template.tif               cell IDs 1..n on valid cells, NA elsewhere
#   land_share.tif             share of land per cell (from Accessibility)
#   predictor_rebuild.csv      counts for the design doc
# Run from pipeline/:  Rscript build_predictors.R
#******************************************************************************

suppressMessages(library(terra))
root    <- normalizePath("..", winslash = "/")
v1_dir  <- file.path(root, "Output/Predictors")
soil_dir <- file.path(root, "Data/Spatial/SoilGrids")
out_dir <- "C:/sdm_v2/predictors"
acc_file <- file.path(out_dir, "raw_accessibility",
                      "accessibility_to_cities_2015_v1.0_clip.tif")
min_land <- 0.25           # design Q15, decided 2026-12-15: 0.5 left out the
                           # Cape Peninsula (0.49), Cape Town (0.30) and Kogelberg
                           # (0.33), which hold ~15% of study-area records
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

## ---- Accessibility source ---------------------------------------------------
if (!file.exists(acc_file)) {
  dir.create(dirname(acc_file), showWarnings = FALSE)
  r <- malariaAtlas::getRaster(
    dataset_id = "Explorer__2015_accessibility_to_cities_v1.0",
    extent = matrix(c(9.5, -36.5, 52.5, -3.5), nrow = 2))
  writeRaster(r, acc_file, gdal = "COMPRESS=DEFLATE")
}

v1_files <- list.files(v1_dir, "^env_stack[0-9]+_[0-9.]+\\.tif$", full.names = TRUE)
grid <- rast(v1_files[1])[[1]]

## ---- Accessibility and land share (30 arcsec -> 0.25 deg, exact factor 30) --
acc <- crop(rast(acc_file), grid)
acc[acc < 0] <- NA
stopifnot(all.equal(res(acc) * 30, res(grid)))
acc_v2 <- aggregate(acc, 30, mean, na.rm = TRUE)
land   <- aggregate(!is.na(acc), 30, mean)
stopifnot(compareGeom(acc_v2, grid))
names(acc_v2) <- "Accessibility"; names(land) <- "land_share"

## ---- SoilGrids (0.00898 deg, not a divisor of 0.25: GDAL area-weighted mean) -
soil_names <- c(ph = "SoilGrids_ph", clay = "SoilGrids_clay",
                silt = "SoilGrids_silt", bd = "SoilGrids_bd")
big <- ext(grid) + 0.5
soil_v2 <- rast(lapply(names(soil_names), function(v) {
  src <- crop(rast(file.path(soil_dir, paste0("SoilGrids_", v, ".tif"))), big)
  resample(src, grid, method = "average")
}))
names(soil_v2) <- soil_names

## ---- template: land >= min_land and every layer defined ---------------------
is_land <- land >= min_land
# Land cells where SoilGrids has no data at all (fully masked, e.g. salt pans
# or dense urban): fill from the nearest cells, iteratively, land cells only.
soil_gap <- is_land & any(is.na(soil_v2))
n_gap <- global(soil_gap, "sum", na.rm = TRUE)[[1]]
fill <- soil_v2
for (i in 1:10) {
  if (!any(global(is_land & is.na(fill), "sum", na.rm = TRUE)[[1]] > 0)) break
  fill <- cover(fill, focal(fill, 3, mean, na.rm = TRUE, na.policy = "only"))
}
soil_v2 <- cover(soil_v2, mask(fill, is_land, maskvalues = c(0, NA)))
acc_gap <- is_land & is.na(acc_v2)   # cannot happen: land share comes from acc
stopifnot(global(acc_gap, "sum", na.rm = TRUE)[[1]] == 0)

v1 <- rast(v1_files[1])
clim_names <- setdiff(names(v1), c(soil_names, "Accessibility"))
clim_ok <- !any(is.na(v1[[clim_names]]))
valid <- is_land & clim_ok & !any(is.na(soil_v2))
valid[valid == 0] <- NA
tpl <- valid
tpl[!is.na(tpl)] <- seq_len(global(!is.na(tpl), "sum")[[1]])
names(tpl) <- "cell_id"
writeRaster(tpl, file.path(out_dir, "template.tif"), overwrite = TRUE,
            datatype = "INT4S")   # logical source would default to byte
writeRaster(land, file.path(out_dir, "land_share.tif"), overwrite = TRUE)

## ---- v2 stacks ----------------------------------------------------------------
new_layers <- c(soil_v2, acc_v2)
for (f in v1_files) {
  s <- rast(f)
  stopifnot(identical(names(s), names(v1)))
  s2 <- c(s[[clim_names]], new_layers)[[names(s)]]
  s2 <- mask(s2, tpl)
  writeRaster(s2, file.path(out_dir, basename(f)), overwrite = TRUE)
}

## ---- summary ----------------------------------------------------------------
old_tpl <- rast(file.path(root, "Output/rastNA.tif"))
n <- function(x) global(x, "sum", na.rm = TRUE)[[1]]
summ <- data.frame(
  item = c("v1 template valid cells", "v2 template valid cells",
           "valid in v2 not v1", "valid in v1 not v2",
           "land cells with SoilGrids filled from neighbours",
           paste0("cells with any land but < ", 100 * min_land, "%"), "stacks written"),
  value = c(n(!is.na(old_tpl)), n(!is.na(tpl)),
            n(!is.na(tpl) & is.na(old_tpl)), n(is.na(tpl) & !is.na(old_tpl)),
            n_gap, n(land > 0 & land < min_land), length(v1_files)))
utils::write.csv(summ, file.path(out_dir, "predictor_rebuild.csv"), row.names = FALSE)
print(summ)
