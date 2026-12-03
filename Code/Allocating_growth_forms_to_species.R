# https://github.com/traitecoevo/growthform

#install.packages("devtools") # if necessary
devtools::install_github("ropenscilabs/datastorr")
devtools::install_github("traitecoevo/growthform")
pacman::p_load(tidyverse, growthform)

gfdat = read.csv('Data/Taseski_growthforms/consensus_species_growthform.csv')

spp_maxent = read.csv("Output/spp_maxent.csv")

# Get species names (and not file names)
spp_maxent$species = unlist(strsplit(spp_maxent$spp_file, split = ".csv"))
spp_maxent$sp = unlist(lapply(strsplit(spp_maxent$species, split = "_"), paste, collapse = ' '))

#Get growth forms
gfs = growth_form_lookup_table(spp_maxent$sp)
spp_maxent = spp_maxent %>% left_join(gfs, by = join_by(sp))

sp_combined = read.csv('Output/Species_list/Combined_list.csv')

spp_maxent$TRYtree = sp_combined$TRYtree[match(spp_maxent$sp, sp_combined$name)]
spp_maxent$GlobalTree = sp_combined$GlobalTree[match(spp_maxent$sp, sp_combined$name)]
length(spp_maxent$gf[!is.na(spp_maxent$gf)])
