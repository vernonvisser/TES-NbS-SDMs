library(raster)
library(ncdf4)

#Focal region
# tesnbsReg = shapefile("Data/Spatial/TES_NbS_focal_basins.shp")
tesnbsReg = shapefile("Data/Spatial/bounding.shp")

#############################################################################################################
# Precipitation
#############################################################################################################
#E20 data
#Open NCDF file
ppt_e20_dets = nc_open("Data/Spatial/Earth2Observe_prec.nc")
ppt_e20_dets
#Get lat lon and time details
lon <- ncvar_get(ppt_e20_dets, "lon")
lat <- ncvar_get(ppt_e20_dets, "lat", verbose = F)
t <- ncvar_get(ppt_e20_dets, "time")
#Store the data in a 3-dimensional array
ppt_e20.array <- ncvar_get(ppt_e20_dets, "Rainf") 
dim(ppt_e20.array) 
#Get NA value
(naVal = ncatt_get(ppt_e20_dets, "Rainf", "_FillValue"))
#Replace NA values
ppt_e20.array[ppt_e20.array == naVal] <- NA
#Create raster function
ncToRast = function(vals, mth, flip){
  ppt_e20_mth <- raster(t(vals), xmn=min(lon), xmx=max(lon), ymn=min(lat), ymx=max(lat), 
                      crs=CRS("+proj=longlat +ellps=WGS84 +datum=WGS84 +no_defs+ towgs84=0,0,0"))
  if(flip){
    ppt_e20_mth <- flip(ppt_e20_mth, direction='y')
  }
  #Crop to study region
  ppt_e20_mth = crop(ppt_e20_mth, tesnbsReg)
  ppt_e20_mth = mask(ppt_e20_mth, tesnbsReg)
  names(ppt_e20_mth) = paste0("ppt_e20_",mth)
  assign(paste0("ppt_e20_",mth), ppt_e20_mth)
}
#Create rasters for each month
ppt_e20_1 = ncToRast(ppt_e20.array[,,1], 1, flip = T)
ppt_e20_2 = ncToRast(ppt_e20.array[,,2], 2, flip = T)
ppt_e20_3 = ncToRast(ppt_e20.array[,,3], 3, flip = T)
ppt_e20_4 = ncToRast(ppt_e20.array[,,4], 4, flip = T)
ppt_e20_5 = ncToRast(ppt_e20.array[,,5], 5, flip = T)
ppt_e20_6 = ncToRast(ppt_e20.array[,,6], 6, flip = T)
ppt_e20_7 = ncToRast(ppt_e20.array[,,7], 7, flip = T)
ppt_e20_8 = ncToRast(ppt_e20.array[,,8], 8, flip = T)
ppt_e20_9 = ncToRast(ppt_e20.array[,,9], 9, flip = T)
ppt_e20_10 = ncToRast(ppt_e20.array[,,10], 10, flip = T)
ppt_e20_11 = ncToRast(ppt_e20.array[,,11], 11, flip = T)
ppt_e20_12 = ncToRast(ppt_e20.array[,,12], 12, flip = T)
#Get annual rainfall
ppt_e20_stack = stack(ppt_e20_1,ppt_e20_2,ppt_e20_3,ppt_e20_4,ppt_e20_5,ppt_e20_6,ppt_e20_7,ppt_e20_8,ppt_e20_9,
                ppt_e20_10,ppt_e20_11,ppt_e20_12)
ppt_e20 = calc(ppt_e20_stack, sum, filename = "Data/Spatial/Earth2Observe_ppt.tif", overwrite = T)


#TerraClim data
#Open NCDF file
ppt_tc_dets = nc_open("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/TerraClimate/TerraClimate19812010_ppt.nc")
ppt_tc_dets
#Get lat lon and time details
lon <- ncvar_get(ppt_tc_dets, "lon")
lat <- ncvar_get(ppt_tc_dets, "lat", verbose = F)
t <- ncvar_get(ppt_tc_dets, "time")
#Store the data in a 3-dimensional array
ppt_tc.array <- ncvar_get(ppt_tc_dets, "ppt") 
dim(ppt_tc.array) 
#Get NA value
(naVal = ncatt_get(ppt_tc_dets, "ppt", "_FillValue"))
#Create rasters for each month
ppt_tc_1 = ncToRast(ppt_tc.array[,,1], 1, flip = F)
ppt_tc_2 = ncToRast(ppt_tc.array[,,2], 2, flip = F)
ppt_tc_3 = ncToRast(ppt_tc.array[,,3], 3, flip = F)
ppt_tc_4 = ncToRast(ppt_tc.array[,,4], 4, flip = F)
ppt_tc_5 = ncToRast(ppt_tc.array[,,5], 5, flip = F)
ppt_tc_6 = ncToRast(ppt_tc.array[,,6], 6, flip = F)
ppt_tc_7 = ncToRast(ppt_tc.array[,,7], 7, flip = F)
ppt_tc_8 = ncToRast(ppt_tc.array[,,8], 8, flip = F)
ppt_tc_9 = ncToRast(ppt_tc.array[,,9], 9, flip = F)
ppt_tc_10 = ncToRast(ppt_tc.array[,,10], 10, flip = F)
ppt_tc_11 = ncToRast(ppt_tc.array[,,11], 11, flip = F)
ppt_tc_12 = ncToRast(ppt_tc.array[,,12], 12, flip = F)
#Get annual rainfall
ppt_tc_stack = stack(ppt_tc_1,ppt_tc_2,ppt_tc_3,ppt_tc_4,ppt_tc_5,ppt_tc_6,ppt_tc_7,ppt_tc_8,ppt_tc_9,
                      ppt_tc_10,ppt_tc_11,ppt_tc_12)
ppt_tc_stack = raster::aggregate(ppt_tc_stack, fact = 6)
ppt_tc_stack = raster::resample(ppt_tc_stack, ppt_e20)
# ppt_tc_highRes = calc(ppt_tc_stack, sum)
# #Aggregate to resolution of E2O data
# dim(ppt_tc_highRes)
# dim(ppt_e20)
# ppt_tc_highRes = raster::aggregate(ppt_tc_highRes, fact = 6)
# ppt_tc = raster::resample(ppt_tc_highRes, ppt_e20)

#Calculate ppt bias
ppt_bias = ppt_tc_stack - ppt_e20_stack
ppt_bias = calc(ppt_bias, sum) / 12

ppt_bias_df = as.data.frame(ppt_bias, xy = TRUE)
library(ggplot2)
ggplot() +
  geom_raster(data = ppt_bias_df, aes(x = x, y = y, fill = layer)) +
  scale_fill_gradientn(colours = c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'), na.value = "transparent",
                       name='Prec bias (mm)') 
ggsave("Data/Spatial/Bias_E2O_TC_ppt.png", device = "png", width = 12, height = 8, units = "cm")

#############################################################################################################
# T min
#############################################################################################################
#E20 data
#Open NCDF file
tmin_e20_dets = nc_open("Data/Spatial/Earth2Observe_tmin.nc")
tmin_e20_dets
#Get lat lon and time details
lon <- ncvar_get(tmin_e20_dets, "lon")
lat <- ncvar_get(tmin_e20_dets, "lat", verbose = F)
t <- ncvar_get(tmin_e20_dets, "time")
#Store the data in a 3-dimensional array
tmin_e20.array <- ncvar_get(tmin_e20_dets, "Tmin") 
dim(tmin_e20.array) 
#Get NA value
(naVal = ncatt_get(tmin_e20_dets, "Tmin", "_FillValue"))
#Replace NA values
tmin_e20.array[tmin_e20.array == naVal] <- NA
#Create raster function
ncToRast = function(vals, mth, flip){
  tmin_e20_mth <- raster(t(vals), xmn=min(lon), xmx=max(lon), ymn=min(lat), ymx=max(lat), 
                        crs=CRS("+proj=longlat +ellps=WGS84 +datum=WGS84 +no_defs+ towgs84=0,0,0"))
  if(flip){
    tmin_e20_mth <- flip(tmin_e20_mth, direction='y')
  }
  #Crop to study region
  tmin_e20_mth = crop(tmin_e20_mth, tesnbsReg)
  tmin_e20_mth = mask(tmin_e20_mth, tesnbsReg)
  names(tmin_e20_mth) = paste0("tmin_e20_",mth)
  assign(paste0("tmin_e20_",mth), tmin_e20_mth)
}
#Create rasters for each month
tmin_e20_1 = ncToRast(tmin_e20.array[,,1], 1, flip = T)
tmin_e20_2 = ncToRast(tmin_e20.array[,,2], 2, flip = T)
tmin_e20_3 = ncToRast(tmin_e20.array[,,3], 3, flip = T)
tmin_e20_4 = ncToRast(tmin_e20.array[,,4], 4, flip = T)
tmin_e20_5 = ncToRast(tmin_e20.array[,,5], 5, flip = T)
tmin_e20_6 = ncToRast(tmin_e20.array[,,6], 6, flip = T)
tmin_e20_7 = ncToRast(tmin_e20.array[,,7], 7, flip = T)
tmin_e20_8 = ncToRast(tmin_e20.array[,,8], 8, flip = T)
tmin_e20_9 = ncToRast(tmin_e20.array[,,9], 9, flip = T)
tmin_e20_10 = ncToRast(tmin_e20.array[,,10], 10, flip = T)
tmin_e20_11 = ncToRast(tmin_e20.array[,,11], 11, flip = T)
tmin_e20_12 = ncToRast(tmin_e20.array[,,12], 12, flip = T)
#Stack rasters
tmin_e20_stack = stack(tmin_e20_1,tmin_e20_2,tmin_e20_3,tmin_e20_4,tmin_e20_5,tmin_e20_6,tmin_e20_7,tmin_e20_8,tmin_e20_9,
                      tmin_e20_10,tmin_e20_11,tmin_e20_12)
tmin_e20 = calc(tmin_e20_stack, sum)
tmin_e20 = calc(tmin_e20, fun = function(x) x/120, filename = "Data/Spatial/Earth2Observe_tmin.tif", overwrite = T)

#TerraClim data
#Open NCDF file
tmin_tc_dets = nc_open("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/TerraClimate/TerraClimate19812010_tmin.nc")
tmin_tc_dets
#Get lat lon and time details
lon <- ncvar_get(tmin_tc_dets, "lon")
lat <- ncvar_get(tmin_tc_dets, "lat", verbose = F)
t <- ncvar_get(tmin_tc_dets, "time")
#Store the data in a 3-dimensional array
tmin_tc.array <- ncvar_get(tmin_tc_dets, "tmin") 
dim(tmin_tc.array) 
#Get NA value
(naVal = ncatt_get(tmin_tc_dets, "tmin", "_FillValue"))
#Replace NA values
tmin_tc.array[tmin_tc.array == naVal] <- NA
#Create rasters for each month
tmin_tc_1 = ncToRast(tmin_tc.array[,,1], 1, flip = F)
tmin_tc_2 = ncToRast(tmin_tc.array[,,2], 2, flip = F)
tmin_tc_3 = ncToRast(tmin_tc.array[,,3], 3, flip = F)
tmin_tc_4 = ncToRast(tmin_tc.array[,,4], 4, flip = F)
tmin_tc_5 = ncToRast(tmin_tc.array[,,5], 5, flip = F)
tmin_tc_6 = ncToRast(tmin_tc.array[,,6], 6, flip = F)
tmin_tc_7 = ncToRast(tmin_tc.array[,,7], 7, flip = F)
tmin_tc_8 = ncToRast(tmin_tc.array[,,8], 8, flip = F)
tmin_tc_9 = ncToRast(tmin_tc.array[,,9], 9, flip = F)
tmin_tc_10 = ncToRast(tmin_tc.array[,,10], 10, flip = F)
tmin_tc_11 = ncToRast(tmin_tc.array[,,11], 11, flip = F)
tmin_tc_12 = ncToRast(tmin_tc.array[,,12], 12, flip = F)
#Stack rasters
tmin_tc_stack = stack(tmin_tc_1,tmin_tc_2,tmin_tc_3,tmin_tc_4,tmin_tc_5,tmin_tc_6,tmin_tc_7,tmin_tc_8,tmin_tc_9,
                     tmin_tc_10,tmin_tc_11,tmin_tc_12)
tmin_tc_stack = raster::aggregate(tmin_tc_stack, fact = 6)
tmin_tc_stack = raster::resample(tmin_tc_stack, tmin_e20)
# tmin_tc_highRes = calc(tmin_tc_stack, sum)
# #Aggregate to resolution of E2O data
# dim(tmin_tc_highRes)
# dim(tmin_e20)
# tmin_tc_highRes = raster::aggregate(tmin_tc_highRes, fact = 6)
# tmin_tc = raster::resample(tmin_tc_highRes, tmin_e20)

#Calculate tmin bias
tmin_bias = tmin_tc_stack - tmin_e20_stack
tmin_bias = calc(tmin_bias, sum) / 12
plot(tmin_bias)

tmin_bias_df = as.data.frame(tmin_bias, xy = TRUE)
library(ggplot2)
ggplot() +
  geom_raster(data = tmin_bias_df, aes(x = x, y = y, fill = layer)) +
  scale_fill_gradientn(colours = c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'), na.value = "transparent",
                       name='Tmin bias (deg)') 
ggsave("Data/Spatial/Bias_E2O_TC_Tmin.png", device = "png", width = 12, height = 8, units = "cm")


#############################################################################################################
# T max
#############################################################################################################
#E20 data
#Open NCDF file
tmax_e20_dets = nc_open("Data/Spatial/Earth2Observe_tmax.nc")
tmax_e20_dets
#Get lat lon and time details
lon <- ncvar_get(tmax_e20_dets, "lon")
lat <- ncvar_get(tmax_e20_dets, "lat", verbose = F)
t <- ncvar_get(tmax_e20_dets, "time")
#Store the data in a 3-dimensional array
tmax_e20.array <- ncvar_get(tmax_e20_dets, "Tmax") 
dim(tmax_e20.array) 
#Get NA value
(naVal = ncatt_get(tmax_e20_dets, "Tmax", "_FillValue"))
#Replace NA values
tmax_e20.array[tmax_e20.array == naVal] <- NA
#Create raster function
ncToRast = function(vals, mth, flip){
  tmax_e20_mth <- raster(t(vals), xmn=min(lon), xmx=max(lon), ymn=min(lat), ymx=max(lat), 
                         crs=CRS("+proj=longlat +ellps=WGS84 +datum=WGS84 +no_defs+ towgs84=0,0,0"))
  if(flip){
    tmax_e20_mth <- flip(tmax_e20_mth, direction='y')
  }
  #Crop to study region
  tmax_e20_mth = crop(tmax_e20_mth, tesnbsReg)
  tmax_e20_mth = mask(tmax_e20_mth, tesnbsReg)
  names(tmax_e20_mth) = paste0("tmax_e20_",mth)
  assign(paste0("tmax_e20_",mth), tmax_e20_mth)
}
#Create rasters for each month
tmax_e20_1 = ncToRast(tmax_e20.array[,,1], 1, flip = T)
tmax_e20_2 = ncToRast(tmax_e20.array[,,2], 2, flip = T)
tmax_e20_3 = ncToRast(tmax_e20.array[,,3], 3, flip = T)
tmax_e20_4 = ncToRast(tmax_e20.array[,,4], 4, flip = T)
tmax_e20_5 = ncToRast(tmax_e20.array[,,5], 5, flip = T)
tmax_e20_6 = ncToRast(tmax_e20.array[,,6], 6, flip = T)
tmax_e20_7 = ncToRast(tmax_e20.array[,,7], 7, flip = T)
tmax_e20_8 = ncToRast(tmax_e20.array[,,8], 8, flip = T)
tmax_e20_9 = ncToRast(tmax_e20.array[,,9], 9, flip = T)
tmax_e20_10 = ncToRast(tmax_e20.array[,,10], 10, flip = T)
tmax_e20_11 = ncToRast(tmax_e20.array[,,11], 11, flip = T)
tmax_e20_12 = ncToRast(tmax_e20.array[,,12], 12, flip = T)
#Stack rasters
tmax_e20_stack = stack(tmax_e20_1,tmax_e20_2,tmax_e20_3,tmax_e20_4,tmax_e20_5,tmax_e20_6,tmax_e20_7,tmax_e20_8,tmax_e20_9,
                       tmax_e20_10,tmax_e20_11,tmax_e20_12)
# tmax_e20 = calc(tmax_e20_stack, sum)
# tmax_e20 = calc(tmax_e20, fun = function(x) x/10, filename = "Data/Spatial/Earth2Observe_tmax1.tif", overwrite = T)

#TerraClim data
#Open NCDF file
tmax_tc_dets = nc_open("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/TerraClimate/TerraClimate19812010_tmax.nc")
tmax_tc_dets
#Get lat lon and time details
lon <- ncvar_get(tmax_tc_dets, "lon")
lat <- ncvar_get(tmax_tc_dets, "lat", verbose = F)
t <- ncvar_get(tmax_tc_dets, "time")
#Store the data in a 3-dimensional array
tmax_tc.array <- ncvar_get(tmax_tc_dets, "tmax") 
dim(tmax_tc.array) 
#Get NA value
(naVal = ncatt_get(tmax_tc_dets, "tmax", "_FillValue"))
#Replace NA values
tmax_tc.array[tmax_tc.array == naVal] <- NA
#Create rasters for each month
tmax_tc_1 = ncToRast(tmax_tc.array[,,1], 1, flip = F)
tmax_tc_2 = ncToRast(tmax_tc.array[,,2], 2, flip = F)
tmax_tc_3 = ncToRast(tmax_tc.array[,,3], 3, flip = F)
tmax_tc_4 = ncToRast(tmax_tc.array[,,4], 4, flip = F)
tmax_tc_5 = ncToRast(tmax_tc.array[,,5], 5, flip = F)
tmax_tc_6 = ncToRast(tmax_tc.array[,,6], 6, flip = F)
tmax_tc_7 = ncToRast(tmax_tc.array[,,7], 7, flip = F)
tmax_tc_8 = ncToRast(tmax_tc.array[,,8], 8, flip = F)
tmax_tc_9 = ncToRast(tmax_tc.array[,,9], 9, flip = F)
tmax_tc_10 = ncToRast(tmax_tc.array[,,10], 10, flip = F)
tmax_tc_11 = ncToRast(tmax_tc.array[,,11], 11, flip = F)
tmax_tc_12 = ncToRast(tmax_tc.array[,,12], 12, flip = F)
#Stack rasters
tmax_tc_stack = stack(tmax_tc_1,tmax_tc_2,tmax_tc_3,tmax_tc_4,tmax_tc_5,tmax_tc_6,tmax_tc_7,tmax_tc_8,tmax_tc_9,
                      tmax_tc_10,tmax_tc_11,tmax_tc_12)
tmax_tc_stack = raster::aggregate(tmax_tc_stack, fact = 6)
tmax_tc_stack = raster::resample(tmax_tc_stack, tmax_e20_stack)
# tmax_tc_highRes = calc(tmax_tc_stack, sum)
# #Aggregate to resolution of E2O data
# dim(tmax_tc_highRes)
# dim(tmax_e20)
# tmax_tc_highRes = raster::aggregate(tmax_tc_highRes, fact = 6)
# tmax_tc = raster::resample(tmax_tc_highRes, tmax_e20)

#Calculate tmax bias
tmax_bias = tmax_tc_stack - tmax_e20_stack
tmax_bias = calc(tmax_bias, sum) / 12
plot(tmax_bias)

tmax_bias_df = as.data.frame(tmax_bias, xy = TRUE)
library(ggplot2)
ggplot() +
  geom_raster(data = tmax_bias_df, aes(x = x, y = y, fill = layer)) +
  scale_fill_gradientn(colours = c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'), na.value = "transparent",
                       name='Tmax bias (deg)') 
ggsave("Data/Spatial/Bias_E2O_TC_Tmax.png", device = "png", width = 12, height = 8, units = "cm")
