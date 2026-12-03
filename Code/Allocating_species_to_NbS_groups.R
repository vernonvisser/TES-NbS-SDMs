###########################################################################
# ALLOCATING SPECIES TO NbS SCENARIOS
###########################################################################
#Scenarios: restoration, afforestation, agroforestry

#pacman allows easy load/install of packages 
# if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, rgbif, rworldmap)
# remotes::install_github("barnabywalker/kewr")
library(kewr)

#Load combined species list
spp_list = read_csv('Output/Species_list/Combined_list.csv') %>%
  distinct(name, .keep_all = T)

#Get list of species modelled
spp_mods = list.files('Output/Maxent_models/')
# Get species names (and not file names)
spp_mods = unlist(lapply(strsplit(spp_mods, split = '_'), paste, collapse = ' '))

#Remove species not modelled from combined species list
spp_list = spp_list[spp_list$name%in%spp_mods,]

#### Agroforestry species - based on presence in PROTA database ####
#*******************************************************************
prota = read.csv("Output/Species_list/PROTA_spp.csv")
prota_uses = read.csv("Output/Species_list/PROTA_uses.csv")
#https://ecbot.science.kew.org/TDWGUses.php
#PROTA uses reclassed based on Cook 1995, above
prota_reclass = read.csv("Output/Species_list/PROTA_uses_TDWG_reclass.csv")

#Make long table of original uses
prota_uses_long = prota_uses %>% 
  pivot_longer(c:as, names_to = "orig_use", values_to = "use_or_not") %>% 
  filter(!is.na(use_or_not)) %>% #Drop NA uses
  dplyr::select(!c(X, use_or_not)) #Drop unused columns

#Reclassify PROTA uses to TDWG standard uses
recode_use = prota_reclass$tdwg_use_l1 #Vector of new TDWG uses
names(recode_use) = prota_reclass$orig_column #Vector named with orignal column values
prota_uses_long = prota_uses_long %>% 
  mutate(tdwg_use_l1 = recode(orig_use, !!!recode_use))

#Change taxon names to GBIF accepted names
recode_taxon = prota$Taxon
names(recode_taxon) = prota$GBIFSpecies
prota_uses_long = prota_uses_long %>% 
  mutate(species = recode(Taxon, !!!recode_taxon)) %>% 
  dplyr::select(species, tdwg_use_l1)

#Assign agroforestry species
spp_list$NbS_agroforestry = 0
spp_list$NbS_agroforestry[spp_list$name %in% prota_uses_long$species] = 1
sum(spp_list$NbS_agroforestry)

#Assign TDWG level 1 uses (from Cook 1995)
levels(as.factor(prota_uses_long$tdwg_use_l1))
#Animal food
spp_list$tdwg_animal_food = 0
spp_list$tdwg_animal_food[spp_list$name %in% 
                            prota_uses_long$species[
                              prota_uses_long$tdwg_use_l1=="Animal food"
                              ]
                          ] = 1
sum(spp_list$tdwg_animal_food)
#Bee plants
spp_list$tdwg_bee_plants = 0
spp_list$tdwg_bee_plants[spp_list$name %in% 
                            prota_uses_long$species[
                              prota_uses_long$tdwg_use_l1=="Bee plants"
                            ]
] = 1
sum(spp_list$tdwg_bee_plants)
#Environmental uses
spp_list$tdwg_environmental_uses = 0
spp_list$tdwg_environmental_uses[spp_list$name %in% 
                           prota_uses_long$species[
                             prota_uses_long$tdwg_use_l1=="Environmental uses"
                           ]
] = 1
sum(spp_list$tdwg_environmental_uses)
#Food
spp_list$tdwg_food = 0
spp_list$tdwg_food[spp_list$name %in% 
                                   prota_uses_long$species[
                                     prota_uses_long$tdwg_use_l1=="Food"
                                   ]
] = 1
sum(spp_list$tdwg_food)
#Food additives
spp_list$tdwg_food_additives = 0
spp_list$tdwg_food_additives[spp_list$name %in% 
                     prota_uses_long$species[
                       prota_uses_long$tdwg_use_l1=="Food additives"
                     ]
] = 1
sum(spp_list$tdwg_food_additives)
#Fuels
spp_list$tdwg_fuels = 0
spp_list$tdwg_fuels[spp_list$name %in% 
                     prota_uses_long$species[
                       prota_uses_long$tdwg_use_l1=="Fuels"
                     ]
] = 1
sum(spp_list$tdwg_fuels)
#Materials
spp_list$tdwg_materials = 0
spp_list$tdwg_materials[spp_list$name %in% 
                     prota_uses_long$species[
                       prota_uses_long$tdwg_use_l1=="Materials"
                     ]
] = 1
sum(spp_list$tdwg_materials)
#Medicines
spp_list$tdwg_medicines = 0
spp_list$tdwg_medicines[spp_list$name %in% 
                     prota_uses_long$species[
                       prota_uses_long$tdwg_use_l1=="Medicines"
                     ]
] = 1
sum(spp_list$tdwg_medicines)



#Social uses
spp_list$tdwg_social_uses = 0
spp_list$tdwg_social_uses[spp_list$name %in% 
                     prota_uses_long$species[
                       prota_uses_long$tdwg_use_l1=="Social uses"
                     ]
] = 1
sum(spp_list$tdwg_social_uses)

#Vertebrate or non-vertebrate poisons
spp_list$tdwg_poisons = 0
spp_list$tdwg_poisons[spp_list$name %in% 
                     prota_uses_long$species[
                       prota_uses_long$tdwg_use_l1=="Vertebrate or non-vertebrate poisons"
                     ]
] = 1
sum(spp_list$tdwg_poisons)



#### Afforestation ####
#*******************************************************************

#Get BGCI Timber Tree list
bgci = read.csv('Data/BGCI_timber_trees/BCGI_timber_trees.csv')

bgci = bgci %>% rename('name' = 'species') %>% 
  mutate(kingdom  = 'Plantae')

#Check against GBIF Taxonomic Backbone
# bgci_GBIF = name_backbone_checklist(bgci)
# 
# #Keep only unique species names
# bgci_GBIF = bgci_GBIF %>% 
#   filter(!is.na(species)) %>% 
#   distinct(species, .keep_all = T) 
# 
# #Write to CSV
# write.csv(bgci_GBIF, "Output/Species_list/BCGI_timber_trees_GBIF_corrected.csv", row.names = F)
bgci_GBIF = read.csv("Output/Species_list/BCGI_timber_trees_GBIF_corrected.csv")

#Assign afforestation species
spp_list$NbS_afforestation = 0
spp_list$NbS_afforestation[spp_list$name %in% bgci_GBIF$species] = 1
sum(spp_list$NbS_afforestation)

# #Tree species
# spp_list$tree = ifelse(spp_list$tree_intern & !is.na(spp_list$tree_intern) |
#                          spp_list$TRYtree & !is.na(spp_list$TRYtree) |
#                          spp_list$GlobalTree & !is.na(spp_list$GlobalTree),
#                        1, 0)
# spp_list %>% filter(tree==1) %>% pull(name)
# 
# #Alien species
# names(spp_list)
# spp_list$alien = ifelse(spp_list$nativeExotic_intern=='Exotic' & !is.na(spp_list$nativeExotic_intern) |
#                          spp_list$GISD=='alien' & !is.na(spp_list$GISD),
#                        1, 0)
# spp_list %>% filter(alien==1 & tree==1) %>% pull(name) %>% unique()
# 
# #Manually assign afforestation species based on list above
# spp_aff = c("Acacia longifolia", "Acacia mearnsii", "Acacia melanoxylon", "Acacia saligna",
#             )


#### Restoration ####
#*******************************************************************

#Check Kew POWO to see if species are native to African mainland or Madagascar
#If native to African mainland, assign as restoration species for mainland Africa
#If native to Madagascar, assign as restoration species for Madagascar

#Create empty columns
spp_list$native_mdg = FALSE
spp_list$native_afr = FALSE

#Change species epithets, "caffra" to "afra" for POWO
which_replace = grep(pattern = "caffra", spp_list$name)
spp_list$name_powo = 
  str_replace_all(spp_list$name, pattern = "caffra", replacement = "afra")
spp_list$name_powo[which_replace]

which(spp_list$name_powo=='Cordia afra')

for(s in 1:nrow(spp_list)){
  #Get POWO species name details
  sp_kew = search_powo(spp_list$name_powo[s], filters=c("species", "accepted"))
  if(sp_kew$total>0){
    # #Get correct list index in which species accepted name occurs (for finding url, below)
    # find_list_index = function(lst, sp_name) {
    #   for (i in seq_along(lst)) {
    #     if (lst[[i]]$name == sp_name) {
    #       return(i)
    #     }
    #   }
    #   return(NA)  # Return NA if no name is found
    # }
    # index_sp = find_list_index(sp_kew$results, spp_list$name_powo[s])
    
    
    #Get POWO distribution details
    if(sp_kew$results[[1]]$accepted){ #Check if name is accepted
      sp_kew_dist = lookup_powo(strsplit(sp_kew$results[[1]]$url, split = "/taxon/urn:lsid:ipni.org:names:")[[1]][2],
                                distribution = T)
      
      #Check whether POWO says species is native to Madagascar
      if('MDG' %in% unlist(sp_kew_dist$distribution$natives)){
        spp_list$native_mdg[s] = TRUE
      }
      
      #Check whether POWO says species is native to African mainland
      if("SOUTHERN_AFRICA" %in% unlist(sp_kew_dist$distribution$natives) |
         "EAST_TROPICAL_AFRICA" %in% unlist(sp_kew_dist$distribution$natives) |
         "WEST_CENTRAL_TROPICAL_AFRICA" %in% unlist(sp_kew_dist$distribution$natives) |
         "SOUTH_TROPICAL_AFRICA" %in% unlist(sp_kew_dist$distribution$natives) ){
        spp_list$native_afr[s] = TRUE
      }
    } else {
      spp_list$native_mdg[s] = NA
      spp_list$native_afr[s] = NA
    }
  } #End Check if name is accepted
}

write.csv(spp_list, 'Output/Species_list/Species_list_scenarios.csv', row.names = F)
