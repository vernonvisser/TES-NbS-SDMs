library(rgbif)
library(countrycode)
library(tidyverse)

#Countries in study area
st_a_countries = c('Angola','Zambia','Malawi','Mozambique','Zimbabwe','Botswana',
                   'Namibia','South Africa','Lesotho','Eswatini','Madagascar') %>%
  countrycode(origin = 'country.name', destination = 'iso2c')

# Set up your username etc., which will be needed later
user = "vervis" # GBIF user name
pwd = "9krZQ5gFYeH!bzA" # GBIF password
email = "vervis@gmail.com" # Your email

# First get the taxon key
plantaeKey = name_suggest(q = 'Plantae', rank = "kingdom")

# Set up the download. This query is sent to GBIF, just as you did manually and then we need to import the download after this.
st_a_download_req = occ_download(
  pred_in("taxonKey", plantaeKey$data$key), # Set the taxonKey
  pred("hasCoordinate", TRUE), # Select only records with coordinates
  pred_in("country", st_a_countries), # Select only records in South Africa
  # pred_not(pred("basisOfRecord ", "FOSSIL_SPECIMEN")),
  pred("hasGeospatialIssue", F),
  # pred_not(pred_in("OccurrenceIssue ", c("BASIS_OF_RECORD_INVALID",'COORDINATE_INVALID',
  #               'COORDINATE_OUT_OF_RANGE','COORDINATE_PRECISION_INVALID',
  #               'COORDINATE_REPROJECTION_SUSPICIOUS','COORDINATE_UNCERTAINTY_METERS_INVALID',
  #               'COUNTRY_COORDINATE_MISMATCH','PRESUMED_NEGATED_LATITUDE',
  #               'PRESUMED_NEGATED_LONGITUDE','PRESUMED_SWAPPED_COORDINATE',
  #               'TAXON_MATCH_FUZZY','ZERO_COORDINATE'))), 
  pred("occurrenceStatus", 'PRESENT'),
  pred_lt("coordinateUncertaintyInMeters", 15000),
  format = "SPECIES_LIST", # Get species list
  user = user, pwd = pwd, email = email # Give rgbif your credentials for GBIF
)

st_a_download_req

occ_download_wait('0174784-210914110416597')

# Download the dataset from GBIF and import it into R
# st_a_spp = occ_download_get(key = "0174784-210914110416597", 
#                             path = "../Data/GBIF/", 
#                             overwrite = TRUE) %>% #Download the data
#   occ_download_import(st_a_spp, na.strings = c("", NA), quote = "") #Import data into R
st_a_spp = occ_download_import(as.download("../Data/GBIF/0174784-210914110416597.zip"), 
                               na.strings = c("", NA), quote = "")

# Remove NAs and duplicate species
st_a_spp = st_a_spp %>%
  filter(!is.na(species)) %>%
  filter(taxonomicStatus=='ACCEPTED') %>%
  distinct(species, .keep_all= TRUE)

# Write to CSV
write.csv(st_a_spp, "../Output/Species_list/GBIF_study_area_spp.csv", row.names = F)
