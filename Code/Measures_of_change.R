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
#3616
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
#s=3905 file does not exist: Output/Maxent_models/Vachellia_nebrownii/MESS_7.tif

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


#******************************************************************************
#### Agroforestry species ####
#******************************************************************************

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

#Calculate measures of change
for(reg in c('afr','mdg')){
  for(nat_al in c('native','alien')){
    for(d_fut in c('1.5','2.0','3.0','4.0')){
      for(chg_m in c('jaccard','loss','gain','persist','persist_prop')){
        eval(parse(text = paste0(
          "rast_mask = shp_",reg
        )))
        get_change_measures(nbs_type = 'agrofor', 
                            measure = chg_m,
                            native_alien = nat_al, region = reg, deg_fut = d_fut, 
                            buff_or_full = 'buff', maskTF = T, rast_mask)
      }
    }
  }
}



#******************************************************************************
#### Choose SSP ####
#******************************************************************************

ssp = 'ssp370'

# for(ssp in c('ssp126','ssp585')){



#******************************************************************************
#### Keta ####
#******************************************************************************
print('Keta')
hub_poly = st_read('Hub_boundaries/Keta_1.shp')
# plot(hub_poly[1], axes = T)
hub = 'Keta'

# Check number of NbS in hub
spp_maxent %>% filter(Hub==hub) %>% 
  group_by(`Nature-based solution`) %>% 
  summarise(n())

#Get Nbs in hub
hub_nbs = spp_maxent %>% filter(Hub==hub) %>% 
  distinct(`Nature-based solution`) %>% pull(`Nature-based solution`)
hub_nbs


## *woodlots ####
#**************
nbs_name = 'woodlots'
hub_nbs[1]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[1]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods, 
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}


## *bees ####
#**************
nbs_name = 'bees'
hub_nbs[2]
spp_nbs = spp_maxent %>%
  filter(Hub==hub & `Nature-based solution`==hub_nbs[2]) %>%
  pull(species) %>%
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures_singlesp(sp = spp_nbs, fut_periods,
                               hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get suitability maps
for(time_periods in c(2040, 2070, 2100)){
  get_sp_suitability(sp = spp_nbs, time_periods, hub_poly = hub_poly, ssp = ssp)
}

#Get stability
single_species_stability(
  sp = 'Apis_mellifera',
  fut_period = 2070,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)
single_species_stability(
  sp = 'Apis_mellifera',
  fut_period = 2100,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)


## *mangroves ####
#**************
nbs_name = 'mangroves'
hub_nbs[3]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[3]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods,
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}


## *sand_dunes ####
#**************
nbs_name = 'sand_dunes'
hub_nbs[4]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[4]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods, 
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}

## *grass_harvest ####
#**************
nbs_name = 'grass_harvest'
hub_nbs[5]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[5]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods, 
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}


#******************************************************************************
### Kigamboni ####
#******************************************************************************
print('Kigamboni')
hub_poly = st_read('Hub_boundaries/Kigamboni_2.shp')
# plot(hub_poly[1], axes = T)
hub = 'Kigamboni'

# Check number of NbS in hub
spp_maxent %>% filter(Hub==hub) %>% 
  group_by(`Nature-based solution`) %>% 
  summarise(n())

#Get Nbs in hub
hub_nbs = spp_maxent %>% filter(Hub==hub) %>% 
  distinct(`Nature-based solution`) %>% pull(`Nature-based solution`)
hub_nbs


## *bees ####
#**************
nbs_name = 'bees'
hub_nbs[1]
spp_nbs = spp_maxent %>%
  filter(Hub==hub & `Nature-based solution`==hub_nbs[1]) %>%
  pull(species) %>%
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures_singlesp(sp = spp_nbs, fut_periods,
                               hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get suitability maps
for(time_periods in c(2040,2070,2100)){
  get_sp_suitability(sp = spp_nbs, time_periods, hub_poly = hub_poly, ssp = ssp)
}

#Get stability
single_species_stability(
  sp = 'Apis_mellifera',
  fut_period = 2070,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)
single_species_stability(
  sp = 'Apis_mellifera',
  fut_period = 2100,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)


## *mangroves ####
#**************
nbs_name = 'mangroves'
hub_nbs[2]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[2]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods, 
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}


#******************************************************************************
### Kumasi ####
#******************************************************************************
print('Kumasi')
hub_poly = st_read('Hub_boundaries/Kumasi_1.shp')
plot(hub_poly[1], axes = T)
hub = 'Kumasi'

# Check number of NbS in hub
spp_maxent %>% filter(Hub==hub) %>% 
  group_by(`Nature-based solution`) %>% 
  summarise(n())

#Get Nbs in hub
hub_nbs = spp_maxent %>% filter(Hub==hub) %>% 
  distinct(`Nature-based solution`) %>% pull(`Nature-based solution`)
hub_nbs


## *green_spaces ####
#*******************
nbs_name = 'green_spaces'
hub_nbs[1]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[1]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods, 
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}



#******************************************************************************
### Morondava ####
#******************************************************************************
print('Morondava')
hub_poly = st_read('Hub_boundaries/Morondava_2.shp')
plot(hub_poly[1], axes = T)
hub = 'Morondava'

# Check number of NbS in hub
spp_maxent %>% filter(Hub==hub) %>% 
  group_by(`Nature-based solution`) %>% 
  summarise(n())

#Get Nbs in hub
hub_nbs = spp_maxent %>% filter(Hub==hub) %>% 
  distinct(`Nature-based solution`) %>% pull(`Nature-based solution`)
hub_nbs


## *bees ####
#**************
nbs_name = 'bees'
hub_nbs[1]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[1]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures_singlesp(sp = spp_nbs, fut_periods, 
                               hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get suitability maps
for(time_periods in c(2040,2070,2100)){
  get_sp_suitability(sp = spp_nbs, time_periods, hub_poly = hub_poly, ssp = ssp)
}

#Get stability
single_species_stability(
  sp = 'Apis_mellifera',
  fut_period = 2070,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)
single_species_stability(
  sp = 'Apis_mellifera',
  fut_period = 2100,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)

## *mangroves ####
#**************
nbs_name = 'mangroves'
hub_nbs[2]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[2]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods, 
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}


#******************************************************************************
### Tamatave ####
#******************************************************************************
print('Tamatave')
hub_poly = st_read('Hub_boundaries/Tamatave_1.shp')
plot(hub_poly[1], axes = T)
hub = 'Tamatave'

# Check number of NbS in hub
spp_maxent %>% filter(Hub==hub) %>% 
  group_by(`Nature-based solution`) %>% 
  summarise(n())

#Get Nbs in hub
hub_nbs = spp_maxent %>% filter(Hub==hub) %>% 
  distinct(`Nature-based solution`) %>% pull(`Nature-based solution`)
hub_nbs


## *woodlot invasives ####
#**************
nbs_name = 'woodlot_invasives'
hub_nbs[1]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[1] &
           `Native or alien`=='alien') %>%
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods, 
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}


## *woodlot native spp to replace invasives ####
#**************
nbs_name = 'woodlot_natives'
hub_nbs[1]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[1] &
           `Native or alien`=='native') %>%
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods, 
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}


## *reforestation ####
#**************
nbs_name = 'reforestation'
hub_nbs[2]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[2]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures_singlesp(sp = spp_nbs, fut_periods, 
                               hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get suitability maps
for(time_periods in c(2040,2070,2100)){
  get_sp_suitability(sp = spp_nbs, time_periods, hub_poly = hub_poly, ssp = ssp)
}

# Get stability
single_species_stability(
  sp = spp_nbs,
  fut_period = 2070,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)
single_species_stability(
  sp = spp_nbs,
  fut_period = 2100,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)

## *agroforestry ####
#**************
nbs_name = 'agroforestry'
hub_nbs[3]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[3]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods, 
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}


#******************************************************************************
### Turkana ####
#******************************************************************************
print('Turkana')
hub_poly = st_read('Hub_boundaries/Turkana_1.shp')
# plot(hub_poly[1], axes = T)
hub = 'Turkana'

# Check number of NbS in hub
spp_maxent %>% filter(Hub==hub) %>% 
  group_by(`Nature-based solution`) %>% 
  summarise(n())

#Get Nbs in hub
hub_nbs = spp_maxent %>% filter(Hub==hub) %>% 
  distinct(`Nature-based solution`) %>% pull(`Nature-based solution`)
hub_nbs


## *bees ####
#**************
nbs_name = 'bees'
hub_nbs[1]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[1]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures_singlesp(sp = spp_nbs, fut_periods, 
                               hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get suitability maps
for(time_periods in c(2040,2070,2100)){
  get_sp_suitability(sp = spp_nbs, time_periods, hub_poly = hub_poly, ssp = ssp)
}

# Get stability
single_species_stability(
  sp = spp_nbs,
  fut_period = 2070,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)
single_species_stability(
  sp = spp_nbs,
  fut_period = 2100,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)

## *agroforestry ####
#**************
nbs_name = 'agroforestry'
hub_nbs[2]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[2]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods, 
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}


## *prosopis ####
#**************
nbs_name = 'prosopis'
hub_nbs[3]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[3]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures_singlesp(sp = spp_nbs, fut_periods, 
                               hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get suitability maps
for(time_periods in c(2040,2070,2100)){
  get_sp_suitability(sp = spp_nbs, time_periods, hub_poly = hub_poly, ssp = ssp)
}

# Get stability
single_species_stability(
  sp = spp_nbs,
  fut_period = 2070,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)
single_species_stability(
  sp = spp_nbs,
  fut_period = 2100,
  hub = hub,                       
  hub_poly = hub_poly,                 
  nbs_name = nbs_name,
  ssp = ssp,
)

#******************************************************************************
### Umzimvubu ####
#******************************************************************************
print('Umzimvubu')
hub_poly = st_read('Hub_boundaries/Umzimvubu_Catchment.shp')
plot(hub_poly[1], axes = T)
hub = 'Umzimvubu'

# Check number of NbS in hub
spp_maxent %>% filter(Hub==hub) %>% 
  group_by(`Nature-based solution`) %>% 
  summarise(n())

#Get Nbs in hub
hub_nbs = spp_maxent %>% filter(Hub==hub) %>% 
  distinct(`Nature-based solution`) %>% pull(`Nature-based solution`)
hub_nbs

## *invasives ####
#**************
nbs_name = 'invasives'
hub_nbs[1]
spp_nbs = spp_maxent %>% 
  filter(Hub==hub & `Nature-based solution`==hub_nbs[1]) %>% 
  pull(species) %>% 
  str_replace(pattern = ' ', replacement = '_')

#Calculate measures of change
for(fut_periods in c(2070, 2100)){
  get_change_measures(spp_list = spp_nbs, fut_periods, 
                      hub, hub_poly, nbs_name = nbs_name, ssp = ssp)
}

#Get species richness maps
for(time_periods in c(2040, 2070, 2100)){
  get_spp_rich(spp_list = spp_nbs, nbs_name = nbs_name, time_period = time_periods, 
               hub_poly = hub_poly,  hub = hub, ssp = ssp)
}


#} #for(ssp in c('ssp126','ssp585'))
