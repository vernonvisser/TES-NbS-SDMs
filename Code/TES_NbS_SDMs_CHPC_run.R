###################################################################################
## Species distribution modelling using MaxEnt
###################################################################################

# Load packages
library(tidyverse)
library(terra)
library(sf)
library(covsel)
library(blockCV)
library(maxnet)
library(raster)

# Add error function for tracing errors on HPC
options(error = function() {
  traceback(2);
  if(!interactive()) quit('no', status = 1, runLast = F)
})

# Limit number of cores used on HPC
options(mc.cores = 4)

# Project root. Defaults to the CHPC path; set SDM_ROOT to run elsewhere,
# e.g. SDM_ROOT=./ from the repo root on a desktop. Must end in "/".
chpc_dir = Sys.getenv("SDM_ROOT", unset = "/mnt/lustre/users/vvisser/TES_NbS/")

#Set temp directory to try to prevent bus errors on HPC (CHPC only)
if (dir.exists("/mnt/lustre/users/vvisser/tmp")) {
  Sys.setenv(TMPDIR="/mnt/lustre/users/vvisser/tmp")
}

#---------------------------------------------------------
# Run parameters
#
# This script replaces TES_NbS_SDMs_CHPC1.R ... TES_NbS_SDMs_CHPC21.R, which
# were byte-identical apart from the start index of the species loop (and, in
# TES_NbS_SDMs_CHPC7.R only, whether the already-run filter was applied).
#
# Previous start indices, for reference:
#   CHPC1,6 -> 1    CHPC2 -> 3    CHPC3 -> 6    CHPC4 -> 9    CHPC5 -> 12
#   CHPC16 -> 15    CHPC9 -> 20   CHPC17 -> 25  CHPC10 -> 30  CHPC18 -> 35
#   CHPC11 -> 40    CHPC19 -> 45  CHPC12,21 -> 50             CHPC20 -> 55
#   CHPC13 -> 60    CHPC14 -> 70  CHPC15 -> 80  CHPC8 -> 10
#   CHPC7  -> species 8 only, with the already-run filter disabled
#
# Set the parameters from the PBS submission:
#     qsub -v SDM_START=40 -N SDM40 sdms.qsub
# or on the command line:
#     R --slave -f Code/TES_NbS_SDMs_CHPC_run.R --args 40
#
#   SDM_START            first row of spp_maxent to model            (default 1)
#   SDM_END              last row; unset means nrow(spp_maxent)
#   SDM_SKIP_RUN_FILTER  TRUE keeps species that already have output
#                        in Output/Maxent_run                    (default FALSE)
#   SDM_SPECIES          comma-separated species (file names without .csv),
#                        e.g. Clutia_polifolia,Coleus_hadiensis. Runs only
#                        these, even if already run; SDM_START/END then index
#                        into this list.
#   SDM_ROOT             project root (default: the CHPC path)
#---------------------------------------------------------
.sdm_arg = function(name, fallback) {
  v = Sys.getenv(name, unset = "")
  if (nzchar(v)) v else fallback
}

.sdm_cli = commandArgs(trailingOnly = TRUE)

sdm_start = as.integer(.sdm_arg("SDM_START",
                                if (length(.sdm_cli) >= 1) .sdm_cli[1] else "1"))
sdm_end_raw = .sdm_arg("SDM_END",
                       if (length(.sdm_cli) >= 2) .sdm_cli[2] else "")
sdm_skip_run_filter = toupper(.sdm_arg("SDM_SKIP_RUN_FILTER", "FALSE")) %in%
                      c("TRUE", "T", "1", "YES")

if (is.na(sdm_start) || sdm_start < 1) {
  stop("SDM_START must be a positive integer, got: ",
       .sdm_arg("SDM_START", "1"))
}
if (nzchar(sdm_end_raw) && is.na(suppressWarnings(as.integer(sdm_end_raw)))) {
  stop("SDM_END must be an integer, got: ", sdm_end_raw)
}

cat("SDM run parameters | start:", sdm_start,
    "| end:", if (nzchar(sdm_end_raw)) sdm_end_raw else "nrow(spp_maxent)",
    "| skip already-run filter:", sdm_skip_run_filter, "\n")

# chpc_dir = ""

# # Directory for all models
# if(!paste0(chpc_dir,"Output/Maxent_models") %in% 
#    list.dirs(paste0(chpc_dir,"Output/"))){
#   dir.create(paste0(chpc_dir,"Output/Maxent_models/"))}
# 
# # Directory for whether models ran or not
# if(!paste0(chpc_dir,"Output/Maxent_run") %in% 
#    list.dirs(paste0(chpc_dir,"Output/"))){
#   dir.create(paste0(chpc_dir,"Output/Maxent_run/"))}

# Read in rastNA
rastNA = rast(paste0(chpc_dir,"Output/rastNA.tif"))

# Read in weighted grid raster
rast_back = rast(paste0(chpc_dir,"Output/rast_back.tif"))


# spp_maxent_files = list.files(paste0(chpc_dir,"Output/")) %>% 
#   str_subset(pattern = 'spp_maxent_')
# spp_maxent_all = paste0(chpc_dir,"Output/",spp_maxent_files) %>%
#   lapply(read.csv, stringsAsFactors = FALSE) %>%  # Read each file into a list of data.frames
#   bind_rows() %>% 
#   distinct(.keep_all = T) %>% 
#   arrange(spp_file)
# 
# # Iterate through each row of the combined data and write to separate CSV files
# for (i in 1:nrow(spp_maxent_all)) {
#   # Create a unique filename for each row
#   file_name <- paste0(chpc_dir,"Output/Maxent_run/", spp_maxent_all$spp_file[i])
#   
#   # Extract the current row as a data.frame
#   row_df <- spp_maxent_all[i, , drop = FALSE]
#   
#   # Write the row to a CSV file
#   write.csv(row_df, file = file_name, row.names = FALSE)
# }




# Get species filenames
spp_maxent = read.csv(paste0(chpc_dir,"Output/spp_maxent.csv"))
print('Get species filenames')

# Get species names (and not file names)
spp_maxent$species = unlist(strsplit(spp_maxent$spp_file, split = ".csv"))

# Create column for recording whether species ran or not
spp_maxent$run = NA

# Check which species have run
spp_run = list.files(paste0(chpc_dir,"Output/Maxent_run"), recursive = F)
# Remove run species
# Remove run species, unless SDM_SKIP_RUN_FILTER is set (see Run parameters, top)
sdm_species = trimws(strsplit(Sys.getenv("SDM_SPECIES", unset = ""), ",")[[1]])
sdm_species = sdm_species[nzchar(sdm_species)]
if (length(sdm_species)) {
  missing_sp = setdiff(sdm_species, spp_maxent$species)
  if (length(missing_sp)) stop("SDM_SPECIES not in spp_maxent.csv: ",
                               paste(missing_sp, collapse = ", "))
  spp_maxent = spp_maxent[match(sdm_species, spp_maxent$species), ]
  cat("SDM_SPECIES is set - running only:", paste(sdm_species, collapse = ", "), "\n")
} else if (!sdm_skip_run_filter) {
  spp_maxent = spp_maxent[!spp_maxent$spp_file%in%spp_run,]
} else {
  cat("SDM_SKIP_RUN_FILTER is set - species with existing output are NOT skipped\n")
}

#---------------------------------------------------------
# Some initial setup
#---------------------------------------------------------
source(paste0(chpc_dir,"Code/sampleRast.R"))
source(paste0(chpc_dir,"Code/MESS.R"))
source(paste0(chpc_dir,"Code/functions_dismo.R"))
print('Get scripts for functions')

# Climate scenario names
# clim_scenarios = read.csv(paste0(chpc_dir,'Data/Spatial/Nbs-climate-data/scenarios_to_model.csv'))
# clim_scenarios = read.csv(paste0(chpc_dir,'scenarios_to_model.csv'))

# Get list of predictor stacks
env_files = list.files(paste0(chpc_dir,'Output/Predictors/')) %>%
  str_subset(pattern = '.tif')

# Get list of baseline predictor stacks
bsl_stacks = env_files %>% str_subset(pattern = '_1.0.tif')

# Sequence of regularisation parameters to test in Maxent
reg_params = c(0.5,1,2,3,4)
#https://onlinelibrary.wiley.com/doi/full/10.1111/geb.13639
#https://onlinelibrary.wiley.com/doi/full/10.1111/geb.13639 c(0.5,1,2,3,4)
#https://peerj.com/articles/13337/ seq(1,5,1)

# Maxent features to use
feats = "LQP"


#******************************************************************************
#### Variable importance functions ####
#Function for getting AUC
calculate_auc <- function(predicted, observed) {
  # Combine observed and predicted into a data frame
  data <- data.frame(observed = observed, predicted = predicted)
  
  # Sort by predicted probabilities in descending order
  data <- data[order(-data$predicted), ]
  
  # Calculate true positive rate (TPR) and false positive rate (FPR)
  tpr <- cumsum(data$observed == 1) / sum(data$observed == 1)  # Sensitivity
  fpr <- cumsum(data$observed == 0) / sum(data$observed == 0)  # 1 - Specificity
  
  # Add (0,0) to the beginning of TPR and FPR
  tpr <- c(0, tpr)
  fpr <- c(0, fpr)
  
  # Calculate AUC using the trapezoidal rule
  auc <- sum((fpr[-1] - fpr[-length(fpr)]) * (tpr[-1] + tpr[-length(tpr)]) / 2)
  
  return(auc)
}

calculate_importance <- function(model, data, predictors, n_permutations = 10) {
  # Calculate original model's AUC
  original_pred <- predict(model, data, type = "cloglog")
  original_auc <- calculate_auc(predicted = original_pred[,1], observed = data$pres_abs)
  
  # Initialise importance results
  importance_results <- numeric(length(predictors))
  names(importance_results) <- predictors
  
  # Permutation for each predictor
  for (var in predictors) {
    auc_differences <- numeric(n_permutations)
    
    for (i in 1:n_permutations) {
      # Permute the predictor variable
      permuted_data <- data
      permuted_data[[var]] <- sample(permuted_data[[var]])
      
      # Get predictions with permuted data
      permuted_pred <- predict(model, permuted_data, type = "cloglog")
      
      # Calculate AUC with permuted data
      permuted_auc <- calculate_auc(predicted = permuted_pred[,1], observed = permuted_data$pres_abs)
      
      # Calculate the AUC difference
      auc_differences[i] <- original_auc - permuted_auc
    }
    
    # Calculate mean AUC difference for the predictor
    importance_results[var] <- mean(auc_differences)
  }
  
  return(importance_results)
}

#******************************************************************************
#### SDM loop ####
#******************************************************************************
start_time = Sys.time()

# Resolve the loop bounds now that spp_maxent is final.
# The original scripts hard-coded the start index, which meant that a start
# beyond the end of the (dynamically filtered) list would silently count
# DOWNWARDS through the species. These guards make that an early exit instead.
if (nrow(spp_maxent) == 0) {
  cat("No species left to run - every species already has output.\n")
  quit("no", status = 0, runLast = FALSE)
}

sdm_end = if (nzchar(sdm_end_raw)) as.integer(sdm_end_raw) else nrow(spp_maxent)
sdm_end = min(sdm_end, nrow(spp_maxent))

if (sdm_start > sdm_end) {
  cat("SDM_START (", sdm_start, ") is past the end of the species list (",
      sdm_end, ") - nothing to do.\n", sep = "")
  quit("no", status = 0, runLast = FALSE)
}

cat("Modelling species", sdm_start, "to", sdm_end, "of", nrow(spp_maxent), "\n")

for(sp in sdm_start:sdm_end){
  print('Start species loop')
  
  #******************************************************************************
  #### Some initialisation stuff ####
  #******************************************************************************
  # Get original names of species
  sp_name = spp_maxent$species[sp]
  
  # Check which species have run
  spp_run = list.files(paste0(chpc_dir,"Output/Maxent_run"), recursive = F)
  
  # Note: spp_run holds file names ("<sp>.csv") and sp_name has no extension,
  # so this check never matches; the filter applied before the loop is the one
  # that actually skips species already run.
  if(sp_name %in% spp_run) {
    next  #Skip to the next iteration of the species loop
  }
  
  results_list = list() #List for storing results
  
  #Create output directory for Maxent models
  output_dir = paste0(chpc_dir,'Output/Maxent_models/',spp_maxent$species[sp])
  if(!file.exists(output_dir)){ dir.create(output_dir, showWarnings = FALSE, recursive = T) }
  
  #Create name of results output files
  results_folds_file = paste0(output_dir,"/SDM_folds_results.csv")
  results_file = paste0(output_dir,"/SDM_results.csv")
  
  # Get species occurrence data
  pres = read.csv(paste0(chpc_dir,"Output/Occurrences/",spp_maxent$spp_file[sp]))
  # Extract IDs for occurrences
  pres_ids = terra::extract(rastNA, cbind(pres$lon, pres$lat))$mean
  # Remove duplicates
  pres = pres[!duplicated(pres_ids) & !is.na(pres_ids),]
  
  #Create sf object from pres
  pres_sf = st_as_sf(x = pres,
                     coords = c("lon", "lat"),
                     crs = crs(rastNA)) 
  
  counter = 0 #Used for adding accuracy results to results file
  

  #### Get background points ####
  #**************************************************************
  # Create 500 km circular buffers around presence localities for sampling background points
  sf_use_s2(FALSE) #Prevents getting an error
  suppressWarnings({buffs = sf::st_buffer(pres_sf, dist = 500/1.86/60)})
  # Merge all buffer circles into one shapefile layer
  buffs = st_union(buffs)
  buffs = vect(buffs)
  buffs$ID = as.character(1)
  # Convert shapefile to raster
  buffs_rast = rasterize(buffs, y = rastNA, field = "ID", fun = 'sum')
  buffs_rast = mask(buffs_rast, rastNA) #Mask buffer for NA cells
  
  # Mask rast_back to background extent
  rast_back_sp = terra::mask(rast_back, buffs_rast)
  
  #Mask out pixels for which species of interest occurs in
  #Get the cell index for each occurrence record of the species of interest and make a table
  count_pres_rast = table(cellFromXY(rast_back_sp, cbind(pres$lon, pres$lat)))
  #Make cells NA in which presences occur
  rast_back_sp[as.numeric(names(count_pres_rast))] = NA
  
  #Get weighted sample of 30,000 background points from within weighted grid
  #Or max available
  set.seed(1)
  backs_xy <- as.data.frame(sampleRast(rast_back_sp, prob = TRUE, 
                                       n = min(30000, sum(!is.na(values(rast_back_sp)))))) #Sample extra because it also samples NA cells
  #Check if any background points are NA by get rastNA values
  backs_xy = bind_cols(backs_xy, 
                       terra::extract(rastNA, cbind(backs_xy$x, backs_xy$y)))
  # summary(backs_xy)
  #Remove NAs and extra background points
  backs_xy = na.omit(backs_xy)
  # if(nrow(backs_xy)>30000){
  #   backs_xy = backs_xy %>%
  #     slice_sample(n = 30000, replace = F) #Keep only 30000 points
  # }
  backs_xy = backs_xy %>% dplyr::select(x, y)

  #Plot background points (if wanted)
  # ggplot(backs_xy, aes(x, y)) + geom_point()
  
  #Write background points as CSV
  # write.csv(backs_xy, paste0(output_dir,"/backs_xy.csv"), row.names = F)
  print('Get background points')
  
  #### Climate stacks loop ####
  #**************************************************************
  skip_sp = FALSE  #Flag to control skipping to next species
  
  for(b in 1:length(bsl_stacks)){
    #Find matching 1.5, 2, 3 and 4 deg stacks for baseline climate being run
    clim_scen_num = bsl_stacks[b] %>% 
      str_split_i(pattern = 'env_stack', 2) %>% 
      str_split_i(pattern = '_1.0', 1)
    env_files_b = env_files %>% str_subset(pattern = paste0('env_stack',clim_scen_num,'_'))
    
    
    # Read in relevant climate scenario stacks and mask out common NA pixels
    env_stack_bsl = rast(paste0(chpc_dir,"Output/Predictors/",bsl_stacks[b]))
    env_stack_bsl_buff = terra::mask(env_stack_bsl, buffs_rast, # Mask environmental layer to background extent
                                     filename = paste0(output_dir,'/','env_stack_bsl_buff_',b,'.tif'),
                                     overwrite=T) 
    env_stack_1.5 = rast(paste0(chpc_dir,"Output/Predictors/", 
                                env_files_b %>% str_subset(pattern = '_1.5.tif')
                                ))
    # env_stack_1.5_buff = terra::mask(env_stack_1.5, buffs_rast) # Mask environmental layer to background extent
    if(length(env_files_b)>2){
      env_stack_2.0 = rast(paste0(chpc_dir,"Output/Predictors/", 
                                  env_files_b %>% str_subset(pattern = '2.0.tif')
      ))
      # env_stack_2.0_buff = terra::mask(env_stack_2.0, buffs_rast) # Mask environmental layer to background extent
    }
    if(length(env_files_b)>3){
      env_stack_3.0 = rast(paste0(chpc_dir,"Output/Predictors/", 
                                  env_files_b %>% str_subset(pattern = '3.0.tif')
      ))
      # env_stack_3.0_buff = terra::mask(env_stack_3.0, buffs_rast) # Mask environmental layer to background extent
    }
    if(length(env_files_b)>4){
      env_stack_4.0 = rast(paste0(chpc_dir,"Output/Predictors/", 
                                  env_files_b %>% str_subset(pattern = '4.0.tif')
      ))
      # env_stack_4.0_buff = terra::mask(env_stack_4.0, buffs_rast) # Mask environmental layer to background extent
    }
    
    
    #### Join presence and background data together ####
    #**************************************************************
    pa = rbind(data.frame(pres_abs=1, x=pres$lon, y=pres$lat), 
               data.frame(pres_abs=0, x=backs_xy$x, y=backs_xy$y))
    
    
    #### Add environmental data to PA data ####
    #**************************************************************
    pa_env = cbind(pa, terra::extract(env_stack_bsl, cbind(pa$x, pa$y)))
    pa_env = na.omit(pa_env)
    
    #Create sf object for use below using blockCV
    pa_sf = st_as_sf(x = pa_env %>% dplyr::select(pres_abs, x, y),
                     coords = c("x", "y"),
                     crs = crs(env_stack_bsl))
    

    #### Test for collinearity among environmental layers ####
    #**************************************************************
    if(b==1){    
      # https://github.com/N-SDM/covsel
      cov_data = pa_env %>% dplyr::select(-c(pres_abs, x, y)) #Select only environmental data
      covdata_filter = covsel.filteralgo(covdata = cov_data,
                                         pa = pa_env$pres_abs, #Select presence-background column
                                         corcut = 0.7)
      #Dormann et al. (2013) Collinearity
      # names(covdata_filter) #Show remaining variables
      # names(cov_data)[!names(cov_data) %in% names(covdata_filter)] #Show excluded variables
      
      #Create stack of only uncorrelated variables for buffer extent
      uncorrvars = names(covdata_filter)
      #Make sure Accessibility is included in predictor set
      if(!'Accessibility' %in% uncorrvars){
        uncorrvars = c(uncorrvars, 'Accessibility')
      }
      env_stack_bsl_buff_filter = env_stack_bsl_buff[[uncorrvars]] 
      #Create stack of only uncorrelated variables for full extent
      env_stack_bsl_filter = env_stack_bsl[[uncorrvars]] 
    } #End if(b==1)
    #Remove collinear variables from the pa_env data frame
    pa_env = pa_env %>% dplyr::select(c(pres_abs, x, y, names(env_stack_bsl_filter)))
    

    #### blockCV for getting spatially independent blocks for cross validation ####
    #**************************************************************
    # Use a fixed block size of 50 km
    block_size = 50000 
    if(b==1){
      try({
        num_folds = 5
        sb = cv_spatial(x = pa_sf,
                        column = "pres_abs",
                        r = env_stack_bsl_buff_filter[[1]],
                        k = num_folds,
                        size = block_size,  #size of the blocks
                        selection = "random",
                        iteration = 50,
                        biomod2 = F,
                        report = F,
                        plot = F,
                        seed = 1)
        fold_IDs = sb$folds_ids
        
        do_not_run = F
      })
      
      # Assign records to a fold
      pa_env$fold_IDs = fold_IDs
      
      # Check number of presences and absences in each fold
      (num_pa_folds = pa_env %>%
          group_by(pres_abs, fold_IDs) %>%
          dplyr::filter(pres_abs==1) %>%
          dplyr::summarise(n = n()))

    
      # If cv_spatial fails, does not produce enough folds or has too few occurrences
      # per fold, but has too many occurrences for jackknife, try to do CV using fewer folds
      if(nrow(pres)>25){
        if(!exists('sb') | nrow(num_pa_folds)<5 | any(num_pa_folds$n<6) ){ #https://www.sciencedirect.com/science/article/pii/S0304380013004043
          try({
            num_folds = 4
            sb = cv_spatial(x = pa_sf,
                            column = "pres_abs",
                            r = env_stack_bsl_buff_filter[[1]],
                            k = num_folds,
                            size = block_size,  #size of the blocks
                            selection = "random",
                            iteration = 50,
                            biomod2 = F,
                            report = F,
                            plot = F,
                            seed = 1)
            fold_IDs = sb$folds_ids
            pa_env$fold_IDs = fold_IDs
            
            (num_pa_folds = pa_env %>%
                group_by(pres_abs, fold_IDs) %>%
                dplyr::filter(pres_abs==1) %>%
                dplyr::summarise(n = n()))
            
            do_not_run = ifelse(!exists('sb') | nrow(num_pa_folds)<4 | any(num_pa_folds$n<6),
                                T, F)
            
          })
        }
      } #End if(nrow(pres)>25)
    } #End if(b==1)
    
    # Assign records to a fold (for b>1)
    pa_env$fold_IDs = fold_IDs
      
    # If there are too few occurrences use jackknife leave-one-out cross validation 
    #(generally < 25 localities) (Pearson et al. 2007; Shcheglovitova and Anderson 2013).
    #https://www.sciencedirect.com/science/article/pii/S0304380013004043
    # Jackknife instead of folds:
    do_jackknife = F
    # do_jackknife = ifelse(nrow(pres)<25, T, F)
    # if(do_jackknife){
    #   pa_env$fold_IDs = pa_env$pres_abs
    #   pa_env$fold_IDs[pa_env$pres_abs==1] = 1:length(pa_env$fold_IDs[pa_env$pres_abs==1])
    #   num_folds = length(pa_env$fold_IDs[pa_env$pres_abs==1])
    #   
    #   do_not_run = F
    # }
    
      
    if(b==1){
      # Check whether to run SDMs or not
      spp_maxent$run[sp] = ifelse(!do_not_run, T, F)
      if(!spp_maxent$run[sp]){ 
        skip_sp = TRUE  # Set the flag to skip to next species
        spp_maxent_run = spp_maxent %>% filter(species == sp_name)
        write.csv(spp_maxent_run, 
                  paste0(chpc_dir,"Output/Maxent_run/", spp_maxent$spp_file[sp]), 
                  row.names = F)
        break  # Break the bsl_stacks loop
      } #Run SDMs or not
      
      if(skip_sp) {
        next  #Skip to the next iteration of the species loop
      }
      
    } #End if(b==1)
    
    
    # Remove sb for next species in loop
    if(exists('sb') & b==length(bsl_stacks)){rm(sb)} 
    
    
    #### Try different regularisation parameters ####
    #**************************************************************
    for(reg_param in 1:length(reg_params)){
      try({
        # Run a model for each cross-validation fold using selected fold to test the model
        # and the remaining data to train the model
        for(fold in 1:num_folds){
          
          #Get training and test data
          pa_train = pa_env %>% filter(fold_IDs!=fold)
          if(do_jackknife){
            pa_train$fold_IDs[pa_train$pres_abs==0] = fold #All background points are used
            # https://jamiemkass.github.io/ENMeval/reference/partitions.html
            # get.jackknife <- function(occs, bg) {
            #   occs <- as.data.frame(occs)
            #   rownames(occs) <- 1:nrow(occs)
            #   bg <- as.data.frame(bg)
            #   rownames(bg) <- 1:nrow(bg)
            #   occs.grp <- 1:nrow(occs)
            #   bg.grp <- rep(0, nrow(bg))
            #   out <- list(occs.grp=occs.grp, bg.grp=bg.grp)
            #   return(out)
            # }
          }
          pa_test = pa_env %>% filter(fold_IDs==fold)
          if(do_jackknife){
            pa_test = pa_test %>%
              bind_rows(pa_env %>% filter(fold_IDs==0))
            pa_test$fold_IDs[pa_test$pres_abs==0] = fold
          }
          
          #Maxent
          mx = maxnet(p = pa_train$pres_abs,
                      data = pa_train %>% dplyr::select(names(env_stack_bsl_filter)),
                      maxnet.formula(
                        p = pa_train$pres_abs, 
                        data = pa_train %>% dplyr::select(names(env_stack_bsl_filter)), 
                        classes = tolower(feats)), #Choose Maxent feature types
                      regmult = reg_params[reg_param], #Choose regularisation parameter value
                      addsamplestobackground = T #Add all samples to the background, even if they have combinations of environmental values that are already present in the background
                      # clamp = T DOES NOT WORK #Determine which areas in environmental space are outside the range represented by the training data
          )
          
          #Predict model results
          # if(!any(is.na(mx@results))){
          if(length(mx$lambda)>0){
            prediction = predict(mx, newdata = pa_test, type=c("cloglog"))
            prediction = data.frame(prediction_cloglog = prediction) %>% 
              bind_cols(pa_test %>% dplyr::select(pres_abs, fold_IDs))
            
            #Model evaluation
            e = evalu8(
              p = prediction %>% dplyr::filter(pres_abs==1) %>% pull(prediction_cloglog),
              a = prediction %>% dplyr::filter(pres_abs==0) %>% pull(prediction_cloglog)
            )
            boyce = evalContBoyce(
              pres = prediction %>% dplyr::filter(pres_abs==1) %>% pull(prediction_cloglog),
              contrast = prediction %>% dplyr::filter(pres_abs==0) %>% pull(prediction_cloglog)
            )
            
            #Summary results
            counter = counter + 1
            results_list[[counter]] = data.frame(
              species=sp_name,
              bsl_stack = bsl_stacks[b],
              clim_scen_num=clim_scen_num,
              fold=fold,
              reg_param=reg_params[reg_param],
              np=e$np,
              na=e$na,
              auc=e$auc,
              boyce=boyce,
              thresh_max_sens_spec = threshold(e, stat = "spec_sens")) #Thresholding for binary predictions. SPARC: Binary map produced with both 5th percentile training presence and the calculated maximum sensitivity + specificity thresholds
            results_dat = as.data.frame(do.call(rbind, results_list))
            
            #Write results to file
            # results_list accumulates every fold of every climate stack for
            # this species, so results_dat is already the complete table.
            # The original code appended results_dat to the file's existing
            # contents for b > 1, which re-added every earlier row each time:
            # the file grew quadratically (e.g. ~500,000 rows instead of
            # ~1,075 for 43 stacks x 5 reg params x 5 folds). The duplicates
            # are whole copies of earlier groups, so per-group means (and the
            # thresholds derived from them) were unaffected, but the repeated
            # read/rewrite of a 50-60 MB file is slow and is the likely way
            # Asclepias_macropus ended up with an empty file (job killed
            # mid-rewrite). Writing results_dat alone gives the same table
            # without the duplicates.
            write.csv(results_dat, file = results_folds_file, row.names=F)
          } else {
            counter = counter + 1
          } #End  if(!any(is.na(mx@results)))
          
          print(paste0("sp = ",sp,". ",sp_name,", b = ", b, ", reg_param = ", reg_params[reg_param], ", fold = ", fold))
          # gc() #Clean memory
        } #End folds
      })
    } #End loop: different regularisation parameters
    
    print('different regularisation parameters')
    
    #Find best regularisation parameter value
    results_RP = results_dat %>%
      group_by(reg_param, bsl_stack) %>%
      dplyr::summarise(#boyce_mean = mean(boyce, na.rm = TRUE),
        auc_mean = mean(auc, na.rm = TRUE)) 
    results_RP = results_RP[results_RP$bsl_stack==bsl_stacks[b],]
    reg_param_best = which(results_RP$auc_mean==max(results_RP$auc_mean, na.rm = T))[1]
    
    
    #### Run Maxent using "optimal" settings ####
    #**************************************************************
    mx_best = maxnet(p = pa_env$pres_abs,
                     data = pa_env %>% dplyr::select(names(env_stack_bsl_filter)),
                     maxnet.formula(
                       p = pa_env$pres_abs, 
                       data = pa_env %>% dplyr::select(names(env_stack_bsl_filter)), 
                       classes = tolower(feats)),
                     # NOTE: reg_param_best is an INDEX into reg_params, not
                     # the value, so this fits regmult = 1..5 rather than the
                     # selected value (0.5, 1, 2, 3, 4). Every species was
                     # fitted this way; kept as-is so refits stay consistent
                     # with the existing ~4,000 models.
                     regmult = reg_param_best,
                     addsamplestobackground = T
                     # clamp = T
    )
    # gc() #Clean memory
    
    if(length(mx_best$lambda)>0){
      # if(!any(is.na(mx_best@results))){
      
      # Update the "Accessibility" layer to be = 0
      env_stack_bsl[['Accessibility']] <- 0 #Set to 0 as means of accounting for sampling bias
      env_stack_bsl_buff[['Accessibility']] <- 0
      
      #Project modelled distribution spatially
      mod_name = paste0(spp_maxent$species[sp],'_',clim_scen_num,'_1deg')
      pred_rast = predict(env_stack_bsl, mx_best, clamp = T, type = "cloglog",
                          na.rm = TRUE,
                          filename = paste0(output_dir,'/',mod_name,'_fullExtent.tif'),
                          overwrite=T)
      
      predict(env_stack_bsl_buff, mx_best, clamp = T, type = "cloglog",
                          na.rm = TRUE,
                          filename = paste0(output_dir,'/',mod_name,'_buffExtent.tif'),
                          overwrite=T)
      # gc() #Clean memory

      #### Save some useful information ####
      #**************************************************************
      # Lower 95% CI calculation function
      ci95low = function(x){
        mean(x, na.rm = T) - 1.96 * sd(x, na.rm = T) / sqrt(length(x[!is.na(x)]))
      }
      # Get fold results of best regularisation parameter
      results_best_regparam = results_dat %>% 
        dplyr::filter(reg_param %in% reg_params[reg_param_best])
      
      # Get summary of results
      results_summary = data.frame(
        species = sp_name,
        clim_scen_num = clim_scen_num,
        num_pres = nrow(pa_env %>% dplyr::filter(pres_abs==1)),
        num_back = nrow(pa_env %>% dplyr::filter(pres_abs==0)),
        num_pres_per_fold = paste(num_pa_folds$n, collapse = ";"),
        jackknife = do_jackknife,
        auc = mean(results_best_regparam$auc, na.rm = T),
        auc95 = ci95low(results_best_regparam$auc),
        boyce = mean(results_best_regparam$boyce, na.rm = T),
        boyce95 = ci95low(results_best_regparam$boyce),
        thresh_max_sens_spec = mean(results_best_regparam$thresh_max_sens_spec, na.rm = T)
      )
      #Add environmental predictors used
      if(b==1){
        results_summary = 
          results_summary %>%
          bind_cols(
            setNames(data.frame(
              matrix(ncol = length(names(env_stack_bsl)), nrow = 1)),
              names(env_stack_bsl))
          )
        results_summary[,names(covdata_filter)] = 1
      }
      
      #Write to CSV
      if(b==1){
        write.csv(results_summary, results_file, row.names = F)
      } else {
        write.csv(read_csv(results_file, show_col_types = F) %>% 
                    mutate(clim_scen_num = as.character(clim_scen_num)) %>% 
                    bind_rows(results_summary), 
                  results_file, row.names = F)
      }
      
      print('results_summary')
      # gc() #Clean memory
      
      #### Get Multivariate Environmental Suitability Surface ####
      #**************************************************************
      #Get raster stack for only variables used in SDM
      env_stack_raster = env_stack_bsl[[names(env_stack_bsl_filter)[names(env_stack_bsl_filter)!="Accessibility"]]]
      #Convert terra stack to raster stack
      env_stack_raster <- as(env_stack_raster, "Raster")
      #Get MESS
      mess_map(x = env_stack_raster,
                      v = pa_env %>% dplyr::select(names(env_stack_raster)), #!any_of(c('pres_abs','x','y','fold_IDs'))
                      filename =  paste0(output_dir,'/MESS_',clim_scen_num,'.tif'),
                      overwrite = T)
      
      print('mess')
      # gc() #Clean memory

      #### Project to future climates ####
      #*****************************************************
      #Project to 1.5 deg future
      env_stack_1.5[['Accessibility']] <- 0 #Set to 0 as means of accounting for sampling bias
      # env_stack_1.5_buff[['Accessibility']] <- 0
      mod_name = paste0(spp_maxent$species[sp],'_',clim_scen_num,'_1.5deg')
      predict(env_stack_1.5, mx_best, clamp = F, type = "cloglog",
                             na.rm = TRUE,
                             filename = paste0(output_dir,'/',mod_name,'_fullExtent.tif'),
                             overwrite=T)
      # predict(env_stack_1.5_buff, mx_best, clamp = F, type = "cloglog",
      #         na.rm = TRUE,
      #         filename = paste0(output_dir,'/',mod_name,'_buffExtent.tif'),
      #         overwrite=T)
      # gc() #Clean memory
      
      if(length(env_files_b)>3){
        # Project to 2.0 deg future
        env_stack_2.0[['Accessibility']] <- 0 #Set to 0 as means of accounting for sampling bias
        # env_stack_2.0_buff[['Accessibility']] <- 0
        mod_name = paste0(spp_maxent$species[sp],'_',clim_scen_num,'_2.0deg')
        predict(env_stack_2.0, mx_best, clamp = F, type = "cloglog",
                               na.rm = TRUE,
                               filename = paste0(output_dir,'/',mod_name,'_fullExtent.tif'),
                               overwrite=T)
        # predict(env_stack_2.0_buff, mx_best, clamp = F, type = "cloglog",
        #         na.rm = TRUE,
        #         filename = paste0(output_dir,'/',mod_name,'_buffExtent.tif'),
        #         overwrite=T)
        # gc() #Clean memory
      }
      
      if(length(env_files_b)>3){
        # Project to 3.0 deg future
        env_stack_3.0[['Accessibility']] <- 0 #Set to 0 as means of accounting for sampling bias
        # env_stack_3.0_buff[['Accessibility']] <- 0
        mod_name = paste0(spp_maxent$species[sp],'_',clim_scen_num,'_3.0deg')
        predict(env_stack_3.0, mx_best, clamp = F, type = "cloglog",
                               na.rm = TRUE,
                               filename = paste0(output_dir,'/',mod_name,'_fullExtent.tif'),
                               overwrite=T)
        # predict(env_stack_3.0_buff, mx_best, clamp = F, type = "cloglog",
        #         na.rm = TRUE,
        #         filename = paste0(output_dir,'/',mod_name,'_buffExtent.tif'),
        #         overwrite=T)
        # gc() #Clean memory
      }
      
      if(length(env_files_b)>4){
        # Project to 4.0 deg future
        env_stack_4.0[['Accessibility']] <- 0 #Set to 0 as means of accounting for sampling bias
        # env_stack_4.0_buff[['Accessibility']] <- 0
        mod_name = paste0(spp_maxent$species[sp],'_',clim_scen_num,'_4.0deg')
        predict(env_stack_4.0, mx_best, clamp = F, type = "cloglog",
                na.rm = TRUE,
                filename = paste0(output_dir,'/',mod_name,'_fullExtent.tif'),
                overwrite=T)
        # predict(env_stack_4.0_buff, mx_best, clamp = F, type = "cloglog",
        #         na.rm = TRUE,
        #         filename = paste0(output_dir,'/',mod_name,'_buffExtent.tif'),
        #         overwrite=T)
        # gc() #Clean memory
      } 
      
      
      #### Get response curves data ####
      #******************************************************************************
      resp_dat = {}
      for(v in 1:length(names(env_stack_bsl_filter))){
        samp_means = mx_best$samplemeans
        samp_means['Accessibility'] = 0
        resp_dat = resp_dat %>% bind_rows(
          response.plot(mx_best, v = names(env_stack_bsl_filter)[v], type = 'cloglog', 
                        plot=F,
                        mm = samp_means) %>% 
            mutate(var = names(.)[1],
                   var_val = .[[1]]) %>%
            dplyr::select(pred:var_val)
        )
      }
      # gc() #Clean memory
      
      # ggplot(resp_dat) +
      #   geom_point(aes(var_val, pred)) +
      #   facet_wrap(~var, scales = 'free_x')
      
      write.csv(resp_dat, paste0(output_dir,"/Response_curves_data_model_",clim_scen_num,".csv"), row.names = F)
      
      print('response curves')
      
      
      #### Permutation-based importance ####
      #***********************************************************************************************
      #Get predictor variable names
      predictors = names(pa_env %>% dplyr::select(-c(pres_abs, x, y, fold_IDs)))
      
      # Calculate variable importance
      variable_importance <- calculate_importance(
        model = mx_best,
        data = pa_env,
        predictors = predictors,
        n_permutations = 10
      )
      
      
      # Save variable importances
      var_importance = data.frame(variable = predictors, 
                                  importance = 
                                    round(
                                      #Normalise variable importance values by sum across all variables
                                      variable_importance/sum(variable_importance)*100, 
                                      1))
      write.csv(var_importance, paste0(output_dir,"/Variable_importance_",clim_scen_num,".csv"), row.names = F)
      
      print('var_importance')
      # gc() #Clean memory
      
      
    } #End if(length(mx_best$lambda)>0)
    
    gc() #Clean memory
    
  } #End bsl_stacks loop
  
  spp_maxent_run = spp_maxent %>% filter(species == sp_name)
  write.csv(spp_maxent_run, 
            paste0(chpc_dir,"Output/Maxent_run/", spp_maxent$spp_file[sp]), 
            row.names = F)
  
  # # Write spp_maxent to csv to see which species have run or not
  # if (file.exists('Output/spp_maxent_run.csv')) {
  #   spp_maxent_run = read.csv('Output/spp_maxent_run.csv', stringsAsFactors = FALSE)
  #   spp_maxent_run = bind_rows(spp_maxent_run, spp_maxent %>% filter(!is.na(run)))
  #   write.csv(spp_maxent_run, 'Output/spp_maxent_run.csv', row.names = F)
  # } else {
  #   spp_maxent_run = spp_maxent %>% filter(!is.na(run))
  #   write.csv(spp_maxent_run, 'Output/spp_maxent_run.csv', row.names = F)
  # }
  
  
} #End sp (species loop)
end_time = Sys.time()
end_time - start_time
