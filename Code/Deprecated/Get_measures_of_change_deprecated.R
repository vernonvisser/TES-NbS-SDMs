#******************************************************************************
#### FUNCTIONS ####
#******************************************************************************
#### Function for getting stack of modal binary predicted distributions ####
get_bin_stack_clim_scens = function(sp, deg_fut, buff_or_full, maskTF, rast_mask){
  # if(deg_fut==1){
  #   deg_string = '_'
  # } else {
  #   deg_string = paste0('_',deg_fut,'deg_')
  # }
  
  #Get names of all rasters for baseline (1 deg) climate
  rast_preds_vec_bsl =  map(paste0('_1deg_',buff_or_full,'Extent.tif'),
                            str_subset,
                            string = list.files(paste0('Output/Maxent_models/',sp))) %>%
    reduce(c) %>%
    sort()
  
  #Get names of all rasters for future (+ deg) climate
  rast_preds_vec_fut =  map(paste0('_',deg_fut,'deg_fullExtent.tif'),
                            str_subset,
                            string = list.files(paste0('Output/Maxent_models/',sp))) %>%
    reduce(c) %>%
    sort()
  
  #Get climate scenario names from rasters
  clim_scenarios_bsl =
    strsplit(rast_preds_vec_bsl, split = paste0(sp,'_')) %>%
    lapply('[', 2) %>%
    unlist() %>%
    strsplit(split = paste0('_1deg_',buff_or_full,'Extent.tif')) %>%
    lapply('[', 1) %>%
    unlist() %>% 
    as.numeric() %>% 
    sort()
  
  clim_scenarios_fut =
    strsplit(rast_preds_vec_fut, split = paste0(sp,'_')) %>%
    lapply('[', 2) %>%
    unlist() %>%
    strsplit(split = paste0('_',deg_fut,'deg_fullExtent.tif')) %>%
    lapply('[', 1) %>%
    unlist() %>% 
    as.numeric() %>% 
    sort()
  
  #Get summary of results
  # results = read.csv(paste0('Output/Maxent_models/',sp,'/SDM_results.csv')) %>% 
  #   arrange(clim_scen_num)
  ### THERE WAS AN ERROR IN THE SDM CODE FOR THE RESULTS SUMMARY:
  # results_best_regparam = results_dat %>% 
  #   dplyr::filter(reg_param %in% reg_params[reg_param_best])
  #THIS DID NOT GROUP BY clim_scen_num or bsl_stack
  
  results_folds = read.csv(paste0('Output/Maxent_models/',sp,'/SDM_folds_results.csv'))
  results = results_folds %>%
    group_by(reg_param, clim_scen_num) %>%
    dplyr::summarise(
      auc_mean = mean(auc, na.rm = TRUE),
      thresh_max_sens_spec = mean(thresh_max_sens_spec, na.rm = TRUE)) %>%
    group_by(clim_scen_num) %>%
    filter(auc_mean == max(auc_mean)) %>%
    arrange(clim_scen_num) %>% 
    ungroup()
  
  #Get AUC threshold values for converting to presence/absence
  thresholds = results$thresh_max_sens_spec[results$clim_scen_num %in% clim_scenarios_fut]
  
  #Get names of rasters for each climate scenario for baseline and future climate
  rast_preds_bsl = paste0('Output/Maxent_models/',sp,'/',
                          sp,'_',clim_scenarios_fut,
                          '_1deg_buffExtent.tif')
  
  rast_preds_fut = paste0('Output/Maxent_models/',sp,'/',
                          sp,'_',clim_scenarios_fut,'_',deg_fut,
                          'deg_fullExtent.tif')
  
  
  #Get MESS maps
  MESS_stack = rast(paste0('Output/Maxent_models/',sp,'/',
                           'MESS_',1:43,'.tif'))
  #Function to reclassify a single MESS raster so that values <0 are NA
  reclassify_raster <- function(x) {
    # Replace values <0 with NA, and others with 1
    x[x < 0] <- NA
    x[x >= 0] <- 1
    return(x)
  }
  #Reclassify MESS maps
  MESS_stack = app(MESS_stack, fun = reclassify_raster)
  
  
  #Get binary rasters for each climate scenario for baseline and future climate
  rast_preds_bsl_bin = map2(rast_preds_bsl, thresholds, function(x,y){
    classify(rast(x),
             rcl = matrix(
               c(0, y, 0,
                 y, 1, 1),
               ncol = 3, byrow = T
             )
    )
  })
  rast_preds_bsl_bin = rast(rast_preds_bsl_bin)
  names(rast_preds_bsl_bin) = paste0('clim_scen_',clim_scenarios_fut)
  #Mask to Madagascar or African mainland (if needed)
  if(maskTF){
    rast_preds_bsl_bin = terra::mask(rast_preds_bsl_bin, rast_mask)
  }
  #Mask binary prediction by MESS
  rast_preds_bsl_bin_list = list()
  for (i in seq_len(nlyr(rast_preds_bsl_bin))) {
    masked_layer = terra::mask(rast_preds_bsl_bin[[i]], MESS_stack[[i]])
    rast_preds_bsl_bin_list[[i]] = masked_layer
  }
  rast_preds_bsl_bin = rast(rast_preds_bsl_bin_list)
  
  
  rast_preds_fut_bin = map2(rast_preds_fut, thresholds, function(x,y){
    classify(rast(x),
             rcl = matrix(
               c(0, y, 0,
                 y, 1, 1),
               ncol = 3, byrow = T
             )
    )
  })
  rast_preds_fut_bin = rast(rast_preds_fut_bin)
  names(rast_preds_fut_bin) = paste0('clim_scen_',clim_scenarios_fut)
  #Mask to Madagascar or African mainland (if needed)
  if(maskTF){
    rast_preds_fut_bin = terra::mask(rast_preds_fut_bin, rast_mask)
  }
  #Mask binary prediction by MESS
  rast_preds_fut_bin_list = list()
  for (i in seq_len(nlyr(rast_preds_fut_bin))) {
    masked_layer = terra::mask(rast_preds_fut_bin[[i]], MESS_stack[[i]])
    rast_preds_fut_bin_list[[i]] = masked_layer
  }
  rast_preds_fut_bin = rast(rast_preds_fut_bin_list)
  
  
  #Put baseline and future binary rasters into a list
  rast_list = list(rast_preds_bsl_bin, rast_preds_fut_bin)
  return(rast_list)
}


#### Function to calculate the Jaccard index across two raster stacks ####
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


#### Function to calculate species lost between two raster stacks ####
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


#### Function to calculate species gained between two raster stacks ####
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


#### Function to calculate species persisting across two raster stacks ####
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


#### Function to calculate proportion of species persisting across two raster stacks ####
get_persist_prop = function(x, y) {
  valid_indices = !is.na(x) & !is.na(y)
  if (sum(valid_indices) == 0) {
    return(NA) # Return NA if no valid pairs are found
  }
  x = x[valid_indices]
  y = y[valid_indices]
  persist <- sum(x == 1 & y == 1)
  
  x = x[!is.na(x)]
  persist_prop = persist / sum(x)
  return(persist_prop)
}


#Function for getting species richness from median predicted distributions
get_spp_rich = function(nbs_type, deg, native_alien, region, 
                        buff_or_full, mask_yes, rast_mask,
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
    rast_preds_vec =  map(paste0(deg,'deg_fullExtent.tif'),
                          str_subset,
                          string = list.files(paste0('Output/Maxent_models/',sp))) %>%
      reduce(c) %>%
      sort()
    
    #Get climate scenario names from rasters
    clim_scenarios =
      strsplit(rast_preds_vec, split = paste0(sp,'_')) %>%
      lapply('[', 2) %>%
      unlist() %>%
      strsplit(split = paste0('_',deg,'deg_fullExtent.tif')) %>%
      lapply('[', 1) %>%
      unlist() %>% 
      as.numeric() %>% 
      sort()
    
    #Get rasters for each climate scenario
    rast_preds = rast(paste0('Output/Maxent_models/',sp,'/',
                             sp,'_',clim_scenarios,'_',deg,
                             'deg_fullExtent.tif'))
    
    #Get one raster from 1 deg climate scenarios of buffer extent to mask full extent rasters
    rast_buff = rast(paste0('Output/Maxent_models/',sp,'/',
                            sp,'_',clim_scenarios[1],'_1deg_fullExtent.tif'))
    
    #Mask rasters to buffer extent
    rast_preds_buff = terra::mask(rast_preds, rast_buff)
    
    #Get MESS maps
    MESS_stack = rast(paste0('Output/Maxent_models/',sp,'/',
                             'MESS_',1:43,'.tif'))
    #Function to reclassify a single MESS raster so that values <0 are NA
    reclassify_raster <- function(x) {
      # Replace values <0 with NA, and others with 1
      x[x < 0] <- NA
      x[x >= 0] <- 1
      return(x)
    }
    #Reclassify MESS maps
    MESS_stack = app(MESS_stack, fun = reclassify_raster)
    
    #Mask prediction by MESS
    rast_preds_list = list()
    for (i in seq_len(nlyr(rast_preds_buff))) {
      masked_layer = terra::mask(rast_preds_buff[[i]], MESS_stack[[i]])
      rast_preds_list[[i]] = masked_layer
    }
    rast_preds = rast(rast_preds_list)
    
    #Get the median from the raster stack
    rast_median = app(rast_preds, fun = median, na.rm = T)
    
    #Mask to Madagascar or African mainland (if needed)
    if(mask_yes){
      rast_median = terra::mask(rast_median, rast_mask)
    }
    
    #Add species median raster to spp_rich_list
    spp_rich_list = append(
      spp_rich_list,
      rast_median
    )
    
  } #End Loop through species
  
  #Get sum of species richness
  spp_rich = app(spp_rich_list, fun = sum, na.rm = T)
  
  #Write raster
  writeRaster(spp_rich, filename = rast_name_path, overwrite = T)
  
  return(spp_rich)
}


#### Function to calculate change in richness across two raster stacks ####
get_rich_chg = function(x, y) {
  valid_indices = !is.na(x) & !is.na(y)
  if (sum(valid_indices) == 0) {
    return(NA) # Return NA if no valid pairs are found
  }
  x = x[valid_indices]
  y = y[valid_indices]
  rich_x <- sum(x)
  rich_y <- sum(y)
  rich_chg <- rich_y - rich_x
  return(rich_chg)
}


#### Function to split a raster stack in two (e.g., contemporary and +2deg fut rasters)
#### and implement a get_... function ####
two_rast_layer_app = function(layers, measure) {
  # Split the input list of layers into two equal parts
  stack1_layers = layers[1:(length(layers)/2)]
  stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
  # Dynamically construct and call a function: get_<measure>(stack1_layers, stack2_layers)
  # eval(parse(text = paste0(
  #   "get_",measure,"(stack1_layers, stack2_layers)"
  # )))
  func <- get(paste0("get_", measure))
  func(stack1_layers, stack2_layers)
}

#### Function for calculating change measures ####
get_change_measures = function(nbs_type, 
                               measure = c('jaccard','loss','gain','persist','persist_prop','rich_chg'),
                               native_alien, region, deg_fut, buff_or_full, 
                               maskTF, rast_mask){
  #Get species list name
  eval(parse(text = paste0(
    "spp_list = spp_",nbs_type,"_",native_alien,"_",region
  )))
  
  #Get names of all climate scenarios
  clim_scen_names = read.csv('Output/Predictors/scenario_names.csv')
  clim_scen_names$mod_num = 1:nrow(clim_scen_names) #Add number corresponding to env_... raster numbers
  # clim_scen_names <- clim_scen_names %>%
  #   mutate(scenario = str_replace_all(scenario, "-", "_"))
  # 
  # 
  # clim_scen_names <- clim_scen_names %>%
  #   mutate(scenario = str_replace_all(scenario, "-", "_")) %>%
  #   transmute(
  #     scenario_rcp45 = paste0(scenario, "_rcp45"),
  #     scenario_rcp85 = paste0(scenario, "_rcp85")
  #   ) %>%
  #   pivot_longer(cols = everything(), values_to = "scenario") %>%
  #   select(scenario)
  
  
  #Create empty lists to store binary predictions for each climate scenario
  for(cs in 1:nrow(clim_scen_names)){
    #Create empty baseline climate list
    eval(parse(text = paste0(
      'bsl_',cs,' = {}'
    )))
    #Create empty future climate list
    eval(parse(text = paste0(
      'fut_',cs,' = {}'
    )))
  }
  
  #Loop through species
  for(sp in spp_list){
    #Get binary baseline and future species predictions
    clim_scen_bin_sp_list = get_bin_stack_clim_scens(sp, deg_fut, buff_or_full, 
                                                     maskTF, rast_mask)
    clim_scen_bin_sp_bsl = clim_scen_bin_sp_list[[1]]
    clim_scen_bin_sp_fut = clim_scen_bin_sp_list[[2]]
    # names(clim_scen_bin_sp_bsl)
    
    #Append binary baseline and future predictions to relevant climate scenario list
    for(cs in 1:nrow(clim_scen_names)){
      eval(parse(text = paste0(
        "if(paste0('clim_scen_',",cs,") %in% names(clim_scen_bin_sp_bsl)){
        rast_rename_bsl = clim_scen_bin_sp_bsl[[paste0('clim_scen_',",cs,")]];
        names(rast_rename_bsl) = sp;
        bsl_",cs," = append(
          bsl_",cs,",
          rast_rename_bsl
        );
        
        rast_rename_fut = clim_scen_bin_sp_fut[[paste0('clim_scen_',",cs,")]];
        names(rast_rename_fut) = sp;
        fut_",cs," = append(
          fut_",cs,",
          rast_rename_fut
        )
        
      }"
      )))
    }
  }
  
  #Check which climate scenario stacks have data
  clim_scen_names$n_bsl = 0
  clim_scen_names$n_fut = 0
  for(cs in 1:nrow(clim_scen_names)){
    eval(parse(text = paste0(
      "if(!is.null(bsl_",cs,")){
    clim_scen_names$n_bsl[cs] = nlyr(bsl_",cs,")
    }"
    )))
    eval(parse(text = paste0(
      "if(!is.null(fut_",cs,")){
    clim_scen_names$n_fut[cs] = nlyr(fut_",cs,")
    }"
    )))
  }
  
  #Select only climate scenarios for which there are data
  clim_scen_avail = clim_scen_names %>% 
    filter(n_bsl == n_fut & n_bsl>0)
  
  #Create empty lists for storing rasters
  jaccard_list = {}
  loss_list = {}
  gain_list = {}
  persist_list = {}
  persist_prop_list = {}
  rich_chg_list = {}
  
  if('jaccard' %in% measure){
    #Create Jaccard index of similarity rasters for each climate scenario that has data
    for(j in 1:nrow(clim_scen_avail)){
      eval(parse(text = paste0(
        "jaccard_list[[j]] = 
      app(c(bsl_",clim_scen_avail$mod_num[j],", 
            fut_",clim_scen_avail$mod_num[j],"), 
          fun = two_rast_layer_app, measure = 'jaccard'
      )"
      )))
    }
    jaccard_stack = rast(jaccard_list)
    names(jaccard_stack) = paste0('clim_scen_',clim_scen_avail$mod_num)
    
    #Write raster
    writeRaster(jaccard_stack, filename = paste0("Output/Rasters_for_figures/regs/jaccard_stack_",
                                                 nbs_type,"_1_to_",deg_fut,"deg_",
                                                 native_alien,"_",region,".tif"),
                overwrite = T)
  }
  
  if('loss' %in% measure){
    #Create loss rasters for each climate scenario that has data
    for(j in 1:nrow(clim_scen_avail)){
      eval(parse(text = paste0(
        "loss_list[[j]] =
      app(c(bsl_",clim_scen_avail$mod_num[j],",
            fut_",clim_scen_avail$mod_num[j],"),
          fun = two_rast_layer_app, measure = 'loss'
      )"
      )))
    }
    loss_stack = rast(loss_list)
    names(loss_stack) = paste0('clim_scen_',clim_scen_avail$mod_num)
    
    #Write raster
    writeRaster(loss_stack, filename = paste0("Output/Rasters_for_figures/regs/loss_stack_",
                                              nbs_type,"_1_to_",deg_fut,"deg_",
                                              native_alien,"_",region,".tif"),
                overwrite = T)
  }
  
  
  if('gain' %in% measure){
    #Create gain rasters for each climate scenario that has data
    for(j in 1:nrow(clim_scen_avail)){
      eval(parse(text = paste0(
        "gain_list[[j]] =
      app(c(bsl_",clim_scen_avail$mod_num[j],",
            fut_",clim_scen_avail$mod_num[j],"),
          fun = two_rast_layer_app, measure = 'gain'
      )"
      )))
    }
    gain_stack = rast(gain_list)
    names(gain_stack) = paste0('clim_scen_',clim_scen_avail$mod_num)
    
    #Write raster
    writeRaster(gain_stack, filename = paste0("Output/Rasters_for_figures/regs/gain_stack_",
                                              nbs_type,"_1_to_",deg_fut,"deg_",
                                              native_alien,"_",region,".tif"),
                overwrite = T)
  }
  
  
  if('persist' %in% measure){
    #Create persistance rasters for each climate scenario that has data
    for(j in 1:nrow(clim_scen_avail)){
      eval(parse(text = paste0(
        "persist_list[[j]] =
      app(c(bsl_",clim_scen_avail$mod_num[j],",
            fut_",clim_scen_avail$mod_num[j],"),
          fun = two_rast_layer_app, measure = 'persist'
      )"
      )))
    }
    persist_stack = rast(persist_list)
    names(persist_stack) = paste0('clim_scen_',clim_scen_avail$mod_num)
    
    #Write raster
    writeRaster(persist_stack, filename = paste0("Output/Rasters_for_figures/regs/persist_stack_",
                                                 nbs_type,"_1_to_",deg_fut,"deg_",
                                                 native_alien,"_",region,".tif"),
                overwrite = T)
  }
  
  
  if('persist_prop' %in% measure){
    #Create persistence rasters for each climate scenario that has data
    for(j in 1:nrow(clim_scen_avail)){
      eval(parse(text = paste0(
        "persist_prop_list[[j]] =
      app(c(bsl_",clim_scen_avail$mod_num[j],",
            fut_",clim_scen_avail$nod_num[j],"),
          fun = two_rast_layer_app, measure = 'persist_prop'
      )"
      )))
    }
    persist_prop_stack = rast(persist_prop_list)
    names(persist_prop_stack) = paste0('clim_scen_',clim_scen_avail$mod_num)
    
    #Write raster
    writeRaster(persist_prop_stack, filename = paste0("Output/Rasters_for_figures/regs/persist_prop_",
                                                      nbs_type,"_1_to_",deg_fut,"deg_",
                                                      native_alien,"_",region,".tif"),
                overwrite = T)
  }
  
  
  if('rich_chg' %in% measure){
    #Create richness change rasters for each climate scenario that has data
    for(j in 1:nrow(clim_scen_avail)){
      eval(parse(text = paste0(
        "rich_chg_list[[j]] =
      app(c(bsl_",clim_scen_avail$mod_num[j],",
            fut_",clim_scen_avail$mod_num[j],"),
          fun = two_rast_layer_app, measure = 'rich_chg'
      )"
      )))
    }
    rich_chg_stack = rast(rich_chg_list)
    names(rich_chg_stack) = paste0('clim_scen_',clim_scen_avail$mod_num)
    
    #Write raster
    writeRaster(rich_chg_stack, filename = paste0("Output/Rasters_for_figures/regs/rich_chg_",
                                                  nbs_type,"_1_to_",deg_fut,"deg_",
                                                  native_alien,"_",region,".tif"),
                overwrite = T)
  }
  
}