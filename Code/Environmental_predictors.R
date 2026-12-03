#******************************************************************************
#### Initial setup ####
#******************************************************************************

#pacman allows easy load/install of packages 
if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, raster, dismo, terra)


#******************************************************************************
#### Climate annual means ####
#******************************************************************************

# RCPs
rcps = c('rcp45', 'rcp85')

# Degree futures
degs = c('1.0','1.5','2.0','3.0','4.0')

# Read in file with list of scenarios to be run for each RCP and degree future combination
data_avail = read.csv('Data/Spatial/Nbs-climate-data/scenarios_to_model.csv')

# View climate model data availability across degree futures
data_avail_wide = data_avail %>% 
  pivot_wider(names_from = deg,
              values_from = deg)
data_avail_wide
names(data_avail_wide)[5:9] = paste0('temp_',degs)
# Remove one climate model ensemble member for which huss and tas not available
data_avail_wide = data_avail_wide %>% 
  filter(scenario!="DMI-HIRHAM5.v1-NCC-NorESM1-M.r1i1p1")
write.csv(data_avail_wide, 'Output/Predictors/scenario_names.csv', row.names = F)

#Names of climate variables - annual means
clim_vars_ann = c('huss', #Near-Surface Specific Humidity
                  'PRCPTOT', #Precipitation
                  'sfcWind', #Near-Surface Wind Speed
                  'TG', #Near-Surface Air Temperature
                  'TX', #Daily Maximum Near-Surface Air Temperature
                  'TN', #Daily Minimum Near-Surface Air Temperature
              #Climate extremes:
              'CDD','CWD') #Also 'TNn','TXx' but these get included because of str_subset
              #https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024EF005147
# 'ps_', #air pressure
# 'rlds_', #surface_downwelling_longwave_flux_in_air
# 'rsds_', #surface_downwelling_shortwave_flux_in_air

# Function to read in annual climate variables
clim_stack_ann_fn = function(deg, cs){
  #Get list of all climate files for deg of interest
  clim_files = list.files(paste0('Data/Spatial/Nbs-climate-data/year/',deg,'/'), recursive = T)
  #Select only required climate variable files
  clim_vars_files = map(.x = clim_vars_ann,
                        str_subset, string = clim_files) %>% reduce(c)
  #Select only climate scenario files of interest
  clim_vars_files = map(.x = paste0(data_avail_wide$global_model[cs],"_historical-",
                                    data_avail_wide$rcp[cs],"_",
                                    data_avail_wide$regional_model[cs]),
                        str_subset, string = clim_vars_files) %>% reduce(c)
  #Create raster stack for selected files
  clim_stack = rast(paste0('Data/Spatial/Nbs-climate-data/year/',deg,'/',clim_vars_files))
  
  #Add PET, Potential evapotranspiration - Thornthwaite. Comes as monthly means
  pet_files = map(.x = 'pet-tho',
                  str_subset, string = clim_files) %>% reduce(c)
  pet_file = map(.x = paste0(data_avail_wide$global_model[cs],"_historical-",
                             data_avail_wide$rcp[cs],"_",
                             data_avail_wide$regional_model[cs]),
                 str_subset, string = pet_files) %>% reduce(c)
  pet_stack = rast(paste0('Data/Spatial/Nbs-climate-data/year/',deg,'/',pet_file))
  #Calculate annual mean
  pet_mean = app(pet_stack, mean)
  names(pet_mean) = 'pet_tho'
  #Add PET to clim_stack
  clim_stack = rast(list(clim_stack, pet_mean))
  
  #Rename rasters in clim_stack
  names(clim_stack) <- gsub("_month=12", "", names(clim_stack))
  
  return(clim_stack)
}

#Read in annual climate variables and create raster stacks for each deg future and
#climate scenario
for(deg in degs){
  for(cs in 1:nrow(data_avail_wide)){
    if(
      !is.na(eval(parse(text=paste0('data_avail_wide$temp_',deg,'')))[cs])
    ) {
      clim_stack_ann = clim_stack_ann_fn(deg, cs)
      assign(paste0('clim_stack_ann_',cs,'_',deg), clim_stack_ann)
    }
  }
}
rm(clim_stack_ann)

   

# List of available raster stacks
clim_stacks_ann = ls() %>%
  str_subset("clim_stack_ann_") %>% as.data.frame() %>% 
  pull(.)
clim_stacks_ann = clim_stacks_ann[clim_stacks_ann!='clim_stack_ann_fn']



#### Do some checking of the climate data ####

# Initialize an empty data frame to store the results
max_values_df <- data.frame()

# Loop through each raster stack
for (i in seq_along(clim_stacks_ann)) {
  
  # Extract the current stack
  r_stack <- eval(parse(text=clim_stacks_ann[i]))
  
  # Get the names of the individual rasters in the stack
  raster_names <- names(r_stack[['Rx5day']])
  
  # Compute the max values for each raster in the current stack
  max_values <- global(r_stack, fun = "max", na.rm = F)
  
  # Create a data frame with the max values and raster names
  stack_df <- data.frame(raster_name = raster_names, max_value = max_values[,1])
  
  # Add the stack ID as a column for reference (optional)
  stack_df$stack_id <- paste0("Stack_", i)
  
  # Bind the current stack's max values to the final data frame
  max_values_df <- bind_rows(max_values_df, stack_df)
}

max_values_df$stack_id[which(is.na(max_values_df$max_value))]
clim_stacks_ann[48:55]

# Group by raster names and compute the maximum across stacks
final_maxs <- max_values_df %>%
  group_by(raster_name) %>%
  slice_max(max_value, with_ties = FALSE, na_rm = TRUE) %>%
  dplyr::select(raster_name, max_value, stack_id) %>%
  rename(max_across_stacks = max_value)

# which(max_values_df$max_value==498)

# Display the final result
print(final_maxs, n = Inf)

counts_per_var = max_values_df %>% 
  group_by(stack_id) %>% 
  summarise(n = n()) 
counts_per_var$n
any(counts_per_var$n<24)

for(c in clim_stacks_ann){
  eval(parse(text=paste0("plot(",c,"[['CWD']])")))
}

#******************************************************************************
#### Climate monthly means - used for calculating bioclim variables ####
#******************************************************************************
#Names of climate variables - monthly means
clim_vars_mth = c('PRCPTOT', #Precipitation
                  'TX', #Daily Maximum Near-Surface Air Temperature
                  'TN') #Daily Minimum Near-Surface Air Temperature

# Function to read in monthly climate variables
clim_mth_fn = function(deg, cs){
  #Get list of all climate files for deg of interest
  clim_files = list.files(paste0('Data/Spatial/Nbs-climate-data/month/',deg,'/'), recursive = T)
  #Select only required climate variable files
  clim_vars_files = map(.x = paste0(clim_vars_mth,"/",clim_vars_mth),
                        str_subset, string = clim_files) %>% reduce(c)
  #Select only climate scenario files of interest
  clim_vars_files = map(.x = paste0(data_avail_wide$global_model[cs],"_historical-",
                                    data_avail_wide$rcp[cs],"_",
                                    data_avail_wide$regional_model[cs]),
                        str_subset, string = clim_vars_files) %>% reduce(c)
  #Create raster stack for selected files
  clim_stack = rast(paste0('Data/Spatial/Nbs-climate-data/month/',deg,'/',clim_vars_files))
  
  return(clim_stack)
}

#Read in monthly climate variables and create raster stacks for each deg future and
#climate scenario
for(deg in degs){
  for(cs in 1:nrow(data_avail_wide)){
    if(
      !is.na(eval(parse(text=paste0('data_avail_wide$temp_',deg,'')))[cs])
    ) {
      clim_stack_mth = clim_mth_fn(deg, cs)
      assign(paste0('clim_stack_mth_',cs,'_',deg), clim_stack_mth)
    }
  }
}
rm(clim_stack_mth)

# List of available monthly raster stacks
clim_stacks_mth = ls() %>%
  str_subset("clim_stack_mth_") %>% as.data.frame() %>% 
  pull(.)

# 
# raster_list <- env_stacks_mth  # Replace with your actual list of raster stacks
# 
# # Initialize an empty data frame to store the results
# max_values_df <- data.frame()
# 
# # Loop through each raster stack
# for (i in seq_along(raster_list)) {
#   
#   # Extract the current stack
#   r_stack <- eval(parse(text=raster_list[i]))
#   
#   # Get the names of the individual rasters in the stack
#   raster_names <- names(r_stack)
#   
#   # Compute the max values for each raster in the current stack
#   max_values <- global(r_stack, fun = "max", na.rm = TRUE)
#   
#   # Create a data frame with the max values and raster names
#   stack_df <- data.frame(raster_name = raster_names, max_value = max_values[,1])
#   
#   # Add the stack ID as a column for reference (optional)
#   stack_df$stack_id <- paste0("Stack_", i)
#   
#   # Bind the current stack's max values to the final data frame
#   max_values_df <- bind_rows(max_values_df, stack_df)
# }
# 
# # Group by raster names and compute the maximum across stacks
# final_maxs <- max_values_df %>%
#   group_by(raster_name) %>%
#   summarise(max_across_stacks = max(max_value, na.rm = TRUE))
# 
# # Display the final result
# print(final_maxs, n = Inf)
# 




# Calculate Bioclim variables using biovars function from dismo
for(r in 1:length(clim_stacks_mth)){
  print(round(c(r/length(clim_stacks_mth)),2))
  try({
    eval(parse(text = 
                 paste0(
                   "rst <-",clim_stacks_mth[r])
    ))
    #Get separate stacks for rainfall, tmin and tmax         
    stack_rain = raster::stack(rst[[grep('PRCPTOT',names(rst))]])
    stack_tmin = raster::stack(rst[[grep('TN_month',names(rst))]])
    stack_tmax = raster::stack(rst[[grep('TX_month',names(rst))]])
    #Calculate bioclim rasters
    eval(parse(text = 
                 paste0(
                   gsub('clim_stack_mth',replacement = 'bio', clim_stacks_mth[r]),
                   " = rast(biovars(stack_rain, stack_tmin, stack_tmax))"
                 )
    ))
    rm(stack_rain, stack_tmin, stack_tmax)
  })
}
    
# List of available bioclim raster stacks
bio_stacks = ls() %>%
  str_subset("bio_") %>% 
  as.data.frame() %>% 
  pull('.')


#******************************************************************************
#### Accessibility ####
#******************************************************************************
#Including this as a means to address sampling bias: https://doi.org/10.1111/ddi.13802
#Accessibility to roads etc. from https://forobs.jrc.ec.europa.eu/gam/download
rast_access = rast('C:/Users/Vernon/Dropbox/GIS/Earth_observations/Human_impacts/Accessibility/Accessibility_2015/accessibility_to_cities_2015_v1.0.tif')

# #Crop to study area extent
rast_access = crop(rast_access, clim_stack_ann_1_1.0)

#Resample accessibility to roads to same resolution as climate layers
res(clim_stack_ann_1_1.0) / res(rast_access)
rast_access = terra::aggregate(rast_access, fact = 30, fun = "mean", na.rm = T)
rast_access = terra::resample(rast_access, clim_stack_ann_1_1.0)
names(rast_access) = 'Accessibility'

#Change NA value
rast_access[rast_access<0] = NA

#******************************************************************************
#### SoilGrids ####
#******************************************************************************
# SoilGrids soil variables (calculated for top 4 soil layers in Google Earth Engine) at 1 km resolution
# https://code.earthengine.google.com/8aae3e37480cdb40be8ff96256211db8
# Merge E & W hemisphere rasters exported from Google Earth Engine
proj_dirs = list.dirs(recursive = F)
if(!"Data/Spatial/SoilGrids/" %in% proj_dirs){dir.create("Data/Spatial/SoilGrids/")}
# pH
# download.file("https://www.dropbox.com/s/arxiuc313b5mdry/SoilGrids_ph_E.tif?raw=1", "Data/Spatial/SoilGrids_ph_E.tif", mode = "wb")
# download.file("https://www.dropbox.com/s/gtrumaf7f5ojasg/SoilGrids_ph_W.tif?raw=1", "Data/Spatial/SoilGrids_ph_W.tif", mode = "wb")
# phE = raster("Data/Spatial/SoilGrids_ph_E.tif")
# phW = raster("Data/Spatial/SoilGrids_ph_W.tif")
# soil_ph = merge(phE, phW, filename = "Data/Spatial/SoilGrids/SoilGrids_ph.tif")
# 
# #Clay
# download.file("https://www.dropbox.com/s/2d2dk59lye4px4w/SoilGrids_clay_E.tif?raw=1", "Data/Spatial/SoilGrids_clay_E.tif", mode = "wb")
# download.file("https://www.dropbox.com/s/4xd95j4th3cgxdh/SoilGrids_clay_W.tif?raw=1", "Data/Spatial/SoilGrids_clay_W.tif", mode = "wb")
# clayE = raster("Data/Spatial/SoilGrids_clay_E.tif")
# clayW = raster('Data/Spatial/SoilGrids_clay_W.tif')
# soil_clay = merge(clayE, clayW, filename='Data/Spatial/SoilGrids/SoilGrids_clay.tif')
# 
# #Silt
# download.file("https://www.dropbox.com/s/btwoui31vva5huz/SoilGrids_silt_E.tif?raw=1", "Data/Spatial/SoilGrids_silt_E.tif", mode = "wb")
# download.file("https://www.dropbox.com/s/w1v432m6mwg5f8b/SoilGrids_silt_W.tif?raw=1", "Data/Spatial/SoilGrids_silt_W.tif", mode = "wb")
# siltE = raster("Data/Spatial/SoilGrids_silt_E.tif")
# siltW = raster("Data/Spatial/SoilGrids_silt_W.tif")
# soil_silt = merge(siltE, siltW, filename = "Data/Spatial/SoilGrids/SoilGrids_silt.tif")
# 
# #Bulk density
# download.file("https://www.dropbox.com/s/8nzl58ghg5nqqwv/SoilGrids_bd_E.tif?raw=1", "Data/Spatial/SoilGrids_bd_E.tif", mode = "wb")
# download.file("https://www.dropbox.com/s/6bsthb055b69qgk/SoilGrids_bd_W.tif?raw=1", "Data/Spatial/SoilGrids_bd_W.tif", mode = "wb")
# bdE = raster("Data/Spatial/SoilGrids_bd_E.tif")
# bdW = raster("Data/Spatial/SoilGrids_bd_W.tif")
# soil_bd = merge(bdE, bdW, filename="Data/Spatial/SoilGrids/SoilGrids_bd.tif")
# 
# # Resample to resolution of other environmental rasters
# soil_ph = rast("Data/Spatial/SoilGrids/SoilGrids_ph.tif")
# soil_ph = resample(soil_ph, clim_stack_ann_1_1.0.tif, filename='Data/Spatial/SoilGrids/soil_ph_CORDEX.tif', overwrite = T)
# soil_clay = rast("Data/Spatial/SoilGrids/SoilGrids_clay.tif")
# soil_clay = resample(soil_clay, clim_stack_ann_1_1.0.tif, filename='Data/Spatial/SoilGrids/soil_clay_CORDEX.tif', overwrite = T)
# soil_silt = rast("Data/Spatial/SoilGrids/SoilGrids_silt.tif")
# soil_silt = resample(soil_silt, clim_stack_ann_1_1.0.tif, filename='Data/Spatial/SoilGrids/soil_silt_CORDEX.tif', overwrite = T)
# soil_bd = rast("Data/Spatial/SoilGrids/SoilGrids_bd.tif")
# soil_bd = resample(soil_bd, clim_stack_ann_1_1.0.tif, filename='Data/Spatial/SoilGrids/soil_bd_CORDEX.tif', overwrite = T)

# Create stack of resampled soil variables
soil_stack = rast(c('Data/Spatial/SoilGrids/soil_ph_CORDEX.tif', 'Data/Spatial/SoilGrids/soil_clay_CORDEX.tif', 'Data/Spatial/SoilGrids/soil_silt_CORDEX.tif', 'Data/Spatial/SoilGrids/soil_bd_CORDEX.tif'))

# Join bioclim variables with annual mean climate variables, soil variables and accessibility
for(stk in 1:length(clim_stacks_ann)){
  print(round(c(stk/length(clim_stacks_ann)),2))
  #Get stack name/number
  stack_name = clim_stacks_ann[stk] %>% 
    str_split_i(pattern = 'clim_stack_ann_', 2)
  #Join stacks
  eval(parse(text = paste0(
    "env_stack",stack_name," = rast(list(clim_stack_ann_",stack_name,", bio_",stack_name,", soil_stack, rast_access))"
  )))
  #Remove unwanted Bioclim and other variables
  eval(parse(text = paste0("env_stack = env_stack",stack_name)))
  env_stack = terra::subset(env_stack, 
                            names(env_stack)[!names(env_stack) %in% 
                                               c("bio1","bio5","bio6","bio12")])
  # Write stack to file
  writeRaster(env_stack, paste0('Output/Predictors/env_stack',stack_name,'.tif'), 
              overwrite = T)
}


#******************************************************************************
# Create raster with common NA cells across all rasters within a stack
#******************************************************************************
rast_files = list.files("Output/Predictors/") %>% 
  str_subset("env_stack")
rastNAstack = rast(paste0("Output/Predictors/",rast_files)) 
rastNA = terra::app(rastNAstack, mean, na.rm = F) #Calculate the "mean" of each pixel across all rasters (will be 0 for non-NA pixels and NA for any pixel that is NA for any of the rasters)
plot(rastNA)
#Now change non-NA values to "ID values" for identifying duplicate occurrences among raster pixels
rastNA[!is.na(rastNA)] = 1:ncell(rastNA[!is.na(rastNA)]) #Assign each pixel a unique number ID
writeRaster(rastNA, "Output/rastNA.tif", overwrite = T)



# # Function to check if a raster has all NA values
# check_all_na <- function(r_stack) {
#   sapply(1:nlyr(r_stack), function(i) {
#     all(is.na(values(r_stack[[i]])))
#   })
# }
# 
# # Apply the function to the raster stack
# all_na_layers <- check_all_na(rastNAstack)
# 
# # Print results
# print(all_na_layers)
# 
# # Identify which layers are all NA
# layers_with_all_na <- which(all_na_layers)
# print(layers_with_all_na)
