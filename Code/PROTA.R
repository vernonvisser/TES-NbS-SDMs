library(raster)
library(rgdal)
library(tidyverse)
library(gdata)
library(rgbif)

#Read in PROTA shapefile 
prota = readOGR('../Data/Africa_Vegetation/PROTA.shp')

#Get study region countries
world = shapefile('C:/Users/Admin/Dropbox/GIS/Mapping_schemes/World_borders/TM_WORLD_BORDERS_SIMPL-0.3/TM_WORLD_BORDERS_SIMPL-0.3.shp')
saf = world[world$ISO3 %in% c('AGO','ZMB','MWI','MOZ','MDG','ZWE','BWA','NAM','ZAF','SWZ','LSO'),]

#Overlay PROTA communities on study area
prota_saf = as.data.frame(over(prota, saf))

#Get PROTA codes from description variable
protaNames = prota$descriptio[!is.na(prota_saf$ISO3)]
protaCodes = unlist(lapply(strsplit(protaNames, split=' '), '[', 1)) %>%
  unique()
#Remove certain PROTA veg types
protaCodes = protaCodes[protaCodes!='water']
protaCodes = protaCodes[protaCodes!='M25b'] #Uses M25a species list
protaCodes = protaCodes[protaCodes!='MabM'] #Mixed veg types
protaCodes = protaCodes[protaCodes!='M11abM'] #Mixed veg types
protaCodes = protaCodes[protaCodes!='M64a'] #Mixed veg types
protaCodes = protaCodes[protaCodes!='M26c'] #Mixed veg types
protaCodes = protaCodes[protaCodes!='M35a'] #No spp data
protaCodes = protaCodes[protaCodes!='M44a'] #Data in 44b
protaCodes = protaCodes[protaCodes!='M48'] #Data in 29e & 39
protaCodes = protaCodes[protaCodes!='M14M'] #Mixed veg types
protaCodes = substring(protaCodes, 2) #Remove "M" from PROTA codes
protaCodes = c(protaCodes, '08a') #Add additional codes not picked up due to abM
protaCodes[order(protaCodes)]

#Create directory for storing PROTA xls files with species and uses
if(!file.exists('../Data/PROTA')){ dir.create('../Data/PROTA', showWarnings = FALSE) }

#Download PROTA veg types species lists and uses
for(p in 1:length(protaCodes)){
  #Get page URL
  URL = paste0('https://apps.worldagroforestry.org/downloads/africamap/Mapping%20unit%20', protaCodes[p], '.xls')
  URLuses = paste0('https://apps.worldagroforestry.org/downloads/africamap/Mapping%20unit%20', protaCodes[p], '_uses.xls')
  #Download xls files
  download.file(URL, destfile = paste0("../Data/PROTA/", protaCodes[p], '.xls'), mode = "wb")
  if(!protaCodes[p]%in%c('20','52','53','57','57a','64a','60a','65','66')){
    download.file(URLuses, destfile = paste0("../Data/PROTA/", protaCodes[p], '_uses.xls'), mode = "wb")
  }
}

#######################################################################################################################
# Join all files together 
#######################################################################################################################
### Files joined together manually - one for mapping unit species and another with just species with uses

#Read in mapping units file
muDat = read.csv('Data/PROTA/All_species_mapping_units.csv')

# #Read in uses file
# library(xlsx)
# usesDat = read.xlsx('../Data/PROTA/All_species_uses.xlsx', sheetIndex = 1, )

#Check species names using GBIF Taxonomic Backbone
sppNames = data.frame(name = muDat$Taxon,
                      rank = "species",
                      kingdon = "Plantae")
checkSpp = unlist(lapply(strsplit(sppNames$name, split=" "), length)) #Get length of taxon name to exclude genera
sppNames = sppNames[!checkSpp %in% c(1,3),]
sppNamesGBIF = name_backbone_checklist(sppNames)
write.csv(sppNamesGBIF, 'Data/GBIF/GBIFacceptedNames.csv', row.names=F)
sppNamesGBIF = read.csv('Data/GBIF/GBIFacceptedNames.csv')
summary(as.factor(sppNamesGBIF$status))

#Remove taxa that are just genera in PROTA dataset
muDat = muDat[!checkSpp %in% c(1,3),]

#Assign accepted names to PROTA dataset
muDat$GBIFSpecies = sppNamesGBIF$species[match(muDat$Taxon, sppNamesGBIF$verbatim_name)]

#Check names with no match
muDat$Taxon[is.na(muDat$GBIFSpecies)] %>% unique()
sppNA_NamesGBIF = name_backbone_checklist(muDat$Taxon[is.na(muDat$GBIFSpecies)], verbose = T)
sppNA_NamesGBIF_accepted = as.data.frame(sppNA_NamesGBIF[sppNA_NamesGBIF$status=="ACCEPTED",])
sppNA_NamesGBIF_accepted = 
  sppNA_NamesGBIF_accepted[order(sppNA_NamesGBIF_accepted$verbatim_name),]
#Seems better to check names manually on GBIF.org

#Change NA names manually
muDat$GBIFSpecies[muDat$Taxon=="Vernonia conferta"] = "Monosis conferta"
muDat$GBIFSpecies[muDat$Taxon=="Acacia erioloba"] = "Vachellia erioloba"
muDat$GBIFSpecies[muDat$Taxon=="Lonchocarpus bussei"] = "Philenoptera bussei"
muDat$GBIFSpecies[muDat$Taxon=="Acacia robusta"] = "Vachellia robusta"
muDat$GBIFSpecies[muDat$Taxon=="Ocotea bullata"] = "Mespilodaphne bullata"
muDat$GBIFSpecies[muDat$Taxon=="Acacia ataxacantha"] = "Senegalia ataxacantha"
muDat$GBIFSpecies[muDat$Taxon=="Acacia sieberiana"] = "Vachellia sieberiana"
muDat$GBIFSpecies[muDat$Taxon=="Rhus pyroides"] = "Searsia pyroides"
muDat$GBIFSpecies[muDat$Taxon=="Rhus ciliata"] = "Searsia ciliata"
muDat$GBIFSpecies[muDat$Taxon=="Rhus lancea"] = "Searsia lancea"
muDat$GBIFSpecies[muDat$Taxon=="Rhus undulata"] = "Searsia undulata"
muDat$GBIFSpecies[muDat$Taxon=="Sarcostemma viminale"] = "Cynanchum viminale"
muDat$GBIFSpecies[muDat$Taxon=="Hartogia capensis"] = "Elaeodendron schinoides"
muDat$GBIFSpecies[muDat$Taxon=="Rhus crenata"] = "Searsia crenata"
muDat$GBIFSpecies[muDat$Taxon=="Rhus glauca"] = "Searsia glauca"
muDat$GBIFSpecies[muDat$Taxon=="Rhus laevigata"] = "Searsia laevigata"
muDat$GBIFSpecies[muDat$Taxon=="Rhus lucida"] = "Searsia lucida"
muDat$GBIFSpecies[muDat$Taxon=="Salsola aphylla"] = "Caroxylon aphyllum"
muDat$GBIFSpecies[muDat$Taxon=="Salsola tuberculata"] = "Caroxylon tuberculatum"
muDat$GBIFSpecies[muDat$Taxon=="Rhus erosa"] = "Searsia erosa"

#Write data to CSV
write.csv(muDat, "Output/Species_list/PROTA_spp.csv", row.names = F)

# #######################################################################################################################
# # TRY data for growth form
# #######################################################################################################################
# #Get TRY trait (growth form) data
# library(data.table)
# trydat = fread(file='Data/TRY/15188.txt', header = T, sep = "\t", dec = ".", quote = "", data.table = T)
# trydat = trydat[trydat$TraitID%in%c(42, 197, 343, 3400, 3401),]
# 
# #Get growth form data from TRY for all PROTA species
# library(purrr)
# growthForms = pmap(list(x=muDat$GBIFSpecies), .f=function(x) unique(trydat$OrigValueStr[trydat$AccSpeciesName %in% x]))
# 
# #Some species seem to match with uncorrected species names rather than GBIF-corrected names
# #Get species with no growth form data using corrected species names
# nogf = muDat$GBIFSpecies[lapply(growthForms, FUN=function(x) length(x))==0]
# nogf %in% trydat$AccSpeciesName
# #Try using uncorrected species names
# nogf = muDat$Taxon[lapply(growthForms, FUN=function(x) length(x))==0]
# nogf %in% trydat$AccSpeciesName
# #Unmatched names
# (unmatchedSpp = unique(trydat$AccSpeciesName[trydat$AccSpeciesName %in% nogf]))
# #Names to change these back to
# muDat[match(unmatchedSpp,muDat$Taxon), c("GBIFSpecies","Taxon")]
# #Change the corrected names back to uncorrected names in new variable
# muDat$TRYspecies = muDat$GBIFSpecies
# muDat$TRYspecies[match(unmatchedSpp,muDat$Taxon)] = muDat$Taxon[match(unmatchedSpp,muDat$Taxon)]
# 
# #Recheck
# growthForms = pmap(list(x=muDat$TRYspecies), .f=function(x) unique(trydat$OrigValueStr[trydat$AccSpeciesName %in% x]))
# nogf = muDat$TRYspecies[lapply(growthForms, FUN=function(x) length(x))==0]
# nogf %in% trydat$AccSpeciesName
# (unmatchedSpp = unique(trydat$AccSpeciesName[trydat$AccSpeciesName %in% nogf]))
# #No unmatched species anymore
# 
# #Species which do not have "tree" in their growth form descriptions
# (notTreeSpp = unique(muDat$TRYspecies[!unlist(lapply(growthForms, FUN=function(x) length(grep('tree', x, ignore.case=T))>0))]))
# #Some of these are trees, but might not have been picked up because the accepted 
# #names in the TRY database don't match those in the GBIF-corrected PROTA names
# trydat[trydat$SpeciesName=='Afzelia africana',] #An example. TRY name is 'Intsia africana'
# #Check if species that don't have "tree" in their growth form descriptions perhaps 
# #match based on the uncorrected TRY names
# (notTreeSpp = unique(muDat$GBIFSpecies[!unlist(lapply(growthForms, FUN=function(x) length(grep('tree', x, ignore.case=T))>0))]))
# (notTreeOrigTryName = notTreeSpp[notTreeSpp %in% trydat$SpeciesName & !notTreeSpp %in% trydat$AccSpeciesName])
# for(s in 1:length(notTreeOrigTryName)){
#   growthForms[muDat$GBIFSpecies==notTreeOrigTryName[s]] = 
#     list(unique(trydat$OrigValueStr[trydat$SpeciesName %in% notTreeOrigTryName[s]]))
# }
# 
# #Check if spp with no growth form data are in TRY dataset
# unmatchedSpp = muDat$TRYspecies[unlist(lapply(growthForms, length))==0]
# unmatchedSpp = unique(unmatchedSpp)[order(unique(unmatchedSpp))]
# muDat$GBIFSpecies[muDat$TRYspecies%in%unmatchedSpp] %in% trydat$SpeciesName
# muDat$GBIFSpecies[muDat$TRYspecies%in%unmatchedSpp] %in% trydat$AccSpeciesName
# unmatchedSpp = muDat$GBIFSpecies[unlist(lapply(growthForms, length))==0]
# unmatchedSpp = unique(unmatchedSpp)[order(unique(unmatchedSpp))]
# muDat$GBIFSpecies[muDat$TRYspecies%in%unmatchedSpp] %in% trydat$SpeciesName
# muDat$GBIFSpecies[muDat$TRYspecies%in%unmatchedSpp] %in% trydat$AccSpeciesName
# unmatchedSpp = muDat$Taxon[unlist(lapply(growthForms, length))==0]
# unmatchedSpp = unique(unmatchedSpp)[order(unique(unmatchedSpp))]
# muDat$GBIFSpecies[muDat$TRYspecies%in%unmatchedSpp] %in% trydat$SpeciesName
# muDat$GBIFSpecies[muDat$TRYspecies%in%unmatchedSpp] %in% trydat$AccSpeciesName
# 
# #Get unique growth forms
# uniqgf = data.frame(gf = unique(unlist(growthForms))) %>% arrange(gf)
# write.csv(uniqgf, "Output/Species_list/TRY_unique_growthforms.csv", row.names=F)
# #Manually check growth forms to assign to herbaceous/tree
# unique(muDat$Taxon[unlist(lapply(growthForms, function(x) length(grep('xerohalophyte', x, ignore.case = F))>0 ))])
# #Read in manually assigned growth forms list (from unique TRY growth forms)
# uniqgf = read.csv("Output/Species_list/TRY_unique_growthforms_edited.csv")
# 
# #Assign tree growth form to muDat
# treeForms = uniqgf$gf[uniqgf$tree==1]
# muDat$tree = unlist(lapply(growthForms, function(x) any(treeForms %in% x) ))
# muDat$tree = unlist(lapply(growthForms, function(x) length(grep('tree', x, ignore.case = T))>0))
# #Some grasses have "Herb/Tree" in their growth forms. Change these to not be trees
# grasses = unlist(lapply(growthForms, function(x) length(grep('grass', x, ignore.case = T))>0 ))
# muDat$tree[muDat$tree & grasses] = FALSE
# grasses = unlist(lapply(growthForms, function(x) length(grep('graminoid', x, ignore.case = T))>0 ))
# muDat$tree[muDat$tree & grasses] = FALSE
# #Make NA any species not in the TRY dataset
# muDat$tree[which(unlist(lapply(growthForms, function(x) length(x)==0)))] = NA
# 







