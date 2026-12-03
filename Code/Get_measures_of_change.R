#******************************************************************************
#### FUNCTIONS ####
#******************************************************************************

#******************************************************************************
#### Get stack of modal binary predicted distributions ####
#******************************************************************************
library(terra)
library(dplyr)
library(purrr)
library(stringr)
library(furrr)

options(error = NULL)

get_bin_stack_clim_scens = function(sp){

  n_workers <- max(1, parallel::detectCores() - 1)
  
  #Species directory
  dir_sp <- file.path("Output/Maxent_models", sp)
  
  #Species files
  files_sp <- list.files(dir_sp, full.names = FALSE)
  
  # Parse scenario numbers robustly: "<sp>_<SCEN>_1deg_..."
  scen_from_name <- function(fvec, suffix_regex) {
    # capture digits between "<sp>_" and the known suffix
    rx <- paste0("^", stringr::fixed(sp), "_(\\d+)", suffix_regex)
    scen <- str_match(fvec, rx)[,2]
    as.integer(scen)
  }
  
  # Patterns for baseline & future
  pat_bsl <- paste0("_1deg_fullExtent\\.tif$")
  pat_1.5 <- paste0("_1.5deg_fullExtent\\.tif$")
  pat_2.0 <- paste0("_2.0deg_fullExtent\\.tif$")
  pat_3.0 <- paste0("_3.0deg_fullExtent\\.tif$")
  pat_4.0 <- paste0("_4.0deg_fullExtent\\.tif$")
  
  # Find candidate files
  cand_bsl <- files_sp[str_detect(files_sp, pat_bsl)]
  cand_1.5 <- files_sp[str_detect(files_sp, pat_1.5)]
  cand_2.0<- files_sp[str_detect(files_sp, pat_2.0)]
  cand_3.0<- files_sp[str_detect(files_sp, pat_3.0)]
  cand_4.0<- files_sp[str_detect(files_sp, pat_4.0)]
  
  # Get scenario names
  scen_bsl <- scen_from_name(cand_bsl, pat_bsl)
  scen_1.5 <- scen_from_name(cand_1.5, pat_1.5)
  scen_2.0 <- scen_from_name(cand_2.0, pat_2.0)
  scen_3.0 <- scen_from_name(cand_3.0, pat_3.0)
  scen_4.0 <- scen_from_name(cand_4.0, pat_4.0)
  
  # Build final file vectors *in scenario order*
  make_paths <- function(scen, suffix) file.path(dir_sp, paste0(sp, "_", scen, suffix))
  paths_bsl <- make_paths(scen_bsl, paste0("_1deg_fullExtent.tif"))
  paths_1.5 <- make_paths(scen_1.5, paste0("_1.5deg_fullExtent.tif"))
  paths_2.0 <- make_paths(scen_2.0, paste0("_2.0deg_fullExtent.tif"))
  paths_3.0 <- make_paths(scen_3.0, paste0("_3.0deg_fullExtent.tif"))
  paths_4.0 <- make_paths(scen_4.0, paste0("_4.0deg_fullExtent.tif"))
  
  #Get summary of results
  # results = read.csv(paste0('Output/Maxent_models/',sp,'/SDM_results.csv')) %>% 
  #   arrange(clim_scen_num)
  ### THERE WAS AN ERROR IN THE SDM CODE FOR THE RESULTS SUMMARY:
  # results_best_regparam = results_dat %>% 
  #   dplyr::filter(reg_param %in% reg_params[reg_param_best])
  #THIS DID NOT GROUP BY clim_scen_num or bsl_stack
  
  results_folds <- read.csv(file.path(dir_sp, "SDM_folds_results.csv"))
  
  results <- results_folds %>%
    group_by(reg_param, clim_scen_num) %>%
    summarise(
      auc_mean = mean(auc, na.rm = TRUE),
      thresh_max_sens_spec = mean(thresh_max_sens_spec, na.rm = TRUE),
      .groups = "drop_last"
    ) %>%
    filter(!is.na(auc_mean)) %>%
    group_by(clim_scen_num) %>%
    filter(auc_mean == max(auc_mean)) %>%
    arrange(clim_scen_num) %>%
    ungroup()

  #Get AUC threshold values for converting to presence/absence
  # thresholds aligned to scen order
  thr_map <- results %>% filter(clim_scen_num %in% scen_bsl) %>%
    select(clim_scen_num, thresh_max_sens_spec)
  thresh_bsl <- thr_map$thresh_max_sens_spec[match(scen_bsl, thr_map$clim_scen_num)]
  thresh_1.5 <- thr_map$thresh_max_sens_spec[match(scen_1.5, thr_map$clim_scen_num)]
  thresh_2.0 <- thr_map$thresh_max_sens_spec[match(scen_2.0, thr_map$clim_scen_num)]
  thresh_3.0 <- thr_map$thresh_max_sens_spec[match(scen_3.0, thr_map$clim_scen_num)]
  thresh_4.0 <- thr_map$thresh_max_sens_spec[match(scen_4.0, thr_map$clim_scen_num)]
  
  # ---- MESS rasters derived from available files ----
  # Expect names like "MESS_<SCEN>.tif" per scenario
  mess_names <- paste0("MESS_", scen_bsl, ".tif")
  MESS_stack <- rast(file.path(dir_sp, mess_names))
  
  # Reclassify MESS: <0 -> NA, >=0 -> 1  (vectorised classify)
  MESS_stack <- classify(MESS_stack, rcl = matrix(c(-Inf, 0, NA,
                                                    0,  Inf, 1), 
                                                  ncol = 3, byrow = TRUE))
  
  # ---- Helpers for parallel binarisation ----
  binarise_paths <- function(paths, thr, out_dir) {
    future::plan(future::multisession, workers = n_workers)
    on.exit({ try(future::plan(future::sequential), silent = TRUE) }, add = TRUE)
    
    files_out <- furrr::future_map2(
      paths, thr,
      function(p, t) {
        r_bin <- classify(
          rast(p),
          rcl = matrix(c(-Inf, t, 0,
                         t,   Inf, 1), ncol = 3, byrow = TRUE)
        )
        out <- mk_outfile(p, out_dir, suffix = "_bin.tif")
        writeRaster(r_bin, out, datatype = "INT1U", overwrite = TRUE)
        out
      },
      .options = furrr::furrr_options(seed = TRUE)
    )
    
    files_out <- unlist(files_out, use.names = FALSE)
    if (!all(file.exists(files_out))) {
      stop("Some binarised files were not written: ",
           paste(files_out[!file.exists(files_out)], collapse = ", "))
    }
    files_out
  }
  
  # before binarise_paths(): create persistent output dirs
  # out_dir_temp <- file.path(dir_sp, "cache_bin")
  # dir.create(out_dir_temp, recursive = TRUE, showWarnings = FALSE)

  # helper to make stable filenames from inputs
  mk_outfile <- function(inpath, out_dir, suffix = "_bin.tif") {
    base <- tools::file_path_sans_ext(basename(inpath))
    file.path(out_dir, paste0(base, suffix))
  }
  
  #Get binary rasters for each climate scenario for baseline and future climate
  bin_files_bsl <- binarise_paths(paths_bsl, thresh_bsl, dir_sp)
  bin_files_1.5 <- binarise_paths(paths_1.5, thresh_1.5, dir_sp)
  bin_files_2.0 <- binarise_paths(paths_2.0, thresh_2.0, dir_sp)
  bin_files_3.0 <- binarise_paths(paths_3.0, thresh_3.0, dir_sp)
  bin_files_4.0 <- binarise_paths(paths_4.0, thresh_4.0, dir_sp)
  
  rast_bin_bsl <- rast(bin_files_bsl)
  rast_bin_1.5 <- rast(bin_files_1.5)
  rast_bin_2.0 <- rast(bin_files_2.0)
  rast_bin_3.0 <- rast(bin_files_3.0)
  rast_bin_4.0 <- rast(bin_files_4.0)
  
  names(rast_bin_bsl) <- paste0("clim_scen_", scen_bsl)
  names(rast_bin_1.5) <- paste0("clim_scen_", scen_1.5)
  names(rast_bin_2.0) <- paste0("clim_scen_", scen_2.0)
  names(rast_bin_3.0) <- paste0("clim_scen_", scen_3.0)
  names(rast_bin_4.0) <- paste0("clim_scen_", scen_4.0)
  
  #Mask binary prediction by MESS
  mask_by_mess_to_files <- function(pred_files, mess_stack, deg){
    #Select only MESS rasters for climate scenarios available in pred_files
    pred_cs = str_replace(
      str_replace(pred_files, pattern = paste0(dir_sp,'/',sp,'_'), ''), 
      pattern = paste("_.*deg_fullExtent_bin.tif$"), ''
    )
    mess_stack = mess_stack[[paste0('MESS_',pred_cs)]]
                
    stopifnot(length(pred_files) == nlyr(mess_stack))
    for(i in seq_along(pred_files)){
      r <- rast(pred_files[i])
      m <- mess_stack[[i]]
      r_mask <- mask(r, m)
      f <- file.path(dir_sp,paste0(sp,'_',i,'_',deg,'deg_binary.tif'))
      writeRaster(r_mask, f, datatype = "INT1U", overwrite = TRUE)
    }
    return(r_mask)
  }
  mess_mask_bsl <- mask_by_mess_to_files(bin_files_bsl, MESS_stack, deg = '1')
  mess_mask_1.5 <- mask_by_mess_to_files(bin_files_1.5, MESS_stack, deg = '1.5')
  mess_mask_2.0 <- mask_by_mess_to_files(bin_files_2.0, MESS_stack, deg = '2.0')
  mess_mask_3.0 <- mask_by_mess_to_files(bin_files_3.0, MESS_stack, deg = '3.0')
  mess_mask_4.0 <- mask_by_mess_to_files(bin_files_4.0, MESS_stack, deg = '4.0')
  
  # Remove out_dir_temp
  # unlink(out_dir_temp, recursive = T)
  
  
}


#******************************************************************************
#### Jaccard index across two raster stacks ####
#******************************************************************************
get_jaccard = function(x, y) {
  valid_indices <- !is.na(x) & !is.na(y)
  
  if (sum(valid_indices) == 0) {
    return(NA) # Return NA if no valid pairs are found
  }
  
  x <- x[valid_indices]
  y <- y[valid_indices]
  
  intersection <- sum(x == 1 & y == 1)
  union <- sum(x == 1 | y == 1)
  
  if (union == 0) {
    return(NA) # Return NA if union is zero (no presence in either raster)
  }
  
  similarity <- intersection / union
  return(similarity)
}

#******************************************************************************
#### Spp lost between two raster stacks ####
#******************************************************************************
get_loss = function(x, y) {
  valid_indices = !is.na(x) & !is.na(y)
  if (sum(valid_indices) == 0) {
    return(NA) # Return NA if no valid pairs are found
  }
  x = x[valid_indices]
  y = y[valid_indices]
  loss <- sum(x == 1 & y == 0)
  return(loss)
}

#******************************************************************************
#### Spp gained between two raster stacks ####
#******************************************************************************
get_gain = function(x, y) {
  valid_indices = !is.na(x) & !is.na(y)
  if (sum(valid_indices) == 0) {
    return(NA) # Return NA if no valid pairs are found
  }
  x = x[valid_indices]
  y = y[valid_indices]
  gain <- sum(x == 0 & y == 1)
  return(gain)
}

#******************************************************************************
#### Spp persisting across two raster stacks ####
#******************************************************************************
get_persist = function(x, y) {
  valid_indices = !is.na(x) & !is.na(y)
  if (sum(valid_indices) == 0) {
    return(NA) # Return NA if no valid pairs are found
  }
  x = x[valid_indices]
  y = y[valid_indices]
  persist <- sum(x == 1 & y == 1)
  return(persist)
}

#******************************************************************************
#### Prop spp persisting across two raster stacks ####
#******************************************************************************
# get_persist_prop = function(x, y) {
#   valid_indices = !is.na(x) & !is.na(y)
#   if (sum(valid_indices) == 0) {
#     return(NA) # Return NA if no valid pairs are found
#   }
#   x = x[valid_indices]
#   y = y[valid_indices]
#   persist <- sum(x == 1 & y == 1)
#   
#   x = x[!is.na(x)]
#   persist_prop = persist / sum(x)
#   return(persist_prop)
# }

#******************************************************************************
# Spp richness from median predicted distributions ####
#******************************************************************************

get_spp_rich_with_var = function(nbs_type, deg, native_alien, region,
                                 mask_yes, rast_mask,
                                 var_name_path_mode = NULL,
                                 var_name_path_iqr = NULL){
  
  #Get spp list
  eval(parse(text = paste0("spp_list = spp_", nbs_type, "_", native_alien, "_", region)))
  
  #Create empty stack
  rich_stack <- NULL  # will become an 18-layer SpatRaster
  
  #Get rastNA
  rastNA = rast('Output/rastNA.tif')
  
  #Loop through species
  for(sp in spp_list){
    #Get names of all rasters for deg climate
    rast_preds_vec = map(paste0(deg,'deg_binary.tif'),
                         str_subset,
                         string = list.files(paste0('Output/Maxent_models/', sp))) %>%
      reduce(c) %>% sort()
    
    #Get climate scenario names from rasters
    clim_scenarios =
      strsplit(rast_preds_vec, split = paste0(sp,'_')) %>%
      lapply('[', 2) %>% unlist() %>%
      strsplit(split = paste0('_',deg,'deg_binary.tif')) %>%
      lapply('[', 1) %>% unlist() %>%
      as.numeric() %>% sort()
    
    #Get rasters for each climate scenario
    rast_preds = rast(paste0('Output/Maxent_models/', sp,'/',
                             sp,'_', clim_scenarios,'_', deg,'deg_binary.tif'))
    
    #Change NAs to 0
    rast_preds0  <- rast_preds
    rast_preds0[is.na(rast_preds0)] <- 0
    
    #Accumulate richness per scenario
    if(is.null(rich_stack)){
      rich_stack <- rast_preds0
    } else {
      rich_stack <- rich_stack + rast_preds0
    }
  }
  
  #Mode of richness across scenarios
  spp_rich_mode <- app(rich_stack, fun = modal, na.rm = TRUE)
  
  #Mask to Madagascar or African mainland (if needed)
  if(mask_yes){
    spp_rich_mode = terra::mask(spp_rich_mode, rastNA)
    spp_rich_mode = terra::mask(spp_rich_mode, rast_mask)
  }
  
  #IQR across 43 richness values per pixel
  iqr_fun <- function(x){
    qs <- stats::quantile(x, probs = c(0.25, 0.75), na.rm = TRUE, type = 7)
    qs[2] - qs[1]
  }
  spp_rich_iqr <- app(rich_stack, fun = iqr_fun)
  
  #Mask to Madagascar or African mainland (if needed)
  if(mask_yes){
    spp_rich_iqr = terra::mask(spp_rich_iqr, rastNA)
    spp_rich_iqr = terra::mask(spp_rich_iqr, rast_mask)
  }
  
  #Write outputs
  if(!is.null(var_name_path_mode))
    writeRaster(spp_rich_mode, filename = var_name_path_mode, overwrite = TRUE)
  if(!is.null(var_name_path_iqr))
    writeRaster(spp_rich_iqr, filename = var_name_path_iqr, overwrite = TRUE)

}


# Get species richness for individual climate scenarios
get_spp_rich_indclim = function(nbs_type, deg, native_alien, region,
                                 mask_yes, rast_mask,
                                name_path = NULL){
  
  #Get spp list
  eval(parse(text = paste0("spp_list = spp_", nbs_type, "_", native_alien, "_", region)))
  
  #Create empty stack
  rich_stack <- NULL  # will become an 18-layer SpatRaster
  
  #Get rastNA
  rastNA = rast('Output/rastNA.tif')
  
  #Loop through species
  for(sp in spp_list){
    #Get names of all rasters for deg climate
    rast_preds_vec = map(paste0(deg,'deg_binary.tif'),
                         str_subset,
                         string = list.files(paste0('Output/Maxent_models/', sp))) %>%
      reduce(c) %>% sort()
    
    #Get climate scenario names from rasters
    clim_scenarios =
      strsplit(rast_preds_vec, split = paste0(sp,'_')) %>%
      lapply('[', 2) %>% unlist() %>%
      strsplit(split = paste0('_',deg,'deg_binary.tif')) %>%
      lapply('[', 1) %>% unlist() %>%
      as.numeric() %>% sort()
    
    #Get rasters for each climate scenario
    rast_preds = rast(paste0('Output/Maxent_models/', sp,'/',
                             sp,'_', clim_scenarios,'_', deg,'deg_binary.tif'))
    
    #Change NAs to 0
    rast_preds0  <- rast_preds
    rast_preds0[is.na(rast_preds0)] <- 0
    
    #Accumulate richness per scenario
    if(is.null(rich_stack)){
      rich_stack <- rast_preds0
    } else {
      rich_stack <- rich_stack + rast_preds0
    }
  }
  
  #Mask to Madagascar or African mainland (if needed)
  if(mask_yes){
    rich_stack = terra::mask(rich_stack, rastNA)
    rich_stack = terra::mask(rich_stack, rast_mask)
  }

  
  #Name layers
  names(rich_stack) <- paste0('clim_scen_',clim_scenarios)
  return(rich_stack)
}




get_spp_rich = function(nbs_type, deg, native_alien, region, 
                        mask_yes, rast_mask,
                        rast_name_path){
  
  #Get species list name
  eval(parse(text = paste0(
    "spp_list = spp_",nbs_type,"_",native_alien,"_",region
  )))
  
  #Create empty list to store species median predictions
  spp_rich_list = {}
  
  #Loop through species
  for(sp in spp_list){ 
    #Get names of all rasters for deg climate
    rast_preds_vec =  map(paste0(deg,'deg_binary.tif'),
                          str_subset,
                          string = list.files(paste0('Output/Maxent_models/',sp))) %>%
      reduce(c) %>%
      sort()
    
    #Get climate scenario names from rasters
    clim_scenarios =
      strsplit(rast_preds_vec, split = paste0(sp,'_')) %>%
      lapply('[', 2) %>%
      unlist() %>%
      strsplit(split = paste0('_',deg,'deg_binary.tif')) %>%
      lapply('[', 1) %>%
      unlist() %>% 
      as.numeric() %>% 
      sort()
    
    #Get rasters for each climate scenario
    rast_preds = rast(paste0('Output/Maxent_models/',sp,'/',
                             sp,'_',clim_scenarios,'_',deg,
                             'deg_binary.tif'))
    
    # #Get one raster from 1 deg climate scenarios of buffer extent to mask full extent rasters
    # rast_buff = rast(paste0('Output/Maxent_models/',sp,'/',
    #                         sp,'_',clim_scenarios[1],'_1deg_fullExtent.tif'))
    # 
    # #Mask rasters to buffer extent
    # rast_preds_buff = terra::mask(rast_preds, rast_buff)
    # 
    # #Get MESS maps
    # MESS_stack = rast(paste0('Output/Maxent_models/',sp,'/',
    #                          'MESS_',1:43,'.tif'))
    # #Function to reclassify a single MESS raster so that values <0 are NA
    # reclassify_raster <- function(x) {
    #   # Replace values <0 with NA, and others with 1
    #   x[x < 0] <- NA
    #   x[x >= 0] <- 1
    #   return(x)
    # }
    # #Reclassify MESS maps
    # MESS_stack = app(MESS_stack, fun = reclassify_raster)
    # 
    # #Mask prediction by MESS
    # rast_preds_list = list()
    # for (i in seq_len(nlyr(rast_preds_buff))) {
    #   masked_layer = terra::mask(rast_preds_buff[[i]], MESS_stack[[i]])
    #   rast_preds_list[[i]] = masked_layer
    # }
    # rast_preds = rast(rast_preds_list)
    
    #Get the mode from the raster stack
    rast_modal = app(rast_preds, fun = modal, na.rm = T)
    
    #Mask to Madagascar or African mainland (if needed)
    if(mask_yes){
      rast_modal = terra::mask(rast_modal, rast_mask)
    }
    
    #Add species modal raster to spp_rich_list
    spp_rich_list = append(
      spp_rich_list,
      rast_modal
    )
    
  } #End Loop through species
  
  #Get sum of species richness
  spp_rich = app(spp_rich_list, fun = sum, na.rm = T)
  
  #Write raster
  writeRaster(spp_rich, filename = rast_name_path, overwrite = T)
  
  return(spp_rich)
}


#******************************************************************************
#### Change in richness across two raster stacks ####
#******************************************************************************
# get_rich_chg = function(x, y) {
#   valid_indices = !is.na(x) & !is.na(y)
#   if (sum(valid_indices) == 0) {
#     return(NA) # Return NA if no valid pairs are found
#   }
#   x = x[valid_indices]
#   y = y[valid_indices]
#   rich_x <- sum(x)
#   rich_y <- sum(y)
#   rich_chg <- rich_y - rich_x
#   return(rich_chg)
# }


#******************************************************************************
#### Split stack in two (e.g., contemp & fut) and implement a get_... function ####
#******************************************************************************
two_rast_layer_app = function(layers, measure) {
  # Split the input list of layers into two equal parts
  stack1_layers = layers[1:(length(layers)/2)]
  stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
  # Dynamically construct and call a function: get_<measure>(stack1_layers, stack2_layers)
  func <- get(paste0("get_", measure))
  func(stack1_layers, stack2_layers)
}


#******************************************************************************
#### Change measures ####
#******************************************************************************
# function(spp_list, fut_period, hub, hub_poly, nbs_name,
#          ssp = 'ssp370',
#          measure = c('jaccard','loss','gain','persist',
#                      'rich_chg','stability'))

get_change_measures = function(nbs_type, 
                               measure = c('jaccard','loss','gain','persist','rich_chg'),
                               native_alien, region, deg_fut, buff_or_full, 
                               maskTF, rast_mask){ 
  
  #Get species list name
  eval(parse(text = paste0(
    "spp_list = spp_",nbs_type,"_",native_alien,"_",region
  )))
  
  #Get names of all rasters for future climate
  rast_preds_vec_bsl =  map(paste0(deg_fut,'deg_binary.tif'),
                            str_subset,
                            string = list.files(paste0('Output/Maxent_models/',spp_list))) %>%
    reduce(c) %>%
    sort() 
  
  #Get climate scenario names from raster names
  clim_scenarios =
    strsplit(rast_preds_vec_bsl, split = paste0(spp_list[1],'_')) %>%
    lapply('[', 2) %>%
    unlist() %>%
    strsplit(split = paste0('_',deg_fut,'deg_binary.tif')) %>%
    lapply('[', 1) %>%
    unlist() %>% 
    as.numeric() %>% 
    sort()
  
  # Create empty named lists for storing baseline and future predictions
  bsl_preds <- list()
  fut_preds <- list()
  
  for (cs in seq_len(length(clim_scenarios))) {
    scen_key <- paste0("clim_scen_", cs)
    bsl_preds[[scen_key]] <- list()
    fut_preds[[scen_key]] <- list()
  }
  
  # Loop through species
  for (sp in spp_list) {
    
    sp_dir = paste0('Output/Maxent_models/',sp)
    
    # Get species binary prediction rasters for baseline climate
    clim_scen_bin_sp_bsl <- rast(file.path(sp_dir, paste0(sp,'_',clim_scenarios,'_',
                                                      '1deg_binary.tif')))
    names(clim_scen_bin_sp_bsl) = paste0("clim_scen_", clim_scenarios)
    
    # Get species binary prediction rasters for future climate
    clim_scen_bin_sp_fut <- rast(file.path(sp_dir, paste0(sp,'_',clim_scenarios,'_',
                                                          deg_fut,'deg_binary.tif')))
    names(clim_scen_bin_sp_fut) = paste0("clim_scen_", clim_scenarios)

    # Loop over all climate scenarios
    for (cs in seq_len(length(clim_scenarios))) {
      
      scen_key <- paste0("clim_scen_", clim_scenarios[cs])
      
      # Check if the species has prediction data for this scenario
      if (scen_key %in% names(clim_scen_bin_sp_bsl)) {
        
        # Get raster and name it with the species name
        rast_bsl <- clim_scen_bin_sp_bsl[[scen_key]]
        names(rast_bsl) <- sp
        bsl_preds[[scen_key]][[sp]] <- rast_bsl
        
        rast_fut <- clim_scen_bin_sp_fut[[scen_key]]
        names(rast_fut) <- sp
        fut_preds[[scen_key]][[sp]] <- rast_fut
      }
    }
  }
  
  
  #Create empty lists for storing rasters
  jaccard_list = {}
  loss_list = {}
  gain_list = {}
  persist_list = {}
  rich_chg_list = {}
  stability_list = {}
  
  #Create dir for storing rasters
  output_dir <- paste0("Output/Rasters_for_figures/",region)
  if (!dir.exists(output_dir)) dir.create(output_dir)
  
  if ("jaccard" %in% measure) {
    for (j in seq_len(length(clim_scenarios))) {
      
      scen_key <- paste0("clim_scen_", clim_scenarios[j])
      
      # Check if both baseline and future data exist for this scenario
      if (scen_key %in% names(bsl_preds) && scen_key %in% names(fut_preds)) {
        
        # Create raster stacks from the lists of species rasters
        bsl_stack <- rast(bsl_preds[[scen_key]])
        fut_stack <- rast(fut_preds[[scen_key]])
        
        # Apply Jaccard index function across raster pairs
        jaccard_list[[scen_key]] <- app(
          c(bsl_stack, fut_stack),
          fun = two_rast_layer_app,
          measure = "jaccard"
        )
      }
    }
    
    # Combine into a single raster stack
    jaccard_stack <- rast(jaccard_list)
    names(jaccard_stack) <- names(jaccard_list)
    
    # Get median and interquartile range of all climate scenarios
    jaccard_median = app(jaccard_stack, median, na.rm = T)
    jaccard_iqr = app(jaccard_stack, IQR, na.rm = T)
    
    #Mask to Madagascar or African mainland (if needed)
    if(maskTF){
      jaccard_median = terra::mask(jaccard_median, rast_mask)
      jaccard_iqr = terra::mask(jaccard_iqr, rast_mask)
    }
    
    # Write to file
    writeRaster(
      jaccard_median, filename = paste0(
        output_dir,"/jaccard_med_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
    writeRaster(
      jaccard_iqr, filename = paste0(
        output_dir,"/jaccard_iqr_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
  }
  
  
  if ("loss" %in% measure) {
    for (j in seq_len(length(clim_scenarios))) {
      
      scen_key <- paste0("clim_scen_", clim_scenarios[j])
      
      # Check if both baseline and future data exist for this scenario
      if (scen_key %in% names(bsl_preds) && scen_key %in% names(fut_preds)) {
        
        # Create raster stacks from the lists of species rasters
        bsl_stack <- rast(bsl_preds[[scen_key]])
        fut_stack <- rast(fut_preds[[scen_key]])
        
        # Apply loss index function across raster pairs
        loss_list[[scen_key]] <- app(
          c(bsl_stack, fut_stack),
          fun = two_rast_layer_app,
          measure = "loss"
        )
      }
    }
    
    # Combine into a single raster stack
    loss_stack <- rast(loss_list)
    names(loss_stack) <- names(loss_list)
    
    # Get median and interquartile range of all climate scenarios
    loss_median = app(loss_stack, median, na.rm = T)
    loss_iqr = app(loss_stack, IQR, na.rm = T)
    
    #Mask to Madagascar or African mainland (if needed)
    if(maskTF){
      loss_median = terra::mask(loss_median, rast_mask)
      loss_iqr = terra::mask(loss_iqr, rast_mask)
    }
    
    # Write to file
    writeRaster(
      loss_median, filename = paste0(
        output_dir,"/loss_med_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
    writeRaster(
      loss_iqr, filename = paste0(
        output_dir,"/loss_iqr_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
  }
  
  
  if ("gain" %in% measure) {
    for (j in seq_len(length(clim_scenarios))) {
      
      scen_key <- paste0("clim_scen_", clim_scenarios[j])
      
      # Check if both baseline and future data exist for this scenario
      if (scen_key %in% names(bsl_preds) && scen_key %in% names(fut_preds)) {
        
        # Create raster stacks from the lists of species rasters
        bsl_stack <- rast(bsl_preds[[scen_key]])
        fut_stack <- rast(fut_preds[[scen_key]])
        
        # Apply gain index function across raster pairs
        gain_list[[scen_key]] <- app(
          c(bsl_stack, fut_stack),
          fun = two_rast_layer_app,
          measure = "gain"
        )
      }
    }
    
    # Combine into a single raster stack
    gain_stack <- rast(gain_list)
    names(gain_stack) <- names(gain_list)
    
    # Get median and interquartile range of all climate scenarios
    gain_median = app(gain_stack, median, na.rm = T)
    gain_iqr = app(gain_stack, IQR, na.rm = T)
    
    #Mask to Madagascar or African mainland (if needed)
    if(maskTF){
      gain_median = terra::mask(gain_median, rast_mask)
      gain_iqr = terra::mask(gain_iqr, rast_mask)
    }
    
    # Write to file
    writeRaster(
      gain_median, filename = paste0(
        output_dir,"/gain_med_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
    writeRaster(
      gain_iqr, filename = paste0(
        output_dir,"/gain_iqr_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
  }
  
  
  if ("persist" %in% measure) {
    for (j in seq_len(length(clim_scenarios))) {
      
      scen_key <- paste0("clim_scen_", clim_scenarios[j])
      
      # Check if both baseline and future data exist for this scenario
      if (scen_key %in% names(bsl_preds) && scen_key %in% names(fut_preds)) {
        
        # Create raster stacks from the lists of species rasters
        bsl_stack <- rast(bsl_preds[[scen_key]])
        fut_stack <- rast(fut_preds[[scen_key]])
        
        # Apply persist index function across raster pairs
        persist_list[[scen_key]] <- app(
          c(bsl_stack, fut_stack),
          fun = two_rast_layer_app,
          measure = "persist"
        )
      }
    }
    
    # Combine into a single raster stack
    persist_stack <- rast(persist_list)
    names(persist_stack) <- names(persist_list)
    
    # Get median and interquartile range of all climate scenarios
    persist_median = app(persist_stack, median, na.rm = T)
    persist_iqr = app(persist_stack, IQR, na.rm = T)
    
    #Mask to Madagascar or African mainland (if needed)
    if(maskTF){
      persist_median = terra::mask(persist_median, rast_mask)
      persist_iqr = terra::mask(persist_iqr, rast_mask)
    }
    
    # Write to file
    writeRaster(
      persist_median, filename = paste0(
        output_dir,"/persist_med_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
    writeRaster(
      persist_iqr, filename = paste0(
        output_dir,"/persist_iqr_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
  }
  
  

  if ("rich_chg" %in% measure) {
    for (j in seq_len(length(clim_scenarios))) {
      
      scen_key <- paste0("clim_scen_", clim_scenarios[j])
      
      # Check if both baseline and future data exist for this scenario
      if (scen_key %in% names(bsl_preds) && scen_key %in% names(fut_preds)) {
        
        # Create raster stacks from the lists of species rasters
        bsl_stack <- rast(bsl_preds[[scen_key]])
        fut_stack <- rast(fut_preds[[scen_key]])
        
        # Apply rich_chg index function across raster pairs
        rich_chg_list[[scen_key]] <- app(
          c(bsl_stack, fut_stack),
          fun = two_rast_layer_app,
          measure = "rich_chg"
        )
      }
    }
    
    # Combine into a single raster stack
    rich_chg_stack <- rast(rich_chg_list)
    names(rich_chg_stack) <- names(rich_chg_list)
    
    # Get median and interquartile range of all climate scenarios
    rich_chg_median = app(rich_chg_stack, median, na.rm = T)
    rich_chg_iqr = app(rich_chg_stack, IQR, na.rm = T)
    
    #Mask to Madagascar or African mainland (if needed)
    if(maskTF){
      rich_chg_median = terra::mask(rich_chg_median, rast_mask)
      rich_chg_iqr = terra::mask(rich_chg_iqr, rast_mask)
    }
    
    # Write to file
    writeRaster(
      rich_chg_median, filename = paste0(
        output_dir,"/rich_chg_med_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
    writeRaster(
      rich_chg_iqr, filename = paste0(
        output_dir,"/rich_chg_iqr_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
  }
  
  
  if ("stability" %in% measure) {
    for (j in seq_len(length(clim_scenarios))) {
      scen_key <- paste0("clim_scen_", clim_scenarios[j])
      
      # Check if baseline data exist for this scenario
      if (scen_key %in% names(bsl_preds)) {
        
        # Create raster stack from the lists of species rasters
        bsl_stack <- rast(bsl_preds[[scen_key]])
        
        # Get richness
        rich_list[[scen_key]] <- sum(bsl_stack, na.rm = T)
        
        # Get stability
        stability_list[[scen_key]] <- 
          get_nbs_stability(r_rich = rich_list[[scen_key]], 
                            r_pers = persist_list[[scen_key]],
                            r_loss = loss_list[[scen_key]],
                            r_jacc = jaccard_list[[scen_key]]
          )
      }
    }
    
    # Combine into a single raster stack
    stability_stack <- rast(stability_list)
    names(stability_stack) <- names(stability_list)
    
    # Get median and interquartile range of all climate scenarios
    stability_median = app(stability_stack, median, na.rm = T)
    stability_iqr = app(stability_stack, IQR, na.rm = T)
    
    #Mask to Madagascar or African mainland (if needed)
    if(maskTF){
      stability_median = terra::mask(stability_median, rast_mask)
      stability_iqr = terra::mask(stability_iqr, rast_mask)
    }
    
    # Write to file
    writeRaster(
      stability_median, filename = paste0(
        output_dir,"/stability_med_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
    writeRaster(
      stability_iqr, filename = paste0(
        output_dir,"/stability_iqr_", nbs_type, "_", deg_fut, "_", 
        region, "_", native_alien, ".tif"),
      overwrite = TRUE
    )
  }
  
}


#******************************************************************************
#### Change measures with individ climate model outputs ####
#******************************************************************************
# nbs_type = 'cash_crops'
# region ='afr'
# native_alien = 'native'
# deg_fut = '1.5'
# measure = c('jaccard')#,'loss','gain','persist','persist_prop'
# rast_mask = shp_afr
# spp_list = spp_cash_crops_native_afr
# maskTF = T
# buff_or_full = 'buff'

get_change_measures_indclim = function(nbs_type, 
                               measure = c('jaccard','loss','gain','persist','rich_chg'),
                               native_alien, region, deg_fut, buff_or_full, 
                               maskTF, rast_mask){ 
  
  #Get species list name
  eval(parse(text = paste0(
    "spp_list = spp_",nbs_type,"_",native_alien,"_",region
  )))
  
  #Get names of all rasters for future climate
  rast_preds_vec_bsl =  map(paste0(deg_fut,'deg_binary.tif'),
                            str_subset,
                            string = list.files(paste0('Output/Maxent_models/',spp_list))) %>%
    reduce(c) %>%
    sort() 
  
  #Get climate scenario names from raster names
  clim_scenarios =
    strsplit(rast_preds_vec_bsl, split = paste0(spp_list[1],'_')) %>%
    lapply('[', 2) %>%
    unlist() %>%
    strsplit(split = paste0('_',deg_fut,'deg_binary.tif')) %>%
    lapply('[', 1) %>%
    unlist() %>% 
    as.numeric() %>% 
    sort()
  
  # Create empty named lists for storing baseline and future predictions
  bsl_preds <- list()
  fut_preds <- list()
  
  for (cs in seq_len(length(clim_scenarios))) {
    scen_key <- paste0("clim_scen_", cs)
    bsl_preds[[scen_key]] <- list()
    fut_preds[[scen_key]] <- list()
  }
  
  # Loop through species
  for (sp in spp_list) {
    
    sp_dir = paste0('Output/Maxent_models/',sp)
    
    # Get species binary prediction rasters for baseline climate
    clim_scen_bin_sp_bsl <- rast(file.path(sp_dir, paste0(sp,'_',clim_scenarios,'_',
                                                          '1deg_binary.tif')))
    names(clim_scen_bin_sp_bsl) = paste0("clim_scen_", clim_scenarios)
    
    # Get species binary prediction rasters for future climate
    clim_scen_bin_sp_fut <- rast(file.path(sp_dir, paste0(sp,'_',clim_scenarios,'_',
                                                          deg_fut,'deg_binary.tif')))
    names(clim_scen_bin_sp_fut) = paste0("clim_scen_", clim_scenarios)
    
    # Loop over all climate scenarios
    for (cs in seq_len(length(clim_scenarios))) {
      
      scen_key <- paste0("clim_scen_", clim_scenarios[cs])
      
      # Check if the species has prediction data for this scenario
      if (scen_key %in% names(clim_scen_bin_sp_bsl)) {
        
        # Get raster and name it with the species name
        rast_bsl <- clim_scen_bin_sp_bsl[[scen_key]]
        names(rast_bsl) <- sp
        bsl_preds[[scen_key]][[sp]] <- rast_bsl
        
        rast_fut <- clim_scen_bin_sp_fut[[scen_key]]
        names(rast_fut) <- sp
        fut_preds[[scen_key]][[sp]] <- rast_fut
      }
    }
  }
  
  
  #Create empty list for storing rasters
  rast_list = {}
  
  #Create dir for storing rasters
  # output_dir <- paste0("Output/Rasters_for_figures/",region)
  # if (!dir.exists(output_dir)) dir.create(output_dir)
  
  for (j in seq_len(length(clim_scenarios))) {
    
    scen_key <- paste0("clim_scen_", clim_scenarios[j])
    
    # Check if both baseline and future data exist for this scenario
    if (scen_key %in% names(bsl_preds) && scen_key %in% names(fut_preds)) {
      
      # Create raster stacks from the lists of species rasters
      bsl_stack <- rast(bsl_preds[[scen_key]])
      fut_stack <- rast(fut_preds[[scen_key]])
      
      # Apply change measure function across raster pairs
      rast_list[[scen_key]] <- app(
        c(bsl_stack, fut_stack),
        fun = two_rast_layer_app,
        measure = measure
      )
    }
  }
  
  # Combine into a single raster stack
  rast_stack <- rast(rast_list)
  names(rast_stack) <- names(rast_list)
  
  #Mask to Madagascar or African mainland (if needed)
  if(maskTF){
    rast_stack = terra::mask(rast_stack, rast_mask)
  }
  
  return(rast_stack)
}


#******************************************************************************
#### Combine Africa and Madagascar rasters ####
#******************************************************************************

get_afr_mdg <- function(measure, rast_afr = rast_afr, rast_mdg = rast_mdg, 
                        nbs_type, deg, native_alien){
  if (is.null(rast_mdg)) {
    rast_combined <- rast_afr
  } else {
    
    if (!compareGeom(rast_afr, rast_mdg, stopOnError = FALSE)) {
      rast_mdg <- project(rast_mdg, rast_afr, method = "near")
      rast_mdg <- resample(rast_mdg, rast_afr, method = "near")
    }
    
    names(rast_mdg) <- names(rast_afr)
    rast_combined <- cover(rast_afr, rast_mdg)
  }
  
  writeRaster(
    rast_combined,
    paste0(
      "Output/Rasters_for_figures/",measure,
      "_", nbs_type, "_", deg, "_", native_alien, ".tif"
    ),
    overwrite = TRUE
  )
}



