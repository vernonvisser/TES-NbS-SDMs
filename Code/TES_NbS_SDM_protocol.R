###################################################################################
## Initial setup
###################################################################################

# Create folders for storing code outputs
dir.create("Data/")
dir.create("Data/Spatial/")
dir.create("Output/")

#pacman allows easy load/install of packages 
if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, raster, dismo, terra)



###################################################################################
## Environmental predictor data
###################################################################################

# Get environmental layers

#----------------------------------------------------------
# CORDEX annual means
#----------------------------------------------------------

# Climate model names
clim_mods = c("CCCma-CanESM2",
              "CNRM-CERFACS-CNRM-CM5",
              "ICHEC-EC-EARTH",
              "MOHC-HadGEM2-ES",
              "MPI-M-MPI-ESM-LR",
              "IPSL-IPSL-CM5A-LR",
              "MIROC-MIROC5")

# Climate scenario names
clim_scen_fnames = c("rcp45-bsl",
                     "rcp85-bsl",
                     "rcp45-gwl1.5",
                     "rcp85-gwl1.5",
                     "rcp45-gwl2.0",
                     "rcp85-gwl2.0",
                     "rcp85-gwl4.0")
clim_scen_names = c("rcp45_bsl",
                    "rcp85_bsl",
                    "rcp45_gwl1.5",
                    "rcp85_gwl1.5",
                    "rcp45_gwl2.0",
                    "rcp85_gwl2.0",
                    "rcp85_gwl4.0")


# Rename directories within climate data folder for each climate scenario
for(c in 1:length(clim_scen_fnames)){
  #Rename clim folder
  eval(parse(text = paste0(
    "file.rename(from = 'Data/Spatial/Nbs-climate-data/",clim_scen_fnames[c],"/clim/', to = 'Data/Spatial/Nbs-climate-data/",clim_scen_fnames[c],"/ann/')"
  )))
  #Rename sdm folder
  eval(parse(text = paste0(
    "file.rename(from = 'Data/Spatial/Nbs-climate-data/",clim_scen_fnames[c],"/sdm/', to = 'Data/Spatial/Nbs-climate-data/",clim_scen_fnames[c],"/mth/')"
  )))
}

# Get lists of climate layers for each climate scenario
for(c in 1:length(clim_scen_fnames)){
  eval(parse(text = paste0(
    "clim_files_ann_",clim_scen_names[c]," = list.files('Data/Spatial/Nbs-climate-data/",clim_scen_fnames[c],"/ann/')"
  )
  ))
  #Keep only .nc files
  eval(parse(text = paste0(
    "clim_files_ann_",clim_scen_names[c]," = clim_files_ann_",clim_scen_names[c],"[grep('.nc',clim_files_ann_",clim_scen_names[c],")]"
  )
  ))
}


# Function to create raster stacks for each RCM and RCP scenario
rcm_stack_fn = function(clim_scen_fname, clim_scen_name,ann_or_mth, rcm_num){
  #clim_scen_fname = one of clim_scen_fnames
  #clim_scen_name = one of clim_scen_names
  #ann_or_mth = 'ann' for annual raster and 'mth' for monthly rasters
  #rcm_num corresponds to position of RCM names in "clim_mods" object
  rast_stack = rast(
    paste0("Data/Spatial/Nbs-climate-data/",clim_scen_fname,"/",ann_or_mth,"/",
           eval(parse(text=paste0("clim_files_",ann_or_mth,"_",
                                  clim_scen_name,"[grep(clim_mods[rcm_num],clim_files_",ann_or_mth,"_",clim_scen_name,")]")
           ))
    )
  )
  return(rast_stack)
} 

# Get raster stacks for each RCM and RCP scenario
for(c in 1:length(clim_scen_names)){
  for(g in 1:7){
    try({
      eval(parse(text = 
                   paste0(
                     "env_stack_ann_",clim_scen_names[c],"_rcm",g,"= rcm_stack_fn(clim_scen_fname ='",clim_scen_fnames[c],"', clim_scen_name ='",clim_scen_names[c],"', ann_or_mth = 'ann', rcm_num =",g,")"
                   )
      ))
    })
  }
}
#There will be some errors because there is no data for three RCMs for rcp45 (rcm4, rcm6, rcm7), no data for rcp45 gwl4.0, and for rcp85 gwl4 only six models reached 4 degrees so missing the one model that did not reach 4 degrees (rcm7)

# List of available raster stacks
env_stacks = ls() %>%
  str_subset("env_stack_ann_rcp")


#--------------------------------------------------------------
# CORDEX monthly means - used for calculating bioclim variables
#--------------------------------------------------------------
# Get list of monthly climate layers
for(c in 1:length(clim_scen_fnames)){
  eval(parse(text = paste0(
    "clim_files_mth_",clim_scen_names[c]," = list.files('Data/Spatial/Nbs-climate-data/",clim_scen_fnames[c],"/mth/')"
  )
  ))
  #Keep only .nc files
  eval(parse(text = paste0(
    "clim_files_mth_",clim_scen_names[c]," = clim_files_mth_",clim_scen_names[c],"[grep('.nc',clim_files_mth_",clim_scen_names[c],")]"
  )
  ))
}


# Get monthly raster stacks for each RCM and RCP scenario
for(c in 1:length(clim_scen_names)){
  for(g in 1:7){
    try({
      eval(parse(text = 
                   paste0(
                     "env_stack_mth_",clim_scen_names[c],"_rcm",g,"= rcm_stack_fn(clim_scen_fname ='",clim_scen_fnames[c],"', clim_scen_name ='",clim_scen_names[c],"', ann_or_mth = 'mth', rcm_num =",g,")"
                   )
      ))
    })
  }
}
#There will be some errors because there is no data for three RCMs for rcp45 (rcm4, rcm6, rcm7), no data for rcp45 gwl4.0, and for rcp85 gwl4 only six models reached 4 degrees so missing the one model that did not reach 4 degrees (rcm7)


# List of available monthly raster stacks
env_mth_stacks = ls() %>%
  str_subset("env_stack_mth") %>% as.data.frame()


# Calculate Bioclim variables using biovars function from dismo
for(c in 1:length(clim_scen_names)){
  for(g in 1:7){
    try({
      eval(parse(text = 
                   paste0(
                     "rst = env_stack_mth_",clim_scen_names[c],"_rcm",g
                   )
      ))
      # Get separate stacks for rainfall, tmin and tmax         
      stack_rain = stack(rst[[grep('Rainf',names(rst))]])
      stack_tmin = stack(rst[[grep('Tairmin',names(rst))]])
      stack_tmax = stack(rst[[grep('Tairmax',names(rst))]])
      # Calculate bioclim rasters
      eval(parse(text = 
                   paste0(
                     "bio_stack_",clim_scen_names[c],"_rcm",g," = biovars(stack_rain, stack_tmin, stack_tmax)"
                   )
      ))
      rm(stack_rain, stack_tmin, stack_tmax)
    })
  }
}


# List of available bioclim raster stacks
bio_stacks = ls() %>%
  str_subset("bio_stack_")


#----------------------------------------------------------
# SoilGrids
#----------------------------------------------------------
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

# Function to add soil data to climate raster stacks
add_soil_fn = function(stack_name){
  soil_stack = rast(c('Data/Spatial/SoilGrids/soil_ph_CORDEX.tif', 'Data/Spatial/SoilGrids/soil_clay_CORDEX.tif', 'Data/Spatial/SoilGrids/soil_silt_CORDEX.tif', 'Data/Spatial/SoilGrids/soil_bd_CORDEX.tif'))
  new_stack = rast(list(stack_name, soil_stack))
  return(new_stack)
}

# Join bioclim variables with raw CORDEX climate variables and soil variables
for(b in 1:length(bio_stacks)){
  rcp_period_rcm = str_split_i(bio_stacks[b], 'bio_stack_', 2) #Get name of stack
  #Join stacks
  eval(parse(text = paste0(
    "env_stack_",rcp_period_rcm," = rast(list(env_stack_ann_",rcp_period_rcm,", rast(bio_stack_",rcp_period_rcm,"), soil_stack))"
  )))
  # Write stack to file
  eval(parse(text = paste0(
    "writeRaster(env_stack_",rcp_period_rcm," , 'Output/Predictors/env_stack_",rcp_period_rcm,".tif', overwrite = T)"
  )))
}


# Create raster with common NA cells across all rasters within a stack
rastNA = env_stack_rcp45_bsl_rcm1[[1]]
rastNA[!is.na(rastNA)] = 0 #Change all non-NA pixels to 0
rastNA = terra::app(rastNA, mean, na.rm = F) #Calculate the "mean" of each pixel across all rasters (will be 0 for non-NA pixels and NA for any pixel that is NA for any of the rasters)
plot(rastNA)
#Now change non-NA values to "ID values" for identifying duplicate occurrences among raster pixels
rastNA[!is.na(rastNA)] = 1:ncell(rastNA[!is.na(rastNA)]) #Assign each pixel a unique number ID
writeRaster(rastNA, "Output/rastNA.tif", overwrite = T)






###################################################################################
## Occurrence data download and cleaning
###################################################################################
# Ocurrence data download from GBIF
user = "vervis" # GBIF user name
pwd = "9krZQ5gFYeH!bzA" # GBIF password
email = "vervis@gmail.com" # Your email

library(rgbif)

# Set up your username etc., which will be needed later
# user = "" # GBIF user name
# pwd = "" # GBIF password
# email = "" # Your email

#Get species list
sppList = read.csv("Output/Species_list/Combined_list.csv")
sppList$genus = unlist(lapply(strsplit(sppList$name, split = " "), "[", 1))
sppList$spEpithet = unlist(lapply(strsplit(sppList$name, split = " "), "[", 2))

# Get GBIF species keys
gbif_species_keys = sppList %>%
  pull("name") %>%
  name_backbone_checklist()  %>% # Match to backbone
  filter(!matchType == "NONE") %>% # Get only matched names
  pull(usageKey) # Get the gbif specieskeys

# Create GBIF download using matched gbif_species_keys from above 
downloadSetup = occ_download(
  pred_in("speciesKey", gbif_species_keys),
  pred_in("basisOfRecord", c('PRESERVED_SPECIMEN','HUMAN_OBSERVATION','OBSERVATION','MACHINE_OBSERVATION')),
  pred("hasCoordinate", TRUE),
  pred("hasGeospatialIssue", FALSE),
  pred_gte("year", 1950),
  format = "SIMPLE_CSV",
  user = user,pwd = pwd,email = email
)

# We can now look at the download key
downloadSetup

# Save citation
writeLines(attr(downloadSetup, "citation"), "Data/GBIF/GBIF_download_citation.txt")

# Take a look and see if our download is ready and see metadata associated with it
occ_download_meta(key = "0142651-230224095556074")

# Download the dataset from GBIF to a folder you choose
occurrences = occ_download_get(key = "0142651-230224095556074", path = "Data/GBIF/", overwrite = TRUE) 

# Unzip the downloaded data
unzip("Data/GBIF/0142651-230224095556074.zip", exdir="Data/GBIF/")



###################################################################################
# GBIF occurrence data splitting into separate files per species
###################################################################################
library(LaF)

# Get column names of the GBIF download file
hdr = scan('Data/GBIF/0142651-230224095556074.csv', sep='\t', what='character', skip=0, nlines=1, fill=T)

#Create new file with " replaced by '
#Open the input and output files
conin <- file('Data/GBIF/0142651-230224095556074.csv', "rt")
conout <- file("Data/GBIF/GBIFdata.csv", "wt")
# we will be reading blocks of data: number of lines read:
blocksize <- 1E6
while(TRUE) {
  lines <- readLines(conin, n=blocksize)
  # replace '"' by '', using fixed=TRUE is much faster
  lines <- gsub('\"', '', lines, fixed=TRUE)
  # write the lines without the '"' to the output connection
  writeLines(lines, conout)
  # test to see if we have reached the end of the file; if so quit loop
  if (length(lines) < blocksize) break;
}
close(conin)
close(conout)

# Use LaF to open connection to GBIF download file
# Check a few lines
scan('Data/GBIF/0142651-230224095556074.csv', sep='\t', what='character', skip=1237, nlines=1, fill=T, quote = "")
scan('Data/GBIF/GBIFdata.csv', sep='\t', what='character', skip=2, nlines=1, fill=T, quote = "")
# Open us LaF
datlaf = laf_open_csv('Data/GBIF/GBIFdata.csv', 
                      column_types = c('string','string','string','string','string','string','string','string','string',
                                       'string','string','string','string','string','string','string',
                                       'string','string','string','string','string','string','string','string',
                                       'string','string','string','string','string','string','string','string',
                                       'string','string','string','string','string','string','string','string',
                                       'string','string','string','string','string','string','string','string','string',
                                       'string'),
                      column_names=hdr,
                      sep='\t', skip=1, ignore_failed_conversion=T)

#Loop to read in data from GBIFdata.csv and write to separate files for each species
sub = 1
while(TRUE){
  print(sub)
  #Read in subset of the GBIF file
  subDat = datlaf[c(1+c(sub-1)*50000):c(sub*50000),c(1,10,13,16,17,22,23,24,33,36,50)]
  sub = sub + 1
  #Test to see if there are any remaining rows, else end loop
  if (nrow(subDat)==0) break;
  #Get vector of unique species names
  spp = unique(subDat$species)
  #Split into genera and species epithets
  genera = unname(unlist(sapply(spp, function(x) lapply(strsplit(as.character(x), split=' '),'[',1))))
  spEpithets = unname(unlist(sapply(spp, function(x) lapply(strsplit(as.character(x), split=' '),'[',2))))
  
  #Get list of CSVs already written for species
  sppFiles = list.files("Data/GBIF/GBIF_species")
  
  #Loop through species and write data to CSV for each species
  for(s in 1:length(spp)){
    spFileName = paste0(genera[s],"_",spEpithets[s],".csv")
    spDat = subDat[subDat$species==spp[s],]
    if(spFileName%in%sppFiles){
      write.table(spDat, paste0("Data/GBIF/GBIF_species/",spFileName), 
                  sep = ",", col.names = !file.exists(paste0("Data/GBIF/GBIF_species/",spFileName)), 
                  append = T, row.names=F)
    } else {
      write.csv(spDat, paste0("Data/GBIF/GBIF_species/",spFileName), row.names=F) 
    }
  }
}



###################################################################################
# Occurrence data cleaning
###################################################################################
library(CoordinateCleaner)
library(countrycode)
library(biogeo)
library(rnaturalearth)

# Create ID raster for identifying duplicate points within pixels
envNA = raster("Data/Spatial/rastNA.tif")
rastID = envNA
rastID[!is.na(rastID)] = 1:ncell(rastID[!is.na(rastID)])

# Get list of species files
spp_files = list.files("Data/GBIF/GBIF_species/")
spp_files = spp_files[spp_files!="NA_NA"]

# Get shapefile for countries and urban areas fron naturalearth
ne_download(
  scale = 50,
  type = "countries",
  destdir = "Data/Spatial/"
)
shp_countries = shapefile("Data/Spatial/ne_50m_admin_0_countries.shp")
names(shp_countries)[names(shp_countries)=="ISO_A3"] = "iso_a3"
ne_download(
  scale = 50,
  type = "urban_areas",
  destdir = "Data/Spatial/"
)
shp_urban = shapefile("Data/Spatial/ne_50m_urban_areas.shp")

# Create list to store the number of occurrences for each species
summ_occ_cleaned = list()

# Loop through species
for(sp in 1:length(spp_files)){ 
  print(sp)
  # Read in occurrences
  occ_sp = read.csv(paste0("Data/GBIF/GBIF_species/",spp_files[sp]))
  
  if(nrow(occ_sp)>20){
    # Rename lon and lat
    occ_sp = occ_sp %>% rename(lon = decimalLongitude, lat = decimalLatitude)
    
    # Points with zero coordinates, zero latitude and longitude
    occ_sp = occ_sp %>% filter(lon!=0 & lat!=0)
    
    # Points in the sea
    if(nrow(occ_sp)>0){
      occNA = extract(envNA, cbind(occ_sp$lon, occ_sp$lat))
      occ_sp = occ_sp[!is.na(occNA),]
    }
    
    # Set up data for cleaning using CoordinateCleaner
    if(nrow(occ_sp)>0){
      if(any(is.na(occ_sp$countryCode))){
        occ_sp$countryCode[is.na(occ_sp$countryCode)] = "NAM" 
      } else {
        occ_sp$countryCode =  countrycode(occ_sp$countryCode, origin =  'iso2c', destination = 'iso3c') #Change country code to ISO3 format
      }
    }
    
    if(nrow(occ_sp)>0){
      try({
        occ_sp_clean = clean_coordinates(x = occ_sp, lon = "lon", lat = "lat",
                                         countries = "countryCode", 
                                         species = "species",
                                         tests = c("capitals", "centroids", "countries", 
                                                   "equal", "gbif", "institutions", "urban"),
                                         country_ref = shp_countries,
                                         urban_ref = shp_urban)
        # summary(occ_sp_clean)
      })
      if(exists("occ_sp_clean")){
        # Remove equal lat and lon, points in capital cities, centroids, urban areas and points at herbaria/institutions
        occ_sp_clean = occ_sp_clean %>% filter(.equ, .cap, .cen, .urb, .inst)
      } else {
        occ_sp_clean = clean_coordinates(x = occ_sp, lon = "lon", lat = "lat",
                                         countries = "countryCode", 
                                         species = "species",
                                         tests = c("capitals", "centroids", "countries", 
                                                   "equal", "gbif", "institutions"),
                                         country_ref = shp_countries,
                                         urban_ref = shp_urban)
        occ_sp_clean = occ_sp_clean %>% filter(.equ, .cap, .cen, .inst)
      }
    } else {
      occ_sp_clean = occ_sp
    }
    
    # Remove records older than 1950
    if(nrow(occ_sp_clean)>0){
      occ_sp_clean = occ_sp_clean %>% filter(year > 1950)
    }
    
    # Remove records with coordinate uncertainty larger than half environmental raster pixel size (10 arcmin) = 10*1.86/2 = 9.3 km ~ 10 km
    if(nrow(occ_sp_clean)>0){
      occ_sp_clean = occ_sp_clean %>% filter(coordinateUncertaintyInMeters < 10000 | is.na(coordinateUncertaintyInMeters))
    }
    
    # Check for rounding of coordinates
    if(nrow(occ_sp_clean)>0){
      occ_sp_coord_round = precisioncheck(occ_sp_clean, x = "lon", y = "lat", s=10, e=30)
      occ_sp_clean = occ_sp_coord_round %>% 
        filter(p10m==0 & p15m==0 & p20m==0 & p25m==0 & p30m==0)
      
      # Duplicate points
      dups = terra::extract(rastID, cbind(occ_sp_clean$lon, occ_sp_clean$lat))
      occ_sp_clean = occ_sp_clean[!duplicated(dups),]
    }
    
    
    # Select only necessary columns for species of interest
    occ_sp_write = occ_sp_clean %>%
      dplyr::select(lon, lat, species, gbifID, locality, countryCode, coordinateUncertaintyInMeters, year, basisOfRecord, issue)
    rm(occ_sp_clean)
    
    # Write to CSV
    if(nrow(occ_sp_write)>0){
      write.csv(occ_sp_write, paste0("Output/GBIF_cleaned/",spp_files[sp]), row.names = F)
    }
    
    # Write summary of number of occurrences
    summ_occ_cleaned[[sp]] = data.frame(spp_file = spp_files[sp], num_occ = nrow(occ_sp_write))
    summ_occ_cleaned_df = as.data.frame(do.call(rbind, summ_occ_cleaned))
    
    #Write to CSV
    write.csv(summ_occ_cleaned_df, "Output/Summary_occurrences_cleaning.csv", row.names = F)
    
  } else {
    # Write summary of number of occurrences
    summ_occ_cleaned[[sp]] = data.frame(spp_file = spp_files[sp], num_occ = nrow(occ_sp))
    summ_occ_cleaned_df = as.data.frame(do.call(rbind, summ_occ_cleaned))
    
    #Write to CSV
    write.csv(summ_occ_cleaned_df, "Output/Summary_occurrences_cleaning.csv", row.names = F)
  }
  
}



###################################################################################
# Occurrence data - get counts within study region
###################################################################################
library(dplyr)
library(terra)

# Get list of species files
spp_files = list.files("Output/GBIF_cleaned/")

# Read in summary of occurrence counts
summ_occ_cleaned_df = read.csv("Output/Summary_occurrences_cleaning.csv")
names(summ_occ_cleaned_df)
summ_occ_cleaned_df$num_occ_sregion = NA # New column for storing counts in study region

# Read in an environmental raster to get study region
rast_sregion = rast("Data/Spatial/Nbs-climate-data/rcp45-bsl/ann/huss_day_CCCma-CanRCM4.r2_historical-rcp45_CCCma-CanESM2.r1i1p1_AFR-44_19510101-20991231_bc_qdm_bsl_clim.nc")

# Loop through species
for(sp in 1:length(spp_files)){
  
  print(sp)
  
  # Read in species occurrences
  occ_sp = read.csv(paste0("Output/GBIF_cleaned/",spp_files[sp]))
  
  # Extract values from environmental raster for occurrences
  occ_sp$in_sregion = terra::extract(rast_sregion, cbind(occ_sp$lon, occ_sp$lat))
  occ_sp$in_sregion = ifelse(!is.na(occ_sp$in_sregion), 1, 0)
  
  # Calculate count of occurrences in the study region and add to the summary
  summ_occ_cleaned_df$num_occ_sregion[summ_occ_cleaned_df$spp_file==spp_files[sp]] = length(occ_sp$in_sregion[occ_sp$in_sregion==1])
}

# Write to CSV
write.csv(summ_occ_cleaned_df, "Output/Summary_occurrences_cleaning.csv", row.names = F)

# Get count of species with enough occurrences (>20)
summ_occ_cleaned_df %>%
  filter(!is.na(num_occ_sregion) & num_occ_sregion>20) %>%
  summarise(num_spp = n())


###################################################################################
## Model domain extent
###################################################################################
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
  filter(!is.na(num_occ_sregion) & num_occ_sregion>20)

#Read in ID raster
rastNA = rast("Output/rastNA.tif")

# Get background grid weighted by number of occurrences of all taxa
#------------------------------------------------------------------
# Make a raster of zeroes that will become the weighted grid to sample background points
rast_back = rastNA
rast_back[!is.na(rast_back)] = 0
# Loop through species files and get counts per pixel
for(sp in 1:nrow(spp_maxent)){
  # Read in species occurrence file
  sp_occ = read.csv(paste0("Output/GBIF_cleaned/",spp_maxent$spp_file[sp]))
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



###################################################################################
## Species distribution modelling using MaxEnt
###################################################################################
#Load (and install) packages
if(!"devtools" %in% installed.packages()) install.packages("devtools")
if(!"blockCV" %in% installed.packages())remotes::install_github("rvalavi/blockCV", 
                                                                dependencies = TRUE)
if(!"covsel" %in% installed.packages()) devtools::install_github("N-SDM/covsel", 
                                                                 dependencies = TRUE)
if(!"rmaxent" %in% installed.packages()) devtools::install_github('johnbaums/rmaxent', 
                                                                  dependencies = TRUE)
if(!"pacman" %in% installed.packages()) install.packages("pacman")
pacman::p_load(tidyverse, terra, sf, enmSdmX, covsel, blockCV, ENMeval,
               ggpubr, maps, dismo, cowplot, rmaxent, radiant.data)

######################################################################
# Maxent modelling
######################################################################
#---------------------------------------------------------
#Presence data organisation
#---------------------------------------------------------

# # Read in summary of occurrence counts
# summ_occ_cleaned_df = read.csv("Output/Summary_occurrences_cleaning.csv") %>%
#   filter(spp_file!="NA_NA.csv")
# 
# # Get list of species with enough occurrences (>20)
# spp_maxent = summ_occ_cleaned_df %>%
#   filter(!is.na(num_occ_sregion) & num_occ_sregion>20)
# 
# Read in ID raster
rastNA = rast("Output/rastNA.tif")

# Read in weighted grid raster
rast_back = rast("Output/rast_back.tif")
# 
# # Remove duplicate occurrences within raster pixels. Then recheck whether there are enough occurrences for modelling
# for(sp in 1:nrow(spp_maxent)){
#   # Get species occurrence data
#   pres = read.csv(paste0("Output/GBIF_cleaned/",spp_maxent$spp_file[sp]))
#   # Extract IDs for occurrences
#   pres_ids = terra::extract(rastNA, cbind(pres$lon, pres$lat)) 
#   # Remove duplicates
#   pres = pres[!duplicated(pres_ids) & !is.na(pres_ids),] 
#   # Change number of occurrences in study region
#   spp_maxent$num_occ_sregion[sp] = nrow(pres)
# }
# # Get list of species with enough occurrences (>20)
# spp_maxent = spp_maxent %>%
#   filter(!is.na(num_occ_sregion) & num_occ_sregion>20)    
# write.csv(spp_maxent, "Output/spp_maxent.csv", row.names = F)
spp_maxent = read.csv("Output/spp_maxent.csv")

# Get species names (and not file names)
spp_maxent$species = unlist(strsplit(spp_maxent$spp_file, split = ".csv"))

#---------------------------------------------------------
# Some initial setup
#---------------------------------------------------------
# Get prepPara function for setting maxent parameters
# Read in from GitHub
# devtools::source_url("https://raw.githubusercontent.com/shandongfx/nimbios_enm/master/Appendix2_prepPara.R")
# OR read from saved R file
source("Code/prepPara.R")

#RCM names
clim_mods = c("CCCma-CanESM2",
              "CNRM-CERFACS-CNRM-CM5",
              "MOHC-HadGEM2-ES",
              "ICHEC-EC-EARTH",
              "CMPI-M-MPI-ESM-LR",
              "IPSL-IPSL-CM5A-LR",
              "MIROC-MIROC5")

# Environmental predictor set names
env_pred_set_names = c("env_stack_rcp45_bsl",
                       "env_stack_rcp85_bsl",
                       "env_stack_rcp45_gwl1.5",
                       "env_stack_rcp85_gwl1.5",
                       "env_stack_rcp45_gwl2.0",
                       "env_stack_rcp85_gwl2.0",
                       "env_stack_rcp85_gwl4.0")

bsl_stacks = c( paste0("env_stack_", "rcp45_bsl_rcm", c(1,2,3,5)),
                paste0("env_stack_", "rcp85_bsl_rcm", 1:7)
)

# Sequence of regularisation parameters to test in Maxent
reg_params = c(0.5,1,2,3,4)
#https://onlinelibrary.wiley.com/doi/full/10.1111/geb.13639
#https://onlinelibrary.wiley.com/doi/full/10.1111/geb.13639 c(0.5,1,2,3,4)
#https://peerj.com/articles/13337/ seq(1,5,1)

# Maxent features to use
feats = "LQP"

#---------------------------------------------------------
# SDM loop
#---------------------------------------------------------
for(sp in 121:130){ #nrow(spp_maxent)
  # maxent_run = function(sp){
  #sp 78, b 11, reg_param 4
  #---------------------------------------------------------
  #Some initialisation stuff
  #---------------------------------------------------------
  # Get original names of species
  sp_name = spp_maxent$species[sp]
  
  results_list = list() #List for storing results
  
  #Create output directory for Maxent models
  if(!"Output/Maxent_models" %in% list.dirs("Output/")){dir.create("Output/Maxent_models/")}
  output_dir = paste0('Output/Maxent_models/',spp_maxent$species[sp])
  if(!file.exists(output_dir)){ dir.create(output_dir, showWarnings = FALSE, recursive = T) }
  
  #Create name of results output files
  results_folds_file = paste0(output_dir,"/SDM_folds_results.csv")
  results_file = paste0(output_dir,"/SDM_results.csv")
  
  # Get species occurrence data
  pres = read.csv(paste0("Output/GBIF_cleaned/",spp_maxent$spp_file[sp]))
  # Extract IDs for occurrences
  pres_ids = terra::extract(rastNA, cbind(pres$lon, pres$lat)) 
  # Remove duplicates
  pres = pres[!duplicated(pres_ids) & !is.na(pres_ids),] 
  
  #Create sf object from pres
  pres_sf = st_as_sf(x = pres,
                     coords = c("lon", "lat"),
                     crs = crs(rastNA)) 
  
  counter = 0 #Used for adding accuracy results to results file
  
  #----------------------------------------------------------------- 
  # Get background points
  #-----------------------------------------------------------------
  # Create 500 km circular buffers around presence localities for sampling background points
  sf_use_s2(FALSE) #Prevents getting an error
  buffs = sf::st_buffer(pres_sf, dist = 500/1.86/60)
  # Merge all buffer circles into one shapefile layer
  buffs = st_union(buffs)
  buffs = vect(buffs)
  buffs$ID = as.character(1)
  # Convert shapefile to raster
  buffs_rast = rasterize(buffs, y = rastNA, field = "ID", fun = 'sum')
  
  # Mask rast_back to background extent
  rast_back_sp = terra::mask(rast_back, buffs_rast)
  
  #Mask out pixels for which species of interest occurs in
  #Get the cell index for each occurrence record of the species of interest and make a table
  count_pres_rast = table(cellFromXY(rast_back_sp, cbind(pres$lon, pres$lat)))
  #Make cells NA in which presences occur
  rast_back_sp[as.numeric(names(count_pres_rast))] = NA
  
  #Get weighted sample of 30,000 background points from within weighted grid
  set.seed(1)
  backs_xy = as.data.frame(sampleRast(rast_back_sp, n = 50000, prob = T)) #Sample extra because it also samples NA cells
  backs_na = terra::extract(rastNA, cbind(backs_xy$x, backs_xy$y))
  backs_xy = bind_cols(backs_xy, backs_na)
  # summary(backs_xy)
  
  #Remove NAs and extra background points
  backs_xy = na.omit(backs_xy)
  backs_xy = backs_xy[sample(nrow(backs_xy), size = 30000, replace = F),]
  backs_xy = backs_xy %>% dplyr::select(x, y)
  
  #Plot background points (if wanted)
  # ggplot(backs_xy, aes(x, y)) + geom_point()
  
  #Write background points as CSV
  write.csv(backs_xy, paste0(output_dir,"/backs_xy.csv"), row.names = F)
  
  
  #---------------------------------------------------------
  # Climate stacks loop
  #---------------------------------------------------------
  for(b in c(1:9,11)){ #1:length(bsl_stacks)
    #Get rcp
    rcp = str_split_i(bsl_stacks[b], "_", 3)
    #Get rcm
    rcm = str_split_i(bsl_stacks[b], "_", 5) %>%
      str_split_i("rcm", 2) %>% as.numeric()
    
    # Read in RCM stacks and mask out common NA pixels
    env_stack_bsl = rast(paste0("Output/Predictors/",bsl_stacks[b],".tif"))
    env_stack_bsl = terra::mask(env_stack_bsl, rastNA)
    env_stack_1.5 = rast(paste0("Output/Predictors/env_stack_", rcp, "_gwl1.5_rcm", rcm, ".tif"))
    env_stack_2.0 = rast(paste0("Output/Predictors/env_stack_", rcp, "_gwl2.0_rcm", rcm, ".tif"))
    if(rcp=="rcp85" & rcm!=7){
      env_stack_4.0 = rast(paste0("Output/Predictors/env_stack_", rcp, "_gwl4.0_rcm", rcm, ".tif"))
    }
    
    # Mask environmental layers to background extent
    env_stack_bsl_buff = terra::mask(env_stack_bsl, buffs_rast)
    env_stack_1.5_buff = terra::mask(env_stack_1.5, buffs_rast)
    env_stack_2.0_buff = terra::mask(env_stack_2.0, buffs_rast)
    if(rcp=="rcp85" & rcm!=7){
      env_stack_4.0_buff = terra::mask(env_stack_4.0, buffs_rast)
    }
    
    #-----------------------------------------------------------------
    #Join presence and background data together
    #-----------------------------------------------------------------
    pa = rbind(data.frame(pres_abs=1, x=pres$lon, y=pres$lat), 
               data.frame(pres_abs=0, x=backs_xy$x, y=backs_xy$y))
    
    #-----------------------------------------------------------------
    #Add environmental data to PA data
    #-----------------------------------------------------------------
    pa_env = cbind(pa, terra::extract(env_stack_bsl, cbind(pa$x, pa$y)))
    pa_env = na.omit(pa_env)
    
    #Create sf object for use below using blockCV
    pa_sf = st_as_sf(x = pa_env %>% dplyr::select(pres_abs, x, y),
                     coords = c("x", "y"),
                     crs = crs(env_stack_bsl))
    
    #-----------------------------------------------------------------
    #Test for collinearity among environmental layers
    #-----------------------------------------------------------------
    if(b==1){
      # https://github.com/N-SDM/covsel
      cov_data = pa_env %>% dplyr::select(-c(pres_abs, x, y)) #Select only environmental data
      covdata_filter = covsel.filteralgo(covdata = cov_data,
                                         pa = pa_env$pres_abs, #Select presence-background column
                                         corcut = 0.7)
      #Dormann et al. (2013) Collinearity
      # names(covdata_filter) #Show remaining variables
      # names(cov_data)[!names(cov_data) %in% names(covdata_filter)] #Show excluded variables
      
      #Create stack of only uncorrelated variables for buffer extent
      env_stack_bsl_buff_filter = env_stack_bsl_buff[[names(covdata_filter)]] 
      #Create stack of only uncorrelated variables for full extent
      env_stack_bsl_filter = env_stack_bsl[[names(covdata_filter)]] 
    }
    #Remove collinear variables from the pa_env data frame
    pa_env = pa_env %>% dplyr::select(c(pres_abs, x, y, names(env_stack_bsl_filter)))
    
    #----------------------------------------------------------------------
    # blockCV for getting spatially independent blocks for cross validation
    #----------------------------------------------------------------------
    # Use a fixed block size of 100 km
    block_size = 100000 
    if(b==1){
      try({
        num_folds = 5
        sb = cv_spatial(x = pa_sf,
                        column = "pres_abs",
                        r = env_stack_bsl_buff_filter[[1]],
                        k = num_folds,
                        size = block_size,  #size of the blocks
                        selection = "random",
                        iteration = 50,
                        biomod2 = F,
                        report = F,
                        plot = F,
                        seed = 1)
        fold_IDs = sb$folds_ids
      })
    }
    # Assign records to a fold
    if(!missing(sb)){
      pa_env$fold_IDs = fold_IDs
    } 
    
    # Check number of presences and absences in each fold
    (num_pa_folds = pa_env %>%
        group_by(pres_abs, fold_IDs) %>%
        dplyr::filter(pres_abs==1) %>%
        dplyr::summarise(n = n()))
    
    # If the cv_spatial fails or if there are too few occurrences per fold, 
    # use jackknife leave-one-out cross validation 
    #(generally < 25 localities) (Pearson et al. 2007; Shcheglovitova and Anderson 2013).
    #https://www.sciencedirect.com/science/article/pii/S0304380013004043
    # Jackknife instead of folds:
    do_jackknife = missing(sb) | nrow(pres)<25
    if(!missing(sb) & b==length(bsl_stacks)){rm(sb)}
    if(do_jackknife){
      pa_env$fold_IDs = pa_env$pres_abs
      pa_env$fold_IDs[pa_env$pres_abs==1] = 1:length(pa_env$fold_IDs[pa_env$pres_abs==1])
      num_folds = length(pa_env$fold_IDs[pa_env$pres_abs==1])
    }
    
    # If cv_spatial does not produce enough folds but too many occurrences for jackknife
    if(nrow(num_pa_folds)<5 & !do_jackknife){
      try({
        num_folds = 4
        sb = cv_spatial(x = pa_sf,
                        column = "pres_abs",
                        r = env_stack_bsl_buff_filter[[1]],
                        k = num_folds,
                        size = block_size,  #size of the blocks
                        selection = "random",
                        iteration = 50,
                        biomod2 = F,
                        report = F,
                        plot = F,
                        seed = 1)
        fold_IDs = sb$folds_ids
        pa_env$fold_IDs = fold_IDs
      })
    }
    
    #----------------------------------------------------------------------
    # Try different regularisation parameters
    #----------------------------------------------------------------------
    for(reg_param in 1:length(reg_params)){
      try({
        #Arguments using prepPara
        args = prepPara(userfeatures=feats, outputformat='cloglog',
                        betamultiplier=reg_params[reg_param], replicates=1,
                        doclamp=T, removeduplicates=F, responsecurves=T, writeplotdata = F)
        args = c(args, 'noaddsamplestobackground', 'noplots')
        
        # Run a model for each cross-validation fold using selected fold to test the model
        # and the remaining data to train the model
        for(fold in 1:num_folds){
          
          #Get training and test data
          pa_train = pa_env %>% filter(fold_IDs!=fold)
          if(do_jackknife){
            pa_train$fold_IDs[pa_train$pres_abs==0] = fold #All background points are used
            # https://jamiemkass.github.io/ENMeval/reference/partitions.html
          }
          pa_test = pa_env %>% filter(fold_IDs==fold)
          if(do_jackknife){
            pa_test = pa_test %>%
              bind_rows(pa_env %>% filter(fold_IDs==0))
            pa_test$fold_IDs[pa_test$pres_abs==0] = fold
          }
          
          #Maxent
          mx = dismo::maxent(x = pa_train %>% dplyr::select(-c(pres_abs, x, y, fold_IDs)),
                             p = pa_train$pres_abs,
                             path = output_dir,
                             args = args,
                             silent = F)
          
          #Predict model results
          if(!any(is.na(mx@results))){
            prediction = rmaxent::project(mx, newdata = pa_test)$prediction_cloglog
            prediction = data.frame(prediction_cloglog = prediction) %>%
              bind_cols(pa_test %>% dplyr::select(pres_abs, fold_IDs))
            
            #Model evaluation
            e = dismo::evaluate(
              p = prediction %>% dplyr::filter(pres_abs==1) %>% pull(prediction_cloglog),
              a = prediction %>% dplyr::filter(pres_abs==0) %>% pull(prediction_cloglog)
            )
            boyce = evalContBoyce(
              pres = prediction %>% dplyr::filter(pres_abs==1) %>% pull(prediction_cloglog),
              contrast = prediction %>% dplyr::filter(pres_abs==0) %>% pull(prediction_cloglog)
            )
            
            #Summary results
            counter = counter + 1
            save(counter, file="Output/Maxent_models/counter.RData")
            results_list[[counter]] = data.frame(
              species=sp_name,
              bsl_stack=bsl_stacks[b],
              rcp=rcp,
              rcm=clim_mods[rcm],
              fold=fold,
              reg_param=reg_params[reg_param],
              np=e@np,
              na=e@na,
              auc=e@auc,
              boyce=boyce,
              thresh_max_sens_spec = dismo::threshold(e, stat = "spec_sens")) #Thresholding for binary predictions. SPARC: Binary map produced with both 5th percentile training presence and the calculated maximum sensitivity + specificity thresholds
            results_dat = as.data.frame(do.call(rbind, results_list))
            
            #Write results to file
            if(b==1){
              write.csv(results_dat, file = results_folds_file, row.names=F)
            } else {
              write.csv(read_csv(results_folds_file, show_col_types = F) %>% 
                          bind_rows(results_dat), 
                        file = results_folds_file, row.names=F)
            }
          } else {
            counter = counter + 1
          } #End  if(!any(is.na(mx@results)))
          
          print(paste0("sp = ",sp,". ",sp_name,", b = ", b, ", reg_param = ", reg_params[reg_param], ", fold = ", fold))
          
        } #End folds
      })
    } #End loop: different regularisation parameters
    
    #Find best regularisation parameter value
    results_RP = results_dat %>%
      group_by(reg_param, bsl_stack) %>%
      dplyr::summarise(boyce_mean = mean(boyce, na.rm = TRUE),
                       auc_mean = mean(auc, na.rm = TRUE)) 
    results_RP = results_RP[results_RP$bsl_stack==bsl_stacks[b],]
    reg_param_best = which(results_RP$auc_mean==max(results_RP$auc_mean, na.rm = T))[1]
    
    
    # Run Maxent using "optimal" settings
    #----------------------------------------------
    # Get optimal settings and put into prepPara format
    args_best = prepPara(userfeatures = feats, 
                         outputformat='cloglog',
                         betamultiplier = reg_params[reg_param_best], 
                         replicates = 1, doclamp=T, removeduplicates=F, responsecurves=F,
                         writeplotdata = F)
    args_best = c(args_best, 'noaddsamplestobackground', 'noplots')
    #Maxent
    mx_best = dismo::maxent(x = pa_env %>% dplyr::select(-c(pres_abs, x, y, fold_IDs)), 
                            p = pa_env$pres_abs, 
                            path = output_dir,
                            args = args_best,
                            silent = F)
    
    if(!any(is.na(mx_best@results))){
      #Project modelled distribution spatially
      mod_name = paste0(spp_maxent$species[sp],'_',rcp,'_bsl_rcm',rcm)
      pred_rast = dismo::predict(mx_best, env_stack_bsl, 
                                 filename = paste0(output_dir,'/',mod_name,'_fullExtent.tif'),
                                 progress = "", args = 'outputformat=Cloglog', overwrite = T)
      dismo::predict(mx_best, env_stack_bsl_buff, 
                     filename = paste0(output_dir,'/',mod_name,'_buffExtent.tif'),
                     progress = "", args = 'outputformat=Cloglog', overwrite = T)
      
      #Model evaluation
      e = dismo::evaluate(
        p = prediction %>% dplyr::filter(pres_abs==1) %>% pull(prediction_cloglog),
        a = prediction %>% dplyr::filter(pres_abs==0) %>% pull(prediction_cloglog)
      )
      
      
      #-----------------------------------
      #Get response curves data
      #-----------------------------------
      resp_dat = {} #Create empty object to store response curves data
      #Get min and max of each variable and create a vector for each
      mins_maxs = terra::minmax(env_stack_bsl_filter)
      var_names = c(names(env_stack_bsl_filter))
      min_max_dat = {}
      for(v in seq_along(var_names)){
        min_max_dat_var = data.frame(
          var_value = seq(mins_maxs[,var_names[v]][1], 
                          mins_maxs[,var_names[v]][2], length.out = 50))
        names(min_max_dat_var) = var_names[v]
        min_max_dat = min_max_dat %>% bind_cols(min_max_dat_var)
      }
      #Dataframe of modal values for each variable
      modal_dat = min_max_dat %>%
        mutate(across(everything(), \(x) radiant.data::modal(x, na.rm = TRUE)))
      
      for(v in seq_along(var_names)){
        vdat = modal_dat
        vdat[,names(vdat)%in%names(vdat)[v]] = min_max_dat[,v]
        suitability = rmaxent::project(mx_best, newdata = vdat)$prediction_cloglog
        
        resp_dat_var = bind_cols(data.frame(var = rep(var_names[v], nrow(vdat))),
                                 data.frame(var_value = vdat[,v], suitability = suitability))
        resp_dat = resp_dat %>% bind_rows(resp_dat_var)
      }
      write.csv(resp_dat,
                paste0(output_dir,"/Response_curves_data_",rcp,'_bsl_rcm',rcm,".csv"),
                row.names = F)
      
      #-----------------------------------
      # Save some useful information
      #-----------------------------------
      # Lower 95% CI calculation function
      ci95low = function(x){
        mean(x, na.rm = T) - 1.96 * sd(x, na.rm = T) / sqrt(length(x[!is.na(x)]))
      }
      # Get fold results of best regularisation parameter
      results_best_regparam = results_dat %>% 
        dplyr::filter(reg_param %in% reg_params[reg_param_best])
      
      # Get summary of results
      results_summary = data.frame(
        species = sp_name,
        rcp = rcp,
        bsl_stack = bsl_stacks[b],
        num_pres = nrow(pa_env %>% dplyr::filter(pres_abs==1)),
        num_pres_per_fold = paste(num_pa_folds$n, collapse = ";"),
        jackknife = do_jackknife,
        auc = mean(results_best_regparam$auc, na.rm = T),
        auc95 = ci95low(results_best_regparam$auc),
        boyce = mean(results_best_regparam$boyce, na.rm = T),
        boyce95 = ci95low(results_best_regparam$boyce),
        thresh_max_sens_spec = mean(results_best_regparam$thresh_max_sens_spec, na.rm = T)
      )
      #Add environmental predictors used
      if(b==1){
        results_summary = 
          results_summary %>%
          bind_cols(
            setNames(data.frame(
              matrix(ncol = length(names(env_stack_bsl)), nrow = 1)),
              names(env_stack_bsl))
          )
      }
      results_summary[,names(covdata_filter)] = 1
      #Write to CSV
      if(b==1){
        write.csv(results_summary, results_file, row.names = F)
      } else {
        write.csv(read_csv(results_file, show_col_types = F) %>% bind_rows(results_summary), 
                  results_file, row.names = F)
      }
      
      #--------------------------------------------------
      #Get Multivariate Environmental Suitability Surface
      #--------------------------------------------------
      mess_map = mess(x = stack(env_stack_bsl_filter),
                      v = pa_env %>% dplyr::select(-c(pres_abs,x,y,fold_IDs)),
                      filename =  paste0(output_dir,'/MESS_',rcp,'_bsl_rcm',rcm,'.tif'), 
                      overwrite = T)
      
      
      #--------------------------------------------------
      #Project to future climates
      #--------------------------------------------------
      # Project to 1.5 deg future
      mod_name = paste0(spp_maxent$species[sp],'_',rcp,'_1.5deg_rcm',rcm)
      pred_rast1.5 = dismo::predict(mx_best, env_stack_1.5, 
                                    filename = paste0(output_dir,'/',mod_name,'_fullExtent.tif'),
                                    progress = "", args = 'outputformat=Cloglog', overwrite = T)
      dismo::predict(mx_best, env_stack_1.5_buff, 
                     filename = paste0(output_dir,'/',mod_name,'_buffExtent.tif'),
                     progress = "", args = 'outputformat=Cloglog', overwrite = T)
      
      # Project to 2.0 deg future
      mod_name = paste0(spp_maxent$species[sp],'_',rcp,'_2deg_rcm',rcm)
      pred_rast2.0 = dismo::predict(mx_best, env_stack_2.0, 
                                    filename = paste0(output_dir,'/',mod_name,'_fullExtent.tif'),
                                    progress = "", args = 'outputformat=Cloglog', 
                                    overwrite = T)
      dismo::predict(mx_best, env_stack_2.0_buff, 
                     filename = paste0(output_dir,'/',mod_name,'_buffExtent.tif'),
                     progress = "", args = 'outputformat=Cloglog', overwrite = T)
      
      if(rcp=="rcp85" & rcm!=7){
        # Project to 4.0 deg future
        mod_name = paste0(spp_maxent$species[sp],'_',rcp,'_4deg_rcm',rcm)
        dismo::predict(mx_best, env_stack_4.0, 
                       filename = paste0(output_dir,'/',mod_name,'_fullExtent.tif'),
                       progress = "", args = 'outputformat=Cloglog', overwrite = T)
        dismo::predict(mx_best, env_stack_4.0_buff, 
                       filename = paste0(output_dir,'/',mod_name,'_buffExtent.tif'),
                       progress = "", args = 'outputformat=Cloglog', overwrite = T)
      } #End if(rcp=="rcp85" & rcm!=7)
      
    } #End if(!any(is.na(mx_best@results)))
  } #End bsl_stacks loop
} #End sp (species loop)



                                                                                                                                                  +ddw





322222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222
.library(foreach)
library(doParallel)
library(doSNOW)
spp_maxent_num = as.list(1:nrow(spp_maxent))
cl = makeCluster(3, "SOCK")
registerDoSNOW(cl)
maxent_runs = foreach(x = 1:2, .packages = c("tidyverse", "terra", "sf", "enmSdmX", "covsel",
                                             "blockCV")) %dopar% 
  {
    maxent_run(spp_maxent_num[[x]])
  }
stopCluster(cl)


###################################################################################
## Map plotting
###################################################################################

#--------------------------------------------------
#Plot maps
#--------------------------------------------------

#Plot predicted contemporary distribution
#----------------------------------------
#Get genus and specific epithet
genus = str_split_i(spp_maxent$species[sp], "_", 1)
sp_epithet = str_split_i(spp_maxent$species[sp], "_", 2)
#Read in predicted contemporary distribution
pred_rast = rast(
  paste0(
    output_dir,'/',spp_maxent$species[sp],'_',rcp,'_bsl_rcm',rcm,'_fullExtent.tif'
  ))
pred_rast_df = as.data.frame(pred_rast, xy = T)
names(pred_rast_df)[3] = 'layer'
#ggplot
gg_prob_map = ggplot() +
  geom_raster(data = pred_rast_df, aes(x = x, y = y, fill = layer)) +
  scale_fill_gradientn(colours = c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'), 
                       na.value = "transparent",
                       name='Suitability', limits=c(0,1), breaks=c(0.25,0.5,0.75)) +
  guides(fill = guide_colourbar(title.hjust = 0.5, title.position='top')) +
  borders(colour = "black", linewidth = 0.1) +
  coord_sf(datum=st_crs(3857), expand = FALSE, 
           xlim = ext(env_stack_bsl_filter)[1:2], ylim = ext(env_stack_bsl_filter)[3:4]) +
  theme_bw() +
  theme(text = element_text(colour = "black"),
        panel.grid.major = element_blank(),
        panel.grid.minor = element_blank(),
        plot.margin = ggplot2::margin(0, 0, 0, 3, "pt"),
        legend.position = "bottom",
        legend.text = element_text(size = 10, colour = "black"),
        legend.title = element_text(size = 12, colour = "black"),
        strip.text = element_text(size = 12, colour = "black"),
        axis.ticks.y = element_line(linewidth=0.2),
        axis.ticks.x.bottom = element_line(linewidth=0.2),
        axis.text = element_text(size = 10, colour = "black"),
        axis.text.y = element_text(angle = 0, hjust = 0.5)) +
  labs(x = NULL, y = NULL, 
       title = as.expression(bquote(italic(.(paste0(genus," ",sp_epithet))))))

#Plot occurrences
#----------------
#Get suitability for each occurrence record
pres$suitability = terra::extract(pred_rast, cbind(pres$lon, pres$lat))$maxent
#Plot
gg_pres_map = ggplot() +
  geom_point(data = pres, aes(lon, lat, fill = suitability),
             size = 1, shape = 21, colour = "transparent") +
  scale_fill_gradientn(colours = c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'),
                       na.value = "transparent",
                       name='Suitability', limits=c(0,1), breaks=c(0.25,0.5,0.75)) +
  borders(colour = "black", linewidth = 0.1) +
  coord_sf(datum=st_crs(3857), expand = FALSE, 
           xlim = ext(env_stack_bsl_filter)[1:2], 
           ylim = ext(env_stack_bsl_filter)[3:4]) +
  theme_bw() +
  theme(text = element_text(colour = "black"),
        panel.grid.major = element_blank(),
        panel.grid.minor = element_blank(),
        plot.margin = ggplot2::margin(0, 0, 0, 3, "pt"),
        legend.position = "none",
        legend.text = element_text(size = 10, colour = "black"),
        legend.title = element_text(size = 12, colour = "black"),
        strip.text = element_text(size = 12, colour = "black"),
        axis.ticks.y = element_line(linewidth=0.2),
        axis.ticks.x.bottom = element_line(linewidth=0.2),
        axis.text = element_text(size = 10, colour = "black"),
        axis.text.y = element_text(angle = 0, hjust = 0.5)) +
  labs(x = NULL, y = NULL, title = "Occurrences")

#Plot binary contemporary distribution
#-------------------------------------
pred_binary = pred_rast
#Convert values above threshold to 1
pred_binary[pred_binary>=results_summary$thresh_max_sens_spec] = 1 
#Convert values below threshold to 0
pred_binary[pred_binary<results_summary$thresh_max_sens_spec] = 0 
#Write binary raster
writeRaster(pred_binary,
            paste0(output_dir,'/',paste0(spp_maxent$species[sp],'_binary'),'.tif'), 
            overwrite = T) 
#Convert binary raster to data.frame for ggplot
pred_binary_df = as.data.frame(pred_binary, xy = T) 
names(pred_binary_df)[3] = 'layer'
pred_binary_df$layer = as.factor(pred_binary_df$layer) #Convert "layer" to factor
pres$binary = as.factor(terra::extract(pred_binary, cbind(pres$lon, pres$lat))$maxent) #Get binary prediction for each occurrence record
#Plot
gg_binary_map = ggplot() +
  geom_raster(data = pred_binary_df, aes(x = x, y = y, fill = layer)) +
  scale_fill_manual(values = c('#2c7bb6','#d7191c'), na.value = "transparent",
                    name='Absent/\nPresent') +
  # geom_point(data = na.omit(pres), aes(lon, lat, fill = binary), size = 2, shape=21, colour = "black", show.legend = F) +
  borders(colour = "black", linewidth = 0.1) +
  coord_sf(datum=st_crs(3857), expand = FALSE, xlim = ext(env_stack_bsl_filter)[1:2], ylim = ext(env_stack_bsl_filter)[3:4]) +
  theme_bw() +
  theme(text = element_text(colour = "black"),
        panel.grid.major = element_blank(),
        panel.grid.minor = element_blank(),
        plot.margin = ggplot2::margin(0, 0, 0, 3, "pt"),
        legend.position = "bottom",
        legend.text = element_text(size = 10, colour = "black"),
        legend.title = element_text(size = 12, colour = "black"),
        strip.text = element_text(size = 12, colour = "black"),
        axis.ticks.y = element_line(linewidth=0.2),
        axis.ticks.x.bottom = element_line(linewidth=0.2),
        axis.text = element_text(size = 10, colour = "black"),
        axis.text.y = element_text(angle = 0, hjust = 0.5)) +
  labs(x = NULL, y = NULL, title = "Binary")


# #Get binary predicted distribution full extent
#       pred_binary = rast(paste0(output_dir,'/',mod_name,'_fullExtent.tif'))
#       #Convert values above threshold to 1
#       pred_binary[pred_binary>=results_summary$thresh_max_sens_spec] = 1 
#       #Convert values below threshold to 0
#       pred_binary[pred_binary<results_summary$thresh_max_sens_spec] = 0 
#       #Write binary raster
#       writeRaster(pred_binary,
#                   paste0(output_dir,'/',mod_name,'_fullExtent.tif'),
#                   overwrite = T) 
#       #Get binary predicted distribution buffer extent
#       pred_binary = rast(paste0(output_dir,'/',mod_name,'_buffExtent.tif'))
#       #Convert values above threshold to 1
#       pred_binary[pred_binary>=results_summary$thresh_max_sens_spec] = 1 
#       #Convert values below threshold to 0
#       pred_binary[pred_binary<results_summary$thresh_max_sens_spec] = 0 
#       #Write binary raster
#       writeRaster(pred_binary,
#                   paste0(output_dir,'/',
#                          paste0(spp_maxent$species[sp],'_binary_1.5deg'),'_buffExtent.tif'),
#                   overwrite = T) 



gg_maps = plot_grid(gg_prob_map, gg_pres_map, gg_binary_map, ncol = 3, align = "h", axis = "bt") + bgcolor("white")

ggsave(gg_maps, filename = paste0(output_dir,'/',spp_maxent$species[sp],"_",rcp,'_rcm',rcm'.png'), device = "png",
       width = 21, height = 16, units = 'cm')

