#*******************************************************************
# #Alien species
# names(spp_list)
# spp_list$alien = 0
# 
# #Download GRIIS alien species checklists https://griis.org/download
# 
# #Get GRIIS country lists of alien species
# griis_data = list.files('Output/Species_list/Alien_species/') %>% 
#   map(~read_csv(paste0('Output/Species_list/Alien_species/', .))) %>%
#         reduce(bind_rows) %>%
#   filter(kingdom == 'Plantae')
# 
# 
# #Assign species alien to African mainland
# spp_list$alien[spp_list$name %in% 
#                  griis_data$accepted_name.species[griis_data$checklist.name!='Madagascar'] &
#                  spp_list$alien==0] = 1
# 
# 
# #Get species alien to Madagascar from GRIIS
# mdg_alien = griis_data %>% filter(checklist.iso_countrycode_alpha3=='MDG') %>% 
#     as.data.frame() %>% pull(accepted_name.species)
# 
# #Create new variable for species alien to Madagascar and add GRIIS species, above
# spp_list$alien_mdg = 0
# spp_list$alien_mdg[spp_list$name%in%mdg_alien] = 1
# 
# #Get list of "non-alien" species in Madagascar
# mdg_not_alien = spp_list$name[spp_list$alien_mdg==0]
# 
# #Get species occurring in Madagascar from occurrences
# spp_list$in_mdg = 0
# #Get map of Africa
# data(countriesLow)
# shp_africa = countriesLow[countriesLow$continent=='Africa' & 
#                             !is.na(countriesLow$continent),]
# for(s in 1:length(mdg_not_alien)){
#   #Get occurrences for species of interest
#   occs = read.csv(paste0('Output/GBIF_cleaned/',paste(
#     unlist(strsplit(mdg_not_alien[s], split = ' ')), collapse = '_'),'.csv'))
#   #Check if occurrences are in Madagascar
#   occs_in_afr = extract(shp_africa, cbind(occs$lon,occs$lat))
#   if(any(occs_in_afr$NAME=='Madagascar', na.rm = T)){
#     #If any occurrences in Madagascar
#     spp_list$in_mdg[spp_list$name==mdg_not_alien[s]] = 1
#   }
#   print(s)
# }
# 
# #Check whether there are more alien species in Madagascar by getting list of species in 
# #Madagascar and that we have classified as alien for the rest of the study area
# #Check https://powo.science.kew.org/
# mdg_poss_alien = spp_list %>% filter(in_mdg==1 & alien==1)
# mdg_poss_alien$name
# 
# #Check Kew POWO to see which of these species are native to Madagascar
# mdg_poss_alien$native_mdg = FALSE
# for(s in 1:nrow(mdg_poss_alien)){
#   #Get POWO species name details
#   sp_kew = search_powo(mdg_poss_alien$name[s], filters=c("species", "accepted"))
#   #Get POWO distribution details
#   sp_kew_dist = lookup_powo(strsplit(sp_kew$results[[1]]$url, split = "/taxon/urn:lsid:ipni.org:names:")[[1]][2],
#                             distribution = T)
#   #Check whether POWO says species is native to Madagascar
#   if('MDG' %in% unlist(sp_kew_dist$distribution$natives)){
#     mdg_poss_alien$native_mdg[s] = TRUE
#   }
# }
# #Check whether all these species are native to Madagascar
# mdg_poss_alien$native_mdg
# 
# #Check if there are any species only listed as alien in Madagascar but not on the African
# #mainland
# spp_list$name[spp_list$alien==0 & spp_list$alien_mdg==1]
# 
# #Check if these are native on the African mainland
# aliens_MDG_not_Africa = data.frame(
#   name = spp_list$name[spp_list$alien==0 & spp_list$alien_mdg==1],
#   native= FALSE)
# for(s in 1:nrow(aliens_MDG_not_Africa)){
#   #Get POWO species name details
#   sp_kew = search_powo(aliens_MDG_not_Africa$name[s], filters=c("species", "accepted"))
#   #Get POWO distribution details
#   sp_kew_dist = lookup_powo(strsplit(sp_kew$results[[1]]$url, split = "/taxon/urn:lsid:ipni.org:names:")[[1]][2],
#                             distribution = T)
#   #Check whether POWO says species is native to Africa
#   if("SOUTHERN_AFRICA" %in% unlist(sp_kew_dist$distribution$natives) |
#      "EAST_TROPICAL_AFRICA" %in% unlist(sp_kew_dist$distribution$natives) |
#      "WEST_CENTRAL_TROPICAL_AFRICA" %in% unlist(sp_kew_dist$distribution$natives) |
#      "SOUTH_TROPICAL_AFRICA" %in% unlist(sp_kew_dist$distribution$natives) ){
#     aliens_MDG_not_Africa$native[s] = TRUE
#   }
# } #Problem with Sorghum arundinaceum
# 
# #Get names of potential aliens on the African mainland 
# aliens_MDG_not_Africa$name[!aliens_MDG_not_Africa$native]
# 
# #Add these to aliens on the African mainland (except Sorghum arundinaceum)
# new_aliens = aliens_MDG_not_Africa$name[!aliens_MDG_not_Africa$native]
# new_aliens = new_aliens[new_aliens!='Sorghum arundinaceum']
# spp_list$alien[spp_list$name %in% new_aliens] = 1
# 
# #Assign restoration species
# spp_list$name[spp_list$alien==0 & spp_list$in_mdg==1]
# 
# 
# spp_list$Nbs_restoration_AFR = ifelse(spp_list$alien==0, 1, 0)
# 
