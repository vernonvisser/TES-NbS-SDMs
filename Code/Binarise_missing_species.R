#******************************************************************************
### Resumable binarisation of species that are missing their binary rasters
#******************************************************************************
#
# Runs get_bin_stack_clim_scens() (Get_measures_of_change.R) for every species
# in Output/Table_species_information.csv that does not yet have a complete set
# of "<sp>_<i>_<deg>deg_binary.tif" files. It uses the same function as the
# original loop in Measures_of_change.R, so the outputs are made the same way
# as for every other species.
#
# Why this exists: the original loop had no error handling and was run in
# chunks by hand. It stopped at species 2509 (Microchloa caffra) on 2025-11-10
# and was never resumed, so species 2509-2999 were never binarised and the null
# model dropped them.
#
# Properties:
#   * Resumable: a species counts as done when, at every warming level, it has
#     as many binary rasters as continuous projections. Re-running the script
#     skips species that are done, and redoes any that were interrupted.
#   * Fault tolerant: an error in one species is logged and the loop moves on.
#   * Logged: one row per attempt is appended to
#     Output/Binarisation_log.csv (species, start, end, status, message).
#
# Run from the repo root:
#   Rscript Code/Binarise_missing_species.R
# Optional arguments limit the run, e.g. to test on one species:
#   Rscript Code/Binarise_missing_species.R Microchloa_caffra
#
# Speed: about 20-30 min per species on a desktop. Writing ~310 rasters per
# species into Dropbox is the bottleneck. Keep the machine from sleeping: a
# sleep is the likely reason the original loop died at species 2509.
#******************************************************************************

suppressPackageStartupMessages({
  library(terra)
  library(dplyr)
  library(purrr)
  library(stringr)
  library(furrr)
})

source("Code/Get_measures_of_change.R")

model_dir <- "Output/Maxent_models"
log_file  <- "Output/Binarisation_log.csv"
levels    <- c("1", "1.5", "2.0", "3.0", "4.0")

#' TRUE if every warming level has as many binary rasters as continuous
#' projections (and at least one of each).
is_complete <- function(sp) {
  f <- list.files(file.path(model_dir, sp))
  if (!length(f)) return(FALSE)
  all(vapply(levels, function(d) {
    n_cont <- sum(endsWith(f, paste0("_", d, "deg_fullExtent.tif")) &
                    startsWith(f, paste0(sp, "_")))
    n_bin  <- sum(endsWith(f, paste0("_", d, "deg_binary.tif")) &
                    startsWith(f, paste0(sp, "_")))
    n_cont > 0 && n_bin == n_cont
  }, logical(1)))
}

append_log <- function(row) {
  utils::write.table(row, log_file, sep = ",", row.names = FALSE,
                     col.names = !file.exists(log_file),
                     append = file.exists(log_file), qmethod = "double")
}

## -- which species need doing ------------------------------------------------
args <- commandArgs(trailingOnly = TRUE)
if (length(args)) {
  todo <- args
} else {
  spp_table <- read.csv("Output/Table_species_information.csv")
  spp_all   <- str_replace(spp_table$species, " ", "_")
  message("Checking ", length(spp_all), " species for complete binary sets...")
  todo <- spp_all[!vapply(spp_all, is_complete, logical(1))]
}
# Species to leave alone, e.g. while their SDMs are being refitted:
#   BINARISE_EXCLUDE=Clutia_polifolia,Coleus_hadiensis Rscript Code/Binarise_missing_species.R
exclude <- trimws(strsplit(Sys.getenv("BINARISE_EXCLUDE", unset = ""), ",")[[1]])
if (length(exclude)) {
  message("Excluding: ", paste(intersect(todo, exclude), collapse = ", "))
  todo <- setdiff(todo, exclude)
}
message(length(todo), " species to binarise")

## -- main loop ------------------------------------------------------------------
for (k in seq_along(todo)) {
  sp <- todo[k]
  if (is_complete(sp)) {
    message(sprintf("[%d/%d] %s already complete, skipping", k, length(todo), sp))
    next
  }
  t0 <- Sys.time()
  message(sprintf("[%d/%d] %s  (started %s)", k, length(todo), sp,
                  format(t0, "%H:%M")))
  res <- tryCatch({
    get_bin_stack_clim_scens(sp)
    if (is_complete(sp)) list(status = "ok", msg = "")
    else list(status = "incomplete", msg = "finished without a full set of binary rasters")
  }, error = function(e) list(status = "error", msg = conditionMessage(e)))
  t1 <- Sys.time()
  append_log(data.frame(species = sp,
                        start   = format(t0, "%Y-%m-%d %H:%M:%S"),
                        end     = format(t1, "%Y-%m-%d %H:%M:%S"),
                        minutes = round(as.numeric(difftime(t1, t0, units = "mins")), 1),
                        status  = res$status,
                        message = gsub("[\r\n]+", " ", res$msg)))
  message(sprintf("    -> %s in %.1f min %s", res$status,
                  as.numeric(difftime(t1, t0, units = "mins")),
                  if (nzchar(res$msg)) paste0("(", res$msg, ")") else ""))
}

done <- vapply(todo, is_complete, logical(1))
message("Finished. Complete: ", sum(done), " / ", length(todo),
        if (any(!done)) paste0(". Still incomplete: ",
                               paste(todo[!done], collapse = ", ")) else "")
