library(tidyverse)
library(rgbif)

# Read in species list
manualSpp = read.csv("../Data/Manual_spp/TES_NbS_SDM_spp_list.csv")

# Remove records with no species epithets
manualSpp = manualSpp %>%
  filter(Species!="") %>%
  arrange(Species)

# Check against GBIF Taxonomic Backbone
manualSppGBIF = data.frame(name = unique(manualSpp$Species),
                          rank = "species",
                          kingdom = "Plantae")
manualSppGBIF = name_backbone_checklist(manualSppGBIF)

# Find unmatched spp and manually check on GBIF.org
manualSppGBIF$verbatim_name[manualSppGBIF$rank!="SPECIES"]
manualSppGBIF$verbatim_name[is.na(manualSppGBIF$species)]
# Change unmatched species
manualSppGBIF$species[manualSppGBIF$verbatim_name=="Acacia ataxacantha"] = "Senegalia ataxacantha"
manualSppGBIF$species[manualSppGBIF$verbatim_name=="Acacia sieberiana"] = "Vachellia sieberiana"
manualSppGBIF$species[manualSppGBIF$verbatim_name=="Mayenus cymosa"] = "Gymnosporia buxifolia"
manualSppGBIF$species[manualSppGBIF$verbatim_name=="Syzygium guineense afromontanum"] = "Syzygium guineense"
manualSppGBIF$species[manualSppGBIF$verbatim_name=="Vachellia robynsiana"] = "Senegalia robynsiana"
manualSppGBIF$species[manualSppGBIF$verbatim_name=="Bauhinia petersiana serpae"] = "Bauhinia macrantha"
# Remove unmatchable species
manualSppGBIF = manualSppGBIF %>%
  filter(!verbatim_name %in% c("Eragrostis spp.", "Adenia neohumbertii"))

# Add growth form and native/exotic data
manualSppGBIF$growthForm = manualSpp$Growth_form[match(manualSppGBIF$verbatim_name,
                                                     manualSpp$Taxon)]
manualSppGBIF$NativeExotic = manualSpp$NativeExotic[match(manualSppGBIF$verbatim_name,
                                                     manualSpp$Taxon)]

# Write to CSV
write.csv(manualSppGBIF, "../Output/Species_list/Manual_spp_GBIFcorrected.csv", 
          row.names = F)





