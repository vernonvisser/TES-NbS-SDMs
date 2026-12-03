#######################################################################################################################
#NOTES
#######################################################################################################################
#Need to check for collinearity
#Use ecoregions as the background extent?
#Future climates
#Parameter options: background extent, number of pseudo-absences, filter distance, covariates, regularisation parameter
#value, features used.

#######################################################################################################################
options(java.parameters = "-Xmx2g" )
library(terra)
library(tidyverse)
library(dismo)
library(spThin) #For spatial thinnning
library(sf)
library(fasterize)
# remotes::install_github("rvalavi/blockCV", dependencies = T)
library(blockCV) #For spatial cross validation
library(covsel) #For covariate selection
library(dismotools)
library(ENMeval) #For getting NAs across entire raster stack

# library(rgbif) #Get occurrences
# library(taxize) # for get_gbifid_
# library(countrycode) #For changing occurrence ISO2 country code to ISO3
# library(CoordinateCleaner) #For cleaning occurrences
# library(biogeo) #For moving points in sea onto land


#######################################################################################################################
# Get environmental layers
#######################################################################################################################
#Get E2O mean annual layers
#--------------------------------------------------------------------------------------------------
e2ofiles = list.files("Data/Spatial/E2O/")
e2ofiles = e2ofiles[grep(pattern = ".grd", e2ofiles)]
e2ofiles = unlist(lapply(strsplit(e2ofiles, split = ".grd"), "[", 1))
e2ofiles = e2ofiles[-grep(pattern = "mthly", e2ofiles)]
#Get E2O monthly layers
ppt_e2o_stack = stack("Data/Spatial/E2O/ppt_mthly")
tmin_e2o_stack = stack("Data/Spatial/E2O/tmin_mthly")
tmax_e2o_stack = stack("Data/Spatial/E2O/tmax_mthly")
#Get bioclim variables using dismo biovars
envStack = biovars(prec = ppt_e2o_stack,
                   tmin = tmin_e2o_stack,
                   tmax = tmax_e2o_stack)
#Drop mean temp and precipitation because the raw e2o variables are probably more accurate
envStack = envStack[[-c(1,12)]]
#Add e2o variables to stack
e2oStack = stack(paste0("Data/Spatial/E2O/",e2ofiles))
envStack = stack(envStack, e2oStack)

#Read in SoilGrid rasters
soilStack = stack('Data/Spatial/soil_ph_envStackRes.tif',
                  'Data/Spatial/soil_clay_envStackRes.tif',
                  'Data/Spatial/soil_silt_envStackRes.tif',
                  'Data/Spatial/soil_bd_envStackRes.tif')
soilStack = resample(soilStack, envStack)
envStack = stack(envStack, soilStack)
writeRaster(envStack, "Output/Predictors/envStack.grd", format = "raster", overwrite = T)
envStack = stack("Output/Predictors/envStack.grd")

prj = projection(envStack) #Get projection of rasters

studyArea = shapefile("Data/Spatial/bounding_pts.shp")
envStackStudyArea = crop(envStack, studyArea)

#----------------------------------------------------------------------------------------
# #Calculate aridity index
# # #CGIAR-ISRIC PET
# # PET = raster::stack(paste0('C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/CGIAR_CSI/PET_monthly/PET_he_monthly/pet_he_',
# #                    c(1:12)))
# # #Worldclim 1.4 monthly prec (use v1.4 because available at 30s resolution)
# # prec = raster::stack(paste0('C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/WORLDCLIM/30_sec/prec/prec_',
# #                             c(1:12)))
# # #Identify runs of consecutive months where PET > monthly precipitation
# # AImths = raster::stack()
# # for(m in 1:12){
# #   AIm = raster::overlay(PET[[m]], prec[[m]], fun=function(x,y){x>y})
# #   names(AIm) = month.abb[m]
# #   AImths = addLayer(AImths, AIm)
# # }
# # #The accumulated aridity index is the sum of the month aridity (precipitation – PET) for
# # #the maximum run of consecutive months where (PET > precipitation)
# # AIstack = stack()
# # for(m in 1:12){
# #   print(m)
# #   precPETminus = raster::overlay(prec[[m]], PET[[m]], fun=function(x,y){x-y}) #Subtract PET from precip for each month
# #   precPETm = overlay(precPETminus, AImths[[m]], fun = function(x, y) {x[y == 0] = 0; x}) #Make pixels=0 where PET > monthly precip
# #   names(precPETm) = month.abb[m]
# #   AIstack = addLayer(AIstack, precPETm)
# # }
# # AI = calc(AIstack, sum, filename='../Output/Predictors/AI.tif') #Sum monthly precPETm to get AI
# # AI = resample(AI, envStack, filename='../Output/Predictors/AI_envStackRes.tif')
# envStack = addLayer(envStack, '../Output/Predictors/AI_envStackRes.tif')
# 
# #SoilGrids soil variables (calculated for top 4 soil layers in Google Earth Engine)
# #Merge E & W hemisphere rasters exported from Google Earth Engine
# #pH
# # phE = raster('C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_ph_E.tif')
# # phW = raster('C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_ph_W.tif')
# # soil_ph = merge(phE, phW, filename='C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_ph.tif')
# # #Clay
# # clayE = raster('C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_clay_E.tif')
# # clayW = raster('C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_clay_W.tif')
# # soil_clay = merge(clayE, clayW, filename='C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_clay.tif')
# # #Silt
# # siltE = raster('C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_silt_E.tif')
# # siltW = raster('C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_silt_W.tif')
# # soil_silt = merge(siltE, siltW, filename='C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_silt.tif')
# # #Bulk density
# # bdE = raster('C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_bd_E.tif')
# # bdW = raster('C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_bd_W.tif')
# # soil_bd = merge(bdE, bdW, filename='C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_bd.tif')
# # #Resample to resoluion of other environmenal rasters
# # soil_ph = resample(soil_ph, envStack, filename='../Output/Predictors/soil_ph_envStackRes.tif')
# # soil_clay = resample(soil_clay, envStack, filename='../Output/Predictors/soil_clay_envStackRes.tif')
# # soil_silt = resample(soil_silt, envStack, filename='../Output/Predictors/soil_silt_envStackRes.tif')
# # soil_bd = resample(soil_bd, envStack, filename='../Output/Predictors/soil_bd_envStackRes.tif')

#--------------------------------------------------------------------------------------
#Read in Worldclim bioclim layers
# bioFiles = paste0('wc2.0_bio_30s_',c('01','02','04','06',12,15))
# envStack = raster::stack(paste0('C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/WORLDCLIM/30_sec/bio/',bioFiles,'.tif')) #Change the directory
# prj = projection(envStack) #Get projection of rasters
# # envStack = crop(envStack, extent(c(-180, 180, -60, 90)))
# 
# bioFiles = paste0('bio_',c('1','2','4','6',12,15))
# envStack = raster::stack(paste0('C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/WORLDCLIM/2.5_min/',bioFiles)) #Change the directory
# prj = projection(envStack) #Get projection of rasters
# # envStack = crop(envStack, extent(c(-180, 180, -60, 90)))

# bioFiles = paste0('wc2.0_bio_5m_',c(paste0('0',1:9),10:19))
# envStack = raster::stack(paste0('C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/WORLDCLIM/5_min/bio/',bioFiles,'.tif')) #Change the directory
# prj = projection(envStack) #Get projection of rasters
# envStack = raster::aggregate(envStack, fact = 3, fun = mean)
# 
# #Read in SoilGrid rasters
# soilStack = stack('C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_ph.tif',
#                   'C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_clay.tif',
#                   'C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_silt.tif',
#                   'C:/Users/Admin/Dropbox/GIS/Earth_observations/Soils/SoilGrids/SoilGrids_bd.tif')
# res(envStack) / res(soilStack)
# # soilStack = raster::aggregate(soilStack, fact = 4) #2.5 min
# soilStack = raster::aggregate(soilStack, fact = 27) #15 min
# soilStack = resample(soilStack, envStack)
# envStack = stack(envStack, soilStack)
# # writeRaster(envStack, "Output/Predictors/envStackWClim2.5min.grd", format = "raster", overwrite = T)
# writeRaster(envStack, "Output/Predictors/envStackWClim15min.grd", format = "raster", overwrite = T)
# # envStack = stack("Output/Predictors/envStackWClim2.5min.grd")
envStack = stack("Output/Predictors/envStackWClim15min.grd")

prj = projection(envStack) #Get projection of rasters

studyArea = shapefile("Data/Spatial/bounding_pts.shp")
envStackStudyArea = crop(envStack, studyArea)


#Create raster with common NA cells across all rasters in envStack
# envNA = envStack
# envNA[!is.na(envNA)] = 0
# envNA = calc(envNA, mean, na.rm = F)
# writeRaster(envNA, 'Output/Predictors/rastNA_WClim2.5min.tif', overwrite = T)
# envNA  = raster('Output/Predictors/rastNA_WClim2.5min.tif')
# writeRaster(envNA, 'Output/Predictors/rastNA_WClim15min.tif', overwrite = T)
envNA = raster('Output/Predictors/rastNA_WClim15min.tif')

# envNA = envStack[[1]]
# envNA <- overlay(envNA, envStack[[2]], envStack[[3]], envStack[[4]],envStack[[5]], envStack[[6]],
#                  fun = function(x,a,b,c,d,e) {
#                    x[
#                      is.na(a[])|is.na(b[])|is.na(c[])|is.na(d[])|is.na(e[])
#                      ] <- NA
#                    return(x)
#                  }, filename = "Output/Predictors/rastNA_E2O_15min.tif", overwrite = T)
#                  # }, filename = "Output/Predictors/rastNA.tif", overwrite = T)
# # envNA = raster('Output/Predictors/rastNA.tif')
# envNA = raster('Output/Predictors/rastNA_15min.tif')




#######################################################################################################################
# Modelling
#######################################################################################################################
# • Maxent settings followed the recommendations of Merow et al. 2013 and Merow et al. 2014 to produce relatively less complex models (e.g. limiting features to linear, quadratic, and product functions) to minimize overfitting.
# • Modeling domains were limited to a spatial buffer of 500km within any geovalid occurrence record
# • Background sampling for pseudoabsence point was a random sample of 50,000 points
# • Five model replicates were used in fitting the model
# • Average of five replicates was used for final species model in baseline climate – and those fitted parameters were used for all projections into future climates
# • 30% of occurrence records were reserved to assess model performance
# • Occurrences from across the globe were used for each species because "global models" were shown to outperform
#   "native" models in the introduced range and were as accurate as "native" models in the native range (Liu et al. 2020; https://doi.org/10.1111/ele.13577)


### SPECIES NAME COULD BE A PROBLEM WITH GBIF RECORDS (species). MIGHT NEED TO USE scientificname

###########################################################################
#Some initialisation stuff
regParams = seq(0,10,0.5)
counter = 0
# memory.limit(size=32172)
#List for storing results
results = list()
#Get prepPara function for setting maxent parameters
# devtools::source_url("https://raw.githubusercontent.com/shandongfx/nimbios_enm/master/Appendix2_prepPara.R")
# source("C:/Users/Admin/Dropbox/Work/SDMs/maxent/prepPara.R")

start_time <- Sys.time() #For testing how long it takes to run a species
for(sp in 1:1){ #length(spp)
  #Read in species occurrence data
  pres = read.csv('Data/GBIF/Vachellia_karoo/0048604-230224095556074.csv', sep = "\t") #This will need to be changed to read
  # pres = read.csv('Data/GBIF/Vachellia_karoo/0048604-230224095556074.csv', sep = "\t")
  
  #Species name
  spName = unique(pres$species)
  genus = strsplit(spName, split=' ')[[1]][1]
  spEpithet = strsplit(spName, split=' ')[[1]][2]
  
  results.file = paste0(paste0('Output/Maxent_models/',genus,'_',spEpithet,"/SDMresults.csv"))
  
  rastID = envNA
  rastID[] = 1:ncell(rastID)
  dups = raster::extract(rastID, cbind(pres$decimalLongitude,pres$decimalLatitude))
  pres = pres[!duplicated(dups) & !is.na(dups),]
  
  #Check if there are enough occurrences to proceed with modelling (>10)
  if(nrow(pres)>10){
    
    ###########################################################################
    #Create output directory
    outputDir = paste0('Output/Maxent_models/',genus,'_',spEpithet)
    if(!file.exists(outputDir)){ dir.create(outputDir, showWarnings = FALSE) }

    ###########################################################################
    #Spatially filter occurrences to reduce sampling bias
    #Divide data into geographically similar clusters
    library(NbClust)
    minNC = round(nrow(pres)/2000,0)
    minNC = ifelse(minNC<2, 3, minNC)
    nclust = NbClust(scale(pres[,c('decimalLongitude','decimalLatitude')]), 
                     distance = "euclidean", min.nc=minNC, max.nc=20, method = "kmeans", index = "gap")
    optNclust = nclust$Best.nc[1] #Optimal number of clusters
    
    pres$clust = nclust$Best.partition
    # ggplot(pres, aes(decimalLongitude, decimalLatitude, col=as.factor(clust))) + geom_point() +
    #   geom_text(aes(decimalLongitude, decimalLatitude, label=as.factor(clust)))
    
    #Do thinning for records in each cluster to reduce computational time
    presThin = {}
    for(c in 1:optNclust){
      presClust = pres[nclust$Best.partition==c,]
      #spThin filter
      presThinC = thin(presClust, 
                       lat.col = "decimalLatitude", long.col = "decimalLongitude", spec.col = "species", 
                       locs.thinned.list.return = T,
                       thin.par=20, reps=1, write.files = F, out.dir=outputDir,
                       write.log.file = F, verbose = TRUE)
      presThinC = presThinC[[1]]
      presThin = rbind(presThin, presThinC)
    }
    #Create sf object from presThin for later purposes
    presThinSf = st_as_sf(x = presThin,
                          coords = c("Longitude", "Latitude"),
                          crs = CRS(prj))
                          # crs = CRS("+init=epsg:3857"))
    
    #####################################################################################
    #Choose block size for environmentally separated k-fold cross-validation
    ### I THINK THIS MIGHT NOT WORK FOR EVERY SPECIES AND WE MIGHT NEED TO DEFINE A FIXED 
    ### BLOCK SIZE, E.G. 100 KM.
    # rng = spatialAutoRange(envStack, speciesData=presThinSf, doParallel=T, showPlots=F)
    # bSize = rng$range
    
    #####################################################################################
    #Create 500 km circular buffers around presence localities for sampling background points
    sf_use_s2(FALSE) # world as flat, 2-D!
    buffs = sf::st_buffer(presThinSf, dist=500/1.86/60) #500000
    buffs = st_wrap_dateline(buffs, options = c("WRAPDATELINE=YES"))
    #Merge all buffer circles into one shapefile layer
    buffs = st_union(buffs)
    buffs = st_sf(buffs)
    #Convert shapefile to raster
    buffsR = fasterize(buffs, raster=envStack[[1]], fun='max')
    backg = overlay(buffsR, envStack[[1]], fun = function(x, y) {
      x[is.na(y[])] <- NA
      return(x)
    })
    
    #####################################################################################
    #Random sample 30,000 background points from within background area defined above
    set.seed(1)
    backsXY = raster::sampleRandom(backg, size = 20000, xy = TRUE, na.rm=T) #Make sample size bigger because of NAs. Extras are removed later anyway.
    backsXY = as.data.frame(backsXY)
    #Remove NA background points
    benv = raster::extract(envNA, backsXY[,1:2])
    benvSampSize = benv[!is.na(benv)]
    benvSampSize = 1:length(benvSampSize)
    backsXY = backsXY[!is.na(benv),]
    if(nrow(backsXY)>20000){
      backsXY = backsXY[sample(benvSampSize, size=20000, replace=F),]
    }
    
    #####################################################################################
    #Join presence and background data together
    pa = rbind(data.frame(species=1, x=presThin$Longitude, y=presThin$Latitude), data.frame(species=0, x=backsXY$x, y=backsXY$y))
    paSf = st_as_sf(x = pa,
                    coords = c("x", "y"),
                    # crs = CRS("+init=epsg:3857"))
                    crs = projection(envStack))
    
    #####################################################################################
    #blockCV for getting spatially independent blocks for cross validation
    numFolds = 3
    # sb = spatialBlock(speciesData = paSf,
    #                   species = "species",
    #                   # rasterLayer = envStack[[1]],
    #                   theRange = 100000,#bSize, # size of the blocks ### USING A FIXED SIZE TO AVOID ERRORS
    #                   k = numFolds,
    #                   selection = "random",
    #                   iteration = 50, # find evenly dispersed folds
    #                   biomod2Format = F,
    #                   showBlocks = F,
    #                   seed = 1)
    # pa$foldIDs = sb$foldID 
    # 
    
    
     sb = cv_spatial(
      x = paSf,
      column = "species",
      # r = envStack[[1]],
      size = 100000,#bSize, # size of the blocks ### USING A FIXED SIZE TO AVOID ERRORS
      k = numFolds,
      selection = "random",
      iteration = 50, # find evenly dispersed folds
      biomod2 = F,
      seed = 1)
    pa$foldIDs = sb$folds_ids 
    
    #Check number of presences and absences in each fold
    (numPAfolds = pa %>%
      group_by(species, foldIDs) %>%
      summarise(n = n()))
    #Should have at least four presences in each fold. If not, reduce number of folds
    ### I HAVEN'T TESTED THIS YET
    # if(any(numPAfolds$n[numPAfolds$species==1]<=4)){
    #   numFolds = 3
    #   sb = spatialBlock(speciesData = paSf,
    #                     species = "species",
    #                     rasterLayer = envNA,
    #                     theRange = bSize, # size of the blocks
    #                     k = numFolds,
    #                     selection = "random",
    #                     iteration = 50, # find evenly dispersed folds
    #                     biomod2Format = F,
    #                     showBlocks = F,
    #                     seed = 1)
    #   pa$foldIDs = sb$foldID
    # }
    # 
    #####################################################################################
    #Add environmental data to PA data
    paEnv = cbind(pa, raster::extract(envStack, cbind(pa$x,pa$y)))
    paEnv = na.omit(paEnv)
    write.csv(paEnv, file = paste0(outputDir,'/paEnv.csv'), row.names = F)
    paEnv = read.csv(paste0(outputDir,'/paEnv.csv'))
    
    #####################################################################################
    #Test for collinearity among environmental layers
    # https://github.com/N-SDM/covsel
    covdata = paEnv %>% dplyr::select(-c(species, x, y, foldIDs))
    paCovsel = paEnv$species
    covdata_filter = covsel.filteralgo(covdata = covdata,
                                      pa = paCovsel,
                                      corcut = 0.7)
    envStackFilter = dropLayer(envStack, names(envStack)[!names(envStack)%in%names(covdata_filter)])
    
    
    #####################################################################################
    ### MAXENT MODELLING ###
    #Try different regularisation parameters
    for(regParam in 1:length(regParams)){
      #Arguments using prepPara
      if(nrow(pres>200)){ #LQP features for n>200, LQ for n<=200
        args=prepPara(userfeatures='LQP', outputformat='cloglog', betamultiplier=regParam, replicates=1, 
                      doclamp=T, removeduplicates=F, responsecurves=T) #Arguments prepared using prepPara
      } else {
        args=prepPara(userfeatures='LQ', outputformat='cloglog', betamultiplier=regParam, replicates=1, 
                      doclamp=T, removeduplicates=F, responsecurves=T) #Arguments prepared using prepPara
      }
      args = c(args, 'noaddsamplestobackground')
      
      
      for(fold in 1:numFolds){
        #Maxent ppm
        paFold = paEnv %>% filter(foldIDs!=fold)
        mx = dismo::maxent(x=envStackFilter, 
                           p=paFold%>%filter(species==1)%>%dplyr::select(x,y), 
                           a=paFold%>%filter(species==0)%>%dplyr::select(x,y),
                           path=outputDir,
                           args=args)
        
        
        # if(any(is.na(mx@results))){
        #   aucs[fold] = NA
        #   results = read.csv(results.file)
        #   resM = data.frame(model=modName, np=nrow(paFold%>%filter(species==1)), na=nrow(paFold%>%filter(species==0)), 
        #                     auc=NA, cor=NA, pcor=NA, prevalence=NA, 
        #                     ODP=NA, CCR=NA, TPR=NA, TNR=NA, FPR=NA, FNR=NA, 
        #                     PPP=NA, NPP=NA, MCR=NA, OR=NA, 
        #                     kappa=NA)
        #   results = rbind(results, resM)
        #   write.csv(results, file = results.file, row.names=F)
        # } else {
        #Predict model results
        prediction = rmaxent::project(mx, newdata=paEnv %>% filter(foldIDs==fold) )$prediction_cloglog
        
        #Model evaluation
        e = dismo::evaluate(p=prediction[paFold$species==1], 
                     a=prediction[paFold$species==0])
        
        #Summary results
        counter = counter + 1
        print(counter)
        save(counter, file="Output/Maxent_models/counter.RData")
        results[[counter]] = data.frame(species=spName, fold=fold, regParam=regParam, np=e@np, na=e@na, auc=e@auc, 
                                        cor=e@cor, pcor=e@pcor, prevalence=e@prevalence[1], ODP=e@ODP[1], 
                                        CCR=mean(e@CCR), TPR=mean(e@TPR), TNR=mean(e@TNR), FPR=mean(e@FPR), 
                                        FNR=mean(e@FNR), PPP=mean(e@PPP, na.rm=T), NPP=mean(e@NPP, na.rm=T), 
                                        MCR=mean(e@MCR), OR=mean(e@OR[e@OR!=Inf], na.rm=T), 
                                        kappa=mean(e@kappa)) 
        resultsDat = as.data.frame(do.call(rbind, results))
        write.csv(resultsDat, file = results.file, row.names=F)
        # } #End: any(is.na(mx@results))
      } #End folds
    } #End loop: different regularisation parameters

    #Find best regularisation parameter value
    (resultsRP = resultsDat %>%
      group_by(species, regParam) %>%
      summarize(aucMean = mean(auc, na.rm = TRUE)))
    write.csv(resultsRP, paste0(paste0('Output/Maxent_models/',genus,'_',spEpithet,"/resultsRP.csv")), row.names = F)
    regParamBest = which(resultsRP$aucMean==max(resultsRP$aucMean))[1]
    
    
    #Models using all records. Five models for each fold. Get an unweighted ensemble
    argsAll = prepPara(userfeatures='LQP', outputformat='cloglog', betamultiplier=regParamBest, replicates=1, 
                  doclamp=T, removeduplicates=F, responsecurves=T) #Arguments prepared using prepPara
    argsAll = c(argsAll, 'noaddsamplestobackground')
    
    for(fold in 1:numFolds){
      #Maxent ppm
      paFold = paEnv %>% filter(foldIDs!=fold)
      mxAll = dismo::maxent(x=envStackFilter, 
                         p=paFold%>%filter(species==1)%>%dplyr::select(x,y), 
                         a=paFold%>%filter(species==0)%>%dplyr::select(x,y),
                         path=outputDir,
                         args=argsAll)
      
      #Project model results
      modName = paste0(genus,'_',spEpithet,'_regParam',regParamBest,'_fold',fold)
      mxMod = read_maxent(outputDir)
      predcloglog = dismo::predict(mxMod, envStackStudyArea, filename = paste0(outputDir,'/',modName,'.tif'),
                                   progress = "text", args = 'outputformat=Cloglog', overwrite = T)
    } #End folds
 
  } #End of check if enough occurrences to proceed with modelling
  
  #Get ensemble predicted distribution
  ensFiles = list.files(outputDir)
  ensFiles = ensFiles[grep(paste0(genus,'_',spEpithet,"_regParam",regParamBest,"_fold"), ensFiles)]
  predEnsStack = stack(paste0(outputDir,"/",ensFiles))
  predEns = calc(predEnsStack, mean, 
                 filename = paste0(outputDir,'/',paste0(genus,'_',spEpithet,'_regParam',regParamBest,'_ensemble'),'.tif'),
                 progress = "text", overwrite = T)
  
  #Plot predicted distribution to png
  predEns_df = as.data.frame(predEns, xy = T)
  names(predEns_df)[3] = 'layer'
  ggplot() +
    geom_raster(data = predEns_df, aes(x = x, y = y, fill = layer)) +
    scale_fill_gradientn(colours = c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'), na.value = "transparent",
                         name='Suitability', limits=c(0,1), breaks=c(0.25,0.5,0.75)) +
    guides(fill = guide_colourbar(title.hjust = 0.5, title.position='top')) +
    # scale_y_continuous(breaks = seq(-34, -24, by = 5),
    #                    labels = paste0(seq(-34, -24, by = 5), "°")) +
    # scale_x_continuous(breaks = seq(10,40,5),
    #                    labels = paste0(seq(10,40,5), "°")) +
    borders(colour = "black", size = 0.1) +
    coord_quickmap(expand = FALSE, xlim = extent(envStackStudyArea)[1:2], ylim = extent(envStackStudyArea)[3:4]) +
    theme_bw() +
    theme(text = element_text(colour = "black", family="Calibri"),
          panel.grid.major = element_blank(),
          panel.grid.minor = element_blank(),
          plot.margin = ggplot2::margin(0, 0, 0, 3, "pt"),
          legend.position = "right",
          legend.text = element_text(size = 10, colour = "black"),
          legend.title = element_text(size = 12, colour = "black"),
          plot.background = element_blank(),
          strip.text = element_text(size = 12, colour = "black"),
          axis.ticks.y = element_line(size=0.2),
          axis.ticks.x.bottom = element_blank(),
          axis.text.x = element_blank(),
          axis.text = element_text(size = 10, colour = "black"),
          axis.text.y = element_text(angle = 0, hjust = 0.5)) +
    labs(x = NULL, y = NULL, title = paste0(genus,' ',spEpithet))
  ggsave(filename = paste0(outputDir,'/',genus,'_',spEpithet,'_WClim_15min.png'), device = "png",
         width = 16, height = 16, units = 'cm')
  
} #End species (sp) loop
end_time <- Sys.time()
end_time - start_time







# library(raster)
library(ggplot2)
# library(classInt)
# library(sf)
# library(tidyverse)
# library(rnaturalearth)
# library(broom)
# library(dismo)
# library(extrafont)
# library(patchwork)
# 
# 

# ggsave(filename = paste0(outputDir,'/',genus,'_',spEpithet,'_WorldClim_15min.png'), device = "png",
#        width = 16, height = 16, units = 'cm')
ggsave(filename = paste0(outputDir,'/',genus,'_',spEpithet,'_WorldClim_2.5min.png'), device = "png",
       width = 16, height = 16, units = 'cm')
# 
# 
# #Occurrence map
# occ = read.csv('../Data/GBIF/0268496-200613084148143.csv', sep='\t')
# occ = occ[occ$species=="Pinus radiata",]
# occ$prob = raster::extract(projEns, occ[,c('decimalLongitude','decimalLatitude')]) #Get suitability values for occurrences
# #Get world map
# wrld = ne_countries()
# wrldtidy = tidy(wrld) #Convert to tbl format for ggplot plotting 
# ggplot() +
#   geom_polygon(data=wrldtidy, aes(x=long, y=lat, group=group), color = "black", fill='white', size = 0.1) +
#   geom_point(data=occ, aes(x=decimalLongitude, y=decimalLatitude, color=prob), size=2, shape=16) +
#   scale_y_continuous(breaks = seq(-34, -24, by = 5),
#                      labels = paste0(seq(-34, -24, by = 5), "°"),
#                      position = "left") +
#   scale_x_continuous(breaks = seq(10,40,5),
#                      labels = paste0(seq(10,40,5), "°")) +
#   scale_color_gradientn(colours = c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'), na.value = "transparent",
#                         name='Suitability', limits=c(0,1), breaks=c(0.25,0.5,0.75)) +
#   guides(color = guide_colourbar(title.hjust = 0.5, title.position='top')) +
#   coord_quickmap(expand = FALSE, xlim = c(17.5,32.5), ylim = c(-37,-32)) +
#   theme_bw() +
#   theme(panel.grid.major = element_blank(),
#         panel.grid.minor = element_blank(),
#         legend.position = "bottom",
#         plot.background = element_blank(),
#         plot.margin = margin(0, 0, 0, 3, "pt"),
#         strip.text = element_text(size = 12, colour = "black"),
#         axis.text = element_text(size = 10, colour = "black")) + 
#   labs(x = NULL, y = NULL)
