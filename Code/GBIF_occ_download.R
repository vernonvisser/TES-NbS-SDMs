###################################################################################
## Occurrence data download and cleaning
###################################################################################
# Ocurrence data download from GBIF
user = "vervis" # GBIF user name
pwd = "9krZQ5gFYeH!bzA" # GBIF password
email = "vervis@gmail.com" # Your email

library(rgbif)

# Set up your username etc., which will be needed later
# user = "" # GBIF user name
# pwd = "" # GBIF password
# email = "" # Your email

#Get species list
sppList = read.csv("Output/Species_list/Combined_list.csv")
sppList$genus = unlist(lapply(strsplit(sppList$name, split = " "), "[", 1))
sppList$spEpithet = unlist(lapply(strsplit(sppList$name, split = " "), "[", 2))

# Get GBIF species keys
gbif_species_keys = sppList %>%
  pull("name") %>%
  name_backbone_checklist()  %>% # Match to backbone
  filter(!matchType == "NONE") %>% # Get only matched names
  pull(usageKey) # Get the gbif specieskeys

# Create GBIF download using matched gbif_species_keys from above 
downloadSetup = occ_download(
  pred_in("speciesKey", gbif_species_keys),
  pred_in("basisOfRecord", c('PRESERVED_SPECIMEN','HUMAN_OBSERVATION','OBSERVATION','MACHINE_OBSERVATION')),
  pred("hasCoordinate", TRUE),
  pred("hasGeospatialIssue", FALSE),
  pred_gte("year", 1950),
  format = "SIMPLE_CSV",
  user = user,pwd = pwd,email = email
)

# We can now look at the download key
downloadSetup

# Save citation
writeLines(attr(downloadSetup, "citation"), "Data/GBIF/GBIF_download_citation.txt")

# Take a look and see if our download is ready and see metadata associated with it
occ_download_meta(key = "0142651-230224095556074")

# Download the dataset from GBIF to a folder you choose
occurrences = occ_download_get(key = "0142651-230224095556074", path = "Data/GBIF/", overwrite = TRUE) 

# Unzip the downloaded data
unzip("Data/GBIF/0142651-230224095556074.zip", exdir="Data/GBIF/")



###################################################################################
# GBIF occurrence data splitting into separate files per species
###################################################################################
library(LaF)

# Get column names of the GBIF download file
hdr = scan('Data/GBIF/0142651-230224095556074.csv', sep='\t', what='character', skip=0, nlines=1, fill=T)

#Create new file with " replaced by '
#Open the input and output files
conin <- file('Data/GBIF/0142651-230224095556074.csv', "rt")
conout <- file("Data/GBIF/GBIFdata.csv", "wt")
# we will be reading blocks of data: number of lines read:
blocksize <- 1E6
while(TRUE) {
  lines <- readLines(conin, n=blocksize)
  # replace '"' by '', using fixed=TRUE is much faster
  lines <- gsub('\"', '', lines, fixed=TRUE)
  # write the lines without the '"' to the output connection
  writeLines(lines, conout)
  # test to see if we have reached the end of the file; if so quit loop
  if (length(lines) < blocksize) break;
}
close(conin)
close(conout)

# Use LaF to open connection to GBIF download file
# Check a few lines
scan('Data/GBIF/0142651-230224095556074.csv', sep='\t', what='character', skip=1237, nlines=1, fill=T, quote = "")
scan('Data/GBIF/GBIFdata.csv', sep='\t', what='character', skip=2, nlines=1, fill=T, quote = "")
# Open us LaF
datlaf = laf_open_csv('Data/GBIF/GBIFdata.csv', 
                      column_types = c('string','string','string','string','string','string','string','string','string',
                                       'string','string','string','string','string','string','string',
                                       'string','string','string','string','string','string','string','string',
                                       'string','string','string','string','string','string','string','string',
                                       'string','string','string','string','string','string','string','string',
                                       'string','string','string','string','string','string','string','string','string',
                                       'string'),
                      column_names=hdr,
                      sep='\t', skip=1, ignore_failed_conversion=T)

#Loop to read in data from GBIFdata.csv and write to separate files for each species
sub = 1
while(TRUE){
  print(sub)
  #Read in subset of the GBIF file
  subDat = datlaf[c(1+c(sub-1)*50000):c(sub*50000),c(1,10,13,16,17,22,23,24,33,36,50)]
  sub = sub + 1
  #Test to see if there are any remaining rows, else end loop
  if (nrow(subDat)==0) break;
  #Get vector of unique species names
  spp = unique(subDat$species)
  #Split into genera and species epithets
  genera = unname(unlist(sapply(spp, function(x) lapply(strsplit(as.character(x), split=' '),'[',1))))
  spEpithets = unname(unlist(sapply(spp, function(x) lapply(strsplit(as.character(x), split=' '),'[',2))))
  
  #Get list of CSVs already written for species
  sppFiles = list.files("Data/GBIF/GBIF_species")
  
  #Loop through species and write data to CSV for each species
  for(s in 1:length(spp)){
    spFileName = paste0(genera[s],"_",spEpithets[s],".csv")
    spDat = subDat[subDat$species==spp[s],]
    if(spFileName%in%sppFiles){
      write.table(spDat, paste0("Data/GBIF/GBIF_species/",spFileName), 
                  sep = ",", col.names = !file.exists(paste0("Data/GBIF/GBIF_species/",spFileName)), 
                  append = T, row.names=F)
    } else {
      write.csv(spDat, paste0("Data/GBIF/GBIF_species/",spFileName), row.names=F) 
    }
  }
}