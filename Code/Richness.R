#*******************************************************************************
#### Calculate species richness for different NbS types and each temp level ####
#*******************************************************************************

#pacman allows easy load/install of packages 
if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, terra, rworldmap, sf)

#Get list of species modelled
spp_mods = list.files('Output/Maxent_models/')

#Check that modal binary predictions are available
for(sp in spp_mods){ 
  #Get list of files in species directory
  check_files = list.files(paste0('Output/Maxent_models/',sp))
  if(!paste0('rast_bin_1deg_buff.tif') %in% check_files){ #Check if predicted distribution available
    spp_mods = spp_mods[spp_mods!=sp]
  }
}


#Get NbS scenarios list
nbs_scenarios = read.csv('Output/Species_list/Species_list_scenarios.csv') %>%
  mutate(file_name = str_replace(name, pattern = ' ', replacement = '_')) 
nbs_scenarios = nbs_scenarios[nbs_scenarios$file_name %in% spp_mods,]


#Get map of Africa and Madagascar
data(countriesLow)
shp_afr = countriesLow[countriesLow$continent=='Africa' & 
                         !is.na(countriesLow$continent),]
shp_afr = st_as_sf(shp_afr[shp_afr$GEO3!='Western Indian Ocean',])
shp_mdg = st_as_sf(countriesLow[countriesLow$ISO_A3=='MDG' & 
                                  !is.na(countriesLow$ISO_A3),])


list_of_spp = spp_agrofor_native_afr
deg = 1
buff_or_full = 'buff'
mask_yes = T
rast_mask = shp_afr
rast_name_path

#Function for getting species richness from modal binary predicted distributions
get_spp_rich = function(list_of_spp, deg, buff_or_full, mask_yes, rast_mask,
                         rast_name_path){
  #Create empty list
  list_rasts = list()
  #Loop through species and get relevant rasters for predicted distribution
  for(sp_name in list_of_spp){ 
    #Get list of files in species directory
    check_files = list.files(paste0('Output/Maxent_models/',sp_name))
    if(paste0('rast_bin_',deg,'deg_',buff_or_full,'.tif') %in% check_files){ #Check if predicted distribution available
      #Add predicted distribution to list
      list_rasts = c(list_rasts, 
                     rast(paste0('Output/Maxent_models/',
                                 sp_name,
                                 paste0('/rast_bin_',deg,'deg_',buff_or_full,'.tif'))))
    }
  }
  rast_sum = rast(list_rasts)
  #Get sum of predicted distributions
  rast_sum = app(rast_sum, fun = sum, na.rm = T)
  #Mask to Madagascar or African mainland (if needed)
  if(mask_yes){
    rast_sum = terra::mask(rast_sum, rast_mask)
  }
  
  
  # mess_stack = rast(paste0('Output/Maxent_models/',sp_name,'/',
  #                          list.files(paste0('Output/Maxent_models/',sp_name))[
  #                            grep('MESS_', 
  #                                 list.files(paste0('Output/Maxent_models/',sp_name,'/')))]
  # ))
  # #Function to reclassify a single MESS raster so that values <0 are NA
  # reclassify_raster <- function(x) {
  #   # Replace values <0 with NA, and others with 1
  #   x[x < 0] <- NA
  #   x[x >= 0] <- 1
  #   return(x)
  # }
  # #Reclassify MESS maps
  # mess_stack = app(mess_stack, fun = reclassify_raster)
  # mess_sum = app(mess_stack, fun = sum, na.rm = T)
  # #Mask binary prediction by mess_sum
  # rast_sum = terra::mask(rast_sum, mess_sum)
  
  
  #Write raster
  writeRaster(rast_sum, filename = rast_name_path, overwrite = T)
  
  return(rast_sum)
}






#### Agroforestry species ####
#### Agroforestry species ####
#Native Africa
spp_agrofor_native_afr = 
  nbs_scenarios %>%
  filter(NbS_agroforestry==1 & native_afr) %>%
  pull(file_name)

#Native Madagascar
spp_agrofor_native_mdg = 
  nbs_scenarios %>%
  filter(NbS_agroforestry==1 & native_mdg) %>%
  pull(file_name)

#Alien Africa
spp_agrofor_alien_afr = 
  nbs_scenarios %>%
  filter(NbS_agroforestry==1 & !native_afr) %>%
  pull(file_name)

#Alien Madagascar
spp_agrofor_alien_mdg = 
  nbs_scenarios %>%
  filter(NbS_agroforestry==1 & !native_mdg) %>%
  pull(file_name)

#Get species richness maps
for(region in c('afr','mdg')){
  for(native_alien in c('native','alien')){
    for(deg in c('1','1.5','2.0','3.0','4.0')){
      eval(parse(text = paste0(
        "pred_agrofor_",native_alien,"_",region,"_",deg,"deg = 
        get_spp_rich(list_of_spp = spp_agrofor_",native_alien,"_",region,",
                               deg = '",deg,"', 
                               buff_or_full = 'buff',
                               mask_yes = T, 
                               rast_mask = shp_",region,",
                               rast_name_path = 
        'Output/Rasters_for_figures/richness_agrofor_",native_alien,"_",region,"_",
        deg,"deg.tif')"
      )))
    }
  }
}



# #### Agroforestry species - fuels ####
# names(nbs_scenarios)
# spp_tdwg_fuels = 
#   nbs_scenarios %>%
#   filter(tdwg_fuels==1) %>%
#   mutate(file_name = str_replace(name, pattern = ' ', replacement = '_')) %>%
#   pull(file_name)
# spp_tdwg_fuels = spp_tdwg_fuels[spp_tdwg_fuels %in% spp_mods]
# 
# 
# pred_tdwg_fuels_1 = get_spp_rich(list_of_spp = spp_tdwg_fuels, 
#                                deg = 1, 
#                                buff_or_full = 'buff')
# pred_tdwg_fuels_1.5 = get_spp_rich(list_of_spp = spp_tdwg_fuels, 
#                                  deg = '1.5', 
#                                  buff_or_full = 'buff')
# pred_tdwg_fuels_2.0 = get_spp_rich(list_of_spp = spp_tdwg_fuels, 
#                                  deg = '2.0', 
#                                  buff_or_full = 'buff')
# pred_tdwg_fuels_3.0 = get_spp_rich(list_of_spp = spp_tdwg_fuels, 
#                                  deg = '3.0', 
#                                  buff_or_full = 'buff')
# pred_tdwg_fuels_4.0 = get_spp_rich(list_of_spp = spp_tdwg_fuels, 
#                                  deg = '4.0', 
#                                  buff_or_full = 'buff')
# plot(pred_tdwg_fuels_4.0-pred_tdwg_fuels_1)
# 
# 
# #### Agroforestry species - poisons ####
# names(nbs_scenarios)
# spp_tdwg_poisons = 
#   nbs_scenarios %>%
#   filter(tdwg_poisons==1) %>%
#   mutate(file_name = str_replace(name, pattern = ' ', replacement = '_')) %>%
#   pull(file_name)
# spp_tdwg_poisons = spp_tdwg_poisons[spp_tdwg_poisons %in% spp_mods]
# 
# 
# pred_tdwg_poisons_1 = get_spp_rich(list_of_spp = spp_tdwg_poisons, 
#                                   deg = 1, 
#                                   buff_or_full = 'buff')
# pred_tdwg_poisons_1.5 = get_spp_rich(list_of_spp = spp_tdwg_poisons, 
#                                     deg = '1.5', 
#                                     buff_or_full = 'buff')
# pred_tdwg_poisons_2.0 = get_spp_rich(list_of_spp = spp_tdwg_poisons, 
#                                     deg = '2.0', 
#                                     buff_or_full = 'buff')
# pred_tdwg_poisons_3.0 = get_spp_rich(list_of_spp = spp_tdwg_poisons, 
#                                     deg = '3.0', 
#                                     buff_or_full = 'buff')
# pred_tdwg_poisons_4.0 = get_spp_rich(list_of_spp = spp_tdwg_poisons, 
#                                     deg = '4.0', 
#                                     buff_or_full = 'buff')
# plot(pred_tdwg_poisons_4.0-pred_tdwg_poisons_1)


#********************************************************************************
#### Afforestation species ####
#Native Africa
spp_afforest_native_afr = 
  nbs_scenarios %>%
  filter(NbS_afforestation==1 & native_afr) %>%
  pull(file_name)

#Native Madagascar
spp_afforest_native_mdg = 
  nbs_scenarios %>%
  filter(NbS_afforestation==1 & native_mdg) %>%
  pull(file_name)

#Alien Africa
spp_afforest_alien_afr = 
  nbs_scenarios %>%
  filter(NbS_afforestation==1 & !native_afr) %>%
  pull(file_name)

#Alien Madagascar
spp_afforest_alien_mdg = 
  nbs_scenarios %>%
  filter(NbS_afforestation==1 & !native_mdg) %>%
  pull(file_name)

#Get species richness maps
for(region in c('afr','mdg')){
  for(native_alien in c('native','alien')){
    for(deg in c('1','1.5','2.0','3.0','4.0')){
      eval(parse(text = paste0(
        "pred_afforest_",native_alien,"_",region,"_",deg,"deg = 
        get_spp_rich(list_of_spp = spp_afforest_",native_alien,"_",region,",
                               deg = '",deg,"', 
                               buff_or_full = 'buff',
                               mask_yes = T, 
                               rast_mask = shp_",region,",
                               rast_name_path = 
        'Output/Rasters_for_figures/richness_afforest_",native_alien,"_",region,"_",
        deg,"deg.tif')"
      )))
    }
  }
}

#*****************************************************************************************
#### Restoration species ####
#Native Africa
spp_restor_native_afr = 
  nbs_scenarios %>%
  filter(native_afr) %>%
  pull(file_name)

#Native Madagascar
spp_restor_native_mdg = 
  nbs_scenarios %>%
  filter(native_mdg) %>%
  pull(file_name)


#Get species richness maps
for(region in c('afr','mdg')){
  for(native_alien in c('native')){
    for(deg in c('1','1.5','2.0','3.0','4.0')){
      eval(parse(text = paste0(
        "pred_restor_",native_alien,"_",region,"_",deg,"deg = 
        get_spp_rich(list_of_spp = spp_restor_",native_alien,"_",region,",
                               deg = '",deg,"', 
                               buff_or_full = 'buff',
                               mask_yes = T, 
                               rast_mask = shp_",region,",
                               rast_name_path = 
        'Output/Rasters_for_figures/richness_restor_",native_alien,"_",region,"_",
        deg,"deg.tif')"
      )))
    }
  }
}


#*****************************************************************************************

#Function to combine African mainland and Madagascar predictions
rast_combine = function(nbs_type,native_alien,deg){
  eval(parse(text = paste0(
    "rst = rast(c(
    'Output/Rasters_for_figures/richness_",nbs_type,"_",native_alien,"_mdg_",deg,"deg.tif',
    'Output/Rasters_for_figures/richness_",nbs_type,"_",native_alien,"_afr_",deg,"deg.tif')) %>% 
    sum(na.rm = T) %>% 
    writeRaster('Output/Rasters_for_figures/richness_",nbs_type,"_",native_alien,"_",
    deg,"deg.tif', 
                overwrite = T)"
  )))
  return(rst)
}

#Combine African mainland and Madagascar predictions
for(nbs_type in c('agrofor','afforest','restor')){
  for(native_alien in c('native','alien')){
    for(deg in c('1','1.5','2.0','3.0','4.0')){
      if(!(nbs_type=='restor' & native_alien=='alien')){
        eval(parse(text = paste0(
          "richness_",nbs_type,"_",native_alien,"_",deg,"deg = 
        rast_combine(nbs_type ='",nbs_type,"',native_alien ='",native_alien,"',
        deg ='",deg,"')"
        )))
      }
    }
  }
}

plot(richness_restor_native_4.0deg - richness_restor_native_1deg)
