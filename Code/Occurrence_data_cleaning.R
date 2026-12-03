###################################################################################
#### Occurrence data cleaning ####
###################################################################################
library(CoordinateCleaner)
library(rnaturalearth)
library(tidyverse)
library(sf)
library(terra)

# Get NA raster for removing occurrences with no environmental data
rastNA = rast("Output/rastNA.tif")

# Get list of GBIF species files
spp_files = list.files("Data/GBIF/GBIF_species/")
spp_files = spp_files[spp_files!="NA_NA"]
gbif_spp = spp_files %>% 
  gsub(pattern = "\\.csv$", replacement = "") %>% # Remove the file extension
  gsub(pattern = "_", replacement = " ")        # Replace underscores with spaces

# Get BIEN data
bien = read.csv('Data/BIEN/BIEN_occurrences.csv')
# Get list of BIEN species
bien_spp = bien %>% 
  distinct(scrubbed_species_binomial) %>% 
  arrange(scrubbed_species_binomial) %>% 
  pull(scrubbed_species_binomial)

# Get list of combined species
spp_list = data.frame(
  species = c(gbif_spp, bien_spp),
  source = c(rep('gbif',length(gbif_spp)), rep('bien',length(bien_spp)))
  ) %>% 
  arrange(species)

# Get shapefile for countries and urban areas fron naturalearth
# ne_download(
#   scale = 50,
#   type = "countries",
#   destdir = "Data/Spatial/"
# )
shp_urban = st_read("Data/Spatial/ne_50m_urban_areas.shp")

# Create list to store the number of occurrences for each species
summ_occ_cleaned = list()

# Loop through species
for(s in 1:length(unique(spp_list$species))){ 
  print(s)
  sp = unique(spp_list$species)[s]
  # Filename
  sp_file = sp %>%
    gsub(pattern = " ", replacement = "_") %>%  # Replace spaces with underscores
    paste0(".csv")                              # Append .csv extension
  
  #******************************************************************************
  ### Get occurrence data ####
  #******************************************************************************
  
  if(sp %in% gbif_spp){
    # Read in GBIF occurrences
    occ_sp = read.csv(paste0("Data/GBIF/GBIF_species/", sp_file)) %>% 
      dplyr::select(!c(scientificName, countryCode, locality, basisOfRecord, issue)) %>% #Remove unwanted column
      mutate(gbifID = as.character(gbifID),
             source = 'GBIF')
  }
  
    
  # If species in both GBIF and BIEN, check if there are BIEN occurrences and 
  # add to GBIF occurrences
  if(sp %in% bien_spp & sp %in% gbif_spp){
    occ_sp_bien = bien %>% 
      filter(scrubbed_species_binomial == sp)
    occ_sp = occ_sp %>% bind_rows(
      data.frame(gbifID = paste0('BIEN',1:nrow(occ_sp_bien)),
                 species = occ_sp_bien$scrubbed_species_binomial,
                 # countryCode = 'Unknown',
                 # locality = NA,
                 decimalLatitude = occ_sp_bien$latitude,
                 decimalLongitude = occ_sp_bien$longitude,
                 coordinateUncertaintyInMeters = NA,
                 year = as.numeric(format(as.Date(occ_sp_bien$date_collected, 
                                                  format = "%Y-%m-%d"), "%Y")),
                 # basisOfRecord = 'PRESERVED_SPECIMEN',
                 # issue = NA
                 source = ifelse(occ_sp_bien$datasource=='GBIF', 'BIEN_GBIF', 'BIEN')
                 )
    )
  }
  
  # If species only in BIEN
  if(sp %in% bien_spp & !sp %in% gbif_spp){
    occ_sp_bien = bien %>% 
      filter(scrubbed_species_binomial == sp)
    occ_sp = data.frame(
      gbifID = paste0('BIEN',1:nrow(occ_sp_bien)),
      species = occ_sp_bien$scrubbed_species_binomial,
      decimalLatitude = occ_sp_bien$latitude,
      decimalLongitude = occ_sp_bien$longitude,
      coordinateUncertaintyInMeters = NA,
      year = as.numeric(format(as.Date(occ_sp_bien$date_collected, 
                                       format = "%Y-%m-%d"), "%Y")),
      source = ifelse(occ_sp_bien$datasource=='GBIF', 'BIEN_GBIF', 'BIEN')
    )
  }
  
  #Remove any duplicated occurrences
  occ_sp = occ_sp %>%
    group_by(decimalLatitude, decimalLongitude) %>%
    filter(source == "GBIF" | n() == 1) %>%  # Keep "GBIF" rows or unique rows
    ungroup()
  
  #******************************************************************************
  ### Correct some points in the sea/water/no data and remove others ####
  #******************************************************************************
  
  if(nrow(occ_sp)>20){
    # Rename lon and lat
    occ_sp = occ_sp %>% rename(lon = decimalLongitude, lat = decimalLatitude)
    
    #Get cell IDs of occurrences with no environmental data
    occ_NA = terra::extract(rastNA, cbind(occ_sp$lon, occ_sp$lat), cells = T) 
    if(any(!is.na(occ_NA$cell))){
      #Add these to occ dataset
      occ_sp$cellID = occ_NA$cell
      #Find occurrences that do not have environmental data
      occ_NA = occ_NA %>%
        filter(is.na(mean)) 
      if(nrow(occ_NA)>0){
        #Get all adjacent cells for above occurrences
        new_cells = as.data.frame(adjacent(rastNA, cells = occ_NA$cell, directions = 'queen', pairs = T))
        if(ncol(new_cells)<1){
          #Remove any cells for which there is no environmental data
          new_cells = new_cells %>%
            mutate(env = terra::extract(rastNA, new_cells$to)) %>%
            filter(!is.na(env))
          if(nrow(new_cells)>0){
            #Add matching new adjacent cells to original cells
            occ_NA$new_cell = new_cells$to[match(occ_NA$cell, new_cells$from)]
            #Remove unmatched occurrences
            occ_NA = occ_NA %>% filter(!is.na(new_cell))
            #Add new coordinates to cleaning dataset
            new_coords = as.data.frame(xyFromCell(rastNA, occ_NA$new_cell))
            if(nrow(new_coords)>0){
              occ_sp$lon[match(occ_NA$cell, occ_sp$cellID)] = new_coords$x
              occ_sp$lat[match(occ_NA$cell, occ_sp$cellID)] = new_coords$y
            }
          }
        }
      }
    }
  }
  
  
  
  if(nrow(occ_sp)>20){

    # Remove points with zero coordinates, zero latitude and longitude
    occ_sp = occ_sp %>% filter(lon!=0 & lat!=0)
    
    # Remove points with no environmental data (e.g., in water)
    if(nrow(occ_sp)>0){
      occNA = terra::extract(rastNA, cbind(occ_sp$lon, occ_sp$lat))
      occ_sp = occ_sp[!is.na(occNA),]
    }
    
    
    #******************************************************************************
    #### Clean using CoordinateCleaner ####
    #******************************************************************************
    if(nrow(occ_sp)>0){
      try({
        occ_sp_clean = clean_coordinates(x = occ_sp, lon = "lon", lat = "lat",
                                         countries = NULL, 
                                         species = "species",
                                         tests = c("capitals", "centroids", 
                                                   "equal", "gbif", "institutions", "urban"),
                                         urban_ref = shp_urban)
        # summary(occ_sp_clean)
      })
      if(exists("occ_sp_clean")){
        # Remove equal lat and lon, points in capital cities, centroids, urban areas and points at herbaria/institutions
        occ_sp_clean = occ_sp_clean %>% filter(.equ, .cap, .cen, .urb, .inst)
      } else { #If for some reason the urban clean did not work
        occ_sp_clean = clean_coordinates(x = occ_sp, lon = "lon", lat = "lat",
                                         countries = NULL, 
                                         species = "species",
                                         tests = c("capitals", "centroids", 
                                                   "equal", "gbif", "institutions"),
                                         country_ref = shp_countries,
                                         urban_ref = shp_urban)
        occ_sp_clean = occ_sp_clean %>% filter(.equ, .cap, .cen, .inst)
      }
    } else {
      occ_sp_clean = occ_sp
    }
    
    
    #******************************************************************************
    #### Remove records older than 1950 ####
    #******************************************************************************
    if(nrow(occ_sp_clean)>0){
      occ_sp_clean = occ_sp_clean %>% filter(year > 1950)
    }
    
    
    #******************************************************************************
    ### Remove coordinates with low precision, i.e. those rounded to quarter degree resolution ####
    #******************************************************************************
    # Check for rounding of coordinates
    if(nrow(occ_sp_clean)>0){
      round.25 = seq(0,.75,0.25)
      xm = occ_sp_clean$lon - floor(occ_sp_clean$lon)
      ym = occ_sp_clean$lat - floor(occ_sp_clean$lat)
      occ_sp_clean = occ_sp_clean[!c(xm%in%round.25 | ym%in%round.25),]
    }
    
    #Remove coordinates with spatial uncertainty greater than environmental raster resolution (0.25 def ~ 28 km)
    if(nrow(occ_sp_clean)>0){
      occ_sp_clean = occ_sp_clean %>% filter(coordinateUncertaintyInMeters < 28000 | is.na(coordinateUncertaintyInMeters))
    }
    
    
    #******************************************************************************
    #### Save cleaned data ####
    #******************************************************************************
    # Select only necessary columns for species of interest
    occ_sp_write = occ_sp_clean %>%
      dplyr::select(lon, lat, species, gbifID)
    rm(occ_sp_clean)
    
    # Write to CSV
    if(nrow(occ_sp_write)>0){
      write.csv(occ_sp_write, paste0("Output/Occurrences/",sp_file), row.names = F)
    }
    
    # Write summary of number of occurrences
    summ_occ_cleaned[[sp]] = data.frame(spp_file = sp_file, num_occ = nrow(occ_sp_write))
    summ_occ_cleaned_df = as.data.frame(do.call(rbind, summ_occ_cleaned))
    
    #Write to CSV
    write.csv(summ_occ_cleaned_df, "Output/Summary_occurrences_cleaning.csv", row.names = F)
    
  } else {
    # Write summary of number of occurrences
    summ_occ_cleaned[[sp]] = data.frame(spp_file = sp_file, num_occ = nrow(occ_sp))
    summ_occ_cleaned_df = as.data.frame(do.call(rbind, summ_occ_cleaned))
    
    #Write to CSV
    write.csv(summ_occ_cleaned_df, "Output/Summary_occurrences_cleaning.csv", row.names = F)
  }
  
  if(exists('occ_sp')){rm(occ_sp)}
  
  Sys.sleep(0.1)
}



#******************************************************************************
#### Occurrence data - get non-duplicated counts within study region ####
#******************************************************************************
library(dplyr)
library(terra)

# Get list of species files
spp_files = list.files("Output/Occurrences/")

# Read in summary of occurrence counts
summ_occ_cleaned_df = read.csv("Output/Summary_occurrences_cleaning.csv")
names(summ_occ_cleaned_df)
summ_occ_cleaned_df$num_occ_nodup = NA # New column for storing non-duplicated counts in study region

# Read in an environmental raster to get study region
rastNA = rast("Output/rastNA.tif")

# Loop through species
for(sp in 1:length(spp_files)){

  print(sp)

  # Read in species occurrences
  occ_sp = read.csv(paste0("Output/Occurrences/",spp_files[sp]))

  # # Extract values from environmental raster for occurrences
  # occ_sp$num_occ_nodup = terra::extract(rastNA, cbind(occ_sp$lon, occ_sp$lat))
  # occ_sp$num_occ_nodup = ifelse(!is.na(occ_sp$in_sregion), 1, 0)
  # Extract IDs for occurrences
  pres_ids = terra::extract(rastNA, cbind(occ_sp$lon, occ_sp$lat))$mean
  # Remove duplicates
  num_occ_nodup = nrow(occ_sp[!duplicated(pres_ids) & !is.na(pres_ids),])

  # Calculate count of occurrences in the study region and add to the summary
  summ_occ_cleaned_df$num_occ_nodup[summ_occ_cleaned_df$spp_file==spp_files[sp]] = num_occ_nodup
}

# Write to CSV
write.csv(summ_occ_cleaned_df, "Output/Summary_occurrences_cleaning.csv", row.names = F)

# Get count of species with enough occurrences (>20)
summ_occ_cleaned_df %>%
  filter(!is.na(num_occ_nodup) & num_occ_nodup>20) %>%
  summarise(num_spp = n())


#******************************************************************************
## Model domain extent
#******************************************************************************
# We developed SDMs using occurrence data from both of species native and invaded ranges (Supplementary Data 1 and 2) in order to avoid underestimating a species' entire niches, because alien terrestrial animals can occupy novel realised niches in new ranges64,65,66.
# <https://www.nature.com/articles/s41467-020-16719-2>
# 
# Hill, M. P., Gallardo, B.
# & Terblanche, J. S. A global assessment of climatic niche shifts and human influence in insect invasions.
# Glob.
# Ecol.
# Biogeogr.
# 26, 679--689 (2017).
# 
# Early, R.
# & Sax, D. F. Climatic niche shifts between species' native and naturalized ranges raise concern for ecological forecasts during invasions and climate change.
# Glob.
# Ecol.
# Biogeogr.
# 23, 1356--1365 (2014).
# 
# Li, Y. M., Liu, X., Li, X. P., Petitpierre, B.
# & Guisan, A. Residence time, expansion toward the equator in the invaded range and native range size matter to climatic niche shifts in non-native species.
# Glob.
# Ecol.
# Biogeogr.
# 23, 1094--1104 (2014).

# Creating a "bias grid" for background sampling
######################################################################

# Read in summary of occurrence counts
summ_occ_cleaned_df = read.csv("Output/Summary_occurrences_cleaning.csv")

# Get list of species with enough occurrences (>20)
spp_maxent = summ_occ_cleaned_df %>%
  filter(!is.na(num_occ_nodup) & num_occ_nodup>20)
write.csv(spp_maxent, "Output/spp_maxent.csv", row.names = F)

#Read in ID raster
rastNA = rast("Output/rastNA.tif")

#******************************************************************************
#### Get background grid weighted by number of occurrences of all taxa ####
#******************************************************************************
# Make a raster of zeroes that will become the weighted grid to sample background points
rast_back = rastNA
rast_back[!is.na(rast_back)] = 0
# Loop through species files and get counts per pixel
for(sp in 1:nrow(spp_maxent)){
  # Read in species occurrence file
  sp_occ = read.csv(paste0("Output/Occurrences/",spp_maxent$spp_file[sp]))
  # Get the cell index for each point and make a table
  count_occs_rast = table(terra::cellFromXY(rast_back, cbind(sp_occ$lon, sp_occ$lat)))
  # Fill in the raster with the counts from the cell index
  rast_back[as.numeric(names(count_occs_rast))] = rast_back[as.numeric(names(count_occs_rast))] + as.numeric(count_occs_rast)
}

# Mask out NA cells
rast_back = mask(rast_back, mask = rastNA)
plot(rast_back)     

# Write raster
writeRaster(rast_back, "Output/rast_back.tif", overwrite = T)

