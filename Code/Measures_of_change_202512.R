#******************************************************************************
### Get measures of change for each NbS in each Hub
#******************************************************************************

#pacman allows easy load/install of packages 
if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, terra, sf, rworldmap)
# terraOptions(progress = TRUE, memfrac = 0.7)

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
# Get NbS scenarios list
for(s in 4025:nrow(spp_table)){
  get_bin_stack_clim_scens(str_replace(spp_table$species[s], pattern = ' ', '_'))
  print(s)
}
#3106
binary_files <- list.files(
  path = "Output/Maxent_models/",
  pattern = "_binary\\.tif$",
  recursive = TRUE,
  full.names = TRUE
)
species_names <- unique(basename(dirname(binary_files)))
spp_run = which(spp_table$spp_file%in%paste0(species_names,'.csv'))

#s=310 Asclepius macropus. Empty SDM_folds_results.csv
#s=777 Clutia_polifolia. Clutia_polifolia_39_1.5deg_fullExtent.tif' not recognized as being in a supported file format
#s=794 Coleus_hadiensis Coleus_hadiensis/Coleus_hadiensis_33_1deg_fullExtent.tif' not recognized as being in a supported file format
#s=1249 Diospyros_scabrida/MESS_16.tif' not recognized as being in a supported file forma

#******************************************************************************
#### Get NbS types ####
#******************************************************************************
# Get NbS scenarios list
nbs_scenarios = read.csv('Output/Species_list/Species_list_scenarios.csv') %>%
  mutate(file_name = str_replace(name, pattern = ' ', replacement = '_')) 
# nbs_scenarios$file_name[which(!nbs_scenarios$file_name %in% str_replace(spp_table$species, 
#                                                pattern=' ', '_'))]
nbs_scenarios = nbs_scenarios[nbs_scenarios$file_name %in% str_replace(spp_table$species, 
                                                                       pattern=' ', '_'),]



# Fuel, Food, Materials, Animal food, Environmental uses
# Female = Food
# Male = Fuel, Animal food, ?Cash crops
# Both = Environmental uses

names(nbs_scenarios)

#******************************************************************************
#### TDWG  Animal food####
#******************************************************************************
summary(nbs_scenarios$tdwg_animal_food)

#Native Africa
spp_animal_food_native_afr = 
  nbs_scenarios %>%
  filter(tdwg_animal_food==1 & native_afr) %>%
  pull(file_name)

#Native Madagascar
spp_animal_food_native_mdg = 
  nbs_scenarios %>%
  filter(tdwg_animal_food==1 & native_mdg) %>%
  pull(file_name)

#Alien Africa
spp_animal_food_alien_afr = 
  nbs_scenarios %>%
  filter(tdwg_animal_food==1 & !native_afr) %>%
  pull(file_name)

#Alien Madagascar
spp_animal_food_alien_mdg = 
  nbs_scenarios %>%
  filter(tdwg_animal_food==1 & !native_mdg) %>%
  pull(file_name)

#Calculate measures of change
for(reg in c('afr','mdg')){
  for(nat_al in c('native','alien')){
    for(d_fut in c('1.5','2.0','3.0','4.0')){
      for(chg_m in c('jaccard')){ #,'loss','gain','persist','persist_prop'
        eval(parse(text = paste0(
          "rast_mask = shp_",reg
        )))
        get_change_measures(nbs_type = 'animal_food', 
                            measure = chg_m,
                            native_alien = nat_al, region = reg, deg_fut = d_fut, 
                            buff_or_full = 'buff', maskTF = T, rast_mask)
      }
    }
  }
}





