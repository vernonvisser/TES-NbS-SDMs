#***************************************************************************
#### Get predicted distributions for contemporary and future climates ####
#***************************************************************************

#pacman allows easy load/install of packages 
if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, terra)


#Get list of species modelled
spp_mods = list.files('Output/Maxent_models/')

#Keep only species successfully run
for(sp in spp_mods){ 
  #Get list of files in species directory
  check_files = list.files(paste0('Output/Maxent_models/',sp))
  if(!'SDM_results.csv' %in% check_files){ #Check if predicted distribution available
    spp_mods = spp_mods[spp_mods!=sp]
  }
}

#Modified median function to get binary values
median_bin = function(r){
  r_m = median(r, na.rm = T)
  r_m[r_m==0.5] = 1
  return(r_m)
}

#Function for getting the SD of pixels predicting the species to be present
bin_sd_fun = function(pixel_values) {
  bin_sd = sqrt( c(
    c(sum(pixel_values) / length(pixel_values)) * 
      c(1 - c(sum(pixel_values) / length(pixel_values)))
    )
  )
  return(bin_sd)
}

#Function for getting median binary predicted distribution
rast_binary_fn = function(sp, deg, buff_or_full){
  if(deg==1){
    deg_string = '_'
  } else {
    deg_string = paste0('_',deg,'deg_')
  }
  #Get names of all rasters
  rast_preds_vec =  map(c(paste0('.r1i1p1_rcp45',deg_string,buff_or_full,'Extent.tif'),
                          paste0('.r1i1p1_rcp85',deg_string,buff_or_full,'Extent.tif')), 
                        str_subset, 
                        string = list.files(paste0('Output/Maxent_models/',spp_mods[sp]))) %>% 
    reduce(c) %>%
    sort()
  
  #Get climate scenario names from rasters
  rasts_clim_scenarios = 
    strsplit(rast_preds_vec, split = paste0(spp_mods[sp],'_')) %>%
    lapply('[', 2) %>% 
    unlist() %>%
    strsplit(split = ifelse(deg==1,
                            paste0('_',buff_or_full,'Extent.tif'), 
                            paste0('_',deg,'deg_',buff_or_full,'Extent.tif'))
    )%>% 
    lapply('[', 1) %>% 
    unlist()
  
  #Get summary of results
  results = read.csv(paste0('Output/Maxent_models/',spp_mods[sp],'/SDM_results.csv')) %>% 
    arrange(clim_scen_name)
  
  thresholds = results$thresh_max_sens_spec[results$clim_scen_name %in% rasts_clim_scenarios]
  
  # rast_preds_stack = rast(paste0('Output/Maxent_models/',spp_mods[sp],'/',rast_preds_vec))
  
  rast_preds_bin = map2(rast_preds_vec, thresholds, function(x,y){
    classify(rast(paste0('Output/Maxent_models/',spp_mods[sp],'/',x)),
             rcl = matrix(
               c(0, y, 0,
                 y, 1, 1),
               ncol = 3, byrow = T
             )
    )
  })
  rast_preds_bin = rast(rast_preds_bin)
  
  #Get the median from the binary raster stack
  rast_bin = app(rast_preds_bin, fun = median_bin)
  writeRaster(rast_bin, 
              paste0('Output/Maxent_models/',spp_mods[sp],'/rast_bin_',deg,'deg_',buff_or_full,'.tif'),
              overwrite = T)
  
  #For each pixel, calculate the SD of a species being predicted to be present
  rast_bin_sd = app(rast_preds_bin, fun = function(pixel_values) {
    bin_sd_fun(pixel_values)
  })
  writeRaster(rast_bin_sd, 
              paste0('Output/Maxent_models/',spp_mods[sp],'/rast_bin_sd_',deg,'deg_',buff_or_full,'.tif'),
              overwrite = T)
  
  return(list(rast_bin, rast_bin_sd))
  
}



for(sp in 11:length(spp_mods)){
  check_files = list.files(paste0('Output/Maxent_models/',spp_mods[sp]))
  if('SDM_results.csv' %in% check_files){
    
    sp_results = read.csv(paste0('Output/Maxent_models/',spp_mods[sp],'/SDM_results.csv'))
    
    
    #https://onlinelibrary-wiley-com.ezproxy.uct.ac.za/doi/10.1111/gcb.16670
    #In this study, those models with AUC greater than 0.7 were considered to have a satisfactory performance (Elith et al., 2011; Phillips et al., 2006).
    #https://doi-org.ezproxy.uct.ac.za/10.1111/gcb.16615
    # a value larger than .7 generally suggests good predictive performance (Settele et al., 2008; Thuiller et al., 2009).
    
    if(all(sp_results$auc>0.7)){
      
      #Get binary prediction for 1, 1.5, 2, 3 and 4 degs
      #Get binary predicted distribution for 1 deg
      # rast_binary_fn(sp, deg=1, buff_or_full='full')
      rast_bin = rast_binary_fn(sp, deg=1, buff_or_full='buff')
      # plot(rast_bin[[1]])
      #Get binary predicted distribution for 1.5 deg
      # rast_binary_fn(sp, deg='1.5', buff_or_full='full')
      rast_bin = rast_binary_fn(sp, deg='1.5', buff_or_full='buff')
      # plot(rast_bin[[1]])
      #Get binary predicted distribution for 2 deg
      # rast_binary_fn(sp, deg='2.0', buff_or_full='full')
      rast_bin = rast_binary_fn(sp, deg='2.0', buff_or_full='buff')
      # plot(rast_bin[[1]])
      #Get binary predicted distribution for 3 deg
      # rast_binary_fn(sp, deg='3.0', buff_or_full='full')
      rast_bin = rast_binary_fn(sp, deg='3.0', buff_or_full='buff')
      # plot(rast_bin[[1]])
      #Get binary predicted distribution for 4 deg
      # rast_binary_fn(sp, deg='4.0', buff_or_full='full')
      rast_bin = rast_binary_fn(sp, deg='4.0', buff_or_full='buff')
      # plot(rast_bin[[1]])
      
      degs = c(1,'1.5','2.0','3.0','4.0')
      file.remove(paste0("Output/Maxent_models/",sp,"/rast_mean_",degs,"deg_buff.tif"))
      file.remove(paste0("Output/Maxent_models/",sp,"/rast_mean_",degs,"deg_full.tif"))
      file.remove(paste0("Output/Maxent_models/",sp,"/rast_bin_",degs,"deg_full.tif"))
      file.remove(paste0("Output/Maxent_models/",sp,"/rast_prop_present_",degs,"deg_buff.tif"))
    }
    
  } #End if('SDM_results.csv' %in% check_files)
  
  print(sp)
  
} #End for(sp in 1:length(spp_mods))

