# Get EartH2Observe data
download.file("https://www.dropbox.com/s/5g83xwpklsmphhl/Rainf_mm_monclim_1979-2014.nc?raw=1", "Data/Spatial/Earth2Observe_prec.nc", mode = "wb")
prec = stack("Data/Spatial/Earth2Observe_prec.nc")
download.file("https://www.dropbox.com/s/bz4abae17uaaxbr/Tmin_degC-monclim_1979-2014.nc?raw=1", "Data/Spatial/Earth2Observe_tmin.nc", mode = "wb")
tmin = stack("Data/Spatial/Earth2Observe_tmin.nc")
download.file("https://www.dropbox.com/s/ckeige4yp7k5r0o/Tmax_degC-monclim_1979-2014.nc?raw=1", "Data/Spatial/Earth2Observe_tmax.nc", mode = "wb")
tmax = stack("Data/Spatial/Earth2Observe_tmax.nc")

# Calculate Bioclim variables using biovars function from dismo
bioStack = biovars(prec, tmin, tmax)

envStackWClim = stack(paste0("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/WORLDCLIM/10_min/bio/wc2.0_bio_10m_",c(paste0("0",1:9),10:19),".tif"))

# Select only required Bioclim variables
envStack = bioStack#[[c(1,2,4,6,12,15)]]
envStack = envStackWClim[[c(1,2,4,6,12,15)]]
envStack = crop(envStack, extent(c(-180, 180, -60, 90))) #Crop to extent of PET data
writeRaster(envStack, "Data/Spatial/bioclimStack.grd", format="raster", overwrite = T)

# # Calculate aridity index
# # CGIAR-ISRIC PET
# PET = raster::stack(paste0('C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/CGIAR_CSI/PET_monthly/Global-ET0_v3_monthly/et0_v3_', c(paste0("0",1:9),10:12), ".tif"))
# # Aggregate to 0.25 degree resolution
# PET = aggregate(PET, fact = 30, fun = mean, na.rm = T, filename = '../Output/Predictors/PET_QuartDeg.grd')

# # #Identify runs of consecutive months where PET > monthly precipitation
# AImths = raster::stack()
# for(m in 1:12){
#   print(m)
#   AIm = raster::overlay(PET[[m]], prec[[m]], fun=function(x,y){x>y})
#   names(AIm) = month.abb[m]
#   AImths = addLayer(AImths, AIm)
# }
# #The accumulated aridity index is the sum of the month aridity (precipitation – PET) for the maximum run of consecutive months where (PET > precipitation)
# AIstack = stack()
# for(m in 1:12){
#   print(m)
#   precPETminus = raster::overlay(prec[[m]], PET[[m]], fun=function(x,y){x-y}) #Subtract PET from precip for each month
#   precPETm = overlay(precPETminus, AImths[[m]], fun = function(x, y) {x[y == 0] = 0; x}) #Make pixels=0 where PET > monthly precip
#   names(precPETm) = month.abb[m]
#   AIstack = addLayer(AIstack, precPETm)
# }
# AI = calc(AIstack, sum, filename='Data/Spatial/AI.tif', overwrite = T) #Sum monthly precPETm to get AI
# AI = resample(AI, envStack, filename='Data/Spatial/AI_envStackRes.tif')
# envStack = addLayer(envStack, 'Data/Spatial/AI_envStackRes.tif')
AI = raster("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/CGIAR_CSI/Global_aridity_annual/AI_annual/ai_yr")
AI = resample(AI, envStack, filename='Data/Spatial/AI_CGIAR_WCLIM.tif', overwrite = T)
envStack = addLayer(envStack, 'Data/Spatial/AI_CGIAR_WCLIM.tif')

# SoilGrids soil variables (calculated for top 4 soil layers in Google Earth Engine) at 1 km resolution
# https://code.earthengine.google.com/8aae3e37480cdb40be8ff96256211db8
# Merge E & W hemisphere rasters exported from Google Earth Engine
# pH
download.file("https://www.dropbox.com/s/arxiuc313b5mdry/SoilGrids_ph_E.tif?raw=1", "Data/Spatial/SoilGrids_ph_E.tif", mode = "wb")
download.file("https://www.dropbox.com/s/gtrumaf7f5ojasg/SoilGrids_ph_W.tif?raw=1", "Data/Spatial/SoilGrids_ph_W.tif", mode = "wb")
phE = raster("Data/Spatial/SoilGrids_ph_E.tif")
phW = raster("Data/Spatial/SoilGrids_ph_W.tif")
soil_ph = merge(phE, phW, filename = "Data/Spatial/SoilGrids_ph.tif")

#Clay
download.file("https://www.dropbox.com/s/2d2dk59lye4px4w/SoilGrids_clay_E.tif?raw=1", "Data/Spatial/SoilGrids_clay_E.tif", mode = "wb")
download.file("https://www.dropbox.com/s/4xd95j4th3cgxdh/SoilGrids_clay_W.tif?raw=1", "Data/Spatial/SoilGrids_clay_W.tif", mode = "wb")
clayE = raster("Data/Spatial/SoilGrids_clay_E.tif")
clayW = raster('Data/Spatial/SoilGrids_clay_W.tif')
soil_clay = merge(clayE, clayW, filename='Data/Spatial/SoilGrids_clay.tif')

#Silt
download.file("https://www.dropbox.com/s/btwoui31vva5huz/SoilGrids_silt_E.tif?raw=1", "Data/Spatial/SoilGrids_silt_E.tif", mode = "wb")
download.file("https://www.dropbox.com/s/w1v432m6mwg5f8b/SoilGrids_silt_W.tif?raw=1", "Data/Spatial/SoilGrids_silt_W.tif", mode = "wb")
siltE = raster("Data/Spatial/SoilGrids_silt_E.tif")
siltW = raster("Data/Spatial/SoilGrids_silt_W.tif")
soil_silt = merge(siltE, siltW, filename = "Data/Spatial/SoilGrids_silt.tif")

#Bulk density
download.file("https://www.dropbox.com/s/8nzl58ghg5nqqwv/SoilGrids_bd_E.tif?raw=1", "Data/Spatial/SoilGrids_bd_E.tif", mode = "wb")
download.file("https://www.dropbox.com/s/6bsthb055b69qgk/SoilGrids_bd_W.tif?raw=1", "Data/Spatial/SoilGrids_bd_W.tif", mode = "wb")
bdE = raster("Data/Spatial/SoilGrids_bd_E.tif")
bdW = raster("Data/Spatial/SoilGrids_bd_W.tif")
soil_bd = merge(bdE, bdW, filename="Data/Spatial/SoilGrids_bd.tif")

# Resample to resolution of other environmental rasters
soil_ph = raster("Data/Spatial/SoilGrids_ph.tif")
soil_ph = resample(soil_ph, envStack, filename='Data/Spatial/soil_ph_WCLIM10min.tif', overwrite = T)
soil_clay = raster("Data/Spatial/SoilGrids_clay.tif")
soil_clay = resample(soil_clay, envStack, filename='Data/Spatial/soil_clay_WCLIM10min.tif', overwrite = T)
soil_silt = raster("Data/Spatial/SoilGrids_silt.tif")
soil_silt = resample(soil_silt, envStack, filename='Data/Spatial/soil_silt_WCLIM10min.tif', overwrite = T)
soil_bd = raster("Data/Spatial/SoilGrids_bd.tif")
soil_bd = resample(soil_bd, envStack, filename='Data/Spatial/soil_bd_WCLIM10min.tif', overwrite = T)

# Add to envStack
envStack = addLayer(envStack, 'Data/Spatial/soil_ph_WCLIM10min.tif',
                    'Data/Spatial/soil_clay_WCLIM10min.tif',
                    'Data/Spatial/soil_silt_WCLIM10min.tif',
                    'Data/Spatial/soil_bd_WCLIM10min.tif')

writeRaster(envStack, "Data/Spatial/envStack.grd", format="raster", overwrite =T)
envStack = stack("Data/Spatial/envStack.grd")
names(envStack)

#Create raster with common NA cells across all rasters
envNA = envStack[[1]]
envNA <- overlay(envNA, envStack[[2]], envStack[[3]], envStack[[4]],envStack[[5]], envStack[[6]], 
                 envStack[[7]], envStack[[8]], envStack[[9]], envStack[[10]], envStack[[11]],
                 fun = function(x,a,b,c,d,e,f,g,h,i,j) {
                   x[is.na(a[])|is.na(b[])|is.na(c[])|is.na(d[])|is.na(e[])
                     |is.na(f[])|is.na(g[])|is.na(h[])|is.na(i[])|is.na(j[])] <- NA
                   return(x)
                 }, filename = "Data/Spatial/rastNA.tif", overwrite = T)
plot(envNA)