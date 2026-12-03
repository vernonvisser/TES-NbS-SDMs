library(tidyverse)

# Get species filenames
spp_maxent = read.csv("Output/spp_maxent.csv")
# Get species names (and not file names)
spp_maxent$species = unlist(strsplit(spp_maxent$spp_file, split = ".csv"))
# Create column for recording whether species ran or not
spp_maxent$run = NA

# Get names of species for which directories were created
spp_dir_create = list.files("Output/Maxent_models/", recursive = F)
# Create empty vector to store species which have not run fully
spp_run_partial = c()

# Check species for which directories were created and
for(s in 1:length(spp_dir_create)){

  sp_dir = paste0("Output/Maxent_models/",spp_dir_create[s])
  sp_files = list.files(sp_dir, recursive = F)

  # Get original names of species
  sp_name = spp_dir_create[s]
  # Create file in Maxent_run directory for species for which SDMs were attempted
  if("Variable_importance_43.csv" %in% sp_files){
    # print(paste('Run -', sp_name))
    spp_maxent_sub = spp_maxent %>% filter(species == sp_name)
    spp_maxent_sub$run = T
    write.csv(spp_maxent_sub,
              paste0("Output/Maxent_run/", sp_name,".csv"),
              row.names = F)
  }

  #Get species which have not run fully
  if(!"Variable_importance_43.csv" %in% sp_files){
    spp_run_partial = c(spp_run_partial, sp_name)
  }
}

# Get species for which SDMs were attempted
spp_maxent_attempt_files = list.files("Output/Maxent_run/", recursive = F)
spp_maxent_attempt = unlist(strsplit(spp_maxent_attempt_files, split = ".csv"))

# Get species not run
spp_not_run = spp_dir_create[!spp_dir_create %in% spp_maxent_attempt]
spp_not_run
spp_not_run = spp_not_run[spp_not_run!='NA']

# Create list of species to try running again
spp_to_retry_run = c(spp_not_run, spp_run_partial)
write.csv(data.frame(species = spp_to_retry_run), 'Output/spp_to_retry_run.csv', 
          row.names = F)

# Create list of species successfully run
spp_success_run = spp_maxent_attempt[!spp_maxent_attempt %in% spp_to_retry_run]
write.csv(data.frame(species = spp_success_run), 'Output/spp_success_run.csv', 
          row.names = F)


#### Delete directories for species not run properly after attempting to rerun ####
for(sp in 1:length(spp_run_partial)){
  unlink(paste0('Output/Maxent_models/',spp_run_partial[sp]),
         recursive = T, force = T)
}


#### Check which species have AUC or Boyce values high enough to include in analyses ####
spp_run = list.files("Output/Maxent_models/", recursive = F) # Get species successfully run
# Create empty vectors to store auc and boyce values
aucs = c()
boyces = c()
for(sp in 1:length(spp_run)){
  # Get results file
  results_file = read.csv(paste0('Output/Maxent_models/',spp_run[sp],'/SDM_results.csv'))
  # Get minimum (of climate scenario models) of AUC and Boyce values for each species
  aucs[sp] =  min(results_file$auc)
  boyces[sp] = min(results_file$boyce)
}
# Create dataframe to store AUC and Boyce values
eval_dat = data.frame(species = spp_run,
                      auc = aucs,
                      boyce = boyces)
write.csv(eval_dat, 'Output/Summary_AUC_Boyce.csv', row.names = F)

#Fair
length(eval_dat$auc[eval_dat$auc>0.7])
length(eval_dat$auc[eval_dat$boyce>0.2])

#Good
length(eval_dat$auc[eval_dat$auc>0.8])
length(eval_dat$auc[eval_dat$boyce>0.5])
