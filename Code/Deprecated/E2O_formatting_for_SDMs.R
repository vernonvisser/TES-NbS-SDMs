#######################################################################################################################
#EartH2Observe data formatting for species distribution modelling
#######################################################################################################################
library(terra)
library(ncdf4)

#Focal region
# tesnbsReg = shapefile("Data/Spatial/TES_NbS_focal_basins.shp")
tesnbsReg = shapefile("Data/Spatial/bounding.shp")

#############################################################################################################
# Precipitation
#############################################################################################################

ncToRast = function(dets, vName, writeDir){
  #Get lat lon and time details
  lon <- ncvar_get(dets, "lon")
  lat <- ncvar_get(dets, "lat", verbose = F)
  t <- ncvar_get(dets, "time")
  varName = names(dets$var[1])
  if(varName=="time_bnds"){
    varName = names(dets$var[2])
  }
  #Store the data in a 3-dimensional array
  var.array <- ncvar_get(dets, varName)
  #Get NA value
  naVal = ncatt_get(dets, varName, "_FillValue")
  #Replace NA values
  var.array[var.array == naVal] <- NA
  
  if(length(dim(var.array))==3){
    #Loop through months of year and create a raster for each
    for(m in 1:12){
      #Select month data
      var_mth = var.array[,,m]
      #Convert to raster
      var_mth_r <- raster(t(var_mth), xmn=min(lon), xmx=max(lon), ymn=min(lat), ymx=max(lat), 
                          crs=CRS("+proj=longlat +ellps=WGS84 +datum=WGS84 +no_defs+ towgs84=0,0,0"))
      #Flip
      var_mth_r <- flip(var_mth_r, direction='y')
      # #Crop to study region
      # var_mth_r = crop(var_mth_r, tesnbsReg)
      # var_mth_r = mask(var_mth_r, tesnbsReg)
      #Assign name
      names(var_mth_r) = paste0(vName,m)
      assign(paste0("mth",m), var_mth_r)
    }
    #Create raster stack from all monthly rasters
    rStack = stack(mth1, mth2, mth3, mth4, mth5, mth6, mth7, mth8, mth9, mth10, mth11, mth12)
    #Write raster stack
    terra::writeRaster(rStack, filename = paste0(writeDir,vName), overwrite = T)
  } else {
    #Convert to raster
    var_r <- raster(t(var.array), xmn=min(lon), xmx=max(lon), ymn=min(lat), ymx=max(lat), 
                        crs=CRS("+proj=longlat +ellps=WGS84 +datum=WGS84 +no_defs+ towgs84=0,0,0"))
    #Flip
    var_r <- flip(var_r, direction='y')
    # #Crop to study region
    # var_r = crop(var_r, tesnbsReg)
    # var_r = mask(var_r, tesnbsReg)
    #Assign name
    names(var_r) = vName
    assign(vName, var_r)
    #Write raster 
    terra::writeRaster(var_r, filename = paste0(writeDir,vName), overwrite = T)
  }
}

#Create raster stacks or rasters for each variable. Some formatting needed for some variables
dets = nc_open("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/EartH2Observe/Rainf_mm_monclim_1979-2014.nc") #Get NCDF file details
ppt_e20 = ncToRast(dets, vName = "ppt_mthly", writeDir = "Data/Spatial/E2O/")
dets = nc_open("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/EartH2Observe/Tair_day_clim_1979-2014.nc") #Get NCDF file details
tair_e20 = ncToRast(dets, vName = "tair", writeDir = "Data/Spatial/E2O/")
tair_e20 = terra::resample(tair_e20, ppt_e20, method = "bilinear", filename = "Data/Spatial/E2O/tair", overwrite = T)
tair_e20 = calc(tair_e20, fun = function(x) x/10, filename = "Data/Spatial/E2O/tair", overwrite = T)
dets = nc_open("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/EartH2Observe/LWdown_day_clim_1979-2014.nc") #Get NCDF file details
lwdown_e20 = ncToRast(dets, vName = "lwdown", writeDir = "Data/Spatial/E2O/")
lwdown_e20 = terra::resample(lwdown_e20, ppt_e20, method = "bilinear", filename = "Data/Spatial/E2O/lwdown", overwrite = T)
dets = nc_open("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/EartH2Observe/Qair_day_clim_1979-2014.nc") #Get NCDF file details
qair_e20 = ncToRast(dets, vName = "qair", writeDir = "Data/Spatial/E2O/")
qair_e20 = terra::resample(qair_e20, ppt_e20, method = "bilinear", filename = "Data/Spatial/E2O/qair", overwrite = T)
dets = nc_open("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/EartH2Observe/SWdown_day_clim_1979-2014.nc") #Get NCDF file details
swdown_e20 = ncToRast(dets, vName = "swdown", writeDir = "Data/Spatial/E2O/")
swdown_e20 = terra::resample(swdown_e20, ppt_e20, method = "bilinear", filename = "Data/Spatial/E2O/swdown", overwrite = T)
dets = nc_open("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/EartH2Observe/Tmax_degC-monclim_1979-2014.nc") #Get NCDF file details
tmax_e20 = ncToRast(dets, vName = "tmax_mthly", writeDir = "Data/Spatial/E2O/")
dets = nc_open("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/EartH2Observe/Tmin_degC-monclim_1979-2014.nc") #Get NCDF file details
tmin_e20 = ncToRast(dets, vName = "tmin_mthly", writeDir = "Data/Spatial/E2O/")
dets = nc_open("C:/Users/Admin/Dropbox/GIS/Earth_observations/Climate/EartH2Observe/Wind_day_clim_1979-2014.nc") #Get NCDF file details
wind_e20 = ncToRast(dets, vName = "wind", writeDir = "Data/Spatial/E2O/")
wind_e20 = terra::resample(wind_e20, ppt_e20, method = "bilinear", filename = "Data/Spatial/E2O/wind", overwrite = T)

#Create mean or sum rasters for variables, as needed
ppt_e20 = calc(ppt_e20, sum, filename = "Data/Spatial/E2O/ppt", overwrite = T)
tmax_e20 = calc(tmax_e20, mean, filename = "Data/Spatial/E2O/tmax", overwrite = T)
tmin_e20 = calc(tmin_e20, mean, filename = "Data/Spatial/E2O/tmin", overwrite = T)
