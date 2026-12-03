#pacman allows easy load/install of packages 
if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, terra, sf, rworldmap)

source('Code/Get_measures_of_change.R')

#******************************************************************************
#### Get species for analysis ####
#******************************************************************************

# #Get list of species for which occurrence data were collected
# spp_table = read.csv('Output/spp_maxent.csv')
# spp_table$species = gsub("_", " ", gsub("\\.csv$", "", spp_table$spp_file))
# 
# #Get list of species modelled
# spp_mods = list.files('Output/Maxent_models/')
# 
# #Keep only species for which all climate scenarios ran
# for(sp in spp_mods){ 
#   #Get list of files in species directory
#   check_files = list.files(paste0('Output/Maxent_models/',sp))
#   if(!paste0(sp,'_43_1deg_fullExtent.tif') %in% check_files){ #Check if predicted distribution available
#     spp_mods = spp_mods[spp_mods!=sp]
#   }
# }
# spp_mods = spp_mods %>% str_replace(pattern='_', ' ')
# 
# #Keep only modelled species in spp_table
# spp_table = spp_table[spp_table$species %in% spp_mods,]
# 
# # Check if models were of high enough accuracy
# spp_table$auc = NA
# for(s in 1:nrow(spp_table)){
#   # Get accuracy
#   sp_accuracy = read.csv(paste0('Output/Maxent_models/',str_replace(spp_table$species[s], 
#                                                                     pattern=' ', '_'),
#                                 '/SDM_results.csv'))
#   spp_table$auc[s] = mean(sp_accuracy$auc)
# }
# spp_table = spp_table %>% dplyr::select(-num_occ)
# spp_table = spp_table %>% 
#   filter(auc>0.7)
# write.csv(spp_table, file = 'Output/Table_species_information.csv', row.names = F)
spp_table = read.csv('Output/Table_species_information.csv')


#Get map of Africa and Madagascar
data(countriesLow)
shp_afr = countriesLow[countriesLow$continent=='Africa' & 
                         !is.na(countriesLow$continent),]
shp_afr = st_as_sf(shp_afr[shp_afr$GEO3!='Western Indian Ocean',])
shp_mdg = st_as_sf(countriesLow[countriesLow$ISO_A3=='MDG' & 
                                  !is.na(countriesLow$ISO_A3),])

#******************************************************************************
#### Get binary maps for species ####
#******************************************************************************
# # Get NbS scenarios list
# for(s in 3150:nrow(spp_table)){
#   get_bin_stack_clim_scens(str_replace(spp_table$species[s], pattern = ' ', '_'))
#   print(s)
# }
# #3106
# binary_files <- list.files(
#   path = "Output/Maxent_models/",
#   pattern = "_binary\\.tif$",
#   recursive = TRUE,
#   full.names = TRUE
# )
# species_names <- unique(basename(dirname(binary_files)))
# spp_run = which(spp_table$spp_file%in%paste0(species_names,'.csv'))

#s=310 Asclepius macropus. Empty SDM_folds_results.csv
#s=777 Clutia_polifolia. Clutia_polifolia_39_1.5deg_fullExtent.tif' not recognized as being in a supported file format
#s=794 Coleus_hadiensis Coleus_hadiensis/Coleus_hadiensis_33_1deg_fullExtent.tif' not recognized as being in a supported file format
#s=1249 Diospyros_scabrida/MESS_16.tif' not recognized as being in a supported file forma


#******************************************************************************
#### Get NbS types ####
#******************************************************************************
# Get NbS scenarios list
# nbs_scenarios = read.csv('Output/Species_list/Species_list_scenarios.csv') %>%
#   mutate(file_name = str_replace(name, pattern = ' ', replacement = '_')) 
# nbs_scenarios = nbs_scenarios[nbs_scenarios$file_name %in% species_names,]
# write.csv(nbs_scenarios, 'Output/Species_list/Species_list_scenarios_runnable.csv')
nbs_scenarios = read.csv('Output/Species_list/Species_list_scenarios_runnable.csv') 


# •	Food - female
# •	Fuel - male
# •	Materials - male
# •	Animal food - male
# •	Income/cash crops - male
# •	Environmental uses - both


# Get list of cash crops according to Claire and check they are in modelled species
cash_crops = c('Coffea mufindiensis',
               # 'Coffea arabica','Coffea canephora','
               # 'Camellia sinensis',
               'Aspalathus linearis',
               'Cyclopia intermedia',
               'Athrixia phylicoides',
               'Agathosma bifida',
               'Agathosma capensis',
               'Agathosma mundtii',
               'Agathosma ovata',
               'Lippia javanica',
               # 'Monsonia burkeana',
               # 'Cocos nucifera',
               'Gossypium herbaceum',
               # 'Gossypium hirsutum',
               # 'Saccharum officinarum',
               # 'Helianthus anuus',
               'Corchorus olitorius',
               'Ricinus communis',
               'Linum africanum',
               'Linum thunbergii',
               # 'Linum usitatissimum',
               # 'Theobroma cacao',
               # 'Hevea brasiliensis',
               'Manihot esculenta',
               # 'Glycine max',
               'Ipomoea batatas',
               # 'Solanum tuberosum',
               # 'Triticum aestivum',
               # 'Eragrostis tef',
               # 'Zea mays',
               # 'Nicotiana tabacum',
               # 'Arachis hypogaea',
               'Cajanus cajan'
)

# Cash crops
cash_crops %in% nbs_scenarios$name
cash_crops[!cash_crops %in% nbs_scenarios$name]
# Add to nbs_scenarios
nbs_scenarios$cash_crops = 0
nbs_scenarios$cash_crops[nbs_scenarios$name %in% cash_crops] = 1
# Add to agroforestry species
nbs_scenarios$NbS_agroforestry[nbs_scenarios$NbS_agroforestry==0 & 
                                 nbs_scenarios$cash_crops==1] = 1


# Agroforestry male
#materials, fuels, animal food, cash crops 
nbs_scenarios = nbs_scenarios %>% mutate(
  agrofor_male = case_when(tdwg_materials == 1 ~ 1,
                           tdwg_fuels == 1 ~ 1, 
                           tdwg_animal_food == 1 ~ 1, 
                           cash_crops == 1 ~ 1,
                           .default = 0))

# Agroforestry uniquely male
#materials, fuels, animal food, cash crops NOT food
nbs_scenarios = nbs_scenarios %>% mutate(
  agrofor_male_only = case_when(tdwg_materials == 1 ~ 1,
                                tdwg_fuels == 1 ~ 1, 
                                tdwg_animal_food == 1 ~ 1, 
                                cash_crops == 1 ~ 1,
                                .default = 0))
nbs_scenarios = nbs_scenarios %>% mutate(
  agrofor_male_only = case_when(agrofor_male_only == 1 & 
                                  tdwg_environmental_uses == 0 ~ 1,
                                .default = 0)
)


#******************************************************************************
#### Get raster stacks ####
#******************************************************************************
nbs_types = c('agrofor','food','fuels','materials','animal_food',
              'environmental_uses','cash_crops','agrofor_male',
              'agrofor_male_only')

#Get species lists for all agroforestry types
spp_agrofor_both_both = 
  nbs_scenarios %>%
  filter(NbS_agroforestry==1) %>%
  pull(file_name)
spp_food_both_both = 
  nbs_scenarios %>%
  filter(tdwg_food==1) %>%
  pull(file_name)
spp_fuels_both_both = 
  nbs_scenarios %>%
  filter(tdwg_fuels==1) %>%
  pull(file_name)
spp_materials_both_both = 
  nbs_scenarios %>%
  filter(tdwg_materials==1) %>%
  pull(file_name)
spp_animal_food_both_both = 
  nbs_scenarios %>%
  filter(tdwg_animal_food==1) %>%
  pull(file_name)
spp_environmental_uses_both_both = 
  nbs_scenarios %>%
  filter(tdwg_environmental_uses==1) %>%
  pull(file_name)
spp_cash_crops_both_both = 
  nbs_scenarios %>%
  filter(cash_crops==1) %>%
  pull(file_name)
spp_agrofor_male_both_both = 
  nbs_scenarios %>%
  filter(agrofor_male==1) %>%
  pull(file_name)
spp_agrofor_male_only_both_both = 
  nbs_scenarios %>%
  filter(agrofor_male_only==1) %>%
  pull(file_name)


#Calculate Jaccard and Loss
for(nbs_type in nbs_types){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('loss')){ #,'jaccard'
      
      rast_m <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = 'both',
        region = "both",
        deg_fut = d_fut,
        buff_or_full = 'buff',
        maskTF = F,
        rast_mask = NULL
      )
      
      writeRaster(rast_m, 
                  paste0('Output/Rasters_for_figures/',
                         chg_m,'_',nbs_type,'_',d_fut,'_allspp.tif'),
                  overwrite=T)
      
    }
  }
}



#Get species richness maps
for(nbs_type in nbs_types){
  for(deg in c('1','1.5','2.0','3.0','4.0')){
    
    rast_spp <- tryCatch(get_spp_rich_indclim(nbs_type, 
                                              deg = deg, 
                                              native_alien = 'both', 
                                              region = 'both', 
                                              mask_yes = F, 
                                              rast_mask = NULL),
                         error = function(e) NULL)
    
    writeRaster(rast_spp, 
                paste0('Output/Rasters_for_figures/',
                       'richness_',nbs_type,'_',deg,'_allspp.tif'),
                overwrite=T)
    
  }
}

