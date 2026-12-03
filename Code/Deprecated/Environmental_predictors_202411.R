#******************************************************************************
#### Initial setup ####
#******************************************************************************

#pacman allows easy load/install of packages 
if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, raster, dismo, terra)


#******************************************************************************
#### CORDEX annual means ####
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

# Names of climate variables - annual means
clim_vars_ann = c('huss_','pr_','ps_','rlds_','rsds_','sfcWind_','tas_','tasmax_',
              'tasmin_')

# Get lists of climate rasters for each RCP and degree future combination
clim_files_missing = c()
for(r in rcps){
  for(d in degs){
    eval(parse(text = paste0(
      "clim_files_ann_",r,"_",d," = list.files('Data/Spatial/Nbs-climate-data/yearmean/",r,"/",d,"/')"
    )
    ))
    #Keep only .nc files
    eval(parse(text = paste0(
      "clim_files_ann_",r,"_",d," = clim_files_ann_",r,"_",d,"[grep('.nc',clim_files_ann_",r,"_",d,")]"
    )
    ))
    #Keep only files for which we have data for both monthly and annual means
    names_mods = data_avail %>%
      filter(rcp == r & deg == as.numeric(d)) %>%
      mutate(string = paste0(global_model,'_historical-',r,'_',regional_model)) %>%
      pull(string) #Get strings with climate scenario names to search for
    if(length(names_mods)>0){
      eval(parse(text = paste0(
        "clim_files_ann_",r,"_",d," = map(names_mods, str_subset, string = clim_files_ann_",r,"_",d,") %>% reduce(c)"
      )
      ))
      
      
      
      file_patterns = map(names_mods, function(x) paste0(clim_vars_ann,'yearmean_', x)) %>%
        reduce(c)
      file_patterns
      missing_files_rcp_deg = file_patterns[which(is.na(sapply(file_patterns, FUN = function(p) 
        grep(p, x = clim_files_ann_rcp45_1.0))))]
      if(length(missing_files_rcp_deg)>0){
        clim_files_missing = c(clim_files_missing, missing_files_rcp_deg)
      }
      
      
      
    }
    #Count whether we have all the necessary climate files
    # eval(parse(text=paste0("clim_files = clim_files_ann_",r,"_",d)))
    # count_true = function(x){
    #   list(sum(any(unlist(x)), na.rm = T))
    # }
    # num_files = map(clim_vars_ann, .f = function(v) 
    #   map(paste0(v, 'yearmean_', names_mods), str_detect, 
    #   string = clim_files) %>%
    #       lmap(count_true) %>% reduce(sum)) %>%
    #   reduce(sum)
    
    

    
    #Record climate file vector name for which not all climate variables are available
    # if(num_files!=108){
    #   clim_files_missing = c(clim_files_missing, paste0("clim_files_ann_",r,"_",d))
    # }
  }
}


# Function to create raster stacks for each RCM and RCP scenario
rcm_stack_fn = function(ann_or_mth, rcp, deg, clim_fnames){
  #ann_or_mth = 'ann' for annual (yearmean) raster and 'mth' for monthly (climatology) rasters
  #rcp = RCP scenario
  #deg = degree scenario
  #clim_fnames = climate model file names
  rast_stack = rast(
    paste0("Data/Spatial/Nbs-climate-data/",ann_or_mth,"/",rcp,"/",deg,"/",
           clim_fnames
    )
  )
  return(rast_stack)
} 

# Get raster stacks for each RCM and RCP scenario
for(r in rcps){
  for(d in degs){
    #Get climate model data available for particular RCP-degree combination
    clim_mods_avail = data_avail %>%
      filter(rcp == r, deg == as.numeric(d))
    #Only do below if there models available
    if(nrow(clim_mods_avail)>0){
      #Get all climate file names for particular RCP-degree combination
      clim_fnames = eval(parse(text = paste0('clim_files_ann_', r,'_', d)))
      #Loop through clim_mods_avail and get available climate file names
      for(s in 1:nrow(clim_mods_avail)){
        clim_fnames_s = 
          clim_fnames[grep(
            pattern = 
              paste0(clim_mods_avail$global_model[s],'_historical-',r,'_',clim_mods_avail$regional_model[s]),
            x = clim_fnames
          )]
        
        #Create raster stack. Give name based on scenario name
        eval(parse(text = 
                     paste0('env_ann_',gsub(pattern = '-', replacement = '_', x = clim_mods_avail$scenario[s]),'_',r,'_',d, "= rcm_stack_fn(ann_or_mth = 'yearmean', r, d, clim_fnames_s)")
        ))
      }
    }
  }
}
    

# List of available raster stacks
env_stacks_ann = ls() %>%
  str_subset("env_ann_") %>% as.data.frame() %>% 
  pull(.)



raster_list <- env_stacks_ann  # Replace with your actual list of raster stacks

# Initialize an empty data frame to store the results
max_values_df <- data.frame()

# Loop through each raster stack
for (i in seq_along(raster_list)) {
  
  # Extract the current stack
  r_stack <- eval(parse(text=raster_list[i]))
  
  # Get the names of the individual rasters in the stack
  raster_names <- names(r_stack)
  
  # Compute the max values for each raster in the current stack
  max_values <- global(r_stack, fun = "max", na.rm = TRUE)
  
  # Create a data frame with the max values and raster names
  stack_df <- data.frame(raster_name = raster_names, max_value = max_values[,1])
  
  # Add the stack ID as a column for reference (optional)
  stack_df$stack_id <- paste0("Stack_", i)
  
  # Bind the current stack's max values to the final data frame
  max_values_df <- bind_rows(max_values_df, stack_df)
}

# Group by raster names and compute the maximum across stacks
final_maxs <- max_values_df %>%
  group_by(raster_name) %>%
  summarise(max_across_stacks = max(max_value, na.rm = TRUE))

# Display the final result
print(final_maxs, n = Inf)


#******************************************************************************
# CORDEX monthly means - used for calculating bioclim variables
#******************************************************************************
# Get list of monthly climate layers
clim_files_missing = c()
for(r in rcps){
  for(d in degs){
    eval(parse(text = paste0(
      "clim_files_mth_",r,"_",d," = list.files('Data/Spatial/Nbs-climate-data/climatology/",r,"/",d,"/')"
    )
    ))
    #Keep only .nc files
    eval(parse(text = paste0(
      "clim_files_mth_",r,"_",d," = clim_files_mth_",r,"_",d,"[grep('.nc',clim_files_mth_",r,"_",d,")]"
    )
    ))
    #Keep only files for which we have data for both monthly and annual means
    names_mods = data_avail %>%
      filter(rcp == r & deg == as.numeric(d)) %>%
      mutate(string = paste0(global_model,'_historical-',r,'_',regional_model)) %>%
      pull(string) #Get strings with climate scenario names to search for
    if(length(names_mods)>0){
      eval(parse(text = paste0(
        "clim_files_mth_",r,"_",d," = map(names_mods, str_subset, string = clim_files_mth_",r,"_",d,") %>% reduce(c)"
      )
      ))
      
      
      
      file_patterns = map(names_mods, function(x) paste0(clim_vars_ann,'yearmean_', x)) %>%
        reduce(c)
      file_patterns
      missing_files_rcp_deg = file_patterns[which(is.na(sapply(file_patterns, FUN = function(p) 
        grep(p, x = clim_files_ann_rcp45_1.0))))]
      if(length(missing_files_rcp_deg)>0){
        clim_files_missing = c(clim_files_missing, missing_files_rcp_deg)
      }
    }
  }
}


# Get monthly raster stacks for each RCM and RCP scenario
# Get raster stacks for each RCM and RCP scenario
for(r in rcps){
  for(d in degs){
    #Get climate model data available for particular RCP-degree combination
    clim_mods_avail = data_avail %>%
      filter(rcp == r, deg == as.numeric(d))
    #Only do below if there models available
    if(nrow(clim_mods_avail)>0){
      #Get all climate file names for particular RCP-degree combination
      clim_fnames = eval(parse(text = paste0('clim_files_mth_', r,'_', d)))
      #Loop through clim_mods_avail and get available climate file names
      for(s in 1:nrow(clim_mods_avail)){
        clim_fnames_s = 
          clim_fnames[grep(
            pattern = 
              paste0(clim_mods_avail$global_model[s],'_historical-',r,'_',clim_mods_avail$regional_model[s]),
            x = clim_fnames
          )]
        
        #Create raster stack. Give name based on scenario name
        eval(parse(text = 
                     paste0('env_mth_',gsub(pattern = '-', replacement = '_', x = clim_mods_avail$scenario[s]),'_',r,'_',d, "= rcm_stack_fn(ann_or_mth = 'climatology', r, d, clim_fnames_s)")
        ))
      }
    }
  }
}

# List of available monthly raster stacks
env_stacks_mth = ls() %>%
  str_subset("env_mth") %>% as.data.frame() %>% 
  pull(.)


raster_list <- env_stacks_mth  # Replace with your actual list of raster stacks

# Initialize an empty data frame to store the results
max_values_df <- data.frame()

# Loop through each raster stack
for (i in seq_along(raster_list)) {
  
  # Extract the current stack
  r_stack <- eval(parse(text=raster_list[i]))
  
  # Get the names of the individual rasters in the stack
  raster_names <- names(r_stack)
  
  # Compute the max values for each raster in the current stack
  max_values <- global(r_stack, fun = "max", na.rm = TRUE)
  
  # Create a data frame with the max values and raster names
  stack_df <- data.frame(raster_name = raster_names, max_value = max_values[,1])
  
  # Add the stack ID as a column for reference (optional)
  stack_df$stack_id <- paste0("Stack_", i)
  
  # Bind the current stack's max values to the final data frame
  max_values_df <- bind_rows(max_values_df, stack_df)
}

# Group by raster names and compute the maximum across stacks
final_maxs <- max_values_df %>%
  group_by(raster_name) %>%
  summarise(max_across_stacks = max(max_value, na.rm = TRUE))

# Display the final result
print(final_maxs, n = Inf)





# Calculate Bioclim variables using biovars function from dismo
for(r in 1:nrow(env_stacks_mth)){
  print(round(c(r/nrow(env_stacks_mth)),2))
  try({
    eval(parse(text = 
                 paste0(
                   "rst =",env_stacks_mth[r,])
    ))
    # Get separate stacks for rainfall, tmin and tmax         
    stack_rain = raster::stack(rst[[grep('Rainf',names(rst))]])
    stack_tmin = raster::stack(rst[[grep('Tairmin',names(rst))]])
    stack_tmax = raster::stack(rst[[grep('Tairmax',names(rst))]])
    # Calculate bioclim rasters
    eval(parse(text = 
                 paste0(
                   gsub('env_mth_',replacement = 'bio_', env_stacks_mth[r,]),
                   " = rast(biovars(stack_rain, stack_tmin, stack_tmax))"
                 )
    ))
    rm(stack_rain, stack_tmin, stack_tmax)
  })
}
    
# List of available bioclim raster stacks
bio_stacks = ls() %>%
  str_subset("bio_") %>% as.data.frame()


#******************************************************************************
# SoilGrids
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

# Resample to resolution of other environmental rasters
soil_ph = rast("Data/Spatial/SoilGrids/SoilGrids_ph.tif")
soil_ph = resample(soil_ph, env_stack_ann_rcp45_bsl_rcm1, filename='Data/Spatial/SoilGrids/soil_ph_CORDEX.tif', overwrite = T)
soil_clay = rast("Data/Spatial/SoilGrids/SoilGrids_clay.tif")
soil_clay = resample(soil_clay, env_stack_ann_rcp45_bsl_rcm1, filename='Data/Spatial/SoilGrids/soil_clay_CORDEX.tif', overwrite = T)
soil_silt = rast("Data/Spatial/SoilGrids/SoilGrids_silt.tif")
soil_silt = resample(soil_silt, env_stack_ann_rcp45_bsl_rcm1, filename='Data/Spatial/SoilGrids/soil_silt_CORDEX.tif', overwrite = T)
soil_bd = rast("Data/Spatial/SoilGrids/SoilGrids_bd.tif")
soil_bd = resample(soil_bd, env_stack_ann_rcp45_bsl_rcm1, filename='Data/Spatial/SoilGrids/soil_bd_CORDEX.tif', overwrite = T)

# Create stack of resampled soil variables
soil_stack = rast(c('Data/Spatial/SoilGrids/soil_ph_CORDEX.tif', 'Data/Spatial/SoilGrids/soil_clay_CORDEX.tif', 'Data/Spatial/SoilGrids/soil_silt_CORDEX.tif', 'Data/Spatial/SoilGrids/soil_bd_CORDEX.tif'))

# Join bioclim variables with annual mean CORDEX climate variables and soil variables
for(b in 1:nrow(bio_stacks)){
  print(round(c(r/nrow(bio_stacks)),2))
  stack_name = gsub(pattern = 'bio_mth_', replacement = '', x = bio_stacks[b,]) #Get name of stack
  #Join stacks
  eval(parse(text = paste0(
    "env_stack_",stack_name," = rast(list(env_ann_",stack_name,", bio_mth_",stack_name,", soil_stack))"
  )))
  # Write stack to file
  eval(parse(text = paste0(
    "writeRaster(env_stack_",stack_name," , 'Output/Predictors/env_stack_",stack_name,".tif', overwrite = T)"
  )))
}


#******************************************************************************
# Create raster with common NA cells across all rasters within a stack
#******************************************************************************
rastNAstack = rast("Output/Predictors/env_stack_CCCma_CanRCM4.r2_CCCma_CanESM2.r1i1p1_rcp45_1.0.tif") #Just use the first stack
rastNA = terra::app(rastNAstack, mean, na.rm = F) #Calculate the "mean" of each pixel across all rasters (will be 0 for non-NA pixels and NA for any pixel that is NA for any of the rasters)
plot(rastNA)
#Now change non-NA values to "ID values" for identifying duplicate occurrences among raster pixels
rastNA[!is.na(rastNA)] = 1:ncell(rastNA[!is.na(rastNA)]) #Assign each pixel a unique number ID
writeRaster(rastNA, "Output/rastNA.tif", overwrite = T)
