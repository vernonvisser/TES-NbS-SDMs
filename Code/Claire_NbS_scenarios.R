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




spp_male = 
  nbs_scenarios %>%
  filter(tdwg_fuels==1 | tdwg_materials==1 | tdwg_animal_food==1) %>%
  pull(file_name)


spp_female = 
  nbs_scenarios %>%
  filter(tdwg_food==1) %>%
  pull(file_name)

spp_female[spp_female%in%spp_male]


spp_env = 
  nbs_scenarios %>%
  filter(tdwg_environmental_uses==1) %>%
  pull(file_name)

spp_env[spp_env%in%spp_male]

names(nbs_scenarios)


#******************************************************************************
#### All agroforestry ####
#******************************************************************************
summary(nbs_scenarios$NbS_agroforestry)
nbs_type = 'agrofor'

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

#Calculate Jaccard
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('jaccard')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'jaccard', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}

#Calculate loss
for(nat_al in c('native')){
  for(d_fut in c('1.5')){
    for(chg_m in c('loss')){       

      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'loss', rast_afr ,rast_mdg,
                  nbs_type, d_fut, nat_al)
      
    }
  }
}


#Get species richness maps
for(nat_al in c('native','alien')){
  for(deg in c('1','1.5','2.0','3.0','4.0')){
    
    rast_afr <- get_spp_rich_indclim(nbs_type, 
                                     deg = deg, native_alien = nat_al, region = 'afr', 
                                     mask_yes = T, rast_mask = shp_afr)
    rast_mdg <- tryCatch(get_spp_rich_indclim(nbs_type, 
                                              deg = deg, native_alien = nat_al, region = 'mdg', 
                                              mask_yes = T, rast_mask = shp_mdg),
                         error = function(e) NULL)
    
    #Join Africa and Madagascar rasters and write
    get_afr_mdg(measure = 'richness', rast_afr ,rast_mdg, 
                nbs_type, deg, nat_al)
    
  }
}


#******************************************************************************
#### TDWG Food ####
#******************************************************************************
summary(nbs_scenarios$tdwg_food)
nbs_type = 'food'

#Native Africa
spp_food_native_afr = 
  nbs_scenarios %>%
  filter(tdwg_food==1 & native_afr) %>%
  pull(file_name)

#Native Madagascar
spp_food_native_mdg = 
  nbs_scenarios %>%
  filter(tdwg_food==1 & native_mdg) %>%
  pull(file_name)

#Alien Africa
spp_food_alien_afr = 
  nbs_scenarios %>%
  filter(tdwg_food==1 & !native_afr) %>%
  pull(file_name)

#Alien Madagascar
spp_food_alien_mdg = 
  nbs_scenarios %>%
  filter(tdwg_food==1 & !native_mdg) %>%
  pull(file_name)

#Calculate Jaccard
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('jaccard')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'jaccard', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}

#Calculate loss
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('loss')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'loss', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}


#Get species richness maps
for(nat_al in c('native','alien')){
  for(deg in c('1','1.5','2.0','3.0','4.0')){
    
    rast_afr <- get_spp_rich_indclim(nbs_type, 
                                     deg = deg, native_alien = nat_al, region = 'afr', 
                                     mask_yes = T, rast_mask = shp_afr)
    rast_mdg <- tryCatch(get_spp_rich_indclim(nbs_type, 
                                              deg = deg, native_alien = nat_al, region = 'mdg', 
                                              mask_yes = T, rast_mask = shp_mdg),
                         error = function(e) NULL)
    
    #Join Africa and Madagascar rasters and write
    get_afr_mdg(measure = 'richness', rast_afr ,rast_mdg, 
                nbs_type, deg, nat_al)
    
  }
}


#******************************************************************************
#### TDWG Fuels ####
#******************************************************************************
summary(nbs_scenarios$tdwg_fuels)
nbs_type = 'fuels'

#Native Africa
spp_fuels_native_afr = 
  nbs_scenarios %>%
  filter(tdwg_fuels==1 & native_afr) %>%
  pull(file_name)

#Native Madagascar
spp_fuels_native_mdg = 
  nbs_scenarios %>%
  filter(tdwg_fuels==1 & native_mdg) %>%
  pull(file_name)

#Alien Africa
spp_fuels_alien_afr = 
  nbs_scenarios %>%
  filter(tdwg_fuels==1 & !native_afr) %>%
  pull(file_name)

#Alien Madagascar
spp_fuels_alien_mdg = 
  nbs_scenarios %>%
  filter(tdwg_fuels==1 & !native_mdg) %>%
  pull(file_name)

#Calculate Jaccard
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('jaccard')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'jaccard', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}

#Calculate loss
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('loss')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'loss', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}


#Get species richness maps
for(nat_al in c('native','alien')){
  for(deg in c('1','1.5','2.0','3.0','4.0')){
    
    rast_afr <- get_spp_rich_indclim(nbs_type, 
                                     deg = deg, native_alien = nat_al, region = 'afr', 
                                     mask_yes = T, rast_mask = shp_afr)
    rast_mdg <- tryCatch(get_spp_rich_indclim(nbs_type, 
                                              deg = deg, native_alien = nat_al, region = 'mdg', 
                                              mask_yes = T, rast_mask = shp_mdg),
                         error = function(e) NULL)
    
    #Join Africa and Madagascar rasters and write
    get_afr_mdg(measure = 'richness', rast_afr ,rast_mdg, 
                nbs_type, deg, nat_al)
    
  }
}


#******************************************************************************
#### TDWG Materials ####
#******************************************************************************
summary(nbs_scenarios$tdwg_materials)
nbs_type = 'materials'

#Native Africa
spp_materials_native_afr = 
  nbs_scenarios %>%
  filter(tdwg_materials==1 & native_afr) %>%
  pull(file_name)

#Native Madagascar
spp_materials_native_mdg = 
  nbs_scenarios %>%
  filter(tdwg_materials==1 & native_mdg) %>%
  pull(file_name)

#Alien Africa
spp_materials_alien_afr = 
  nbs_scenarios %>%
  filter(tdwg_materials==1 & !native_afr) %>%
  pull(file_name)

#Alien Madagascar
spp_materials_alien_mdg = 
  nbs_scenarios %>%
  filter(tdwg_materials==1 & !native_mdg) %>%
  pull(file_name)

#Calculate Jaccard
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('jaccard')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'jaccard', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}

#Calculate loss
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('loss')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'loss', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}


#Get species richness maps
for(nat_al in c('native','alien')){
  for(deg in c('1','1.5','2.0','3.0','4.0')){
    
    rast_afr <- get_spp_rich_indclim(nbs_type, 
                                     deg = deg, native_alien = nat_al, region = 'afr', 
                                     mask_yes = T, rast_mask = shp_afr)
    rast_mdg <- tryCatch(get_spp_rich_indclim(nbs_type, 
                                              deg = deg, native_alien = nat_al, region = 'mdg', 
                                              mask_yes = T, rast_mask = shp_mdg),
                         error = function(e) NULL)
    
    #Join Africa and Madagascar rasters and write
    get_afr_mdg(measure = 'richness', rast_afr ,rast_mdg, 
                nbs_type, deg, nat_al)
    
  }
}

#******************************************************************************
#### TDWG Animal Food ####
#******************************************************************************
summary(nbs_scenarios$tdwg_animal_animal_food)
nbs_type = 'animal_food'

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

#Calculate Jaccard
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('jaccard')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'jaccard', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}

#Calculate loss
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('loss')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'loss', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}


#Get species richness maps
for(nat_al in c('native','alien')){
  for(deg in c('1','1.5','2.0','3.0','4.0')){
    
    rast_afr <- get_spp_rich_indclim(nbs_type, 
                                     deg = deg, native_alien = nat_al, region = 'afr', 
                                     mask_yes = T, rast_mask = shp_afr)
    rast_mdg <- tryCatch(get_spp_rich_indclim(nbs_type, 
                                              deg = deg, native_alien = nat_al, region = 'mdg', 
                                              mask_yes = T, rast_mask = shp_mdg),
                         error = function(e) NULL)
    
    #Join Africa and Madagascar rasters and write
    get_afr_mdg(measure = 'richness', rast_afr ,rast_mdg, 
                nbs_type, deg, nat_al)
    
  }
}


#******************************************************************************
#### TDWG Environmental Uses ####
#******************************************************************************
summary(nbs_scenarios$tdwg_environmental_uses)
nbs_type = 'environmental_uses'

#Native Africa
spp_environmental_uses_native_afr = 
  nbs_scenarios %>%
  filter(tdwg_environmental_uses==1 & native_afr) %>%
  pull(file_name)

#Native Madagascar
spp_environmental_uses_native_mdg = 
  nbs_scenarios %>%
  filter(tdwg_environmental_uses==1 & native_mdg) %>%
  pull(file_name)

#Alien Africa
spp_environmental_uses_alien_afr = 
  nbs_scenarios %>%
  filter(tdwg_environmental_uses==1 & !native_afr) %>%
  pull(file_name)

#Alien Madagascar
spp_environmental_uses_alien_mdg = 
  nbs_scenarios %>%
  filter(tdwg_environmental_uses==1 & !native_mdg) %>%
  pull(file_name)

#Calculate Jaccard
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('jaccard')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'jaccard', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}

#Calculate loss
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('loss')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'loss', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}


#Get species richness maps
for(nat_al in c('native','alien')){
  for(deg in c('1','1.5','2.0','3.0','4.0')){
    
    rast_afr <- get_spp_rich_indclim(nbs_type, 
                                     deg = deg, native_alien = nat_al, region = 'afr', 
                                     mask_yes = T, rast_mask = shp_afr)
    rast_mdg <- tryCatch(get_spp_rich_indclim(nbs_type, 
                                              deg = deg, native_alien = nat_al, region = 'mdg', 
                                              mask_yes = T, rast_mask = shp_mdg),
                         error = function(e) NULL)
    
    #Join Africa and Madagascar rasters and write
    get_afr_mdg(measure = 'richness', rast_afr ,rast_mdg, 
                nbs_type, deg, nat_al)
    
  }
}


#******************************************************************************
#### Cash Crops ####
#******************************************************************************
nbs_type = 'cash_crops'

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
 
cash_crops %in% nbs_scenarios$name
cash_crops[!cash_crops %in% nbs_scenarios$name]
# Add to nbs_scenarios
nbs_scenarios$cash_crops = 0
nbs_scenarios$cash_crops[nbs_scenarios$name %in% cash_crops] = 1

#Native Africa
spp_cash_crops_native_afr = 
  nbs_scenarios %>%
  filter(cash_crops==1 & native_afr) %>%
  pull(file_name)

#Native Madagascar
spp_cash_crops_native_mdg = 
  nbs_scenarios %>%
  filter(cash_crops==1 & native_mdg) %>%
  pull(file_name)

#Alien Africa
spp_cash_crops_alien_afr = 
  nbs_scenarios %>%
  filter(cash_crops==1 & !native_afr) %>%
  pull(file_name)

#Alien Madagascar
spp_cash_crops_alien_mdg = 
  nbs_scenarios %>%
  filter(cash_crops==1 & !native_mdg) %>%
  pull(file_name)

#Calculate Jaccard
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('jaccard')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'jaccard', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}

#Calculate loss
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('loss')){ 
          
        rast_afr <- get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "afr",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_afr
        )
        
        rast_mdg <- tryCatch(
          get_change_measures_indclim(
            nbs_type = nbs_type,
            measure = chg_m,
            native_alien = nat_al,
            region = "mdg",
            deg_fut = d_fut,
            buff_or_full = buff_or_full,
            maskTF = TRUE,
            rast_mask = shp_mdg
          ),
          error = function(e) NULL
        )
        
        #Join Africa and Madagascar rasters and write
        get_afr_mdg(measure = 'loss', rast_afr ,rast_mdg, 
                    nbs_type, d_fut, nat_al)
          
    }
  }
}


#Get species richness maps
for(nat_al in c('native','alien')){
  for(deg in c('1','1.5','2.0','3.0','4.0')){
      
    rast_afr <- get_spp_rich_indclim(nbs_type, 
                          deg = deg, native_alien = nat_al, region = 'afr', 
                          mask_yes = T, rast_mask = shp_afr)
    rast_mdg <- tryCatch(get_spp_rich_indclim(nbs_type, 
                          deg = deg, native_alien = nat_al, region = 'mdg', 
                          mask_yes = T, rast_mask = shp_mdg),
    error = function(e) NULL)
    
    
    #Join Africa and Madagascar rasters and write
    get_afr_mdg(measure = 'richness', rast_afr ,rast_mdg, 
                nbs_type, deg, nat_al)
  }
}


#******************************************************************************
#### Agroforestry male ####
#******************************************************************************
#materials, fuels, animal food, cash crops 
nbs_scenarios = nbs_scenarios %>% mutate(
  agrofor_male = case_when(tdwg_materials == 1 ~ 1,
                           tdwg_fuels == 1 ~ 1, 
                           tdwg_animal_food == 1 ~ 1, 
                           cash_crops == 1 ~ 1,
                           .default = 0)
)
summary(as.factor(nbs_scenarios$agrofor_male))
nbs_type = 'agrofor_male'

#Native Africa
spp_agrofor_male_native_afr = 
  nbs_scenarios %>%
  filter(agrofor_male==1 & native_afr) %>%
  pull(file_name)

#Native Madagascar
spp_agrofor_male_native_mdg = 
  nbs_scenarios %>%
  filter(agrofor_male==1 & native_mdg) %>%
  pull(file_name)

#Alien Africa
spp_agrofor_male_alien_afr = 
  nbs_scenarios %>%
  filter(agrofor_male==1 & !native_afr) %>%
  pull(file_name)

#Alien Madagascar
spp_agrofor_male_alien_mdg = 
  nbs_scenarios %>%
  filter(agrofor_male==1 & !native_mdg) %>%
  pull(file_name)

#Calculate Jaccard
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('jaccard')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'jaccard', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}

#Calculate loss
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('loss')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'loss', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}


#Get species richness maps
for(nat_al in c('native','alien')){
  for(deg in c('1','1.5','2.0','3.0','4.0')){
    
    rast_afr <- get_spp_rich_indclim(nbs_type, 
                                     deg = deg, native_alien = nat_al, region = 'afr', 
                                     mask_yes = T, rast_mask = shp_afr)
    rast_mdg <- tryCatch(get_spp_rich_indclim(nbs_type, 
                                              deg = deg, native_alien = nat_al, region = 'mdg', 
                                              mask_yes = T, rast_mask = shp_mdg),
                         error = function(e) NULL)
    
    #Join Africa and Madagascar rasters and write
    get_afr_mdg(measure = 'richness', rast_afr ,rast_mdg, 
                nbs_type, deg, nat_al)
    
  }
}


#******************************************************************************
#### Agroforestry uniquely male ####
#******************************************************************************
#materials, fuels, animal food, cash crops NOT food
nbs_scenarios = nbs_scenarios %>% mutate(
  agrofor_male_only = case_when(tdwg_materials == 1 ~ 1,
                           tdwg_fuels == 1 ~ 1, 
                           tdwg_animal_food == 1 ~ 1, 
                           cash_crops == 1 ~ 1,
                           .default = 0)
)
nbs_scenarios = nbs_scenarios %>% mutate(
  agrofor_male_only = case_when(agrofor_male_only == 1 & 
                                  tdwg_environmental_uses == 0 ~ 1,
                                .default = 0)
)
summary(as.factor(nbs_scenarios$agrofor_male_only))
nbs_type = 'agrofor_male_only'

#Native Africa
spp_agrofor_male_only_native_afr = 
  nbs_scenarios %>%
  filter(agrofor_male_only==1 & native_afr) %>%
  pull(file_name)

#Native Madagascar
spp_agrofor_male_only_native_mdg = 
  nbs_scenarios %>%
  filter(agrofor_male_only==1 & native_mdg) %>%
  pull(file_name)

#Alien Africa
spp_agrofor_male_only_alien_afr = 
  nbs_scenarios %>%
  filter(agrofor_male_only==1 & !native_afr) %>%
  pull(file_name)

#Alien Madagascar
spp_agrofor_male_only_alien_mdg = 
  nbs_scenarios %>%
  filter(agrofor_male_only==1 & !native_mdg) %>%
  pull(file_name)

#Calculate Jaccard
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('jaccard')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'jaccard', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}

#Calculate loss
for(nat_al in c('native','alien')){
  for(d_fut in c('1.5','2.0','3.0','4.0')){
    for(chg_m in c('loss')){ 
      
      rast_afr <- get_change_measures_indclim(
        nbs_type = nbs_type,
        measure = chg_m,
        native_alien = nat_al,
        region = "afr",
        deg_fut = d_fut,
        buff_or_full = buff_or_full,
        maskTF = TRUE,
        rast_mask = shp_afr
      )
      
      rast_mdg <- tryCatch(
        get_change_measures_indclim(
          nbs_type = nbs_type,
          measure = chg_m,
          native_alien = nat_al,
          region = "mdg",
          deg_fut = d_fut,
          buff_or_full = buff_or_full,
          maskTF = TRUE,
          rast_mask = shp_mdg
        ),
        error = function(e) NULL
      )
      
      #Join Africa and Madagascar rasters and write
      get_afr_mdg(measure = 'loss', rast_afr ,rast_mdg, 
                  nbs_type, d_fut, nat_al)
      
    }
  }
}


#Get species richness maps
for(nat_al in c('native','alien')){
  for(deg in c('1','1.5','2.0','3.0','4.0')){
    
    rast_afr <- get_spp_rich_indclim(nbs_type, 
                                     deg = deg, native_alien = nat_al, region = 'afr', 
                                     mask_yes = T, rast_mask = shp_afr)
    rast_mdg <- tryCatch(get_spp_rich_indclim(nbs_type, 
                                              deg = deg, native_alien = nat_al, region = 'mdg', 
                                              mask_yes = T, rast_mask = shp_mdg),
                         error = function(e) NULL)
    
    #Join Africa and Madagascar rasters and write
    get_afr_mdg(measure = 'richness', rast_afr ,rast_mdg, 
                nbs_type, deg, nat_al)
    
  }
}


#******************************************************************************
#### Agroforestry uniquely female ####
#******************************************************************************
#food NOT materials, fuels, animal food, cash crops 
nbs_scenarios = nbs_scenarios %>% mutate(
  agrofor_female_only = case_when(agrofor_male != 1 & 
                                  tdwg_food == 1 ~ 1,
                                .default = 0)
)
summary(as.factor(nbs_scenarios$agrofor_female_only))


# #******************************************************************************
# #### Combine rasters from Africa and Madagascar ####
# #******************************************************************************
# measures = c('richness','richness_iqr') #'jaccard_iqr','jaccard_med',
# nbs_types = c('food','fuels','materials','animal_food','environmental_uses','cash_crops',
#               'agrofor','agrofor_male','agrofor_male_only')
# 
# for(measure in measures){
#   for(nbs_type in nbs_types){
#     for(native_alien in c('native','alien')){ 
#       for(deg in c('1','1.5','2.0','3.0','4.0')){
#         if(deg=='1' & measure!='richness' | deg=='1' & measure!='richness_iqr'){
#           next
#         }
#         #Get Africa and Madagascar rasters
#         rast_afr = rast(paste0('Output/Rasters_for_figures/afr/',
#                                measure,'_',nbs_type,'_',deg,'_afr_',native_alien,'.tif'))
#         rast_mdg <- tryCatch({
#             rast(paste0(
#               "Output/Rasters_for_figures/mdg/",
#               measure, "_", nbs_type, "_", deg, "_mdg_", native_alien, ".tif"
#             ))
#           }, 
#           error = function(e) {
#             rast_mdg = rast_afr
#             rast_mdg[] = 0
#           }
#         )
#         
#         #Combine rasters
#         r = c(rast_afr, rast_mdg)
#         rast_combined = sum(r, na.rm = TRUE)
#         writeRaster(rast_combined, 
#                     paste0('Output/Rasters_for_figures/',
#                     measure,'_',nbs_type,'_',deg,'_',native_alien,'.tif'),
#                     overwrite = T)
#       }
#     }
#   }
# }
