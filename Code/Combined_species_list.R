library(tidyverse)
library(rgbif)

# Read in different species lists
manual_spp_GBIF = read.csv('Output/Species_list/Manual_spp_GBIFcorrected.csv')
prota_spp_GBIF = read.csv('Output/Species_list/PROTA_spp.csv')
gbif_st_a_spp = read.csv("Output/Species_list/GBIF_study_area_spp.csv")
bien_spp_GBIF = read.csv('Output/Species_list/BIEN_species.csv')

# Remove duplicate species in PROTA dataset
prota_spp_GBIF = prota_spp_GBIF %>% arrange(GBIFSpecies)
prota_spp_GBIF = prota_spp_GBIF %>% distinct(GBIFSpecies, .keep_all = T)

# Remove duplicate species in Manual dataset, but keep those classified as trees
# Identify species classified as trees
manual_spp_GBIF_tree = aggregate(manual_spp_GBIF$growthForm, by=list(manual_spp_GBIF$species), FUN = function(x) 
  length(grep("tree", x, ignore.case = T))>0)
# Remove duplicates
manual_spp_GBIF = manual_spp_GBIF %>% distinct(species, .keep_all = T)
# Add tree as a variable
manual_spp_GBIF$tree_intern = manual_spp_GBIF_tree$x[match(manual_spp_GBIF$species, manual_spp_GBIF_tree$Group.1)]

# Remove species from GBIF list that are in PROTA and Manual list
# gbif_st_a_spp = gbif_st_a_spp %>%
#   filter(!gbif_st_a_spp$species %in% manual_spp_GBIF$species,
#          !gbif_st_a_spp$species %in% prota_spp_GBIF$NewSpecies)

# Remove species from PROTA and Manual list that are not in GBIF list (no occurrences
# available anyway)
# manual_spp_GBIF = manual_spp_GBIF %>%
#   filter(!manual_spp_GBIF$species %in% gbif_st_a_spp$species)
# prota_spp_GBIF = prota_spp_GBIF %>%
#   filter(!prota_spp_GBIF$NewSpecies %in% gbif_st_a_spp$species)

# Get a combined list
spp_list = data.frame(name = c(gbif_st_a_spp$species,
                               manual_spp_GBIF$species,
                               prota_spp_GBIF$GBIFSpecies,
                               bien_spp_GBIF$species),
                      OrigName = c(rep(NA, nrow(gbif_st_a_spp)),
                               manual_spp_GBIF$verbatim_name,
                               prota_spp_GBIF$Taxon,
                               rep(NA, nrow(bien_spp_GBIF))),
                      source = c(rep("GBIF", nrow(gbif_st_a_spp)),
                                 rep("Manual", nrow(manual_spp_GBIF)),
                                 rep("PROTA", nrow(prota_spp_GBIF)),
                                 rep("BIEN", nrow(bien_spp_GBIF))),
                      nativeExotic_intern = c(rep(NA, nrow(gbif_st_a_spp)),
                                              manual_spp_GBIF$NativeExotic,
                                              rep(NA, nrow(prota_spp_GBIF)),
                                              rep(NA, nrow(bien_spp_GBIF))),
                      growthForm_intern = c(rep(NA, nrow(gbif_st_a_spp)),
                                            manual_spp_GBIF$growthForm,
                                            rep(NA, nrow(prota_spp_GBIF)),
                                            rep(NA, nrow(bien_spp_GBIF))),
                      tree_intern = c(rep(NA, nrow(gbif_st_a_spp)),
                                      manual_spp_GBIF$tree_intern,
                                      rep(NA, nrow(prota_spp_GBIF)),
                                      rep(NA, nrow(bien_spp_GBIF)))
                      )

# Order by species name
spp_list = spp_list %>% arrange(name)

# # Check for duplicates in spp_list
# dups = spp_list$name[duplicated(spp_list$name)] # Get duplicate species names
# dups_spp_list = spp_list %>% filter(name%in%dups) %>% arrange(name) #Get dataset of duplicate species
# # Create new dataset comparing growth forms between different data sources for duplicate species
# dups_spp_list_gf = dups_spp_list %>% 
#   select(name, source, growthForm) %>% 
#   pivot_wider(
#   names_from = source,
#   values_from = growthForm
# )
# # Assign as "tree" all species for which any of PROTA or Manual described the species as trees
# dups_spp_list_gf$tree = ifelse(dups_spp_list_gf$Manual=='Tree' & !is.na(dups_spp_list_gf$Manual) |
#                                  dups_spp_list_gf$PROTA=='Tree' & !is.na(dups_spp_list_gf$PROTA),
#                                'Tree', FALSE)
# # Remove duplicates from spp_list
# # spp_list = spp_list %>% distinct(name, .keep_all = T)
# # Assign as "Tree" based on dups_spp_list_gf
# spp_list$tree = dups_spp_list_gf$tree[match(spp_list$name, dups_spp_list_gf$name)]
# spp_list$growthForm = ifelse(spp_list$growthForm=="Tree" & !is.na(spp_list$growthForm) |
#                                spp_list$tree=="Tree" & !is.na(spp_list$tree),
#                              "Tree", spp_list$growthForm)


#######################################################################################################################
# Get growth form based on TRY database
#######################################################################################################################
#Get TRY trait (growth form) data
library(data.table)
trydat = fread(file='Data/TRY/15188.txt', header = T, sep = "\t", dec = ".", quote = "", data.table = T)
trydat = trydat[trydat$TraitID%in%c(42, 197, 343, 3400, 3401),]

#Get growth form data from TRY for all PROTA species
library(purrr)
# growthForms = pmap(list(x=spp_list$name), .f=function(x) unique(trydat$OrigValueStr[trydat$AccSpeciesName %in% x]))
# save(growthForms, file = "Output/Species_list/growthForms.RData")
load("Output/Species_list/growthForms.RData")

#Some species seem to match with uncorrected species names rather than GBIF-corrected names
#Get species with no growth form data using corrected species names
nogf = spp_list$name[lapply(growthForms, FUN=function(x) length(x))==0]
summary(nogf %in% trydat$AccSpeciesName)
#Try using uncorrected species names
nogf = spp_list$OrigName[lapply(growthForms, FUN=function(x) length(x))==0]
summary(nogf %in% trydat$AccSpeciesName)
#Unmatched names
(unmatchedSpp = unique(trydat$AccSpeciesName[trydat$AccSpeciesName %in% nogf]))
#Names to change these back to
spp_list[match(unmatchedSpp,spp_list$OrigName), c("name","OrigName")]

#Recheck
growthFormsUnmatched = pmap(list(x=spp_list$OrigName[spp_list$OrigName%in%unmatchedSpp]), 
                            .f=function(x) unique(trydat$OrigValueStr[trydat$AccSpeciesName %in% x]))
#Add these growth forms to other growth forms data

counter = 0
for(l in which(spp_list$OrigName %in% unmatchedSpp)){
  counter = counter + 1
  growthForms[[l]] = growthFormsUnmatched[[counter]]
}

#Get unique growth forms
uniqgf = data.frame(gf = unique(unlist(growthForms))) %>% arrange(gf)
write.csv(uniqgf, "Output/Species_list/TRY_unique_growthforms.csv", row.names=F)
#Manually check growth forms to assign to herbaceous/tree
unique(spp_list$name[unlist(lapply(growthForms, function(x) length(grep('Vine, Subshrub, Shrub', x, ignore.case = F))>0 ))])
#Read in manually assigned growth forms list (from unique TRY growth forms)
uniqgf_ed = read.csv("Output/Species_list/TRY_unique_growthforms_edited.csv")

#Assign TRY growth forms to spp_list
treeForms = uniqgf_ed$gf[uniqgf_ed$tree==1 & !is.na(uniqgf_ed$tree)]
spp_list$TRYtree = unlist(lapply(growthForms, function(x) any(treeForms %in% x) ))
shrubForms = uniqgf_ed$gf[uniqgf_ed$shrub==1 & !is.na(uniqgf_ed$shrub)]
spp_list$TRYshrub = unlist(lapply(growthForms, function(x) any(shrubForms %in% x) ))
herbForms = uniqgf_ed$gf[uniqgf_ed$herb==1 & !is.na(uniqgf_ed$herb)]
spp_list$TRYherb = unlist(lapply(growthForms, function(x) any(herbForms %in% x) ))
climberForms = uniqgf_ed$gf[uniqgf_ed$climber==1 & !is.na(uniqgf_ed$climber)]
spp_list$TRYclimber = unlist(lapply(growthForms, function(x) any(climberForms %in% x) ))
#Make NA any species not in the TRY dataset
spp_list$TRYtree[which(unlist(lapply(growthForms, function(x) length(x)==0)))] = NA
spp_list$TRYshrub[which(unlist(lapply(growthForms, function(x) length(x)==0)))] = NA
spp_list$TRYherb[which(unlist(lapply(growthForms, function(x) length(x)==0)))] = NA
spp_list$TRYclimber[which(unlist(lapply(growthForms, function(x) length(x)==0)))] = NA

#######################################################################################################################
# Add Global Tree dataset
#######################################################################################################################
#https://tools.bgci.org/global_tree_search.php
# Get Global Tree dataset
globalTree = read.csv("Data/GlobalTreeSearch/global_tree_search_trees_1_5.csv")
globalTree = data.frame(name = globalTree$TaxonName,
                        rank = 'species',
                        kingdom = 'Plantae')
# Remove duplicated records
globalTree = globalTree[!duplicated(globalTree$name),]

# Check against GBIF Taxonomic Backbone
# Break into ~5000 record segments to make it work
counter = 1
globalTreeGBIF = {}
for(i in 1:11){
  if(i<12){
    globalTreeGBIF.i = name_backbone_checklist(globalTree[counter:c(counter + 5000),])
    counter = counter + 5000
    globalTreeGBIF = rbind(globalTreeGBIF, globalTreeGBIF.i)
  } else {
    globalTreeGBIF.i = name_backbone_checklist(globalTree[counter:nrow(globalTree),])
    globalTreeGBIF = rbind(globalTreeGBIF, globalTreeGBIF.i)
  }
  
}
# Write to CSV
write.csv(globalTreeGBIF, "Output/Species_list/Global_Tree_Search_GBIF_corrected.csv", row.names = F)

# Read in CSV
globalTreeGBIF = read.csv("Output/Species_list/Global_Tree_Search_GBIF_corrected.csv")

# Drop NAs and duplicated names
globalTreeGBIF = globalTreeGBIF %>%
  drop_na(verbatim_name) %>%
  distinct(verbatim_name, .keep_all = T)


# Add Global Tree Search trees to spp_list
spp_list$GlobalTree = NA
spp_list$GlobalTree[spp_list$name %in% globalTreeGBIF$species] = TRUE

#Write to CSV
write.csv(spp_list, "Output/Species_list/Combined_list.csv", row.names = F)

# #######################################################################################################################
# # Add native/alien status from originr package (archived)
# #######################################################################################################################
# # https://cran.r-project.org/src/contrib/Archive/originr/
# library(originr)
# nsr_countries
# 
# spp_list$GISD = NA
# spp = unique(spp_list$name)
# for(s in 1:length(spp)){
#   gisddat = gisd(spp[s])
#   if(!is.null(gisddat[[1]]$alien_range)){
#     if(any(gisddat[[1]]$alien_range %in% c("south africa","namibia","botswana","zimbabwe","mozambique",
#                                     "zambia","madagascar","malawi","lesotho","swaziland","eswatini"))){
#       spp_list$GISD[spp_list$name %in% spp[s]] = "alien"
#     }
#     
#   }
# }
# summary(as.factor(spp_list$GISD))

spp_list_unique = spp_list %>% distinct(name)
spp_list_unique

countries = c('Angola','Zambia','Malawi','Mozambique','Zimbabwe','Botswana',
                   'Namibia','Lesotho','Swaziland','Madagascar','South Africa')

library(kewr)
check_status <- function(species) {
  result <- search_powo(species)
  if(!is.null(result$results)){
    powo_id <- result$results[[1]]$fqId %>% 
      str_remove(pattern = 'urn:lsid:ipni.org:names:')
    species_info <- lookup_powo(powo_id, distribution = T)
    
    dat_sp = data.frame(species, country = countries, native = NA, alien = NA)
    
    for(cntry in 1:length(countries)){
      dat_sp$native[cntry] <- any(grepl(countries[cntry], species_info$distribution$native, ignore.case = TRUE))
      dat_sp$alien[cntry] <- any(grepl(countries[cntry], species_info$distribution$introduced, ignore.case = TRUE))
    }
    
    return(dat_sp)
  }
}


# Apply to the species list
spp_list_unique_alien <- do.call(rbind, apply(spp_list_unique, 1, function(row) {
  check_status(row["name"])
}))

#Write to CSV
write.csv(spp_list_unique_alien, "Output/Species_list/Combined_list_unique_aliens.csv", row.names = F)






# Make a note of species from PROTA or Manual dataset that are not in GBIF or BIEN
spp_list$noOcc = 0
manSppNGBIF = manual_spp_GBIF$species[!manual_spp_GBIF$species %in% gbif_st_a_spp$species &
                                        !manual_spp_GBIF$species %in% bien_spp_GBIF$species]
spp_list$noOcc[spp_list$name%in%manSppNGBIF] = 1
protaSppNGBIF = prota_spp_GBIF$GBIFSpecies[!prota_spp_GBIF$GBIFSpecies %in% gbif_st_a_spp$species &
                                             !prota_spp_GBIF$species %in% bien_spp_GBIF$species]
spp_list$noOcc[spp_list$name%in%protaSppNGBIF] = 1


summary(as.factor(spp_list$noOcc))
spp_list %>% filter(noOcc==1) %>% 
  pull(name)








