#*****************************************************************************************
#### Get maps of Jaccard's index of similarity for contemporary vs future climates ####
#*****************************************************************************************

#pacman allows easy load/install of packages 
if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, terra, sf, rworldmap)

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


#Function for getting stack of modal binary predicted distributions
get_bin_stack = function(list_of_spp, deg, buff_or_full, mask = F, rast_mask){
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
  #Convert list of predicted distributions to a raster stack    
  rast_stack = rast(list_rasts)
  #Mask to Madagascar or African mainland (if needed)
  if(mask){
    rast_stack = terra::mask(rast_stack, rast_mask)
  }

  return(rast_stack)
}



#Functions to calculate the Jaccard index across two raster stacks
jaccard_index <- function(x, y) {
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

jaccard_index_rast <- function(layers) {
  stack1_layers = layers[1:(length(layers)/2)]
  stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
  jaccard_index(stack1_layers, stack2_layers)
}


#Function to calculate species lost between two raster stacks
get_loss <- function(x, y) {
  valid_indices <- !is.na(x) & !is.na(y)
  if (sum(valid_indices) == 0) {
    return(NA) # Return NA if no valid pairs are found
  }
  x <- x[valid_indices]
  y <- y[valid_indices]
  loss <- sum(x == 1 & y == 0)
  return(loss)
}

#Function to calculate species gained between two raster stacks
get_gain <- function(x, y) {
  valid_indices <- !is.na(x) & !is.na(y)
  if (sum(valid_indices) == 0) {
    return(NA) # Return NA if no valid pairs are found
  }
  x <- x[valid_indices]
  y <- y[valid_indices]
  gain <- sum(x == 0 & y == 1)
  return(gain)
}

#Function to calculate species persisting across two raster stacks
get_persist <- function(x, y) {
  valid_indices <- !is.na(x) & !is.na(y)
  if (sum(valid_indices) == 0) {
    return(NA) # Return NA if no valid pairs are found
  }
  x <- x[valid_indices]
  y <- y[valid_indices]
  persist <- sum(x == 1 & y == 1)
  return(persist)
}

#********************************************************************************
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

#Get Jaccard predictions for different temperature scenarios and native/alien
stack_agrofor_1deg_native_afr = get_bin_stack(list_of_spp = spp_agrofor_native_afr, 
                                   deg = 1, 
                                   buff_or_full = 'buff',
                                   mask = T, 
                                   rast_mask = shp_afr)
stack_agrofor_1.5deg_native_afr = get_bin_stack(list_of_spp = spp_agrofor_native_afr, 
                                   deg = '1.5', 
                                   buff_or_full = 'buff',
                                   mask = T, 
                                   rast_mask = shp_afr)
stack_agrofor_2.0deg_native_afr = get_bin_stack(list_of_spp = spp_agrofor_native_afr, 
                                     deg = '2.0', 
                                     buff_or_full = 'buff',
                                     mask = T, 
                                     rast_mask = shp_afr)
stack_agrofor_3.0deg_native_afr = get_bin_stack(list_of_spp = spp_agrofor_native_afr, 
                                     deg = '3.0', 
                                     buff_or_full = 'buff',
                                     mask = T, 
                                     rast_mask = shp_afr)
stack_agrofor_4.0deg_native_afr = get_bin_stack(list_of_spp = spp_agrofor_native_afr, 
                                   deg = '4.0', 
                                   buff_or_full = 'buff',
                                   mask = T, 
                                   rast_mask = shp_afr)

stack_agrofor_1deg_native_mdg = get_bin_stack(list_of_spp = spp_agrofor_native_mdg, 
                                              deg = 1, 
                                              buff_or_full = 'buff',
                                              mask = T, 
                                              rast_mask = shp_mdg)
stack_agrofor_1.5deg_native_mdg = get_bin_stack(list_of_spp = spp_agrofor_native_mdg, 
                                                deg = '1.5', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_mdg)
stack_agrofor_2.0deg_native_mdg = get_bin_stack(list_of_spp = spp_agrofor_native_mdg, 
                                                deg = '2.0', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_mdg)
stack_agrofor_3.0deg_native_mdg = get_bin_stack(list_of_spp = spp_agrofor_native_mdg, 
                                                deg = '3.0', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_mdg)
stack_agrofor_4.0deg_native_mdg = get_bin_stack(list_of_spp = spp_agrofor_native_mdg, 
                                                deg = '4.0', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_mdg)

stack_agrofor_1deg_alien_afr = get_bin_stack(list_of_spp = spp_agrofor_alien_afr, 
                                              deg = 1, 
                                              buff_or_full = 'buff',
                                              mask = T, 
                                              rast_mask = shp_afr)
stack_agrofor_1.5deg_alien_afr = get_bin_stack(list_of_spp = spp_agrofor_alien_afr, 
                                                deg = '1.5', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_afr)
stack_agrofor_2.0deg_alien_afr = get_bin_stack(list_of_spp = spp_agrofor_alien_afr, 
                                                deg = '2.0', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_afr)
stack_agrofor_3.0deg_alien_afr = get_bin_stack(list_of_spp = spp_agrofor_alien_afr, 
                                                deg = '3.0', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_afr)
stack_agrofor_4.0deg_alien_afr = get_bin_stack(list_of_spp = spp_agrofor_alien_afr, 
                                                deg = '4.0', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_afr)

stack_agrofor_1deg_alien_mdg = get_bin_stack(list_of_spp = spp_agrofor_alien_mdg, 
                                              deg = 1, 
                                              buff_or_full = 'buff',
                                              mask = T, 
                                              rast_mask = shp_mdg)
stack_agrofor_1.5deg_alien_mdg = get_bin_stack(list_of_spp = spp_agrofor_alien_mdg, 
                                                deg = '1.5', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_mdg)
stack_agrofor_2.0deg_alien_mdg = get_bin_stack(list_of_spp = spp_agrofor_alien_mdg, 
                                                deg = '2.0', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_mdg)
stack_agrofor_3.0deg_alien_mdg = get_bin_stack(list_of_spp = spp_agrofor_alien_mdg, 
                                                deg = '3.0', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_mdg)
stack_agrofor_4.0deg_alien_mdg = get_bin_stack(list_of_spp = spp_agrofor_alien_mdg, 
                                                deg = '4.0', 
                                                buff_or_full = 'buff',
                                                mask = T, 
                                                rast_mask = shp_mdg)




#*******
####For native afr, calculate Jaccard index between different temperature scenarios####
#Jaccard between 1 and 1.5 deg
jaccard_agrofor_1_to_1.5_deg_native_afr = 
  app(c(stack_agrofor_1deg_native_afr, stack_agrofor_1.5deg_native_afr), 
      fun = jaccard_index_rast
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_agrofor_1_to_1.5_deg_native_afr,
            "Output/Rasters_for_figures/jaccard_agrofor_1_to_1.5_deg_native_afr.tif", 
            overwrite = TRUE)
#Jaccard between 1 and 2.0 deg
jaccard_agrofor_1_to_2.0_deg_native_afr = 
  app(c(stack_agrofor_1deg_native_afr, stack_agrofor_2.0deg_native_afr), 
      fun = jaccard_index_rast
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_agrofor_1_to_2.0_deg_native_afr,
            "Output/Rasters_for_figures/jaccard_agrofor_1_to_2.0_deg_native_afr.tif", 
            overwrite = TRUE)
#Jaccard between 1 and 3.0 deg
jaccard_agrofor_1_to_3.0_deg_native_afr = 
  app(c(stack_agrofor_1deg_native_afr, stack_agrofor_3.0deg_native_afr), 
      fun = jaccard_index_rast
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_agrofor_1_to_3.0_deg_native_afr,
            "Output/Rasters_for_figures/jaccard_agrofor_1_to_3.0_deg_native_afr.tif", 
            overwrite = TRUE)
#Jaccard between 1 and 4.0 deg
jaccard_agrofor_1_to_4.0_deg_native_afr = 
  app(c(stack_agrofor_1deg_native_afr, stack_agrofor_4.0deg_native_afr), 
      fun = jaccard_index_rast
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_agrofor_1_to_4.0_deg_native_afr,
            "Output/Rasters_for_figures/jaccard_agrofor_1_to_4.0_deg_native_afr.tif", overwrite = TRUE)

#Plot the result
plot(jaccard_agrofor_1_to_4.0_deg_native_afr)

####For native mdg, calculate Jaccard index between different temperature scenarios####
#Jaccard between 1 and 1.5 deg
jaccard_agrofor_1_to_1.5_deg_native_mdg = 
  app(c(stack_agrofor_1deg_native_mdg, stack_agrofor_1.5deg_native_mdg), 
      fun = jaccard_index_rast
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_agrofor_1_to_1.5_deg_native_mdg,
            "Output/Rasters_for_figures/jaccard_agrofor_1_to_1.5_deg_native_mdg.tif", 
            overwrite = TRUE)
#Jaccard between 1 and 2.0 deg
jaccard_agrofor_1_to_2.0_deg_native_mdg = 
  app(c(stack_agrofor_1deg_native_mdg, stack_agrofor_2.0deg_native_mdg), 
      fun = jaccard_index_rast
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_agrofor_1_to_2.0_deg_native_mdg,
            "Output/Rasters_for_figures/jaccard_agrofor_1_to_2.0_deg_native_mdg.tif", 
            overwrite = TRUE)
#Jaccard between 1 and 3.0 deg
jaccard_agrofor_1_to_3.0_deg_native_mdg = 
  app(c(stack_agrofor_1deg_native_mdg, stack_agrofor_3.0deg_native_mdg), 
      fun = jaccard_index_rast
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_agrofor_1_to_3.0_deg_native_mdg,
            "Output/Rasters_for_figures/jaccard_agrofor_1_to_3.0_deg_native_mdg.tif", 
            overwrite = TRUE)
#Jaccard between 1 and 4.0 deg
jaccard_agrofor_1_to_4.0_deg_native_mdg = 
  app(c(stack_agrofor_1deg_native_mdg, stack_agrofor_4.0deg_native_mdg), 
      fun = jaccard_index_rast
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_agrofor_1_to_4.0_deg_native_mdg,
            "Output/Rasters_for_figures/jaccard_agrofor_1_to_4.0_deg_native_mdg.tif", overwrite = TRUE)

#Plot the result
plot(jaccard_agrofor_1_to_4.0_deg_native_mdg)


#Combine African mainland and Madagascar predictions
jaccard_agrofor_1_to_1.5_deg_native = 
  rast(list(jaccard_agrofor_1_to_1.5_deg_native_afr, 
            jaccard_agrofor_1_to_1.5_deg_native_mdg)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/jaccard_agrofor_1_to_1.5_deg_native.tif', 
                                 overwrite = T)




#*******
#Calculate loss of species between different temperature scenarios
#loss between 1 and 1.5 deg
loss_agrofor_1_to_1.5_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_1.5deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )
#Save the resulting loss raster
writeRaster(loss_agrofor_1_to_1.5_deg,
            "Output/Rasters_for_figures/loss_agrofor_1_to_1.5_deg.tif", overwrite = TRUE)
#loss between 1 and 2.0 deg
loss_agrofor_1_to_2.0_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_2.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )
#Save the resulting loss raster
writeRaster(loss_agrofor_1_to_2.0_deg,
            "Output/Rasters_for_figures/loss_agrofor_1_to_2.0_deg.tif", overwrite = TRUE)
#loss between 1 and 3.0 deg
loss_agrofor_1_to_3.0_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_3.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )
#Save the resulting loss raster
writeRaster(loss_agrofor_1_to_3.0_deg,
            "Output/Rasters_for_figures/loss_agrofor_1_to_3.0_deg.tif", overwrite = TRUE)
#loss between 1 and 4.0 deg
loss_agrofor_1_to_4.0_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_4.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )
#Save the resulting loss raster
writeRaster(loss_agrofor_1_to_4.0_deg,
            "Output/Rasters_for_figures/loss_agrofor_1_to_4.0_deg.tif", overwrite = TRUE)

#Plot the result
plot(loss_agrofor_1_to_4.0_deg)

#*******
#Calculate gain of species between different temperature scenarios
#gain between 1 and 1.5 deg
gain_agrofor_1_to_1.5_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_1.5deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )
#Save the resulting gain raster
writeRaster(gain_agrofor_1_to_1.5_deg,
            "Output/Rasters_for_figures/gain_agrofor_1_to_1.5_deg.tif", overwrite = TRUE)
#gain between 1 and 2.0 deg
gain_agrofor_1_to_2.0_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_2.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )
#Save the resulting gain raster
writeRaster(gain_agrofor_1_to_2.0_deg,
            "Output/Rasters_for_figures/gain_agrofor_1_to_2.0_deg.tif", overwrite = TRUE)
#gain between 1 and 3.0 deg
gain_agrofor_1_to_3.0_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_3.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )
#Save the resulting gain raster
writeRaster(gain_agrofor_1_to_3.0_deg,
            "Output/Rasters_for_figures/gain_agrofor_1_to_3.0_deg.tif", overwrite = TRUE)
#gain between 1 and 4.0 deg
gain_agrofor_1_to_4.0_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_4.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )
#Save the resulting gain raster
writeRaster(gain_agrofor_1_to_4.0_deg,
            "Output/Rasters_for_figures/gain_agrofor_1_to_4.0_deg.tif", overwrite = TRUE)

#Plot the result
plot(gain_agrofor_1_to_4.0_deg)

#*******
#Calculate persistance of species between different temperature scenarios
#persistance between 1 and 1.5 deg
persist_agrofor_1_to_1.5_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_1.5deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )
#Save the resulting persistance raster
writeRaster(persist_agrofor_1_to_1.5_deg,
            "Output/Rasters_for_figures/persist_agrofor_1_to_1.5_deg.tif", overwrite = TRUE)
#persistance between 1 and 2.0 deg
persist_agrofor_1_to_2.0_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_2.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )
#Save the resulting persistance raster
writeRaster(persist_agrofor_1_to_2.0_deg,
            "Output/Rasters_for_figures/persist_agrofor_1_to_2.0_deg.tif", overwrite = TRUE)
#persistance between 1 and 3.0 deg
persist_agrofor_1_to_3.0_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_3.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )
#Save the resulting persistance raster
writeRaster(persist_agrofor_1_to_3.0_deg,
            "Output/Rasters_for_figures/persist_agrofor_1_to_3.0_deg.tif", overwrite = TRUE)
#persistance between 1 and 4.0 deg
persist_agrofor_1_to_4.0_deg = 
  app(c(stack_agrofor_1deg, stack_agrofor_4.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )
#Save the resulting persistance raster
writeRaster(persist_agrofor_1_to_4.0_deg,
            "Output/Rasters_for_figures/persist_agrofor_1_to_4.0_deg.tif", overwrite = TRUE)

#Plot the result
plot(persist_agrofor_1_to_4.0_deg)


#********************************************************************************
#### Afforestation species ####
spp_afforestation = 
  nbs_scenarios %>%
  filter(NbS_afforestation==1) %>%
  mutate(file_name = str_replace(name, pattern = ' ', replacement = '_')) %>%
  pull(file_name)
spp_afforestation = spp_afforestation[spp_afforestation %in% spp_mods]

#Get Jaccard predictions for different temperature scenarios
stack_afforest_1deg = get_bin_stack(list_of_spp = spp_afforestation, 
                                   deg = 1, 
                                   buff_or_full = 'buff')
stack_afforest_1.5deg = get_bin_stack(list_of_spp = spp_afforestation, 
                                     deg = '1.5', 
                                     buff_or_full = 'buff')
stack_afforest_2.0deg = get_bin_stack(list_of_spp = spp_afforestation, 
                                     deg = '2.0', 
                                     buff_or_full = 'buff')
stack_afforest_3.0deg = get_bin_stack(list_of_spp = spp_afforestation, 
                                     deg = '3.0', 
                                     buff_or_full = 'buff')
stack_afforest_4.0deg = get_bin_stack(list_of_spp = spp_afforestation, 
                                     deg = '4.0', 
                                     buff_or_full = 'buff')

#Calculate Jaccard index between different temperature scenarios
#Jaccard between 1 and 1.5 deg
jaccard_afforest_1_to_1.5_deg = 
  app(c(stack_afforest_1deg, stack_afforest_1.5deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_afforest_1_to_1.5_deg,
            "Output/Rasters_for_figures/jaccard_afforest_1_to_1.5_deg.tif", overwrite = TRUE)
#Jaccard between 1 and 2.0 deg
jaccard_afforest_1_to_2.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_2.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_afforest_1_to_2.0_deg,
            "Output/Rasters_for_figures/jaccard_afforest_1_to_2.0_deg.tif", overwrite = TRUE)
#Jaccard between 1 and 3.0 deg
jaccard_afforest_1_to_3.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_3.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_afforest_1_to_3.0_deg,
            "Output/Rasters_for_figures/jaccard_afforest_1_to_3.0_deg.tif", overwrite = TRUE)
#Jaccard between 1 and 4.0 deg
jaccard_afforest_1_to_4.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_4.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )
#Save the resulting Jaccard index raster
writeRaster(jaccard_afforest_1_to_4.0_deg,
            "Output/Rasters_for_figures/jaccard_afforest_1_to_4.0_deg.tif", overwrite = TRUE)

#Plot the result
plot(jaccard_afforest_1_to_2.0_deg)


#*******
#Calculate loss of species between different temperature scenarios
#loss between 1 and 1.5 deg
loss_afforest_1_to_1.5_deg = 
  app(c(stack_afforest_1deg, stack_afforest_1.5deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )
#Save the resulting loss raster
writeRaster(loss_afforest_1_to_1.5_deg,
            "Output/Rasters_for_figures/loss_afforest_1_to_1.5_deg.tif", overwrite = TRUE)
#loss between 1 and 2.0 deg
loss_afforest_1_to_2.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_2.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )
#Save the resulting loss raster
writeRaster(loss_afforest_1_to_2.0_deg,
            "Output/Rasters_for_figures/loss_afforest_1_to_2.0_deg.tif", overwrite = TRUE)
#loss between 1 and 3.0 deg
loss_afforest_1_to_3.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_3.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )
#Save the resulting loss raster
writeRaster(loss_afforest_1_to_3.0_deg,
            "Output/Rasters_for_figures/loss_afforest_1_to_3.0_deg.tif", overwrite = TRUE)
#loss between 1 and 4.0 deg
loss_afforest_1_to_4.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_4.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )
#Save the resulting loss raster
writeRaster(loss_afforest_1_to_4.0_deg,
            "Output/Rasters_for_figures/loss_afforest_1_to_4.0_deg.tif", overwrite = TRUE)

#Plot the result
plot(loss_afforest_1_to_4.0_deg)

#*******
#Calculate gain of species between different temperature scenarios
#gain between 1 and 1.5 deg
gain_afforest_1_to_1.5_deg = 
  app(c(stack_afforest_1deg, stack_afforest_1.5deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )
#Save the resulting gain raster
writeRaster(gain_afforest_1_to_1.5_deg,
            "Output/Rasters_for_figures/gain_afforest_1_to_1.5_deg.tif", overwrite = TRUE)
#gain between 1 and 2.0 deg
gain_afforest_1_to_2.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_2.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )
#Save the resulting gain raster
writeRaster(gain_afforest_1_to_2.0_deg,
            "Output/Rasters_for_figures/gain_afforest_1_to_2.0_deg.tif", overwrite = TRUE)
#gain between 1 and 3.0 deg
gain_afforest_1_to_3.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_3.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )
#Save the resulting gain raster
writeRaster(gain_afforest_1_to_3.0_deg,
            "Output/Rasters_for_figures/gain_afforest_1_to_3.0_deg.tif", overwrite = TRUE)
#gain between 1 and 4.0 deg
gain_afforest_1_to_4.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_4.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )
#Save the resulting gain raster
writeRaster(gain_afforest_1_to_4.0_deg,
            "Output/Rasters_for_figures/gain_afforest_1_to_4.0_deg.tif", overwrite = TRUE)

#Plot the result
plot(gain_afforest_1_to_4.0_deg)

#*******
#Calculate persistance of species between different temperature scenarios
#persistance between 1 and 1.5 deg
persist_afforest_1_to_1.5_deg = 
  app(c(stack_afforest_1deg, stack_afforest_1.5deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )
#Save the resulting persistance raster
writeRaster(persist_afforest_1_to_1.5_deg,
            "Output/Rasters_for_figures/persist_afforest_1_to_1.5_deg.tif", overwrite = TRUE)
#persistance between 1 and 2.0 deg
persist_afforest_1_to_2.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_2.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )
#Save the resulting persistance raster
writeRaster(persist_afforest_1_to_2.0_deg,
            "Output/Rasters_for_figures/persist_afforest_1_to_2.0_deg.tif", overwrite = TRUE)
#persistance between 1 and 3.0 deg
persist_afforest_1_to_3.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_3.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )
#Save the resulting persistance raster
writeRaster(persist_afforest_1_to_3.0_deg,
            "Output/Rasters_for_figures/persist_afforest_1_to_3.0_deg.tif", overwrite = TRUE)
#persistance between 1 and 4.0 deg
persist_afforest_1_to_4.0_deg = 
  app(c(stack_afforest_1deg, stack_afforest_4.0deg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )
#Save the resulting persistance raster
writeRaster(persist_afforest_1_to_4.0_deg,
            "Output/Rasters_for_figures/persist_afforest_1_to_4.0_deg.tif", overwrite = TRUE)

#Plot the result
plot(persist_afforest_1_to_4.0_deg)



#********************************************************************************
#### Restoration species ####
spp_restoration_mdg = 
  nbs_scenarios %>%
  filter(native_mdg) %>%
  mutate(file_name = str_replace(name, pattern = ' ', replacement = '_')) %>%
  pull(file_name)
spp_restoration_mdg = spp_restoration_mdg[spp_restoration_mdg %in% spp_mods]

spp_restoration_africa = 
  nbs_scenarios %>%
  filter(native_afr) %>%
  mutate(file_name = str_replace(name, pattern = ' ', replacement = '_')) %>%
  pull(file_name)
spp_restoration_africa = spp_restoration_africa[spp_restoration_africa %in% spp_mods]


#Get Jaccard predictions for different temperature scenarios for Madagascar
stack_restor_1deg_mdg = get_bin_stack(list_of_spp = spp_restoration_mdg, 
                                    deg = 1, 
                                    buff_or_full = 'buff',
                                    mask = T, 
                                    rast_mask = shp_mdg)
stack_restor_1.5deg_mdg = get_bin_stack(list_of_spp = spp_restoration_mdg, 
                                    deg = '1.5', 
                                    buff_or_full = 'buff',
                                    mask = T, 
                                    rast_mask = shp_mdg)
stack_restor_2.0deg_mdg = get_bin_stack(list_of_spp = spp_restoration_mdg, 
                                    deg = '2.0', 
                                    buff_or_full = 'buff',
                                    mask = T, 
                                    rast_mask = shp_mdg)
stack_restor_3.0deg_mdg = get_bin_stack(list_of_spp = spp_restoration_mdg, 
                                    deg = '3.0', 
                                    buff_or_full = 'buff',
                                    mask = T, 
                                    rast_mask = shp_mdg)
stack_restor_4.0deg_mdg = get_bin_stack(list_of_spp = spp_restoration_mdg, 
                                    deg = '4.0', 
                                    buff_or_full = 'buff',
                                    mask = T, 
                                    rast_mask = shp_mdg)
#Get Jaccard predictions for different temperature scenarios for the African mainland
stack_restor_1deg_afr = get_bin_stack(list_of_spp = spp_restoration_africa, 
                                      deg = 1, 
                                      buff_or_full = 'buff',
                                      mask = T, 
                                      rast_mask = shp_afr)
stack_restor_1.5deg_afr = get_bin_stack(list_of_spp = spp_restoration_africa, 
                                        deg = '1.5', 
                                        buff_or_full = 'buff',
                                        mask = T, 
                                        rast_mask = shp_afr)
stack_restor_2.0deg_afr = get_bin_stack(list_of_spp = spp_restoration_africa, 
                                        deg = '2.0', 
                                        buff_or_full = 'buff',
                                        mask = T, 
                                        rast_mask = shp_afr)
stack_restor_3.0deg_afr = get_bin_stack(list_of_spp = spp_restoration_africa, 
                                        deg = '3.0', 
                                        buff_or_full = 'buff',
                                        mask = T, 
                                        rast_mask = shp_afr)
stack_restor_4.0deg_afr = get_bin_stack(list_of_spp = spp_restoration_africa, 
                                        deg = '4.0', 
                                        buff_or_full = 'buff',
                                        mask = T, 
                                        rast_mask = shp_afr)

#*******
#Calculate Jaccard index between different temperature scenarios for Madagascar
#Jaccard between 1 and 1.5 deg
jaccard_restor_1_to_1.5_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_1.5deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )
#Jaccard between 1 and 2.0 deg
jaccard_restor_1_to_2.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_2.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )
#Jaccard between 1 and 3.0 deg
jaccard_restor_1_to_3.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_3.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )
#Jaccard between 1 and 4.0 deg
jaccard_restor_1_to_4.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_4.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )
#Calculate Jaccard index between different temperature scenarios for the African mainland
#Jaccard between 1 and 1.5 deg
jaccard_restor_1_to_1.5_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_1.5deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )
#Jaccard between 1 and 2.0 deg
jaccard_restor_1_to_2.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_2.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )
#Jaccard between 1 and 3.0 deg
jaccard_restor_1_to_3.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_3.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )
#Jaccard between 1 and 4.0 deg
jaccard_restor_1_to_4.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_4.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        jaccard_index(stack1_layers, stack2_layers)
      }
  )


#Combine African mainland and Madagascar predictions
jaccard_restor_1_to_1.5_deg = rast(list(jaccard_restor_1_to_1.5_deg_mdg, 
                                        jaccard_restor_1_to_1.5_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/jaccard_restor_1_to_1.5_deg.tif', overwrite = T)
jaccard_restor_1_to_2.0_deg = rast(list(jaccard_restor_1_to_2.0_deg_mdg, 
                                        jaccard_restor_1_to_2.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/jaccard_restor_1_to_2.0_deg.tif', overwrite = T)
jaccard_restor_1_to_3.0_deg = rast(list(jaccard_restor_1_to_3.0_deg_mdg, 
                                        jaccard_restor_1_to_3.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/jaccard_restor_1_to_3.0_deg.tif', overwrite = T)
jaccard_restor_1_to_4.0_deg = rast(list(jaccard_restor_1_to_4.0_deg_mdg, 
                                        jaccard_restor_1_to_4.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/jaccard_restor_1_to_4.0_deg.tif', overwrite = T)

#Plot the result
plot(jaccard_restor_1_to_2.0_deg)


#*******
#Calculate loss of species between different temperature scenarios for the African mainland
#loss between 1 and 1.5 deg
loss_restor_1_to_1.5_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_1.5deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )

#loss between 1 and 2.0 deg
loss_restor_1_to_2.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_2.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )

#loss between 1 and 3.0 deg
loss_restor_1_to_3.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_3.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )

#loss between 1 and 4.0 deg
loss_restor_1_to_4.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_4.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )


#Calculate loss of species between different temperature scenarios for Madagascar
#loss between 1 and 1.5 deg
loss_restor_1_to_1.5_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_1.5deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )

#loss between 1 and 2.0 deg
loss_restor_1_to_2.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_2.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )

#loss between 1 and 3.0 deg
loss_restor_1_to_3.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_3.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )

#loss between 1 and 4.0 deg
loss_restor_1_to_4.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_4.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_loss(stack1_layers, stack2_layers)
      }
  )


#Combine African mainland and Madagascar predictions
loss_restor_1_to_1.5_deg = rast(list(loss_restor_1_to_1.5_deg_mdg, 
                                        loss_restor_1_to_1.5_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/loss_restor_1_to_1.5_deg.tif', overwrite = T)
loss_restor_1_to_2.0_deg = rast(list(loss_restor_1_to_2.0_deg_mdg, 
                                        loss_restor_1_to_2.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/loss_restor_1_to_2.0_deg.tif', overwrite = T)
loss_restor_1_to_3.0_deg = rast(list(loss_restor_1_to_3.0_deg_mdg, 
                                        loss_restor_1_to_3.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/loss_restor_1_to_3.0_deg.tif', overwrite = T)
loss_restor_1_to_4.0_deg = rast(list(loss_restor_1_to_4.0_deg_mdg, 
                                        loss_restor_1_to_4.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/loss_restor_1_to_4.0_deg.tif', overwrite = T)

#Plot the result
plot(loss_restor_1_to_2.0_deg)

#*******
#Calculate gain of species between different temperature scenarios for the African mainland
#gain between 1 and 1.5 deg
gain_restor_1_to_1.5_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_1.5deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )

#gain between 1 and 2.0 deg
gain_restor_1_to_2.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_2.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )

#gain between 1 and 3.0 deg
gain_restor_1_to_3.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_3.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )

#gain between 1 and 4.0 deg
gain_restor_1_to_4.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_4.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )


#Calculate gain of species between different temperature scenarios for Madagascar
#gain between 1 and 1.5 deg
gain_restor_1_to_1.5_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_1.5deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )

#gain between 1 and 2.0 deg
gain_restor_1_to_2.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_2.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )

#gain between 1 and 3.0 deg
gain_restor_1_to_3.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_3.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )

#gain between 1 and 4.0 deg
gain_restor_1_to_4.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_4.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_gain(stack1_layers, stack2_layers)
      }
  )


#Combine African mainland and Madagascar predictions
gain_restor_1_to_1.5_deg = rast(list(gain_restor_1_to_1.5_deg_mdg, 
                                     gain_restor_1_to_1.5_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/gain_restor_1_to_1.5_deg.tif', overwrite = T)
gain_restor_1_to_2.0_deg = rast(list(gain_restor_1_to_2.0_deg_mdg, 
                                     gain_restor_1_to_2.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/gain_restor_1_to_2.0_deg.tif', overwrite = T)
gain_restor_1_to_3.0_deg = rast(list(gain_restor_1_to_3.0_deg_mdg, 
                                     gain_restor_1_to_3.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/gain_restor_1_to_3.0_deg.tif', overwrite = T)
gain_restor_1_to_4.0_deg = rast(list(gain_restor_1_to_4.0_deg_mdg, 
                                     gain_restor_1_to_4.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/gain_restor_1_to_4.0_deg.tif', overwrite = T)

#Plot the result
plot(gain_restor_1_to_2.0_deg)

#*******
#Calculate persistance of species between different temperature scenarios
#persistance between 1 and 1.5 deg
persist_restor_1_to_1.5_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_1.5deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )

#persistance between 1 and 2.0 deg
persist_restor_1_to_2.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_2.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )

#persistance between 1 and 3.0 deg
persist_restor_1_to_3.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_3.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )

#persistance between 1 and 4.0 deg
persist_restor_1_to_4.0_deg_afr = 
  app(c(stack_restor_1deg_afr, stack_restor_4.0deg_afr), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )


#Calculate persist of species between different temperature scenarios for Madagascar
#persistance between 1 and 1.5 deg
persist_restor_1_to_1.5_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_1.5deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )

#persistance between 1 and 2.0 deg
persist_restor_1_to_2.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_2.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )

#persistance between 1 and 3.0 deg
persist_restor_1_to_3.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_3.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )

#persistance between 1 and 4.0 deg
persist_restor_1_to_4.0_deg_mdg = 
  app(c(stack_restor_1deg_mdg, stack_restor_4.0deg_mdg), 
      fun = function(layers) {
        stack1_layers = layers[1:(length(layers)/2)]
        stack2_layers = layers[(length(layers)/2 + 1):length(layers)]
        get_persist(stack1_layers, stack2_layers)
      }
  )


#Combine African mainland and Madagascar predictions
persist_restor_1_to_1.5_deg = rast(list(persist_restor_1_to_1.5_deg_mdg, 
                                     persist_restor_1_to_1.5_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/persist_restor_1_to_1.5_deg.tif', overwrite = T)
persist_restor_1_to_2.0_deg = rast(list(persist_restor_1_to_2.0_deg_mdg, 
                                     persist_restor_1_to_2.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/persist_restor_1_to_2.0_deg.tif', overwrite = T)
persist_restor_1_to_3.0_deg = rast(list(persist_restor_1_to_3.0_deg_mdg, 
                                     persist_restor_1_to_3.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/persist_restor_1_to_3.0_deg.tif', overwrite = T)
persist_restor_1_to_4.0_deg = rast(list(persist_restor_1_to_4.0_deg_mdg, 
                                     persist_restor_1_to_4.0_deg_afr)) %>% 
  sum(na.rm = T) %>% 
  writeRaster('Output/Rasters_for_figures/persist_restor_1_to_4.0_deg.tif', overwrite = T)

#Plot the result
plot(persist_restor_1_to_2.0_deg)
