# --- Packages ---
library(terra)
library(geodata)
library(rayshader)

# --- 1) Base DEM for South Africa ---
elev <- geodata::elevation_30s(country = "ZAF", path = file.path(tempdir(), "geodata_cache"))

# Project DEM (Web Mercator works well with rayshader)
elev <- terra::project(elev, "EPSG:3857")

# Fill NA holes (important for 3D surface)
elev[is.na(elev)] <- global(elev, "min", na.rm = TRUE)[1,1]

# ---- Robust matrix rotation helpers ----
rot90_cw  <- function(m) m[, ncol(m):1, drop = FALSE] |> t()      # 90° clockwise
rot90_ccw <- function(m) t(m)[nrow(m):1, , drop = FALSE]         # 90° counter-clockwise
rot180    <- function(m) m[nrow(m):1, ncol(m):1, drop = FALSE]   # 180°

# Convert terra raster -> matrix, then fix orientation
to_ray_matrix <- function(r, rotate = c("cw", "ccw", "180", "none")) {
  rotate <- match.arg(rotate)
  m <- terra::as.matrix(r, wide = TRUE)
  
  # rayshader expects "north up"; terra::as.matrix has row 1 = north, but
  # the 3D plotting often needs a flip/rotation depending on pathway.
  # Try the rotation that matches your symptom.
  m <- switch(
    rotate,
    cw   = rot90_cw(m),
    ccw  = rot90_ccw(m),
    "180"= rot180(m),
    none = m
  )
  
  # Final north-up vertical flip (usually needed for rayshader surface)
  m[nrow(m):1, , drop = FALSE]
}




# Matrix for rayshader
elmat   <- to_ray_matrix(elev)

# --- 2) Read your binary raster (0/1) and align it to the DEM ---
# Replace with your path:
bin <- terra::rast("../TES_NbS/Output/Maxent_models/Agathosma_capensis/Agathosma_capensis_1_1deg_binary.tif")

# Make sure it's in the same CRS as elev
if (!terra::same.crs(bin, elev)) {
  bin <- terra::project(bin, terra::crs(elev))
}

# Match resolution/extent to DEM grid
# (resample = nearest-neighbour since it's categorical/binary)
bin <- terra::resample(bin, elev, method = "near")

# Ensure it's really 0/1 (optional safety)
bin <- classify(bin, rcl = matrix(c(-Inf, 0.5, 0,
                                    0.5, Inf, 1), ncol = 3, byrow = TRUE))

# Convert to matrix for overlay
bin_mat <- to_ray_matrix(bin)
bin_mat = rayshader::raster_to_matrix(bin)

# --- 3) Build an RGBA overlay where only 1s are visible ---
# Pick a “stand-out but not neon” colour that works over neutral/Imhof textures:
presence_col <- "#00A6D6"   # teal/cyan (high contrast over relief)
alpha_1      <- 0.85        # opacity for the 1s

rgb <- grDevices::col2rgb(presence_col) / 255
mask <- bin_mat == 1

overlay_rgba <- array(0, dim = c(nrow(bin_mat), ncol(bin_mat), 4))
overlay_rgba[,,1] <- ifelse(mask, rgb[1], 0)       # R
overlay_rgba[,,2] <- ifelse(mask, rgb[2], 0)       # G
overlay_rgba[,,3] <- ifelse(mask, rgb[3], 0)       # B
overlay_rgba[,,4] <- ifelse(mask, alpha_1, 0)      # A (only where 1s)

# --- 4) Shading (compute these first; your pipeline referenced them) ---
ray_shade <- rayshader::ray_shade(elmat, zscale = 50, sunangle = 315, multicore = TRUE)
amb_shade <- rayshader::ambient_shade(elmat, zscale = 50, multicore = TRUE)

# --- 5) Render: relief + binary presence overlay + 3D plot ---
elmat %>%
  sphere_shade(texture = "imhof4") %>%
  add_shadow(ray_shade, 0.60) %>%
  add_shadow(amb_shade, 0.30) %>%
  rayimage::render_image_overlay(overlay_rgba, alpha = 1, rescale_original=T) %>%   # alphalayer=1 respects our alpha channel
  plot_3d(elmat,
          zscale = 50,            # larger = flatter; smaller = more exaggeration
          solid = TRUE,
          soliddepth = -100,
          shadow = TRUE,
          background = "white",
          windowsize = c(800, 600),
          theta = 0,
          phi = 50,
          zoom = 0.75)

# Optional: save a snapshot
# render_snapshot("sa_relief_with_presence.png", clear = TRUE)






























# --- Packages ---
library(terra)
library(geodata)
library(rayshader)

# --- 1) Base DEM for South Africa ---
elev <- geodata::elevation_30s(country = "ZAF", path = file.path(tempdir(), "geodata_cache"))
elev <- terra::project(elev, "EPSG:3857")
# elev[is.na(elev)] <- terra::global(elev, "min", na.rm = TRUE)[1,1]
elmat <- rayshader::raster_to_matrix(elev)

# --- 2) Read + align your binary raster to the DEM grid (GIS alignment) ---
bin <- terra::rast("../TES_NbS/Output/Maxent_models/Agathosma_capensis/Agathosma_capensis_1_1deg_binary.tif")

if (!terra::same.crs(bin, elev)) bin <- terra::project(bin, terra::crs(elev))
bin <- terra::resample(bin, elev, method = "near")

# --- 3) Matrix for overlay + your required fix:
#       rotate 90° clockwise + invert (flip vertically) ---
bin_mat <- rayshader::raster_to_matrix(bin)

# rotate 90° clockwise
bin_mat <- bin_mat[, ncol(bin_mat):1, drop = FALSE] |> t()

# invert (vertical flip)
bin_mat <- bin_mat[nrow(bin_mat):1, , drop = FALSE]

# --- 4) Build RGBA overlay where only 1s are visible ---
presence_col <- "#00A6D6"  # teal/cyan stands out over relief
alpha_1 <- 0.85

rgb  <- grDevices::col2rgb(presence_col) / 255
mask <- (bin_mat == 1)

overlay_rgba <- array(0, dim = c(nrow(bin_mat), ncol(bin_mat), 4))
overlay_rgba[,,1] <- ifelse(mask, rgb[1], 0)
overlay_rgba[,,2] <- ifelse(mask, rgb[2], 0)
overlay_rgba[,,3] <- ifelse(mask, rgb[3], 0)
overlay_rgba[,,4] <- ifelse(mask, alpha_1, 0)

# --- 5) Shading ---
ray_shade <- rayshader::ray_shade(elmat, zscale = 50, sunangle = 315, multicore = TRUE)
amb_shade <- rayshader::ambient_shade(elmat, zscale = 50, multicore = TRUE)


elmat %>%
    sphere_shade(texture = "imhof4") %>%
    add_shadow(ray_shade, 0.60) %>%
    add_shadow(amb_shade, 0.30) %>%
    add_overlay(overlay_rgba, alphalayer = 1) %>%
  rayshader::plot_map()
















library(terra)
library(geodata)
library(ggplot2)

# DEM
elev <- geodata::elevation_30s("ZAF", path = tempdir())
elev <- project(elev, "EPSG:3857")

# Terrain derivatives
slope  <- terrain(elev, "slope",  unit = "radians")
aspect <- terrain(elev, "aspect", unit = "radians")

hill   <- shade(slope, aspect, angle = 40, direction = 315)

hill_df <- as.data.frame(hill, xy = TRUE, na.rm = FALSE)
colnames(hill_df)[3] <- "shade"

# Binary raster
bin <- rast("../TES_NbS/Output/Maxent_models/Agathosma_capensis/Agathosma_capensis_1_1deg_binary.tif")
if (!same.crs(bin, elev)) bin <- project(bin, crs(elev))
bin <- resample(bin, elev, method = "near")

bin_df <- as.data.frame(bin, xy = TRUE, na.rm = FALSE)
colnames(bin_df)[3] <- "presence"

# Plot
p <- ggplot() +
  
  geom_raster(data = hill_df,
              aes(x, y, fill = shade)) +
  
  scale_fill_gradient(low = "#F5F5F5",
                      high = "#6E6E6E",
                      na.value = "white",
                      guide = "none") +
  
  geom_raster(data = subset(bin_df, presence == 1),
              aes(x, y),
              fill = "#00A6D6",
              alpha = 0.85) +
  
  coord_equal(expand = FALSE) +
  theme_void() +
  theme(
    panel.background = element_rect(fill = "white"),
    plot.background  = element_rect(fill = "white")
  )

print(p)











library(terra)
library(geodata)
library(ggplot2)
library(tidyterra)
library(ggnewscale)

# --- DEM ---
elev <- geodata::elevation_30s("ZAF", path = tempdir())
elev <- terra::project(elev, "EPSG:3857")

# --- Binary raster ---
bin <- terra::rast("../TES_NbS/Output/Maxent_models/Agathosma_capensis/Agathosma_capensis_1_1deg_binary.tif")
if (!terra::same.crs(bin, elev)) bin <- terra::project(bin, terra::crs(elev))
bin <- terra::resample(bin, elev, method = "near")

# Keep only 1s (everything else -> NA)
bin1 <- bin
bin1[bin1 != 1] <- NA

# Convert ONLY the 1s to a data.frame for overlay
bin_df <- as.data.frame(bin1, xy = TRUE, na.rm = TRUE)
colnames(bin_df)[3] <- "presence"

p <- ggplot() +
  geom_spatraster(data = elev) +
  scale_fill_gradientn(
  colours = c(
    "#F7F4EA",
    "#E8DFC6",
    "#D3C8A2",
    "#B7B083",
    "#999973",
    "#7C8174"
  ),
  na.value = "#F2F2F2",
  guide = "none"
) +
  geom_raster(
    data = bin_df,
    aes(x, y),
    fill = "#00A6D6",
    alpha = 0.55
  ) +
  coord_sf(crs = terra::crs(elev), datum = NA, expand = FALSE) +
  theme_void() +
  theme(
    panel.background = element_rect(fill = "#F2F2F2", colour = NA),
    plot.background  = element_rect(fill = "#F2F2F2", colour = NA)
  )

print(p)
