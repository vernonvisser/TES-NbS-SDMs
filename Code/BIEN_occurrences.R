library(BIEN)
library(tidyverse)
library(rgbif)

bien_countries = BIEN_metadata_list_political_names()

#Countries in study area
st_a_countries = c('Angola','Zambia','Malawi','Mozambique','Zimbabwe','Botswana',
                   'Namibia','Lesotho','Swaziland','Madagascar') #South Africa

#Check country names
st_a_countries %in% bien_countries$country

#Get BIEN data for South Africa
occ_sa = BIEN_occurrence_country(country = "South Africa")
summary(as.factor(occ_sa$datasource))
#Check number of occurrences that are not from GBIF
occ_sa %>% filter(!is.na(latitude) & datasource!='GBIF') %>% 
  nrow()

#Get BIEN occurrences for countries other than South Africa in the study region
occ_others = BIEN_occurrence_country(country =  st_a_countries)

#Join SA and other countries' data
occ_bien = occ_sa %>% 
  bind_rows(occ_others)

#Remove occurrences without names and coordinates
occ_bien = occ_bien %>% 
  filter(!is.na(scrubbed_species_binomial) & !is.na(latitude))

#Get unique species names
bien_spp = occ_bien %>% 
  distinct(scrubbed_species_binomial) %>% 
  arrange(scrubbed_species_binomial) %>% 
  pull(scrubbed_species_binomial)
#Check for GBIF names
occ_bien_gbifnames =  name_parse(bien_spp)
#Check whether species names match with GBIF names
bien_spp[!bien_spp %in% occ_bien_gbifnames$canonicalname]
#Remove one unmatched species
occ_bien = occ_bien %>% 
  filter(scrubbed_species_binomial!="Argyroderma x octophyllum")
bien_spp = bien_spp[bien_spp!="Argyroderma x octophyllum"]

#Convert bien_spp to a dataframe
bien_spp = data.frame(species = bien_spp)

#Write to CSV
write.csv(occ_bien, file = "Data/BIEN/BIEN_occurrences.csv", row.names = F)
write.csv(bien_spp, file = "Output/Species_list/BIEN_species.csv", row.names = F)
