#**********************************************************************
#### Create plot of ####
#**********************************************************************

#pacman allows easy load/install of packages 
if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, terra, biscale, cowplot, ggpubr, sf, rworldmap, classInt)

#Get list of species modelled
spp_mods = list.files('Output/Maxent_models/')

#Check that modal binary predictions are available
for(sp in spp_mods){ 
  #Get list of files in species directory
  check_files = list.files(paste0('Output/Maxent_models/',sp))
  if(!paste0('rast_bin_1deg_buff.tif') %in% check_files){ #Check if predicted distribution available
    spp_mods = spp_mods[spp_mods!=sp]
  }
}

#Get NbS scenarios list
nbs_scenarios = read.csv('Output/Species_list/Species_list_scenarios.csv') %>%
  mutate(file_name = str_replace(name, pattern = ' ', replacement = '_')) 
nbs_scenarios = nbs_scenarios[nbs_scenarios$file_name %in% spp_mods,]


#Get countries map
#Get map of Africa and Madagascar
data(countriesLow)
shp_afr = countriesLow[countriesLow$continent=='Africa' & 
                         !is.na(countriesLow$continent),]
shp_afr = st_as_sf(shp_afr)

#**********************************************************************************
#### Get richness, jaccard, persistence, loss and gain rasters ####
#**********************************************************************************

nbs_type = 'agrofor'
native_alien = 'native'
temp = "2.0"

# Function to get richness, jaccard, persistence, loss and gain rasters
get_rasters = function(nbs_type, native_alien, temp = "2.0"){
  #Get baseline richness map
  rast_rich_bsl = rast(paste0("Output/Rasters_for_figures/richness_",nbs_type,"_",
                              native_alien,"_1deg.tif"))
  #Assign 0 as NA
  rast_rich_bsl[rast_rich_bsl==0] = NA
  names(rast_rich_bsl) = 'rich_bsl'
  
  #Get future richness map
  rast_rich_fut = rast(paste0("Output/Rasters_for_figures/richness_",nbs_type,"_",
                              native_alien,"_",temp,"deg.tif"))
  #Assign 0 as NA
  rast_rich_fut[rast_rich_fut==0] = NA
  names(rast_rich_fut) = 'rich_fut'
  
  
  #Get richness change
  rast_rich_chg = c(rast_rich_fut - rast_rich_bsl) 
  names(rast_rich_chg) = 'rich_chg'
  
  #Get proportional richness change
  rast_rich_chg_prop = c(rast_rich_chg / rast_rich_bsl) 
  names(rast_rich_chg_prop) = 'rich_chg_prop'
  
  
  #Get turnover (Jaccard) maps
  if(nbs_type=='restor'){
    rast_jacc = rast(paste0("Output/Rasters_for_figures/jaccard_",nbs_type,"_1_to_",
                            temp,"_deg.tif"))
  } else {
    rast_jacc = rast(paste0("Output/Rasters_for_figures/jaccard_",nbs_type,"_1_to_",
                            temp,"deg_",native_alien,".tif"))
  }
  names(rast_jacc) = 'jaccard'
  
  #Get persistence
  if(nbs_type=='restor'){
    rast_persist_prop = rast(paste0("Output/Rasters_for_figures/persist_",nbs_type,"_1_to_",
                                    temp,"_deg.tif")) /
      rast_rich_bsl
  } else {
    rast_persist_prop = rast(paste0("Output/Rasters_for_figures/persist_",nbs_type,"_1_to_",
                                    temp,"deg_",native_alien,".tif"))
    rast_persist_prop[rast_persist_prop>rast_rich_bsl] = 
      rast_rich_bsl[rast_persist_prop>rast_rich_bsl]
    rast_persist_prop[rast_rich_bsl==0] = NA
    rast_persist_prop = rast_persist_prop / rast_rich_bsl
  }
  names(rast_persist_prop) = 'persist_prop'
  
  
  #Get loss
  # if(nbs_type=='restor'){
    rast_loss_prop = rast(paste0("Output/Rasters_for_figures/loss_",nbs_type,"_1_to_",
                                 temp,"_deg.tif")) /
      rast_rich_bsl
  # } else {
  #   rast_loss_prop = rast(paste0("Output/Rasters_for_figures/loss_",nbs_type,"_1_to_",
  #                                temp,"deg_",native_alien,".tif"))
  #   rast_loss_prop[rast_loss_prop>rast_rich_bsl] = 
  #     rast_rich_bsl[rast_loss_prop>rast_rich_bsl]
  #   rast_loss_prop[rast_rich_bsl==0] = NA
  #   rast_loss_prop = rast_loss_prop / rast_rich_bsl
  # }
  names(rast_loss_prop) = 'loss_prop'
  
  
  #Get gain
  # if(nbs_type=='restor'){
    rast_gain_prop = rast(paste0("Output/Rasters_for_figures/gain_",nbs_type,"_1_to_",
                                 temp,"_deg.tif")) /
      rast_rich_bsl
  # } else {
  #   rast_gain_prop = rast(paste0("Output/Rasters_for_figures/gain_",nbs_type,"_1_to_",
  #                                temp,"deg_",native_alien,".tif"))
  #   rast_gain_prop[rast_gain_prop>rast_rich_bsl] = 
  #     rast_rich_bsl[rast_gain_prop>rast_rich_bsl]
  #   rast_gain_prop[rast_rich_bsl==0] = NA
  #   rast_gain_prop = rast_gain_prop / rast_rich_bsl
  # }
  names(rast_gain_prop) = 'gain_prop'
  
  
  #Get gain-loss
  rast_gain_loss = rast_gain_prop - rast_loss_prop
  names(rast_gain_loss) = 'gain_loss'
  
  
  #Combine all rasters into a stack
  rast_all = rast(list(rast_rich_bsl, rast_rich_fut, rast_rich_chg, rast_rich_chg_prop,
                       rast_jacc, rast_persist_prop, rast_loss_prop, rast_gain_prop, 
                       rast_gain_loss))
  return(rast_all)
}


# Get richness, jaccard, persistence, loss and gain rasters for all NbS types
rasts_afforest_alien = get_rasters(nbs_type = 'afforest', native_alien = 'alien', 
                                   temp = "2.0")
rasts_afforest_native = get_rasters(nbs_type = 'afforest', native_alien = 'native', 
                                    temp = "2.0")
rasts_agrofor_alien = get_rasters(nbs_type = 'agrofor', native_alien = 'alien', 
                                  temp = "2.0")
rasts_agrofor_native = get_rasters(nbs_type = 'agrofor', native_alien = 'native', 
                                   temp = "2.0")
rasts_restor = get_rasters(nbs_type = 'restor', native_alien = 'native', 
                           temp = "2.0")


#**********************************************************************************
#### Generate map plots of rasters ####
#**********************************************************************************
#Figure titles
nbs_titles = c("Afforestation\n(alien)", 
            "Afforestation\n(native)", 
            "Agroforestry\n(alien)", 
            "Agroforestry\n(native)",
            "Restoration\n(native)")

nbs_type_native_alien = c('afforest_alien','afforest_native',
                           'agrofor_alien','agrofor_native','restor')

# Function for generating map plots of raster
plot_map = function(rst, col_scale = 'heat', legend_lab, leg_min, leg_max,
                    viridis_direction = 1, fig_title){
  # Get the extent (bounding box) of the raster
  raster_extent = ext(rst)
  
  #Convert raster data to data frame
  plot_dat = rst %>% as.data.frame(xy = TRUE)
  names(plot_dat)[3] = 'var'
  
  # Create map figure
  gg_map = ggplot() +
    geom_raster(data = plot_dat,
                aes(x = x, y = y, fill = var)) +
    geom_sf(data = shp_afr, fill = NA, color = "black", size = 0.5) +
    coord_sf(crs = st_crs(4326),
             xlim = c(raster_extent[1], raster_extent[2]), 
             ylim = c(raster_extent[3], raster_extent[4])) +
    labs(
      title = fig_title,
      x = "",
      y = ""
    )  +
    theme_bw() +
    theme(panel.grid.major = element_blank(),
          panel.grid.minor = element_blank(),
          plot.background = element_rect(fill = 'white'),
          plot.title = element_text(size = 8, hjust = 0, 
                                    margin = margin(0.1, 0, 0.1, 0, unit = "cm")),
          axis.ticks = element_blank(),
          axis.text.x = element_blank(),
          axis.text.y = element_blank(),
          axis.text = element_text(margin = margin(0, 0, 0, 0)),
          plot.margin = unit(c(0, 0, 0, 0), "cm"),
          legend.box.margin = margin(unit(c(0, 0, 0, 0), "cm")),
          legend.margin = margin(unit(c(0, 0, 0, 0), "cm")),
          legend.box.spacing = unit(0.1, "cm"),
          legend.text = element_text(size = 6, 
                                     margin = margin(0,0,0,0.1, unit = "cm")),
          legend.key.height = unit(0.25, 'cm'),
          legend.key.width = unit(0.1, 'cm'),
          legend.title = element_blank(),
          legend.ticks = element_blank(),
          panel.spacing = unit(0, "cm"))
  if(col_scale == 'heat'){
    gg_map_col = gg_map + 
      scale_fill_gradientn(colours = 
                             c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'),
                           na.value = "white",
                           name = legend_lab, 
                           limits=c(leg_min,leg_max)) 
  } else if(col_scale == 'heat_rev'){
    gg_map_col = gg_map + 
      scale_fill_gradientn(colours = 
                             rev(c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c')),
                           na.value = "white", 
                           limits=c(leg_min,leg_max),
                           name = legend_lab)
  } else if(col_scale == 'purple_orange'){
    gg_map_col = gg_map + 
      scale_fill_gradientn(colours = 
                             c('#542788','#b2abd2','#f7f7f7','#fdb863','#b35806'),
                           na.value = "white",
                           name = legend_lab, 
                           limits=c(leg_min,leg_max))
  }
  else if(col_scale == 'viridis'){
    gg_map_col = gg_map + 
      scale_fill_viridis_c(na.value = "transparent",
                           name = legend_lab, 
                           limits=c(leg_min,leg_max),
                           direction = viridis_direction)
    
  }
  
  return(gg_map_col)
}


# Generate map plots of rasters
for(n in 1:length(nbs_type_native_alien)){
  eval(parse(text = paste0(
    "
    map_",nbs_type_native_alien[n],"_rich = 
plot_map(rst = rasts_",nbs_type_native_alien[n],"[['rich_bsl']], col_scale = 'heat', 
         legend_lab = 'Richness', fig_title = nbs_titles[n],
         leg_min = 0, 
         leg_max = max(minmax(rasts_",nbs_type_native_alien[n],"[['rich_bsl']])))
map_",nbs_type_native_alien[n],"_rich_fut = 
plot_map(rst = rasts_",nbs_type_native_alien[n],"[['rich_fut']], col_scale = 'heat', 
         legend_lab = 'Richness', fig_title = nbs_titles[n],
         leg_min = 0, 
         leg_max = max(minmax(rasts_",nbs_type_native_alien[n],"[['rich_bsl']])))
map_",nbs_type_native_alien[n],"_rich_chg =
plot_map(rst = rasts_",nbs_type_native_alien[n],"[['rich_chg']], col_scale = 'purple_orange', 
         legend_lab = 'Richness \nchange',
         leg_min = -(max(abs(minmax(rasts_",nbs_type_native_alien[n],"[['rich_chg']])))), 
         leg_max = max(abs(minmax(rasts_",nbs_type_native_alien[n],"[['rich_chg']]))),
         fig_title = nbs_titles[n])
map_",nbs_type_native_alien[n],"_turnover =
plot_map(rst = 1-rasts_",nbs_type_native_alien[n],"[['jaccard']], col_scale = 'viridis', 
         legend_lab = 'Turnover',
         leg_min = 0, leg_max = 1, fig_title = nbs_titles[n])
map_",nbs_type_native_alien[n],"_persist =
plot_map(rst = rasts_",nbs_type_native_alien[n],"[['persist_prop']], col_scale = 'viridis', 
         legend_lab = 'Persistence prop.',
         leg_min = 0, leg_max = 1, viridis_direction = -1, fig_title = nbs_titles[n])
map_",nbs_type_native_alien[n],"_loss =
plot_map(rst = rasts_",nbs_type_native_alien[n],"[['loss_prop']], col_scale = 'viridis', 
         legend_lab = 'Loss prop.',
         leg_min = 0, leg_max = 1, fig_title = nbs_titles[n])
map_",nbs_type_native_alien[n],"_gain =
plot_map(rst = rasts_",nbs_type_native_alien[n],"[['gain_prop']], col_scale = 'viridis', 
         legend_lab = 'Gain prop.',
         leg_min = 0, leg_max = 1, fig_title = nbs_titles[n])
map_",nbs_type_native_alien[n],"_gain_loss =
plot_map(rst = rasts_",nbs_type_native_alien[n],"[['gain_loss']], col_scale = 'purple_orange', 
         legend_lab = 'Gain - Loss',
         leg_min = -1, leg_max = 1, fig_title = nbs_titles[n])
    "
  )))
}


#**********************************************************************************
#### Get raster (and other data) in data.frame format ####
# (needed for bivariate maps and mean and error plots)
#**********************************************************************************

# Get biome map
shp_biome = st_read('C:/Users/Vernon/Dropbox/GIS/Mapping_schemes/Dinerstein_Ecoregions/Ecoregions2017_WGS84.shp')
names(shp_biome)
# Convert to raster
rast_biome = rasterize(shp_biome, rasts_agrofor_native, field = 'BIOME_NUM')
# Dataframe with biome numbers and associated names
biome_matches = data.frame(BIOME_NUM = c(1,2,7,9,10,12,13,14),
                           BIOME_NAME = NA)
biome_matches$BIOME_NAME = 
  shp_biome$BIOME_NAME[match(biome_matches$BIOME_NUM, shp_biome$BIOME_NUM)]


# Landcover map from Dynamic World
# Get list of lc files
rast_lc_files = list.files("C:/Users/Vernon/Dropbox/GIS/Earth_observations/Land_cover/Dynamic_World/TES_NbS/") %>% 
  str_subset(pattern = '.tif')
# Get rasters of all raster files and read into a list
rasts_lc = lapply(
  paste0("C:/Users/Vernon/Dropbox/GIS/Earth_observations/Land_cover/Dynamic_World/TES_NbS/",
         rast_lc_files), rast)
# Combine all rasters into one
rast_lc = do.call(mosaic, c(rasts_lc, fun = 'first'))
# Get the majority land cover per climate raster pixel size
rast_lc_agg = terra::resample(rast_lc, rasts_agrofor_native, method = 'med')
# Plot the combined raster to check the result
plot(rast_lc_agg)
# Dataframe with land cover numbers and associated names
lc_matches = data.frame(
  lc_num = 1:8,
  lc_name = c('Water','Trees','Grass','Flooded Veg','Crops','Shrub & scrub','Built','Bare')
)


# Function for getting plot data
get_plot_dat = function(nbs_type, native_alien, temp = "2.0"){
  
  # Get richness and change rasters
  if(nbs_type!='restor'){
    eval(parse(text = paste0("
                           rasts_nbs_type = rasts_",nbs_type,"_",native_alien
    )))
  } else {
    eval(parse(text = paste0("
                           rasts_nbs_type = rasts_",nbs_type
    )))
  }
  
  
  # Get climate (temp and prec) rasters
  rasts_clim_bsl = rast("Output/Predictors/env_stack_CLMcom_CCLM4_8_17.v1_MPI_M_MPI_ESM_LR.r1i1p1_rcp45_1.0.tif")
  rast_temp_bsl = rasts_clim_bsl[['bio1']]-273.15
  rast_prec_bsl = rasts_clim_bsl[['bio12']] * 30
  rasts_clim_fut = rast(paste0(
    "Output/Predictors/env_stack_CLMcom_CCLM4_8_17.v1_CNRM_CERFACS_CNRM_CM5.r1i1p1_rcp85_",temp,".tif"))
  rast_temp_fut = rasts_clim_fut[['bio1']]-273.15
  rast_prec_fut = rasts_clim_fut[['bio12']] * 30
  
  
  plot_dat = data.frame(
    nbs_type = nbs_type,
    native_alien = native_alien,
    x = crds(rasts_nbs_type, df = T, na.rm = F)$x,
    y = crds(rasts_nbs_type, df = T, na.rm = F)$y,
    rich_bsl = unname(values(rasts_nbs_type[['rich_bsl']])),
    rich_fut = unname(values(rasts_nbs_type[['rich_fut']])),
    rich_chg = unname(values(rasts_nbs_type[['rich_chg']])),
    jacc = unname(values(rasts_nbs_type[['jaccard']])),
    persist_prop = unname(values(rasts_nbs_type[['persist_prop']])),
    loss_prop = unname(values(rasts_nbs_type[['loss_prop']])),
    gain_prop = unname(values(rasts_nbs_type[['gain_prop']])),
    gain_loss = unname(values(rasts_nbs_type[['gain_loss']])),
    temp_bsl =  unname(values(rast_temp_bsl)),
    prec_bsl =  unname(values(rast_prec_bsl)),
    temp_fut =  unname(values(rast_temp_fut)),
    prec_fut =  unname(values(rast_prec_fut)),
    biome_num = unname(values(rast_biome)),
    lc_num = unname(values(rast_lc_agg))
  ) %>%
    drop_na() %>%
    mutate(rich_chg_prop = rich_chg / rich_bsl,
           temp_chg = temp_fut - temp_bsl,
           prec_chg = prec_fut - prec_bsl,
           turnover = 1 - jacc,
           rich_scaled = rich_bsl / max(rich_bsl, na.rm = T),
           rich_fut_scaled = rich_fut / max(rich_fut, na.rm = T),
           rich_chg_prop = rich_fut / rich_bsl)
  
  # Get biome names
  plot_dat$biome = 
    biome_matches$BIOME_NAME[match(plot_dat$biome_num, biome_matches$BIOME_NUM)]
  
  # Get landcover names
  plot_dat$lc = 
    lc_matches$lc_name[match(plot_dat$lc_num, lc_matches$lc_num)]
  
  plot_dat = plot_dat %>%
    drop_na()
  
  return(plot_dat)
}


# Get plot data for all NbS types
plot_dat_afforest_alien = get_plot_dat(nbs_type = "afforest", 
                                       native_alien = 'alien', temp = "2.0")
plot_dat_afforest_native = get_plot_dat(nbs_type = "afforest",
                                        native_alien = 'native', temp = "2.0")
plot_dat_agrofor_alien = get_plot_dat(nbs_type = "agrofor", 
                                      native_alien = 'alien', temp = "2.0")
plot_dat_agrofor_native = get_plot_dat(nbs_type = "agrofor", 
                                       native_alien = 'native', temp = "2.0")
plot_dat_restor = get_plot_dat(nbs_type = "restor", native_alien = 'native', temp = "2.0")


# Combine all NbS types plot data
plot_dat = plot_dat_afforest_alien %>% 
  bind_rows(plot_dat_afforest_native, 
            plot_dat_agrofor_alien,  plot_dat_agrofor_native,
            plot_dat_restor) %>%
  mutate(nbs_type_native_alien = paste0(nbs_type,'_',native_alien))


#**********************************************************************************
#### Create bivariate maps ####
#**********************************************************************************
#Figure titles
nbs_titles = c("Afforestation\n(alien)", 
               "Afforestation\n(native)", 
               "Agroforestry\n(alien)", 
               "Agroforestry\n(native)",
               "Restoration\n(native)")

#Create list of NbS types plot data
plot_dats = list(plot_dat_afforest_alien, plot_dat_afforest_native,
                 plot_dat_agrofor_alien, plot_dat_agrofor_native,
                 plot_dat_restor)
nbs_types = c('afforest_alien','afforest_native','agrofor_alien','agrofor_native',
              'restor')
raster_extent = ext(rast_biome)


#Get persistence vs gain-loss maps
for(p in 1:5){
  #Cut raster data by biclass breaks
  rast_bi_class_x <- bi_class(plot_dats[[p]], x = persist_prop, y = gain_loss, 
                            style = "fisher", dim = 2, keep_factors = T)
  levels(as.factor(rast_bi_class_x$bi_x))
  # rast_bi_class_bi_y = cut(plot_dats[[p]]$gain_loss, breaks = 5)
  rast_bi_class_bi_y = cut(plot_dats[[p]]$gain_loss, breaks = c(-1,0,1.1), right = F) #right = F so that zero is not included in lower interval
  levels(as.factor(rast_bi_class_bi_y))
  # rast_bi_class_y <- bi_class(plot_dats[[p]], x = persist_prop, y = gain_loss, 
  #                             style = "equal", dim = 4, keep_factors = T)
  rast_bi_class = rast_bi_class_x
  # rast_bi_class$bi_y = rast_bi_class_y$bi_y
  rast_bi_class$bi_y = rast_bi_class_bi_y
  rast_bi_class$bi_class = paste0(
    as.integer(rast_bi_class$bi_x),"-",as.integer(rast_bi_class$bi_y))
  
  # pal_modified = data.frame(
  #   cols = bi_pal(pal = "BlueOr", dim = 3, preview = F),
  #   levels = levels(as.factor(rast_bi_class$bi_class))
  # )
  # pal_modified = pal_modified %>% 
  #   bind_rows(data.frame(
  #     cols = 'grey30', levels = '0-0'
  #   ))
  
  #Get biclass map
  map_bi_class = ggplot() +
    geom_raster(data = rast_bi_class , aes(x = x, y = y, fill = bi_class)) +
    geom_sf(data = shp_afr, fill = 'transparent', color = "black", size = 0.5) +
    coord_sf(crs = st_crs(4326),
             xlim = c(raster_extent[1], raster_extent[2]), 
             ylim = c(raster_extent[3], raster_extent[4])) +
    bi_scale_fill(pal = "BlueOr", dim = 2) +
    # scale_fill_manual(values = vsup.viridis(9)) +
    labs(
      title = nbs_titles[p],
      x = "",
      y = ""
    ) +
    theme_bw() +
    theme(panel.grid.major = element_blank(),
          panel.grid.minor = element_blank(),
          plot.background = element_rect(fill = 'white'),
          plot.title = element_text(size = 8, hjust = 0, 
                                    margin = margin(0.1, 0, 0.1, 0, unit = "cm")),
          axis.ticks = element_blank(),
          axis.text.x = element_blank(),
          axis.text.y = element_blank(),
          axis.text = element_text(margin = margin(0, 0, 0, 0)),
          plot.margin = unit(c(0, 0, 0, 0), "cm"),
          legend.box.margin = margin(unit(c(0, 0, 0, 0), "cm")),
          legend.margin = margin(unit(c(0, 0, 0, 0), "cm")),
          legend.box.spacing = unit(0.1, "cm"),
          legend.text = element_text(size = 6, 
                                     margin = margin(0,0,0,0.1, unit = "cm")),
          legend.key.height = unit(0.25, 'cm'),
          legend.key.width = unit(0.1, 'cm'),
          legend.title = element_blank(),
          legend.ticks = element_blank(),
          panel.spacing = unit(0, "cm"))
  
  #Assign ggplot object a name
  eval(parse(text = paste0("
                           map_persist_gain_loss_",nbs_types[p]," = map_bi_class
                           ")))

  #Assign rast_bi_class raster a name
  eval(parse(text = paste0("
                           rast_persist_gain_loss_",nbs_types[p]," = rast_bi_class
                           ")))
}


# Create legend
legend_labs_x = bi_class_breaks(plot_dat_afforest_alien, 
                              x = persist_prop, y = gain_loss, style = "fisher", 
                           dim = 2, dig_lab = 2, split = FALSE)
# legend_labs_y = bi_class_breaks(plot_dat_afforest_alien, 
#                                 x = persist_prop, y = gain_loss, style = "equal", 
#                                 dim = 3, dig_lab = 1, split = FALSE)
legend_labs = legend_labs_x
# legend_labs$bi_y = legend_labs_y$bi_y
legend_labs$bi_y = c("-1-0","0-1")
legend_persist_gain_rich = bi_legend(pal = "BlueOr",
                                 dim = 2,
                                 xlab = "Persistence",
                                 ylab = "Gain-Loss",
                                 breaks = legend_labs,
                                 size = 5,
                                 arrows = F) +
  theme(axis.ticks = element_blank(),
        axis.text.x = element_text(angle = 90))




# #Alternative using dim = 5
# bi_class_custom_fisher <- function(data, x, y, dim = 5, style = "fisher") {
#   x_var <- enquo(x)
#   y_var <- enquo(y)
#   
#   # Create breaks using Fisher-Jenks natural breaks for the x variable
#   x_breaks <- classIntervals(data[[rlang::as_name(x_var)]], n = dim, style = style)$brks
#   
#   # Create breaks using Fisher-Jenks natural breaks for the y variable
#   y_breaks <- classIntervals(data[[rlang::as_name(y_var)]], n = dim, style = style)$brks
#   
#   # Classify both variables based on Fisher-Jenks breaks
#   data <- data %>%
#     mutate(
#       x_class = cut(!!x_var, breaks = x_breaks, include.lowest = TRUE),
#       y_class = cut(!!y_var, breaks = y_breaks, include.lowest = TRUE),
#       bi_class = paste(as.integer(x_class), as.integer(y_class), sep = "-")
#     )
#   
#   return(data)
# }
# 
# bi_palette_4x4 <- viridis(25) # 4x4 = 16 colors
# custom_pal <- c(
#   "1-1" = "#440154",  # low x, low y
#   "2-1" = "#450F62",  
#   "3-1" = "#471E70",  
#   "4-1" = "#452B79",  
#   "5-1" = "#433982",  
#   "1-2" = "#3F4587",  
#   "2-2" = "#3A518A",  
#   "3-2" = "#355C8C",  
#   "4-2" = "#30678D",  
#   "5-2" = "#2C718E",  
#   "1-3" = "#287B8E",  
#   "2-3" = "#24848D",  
#   "3-3" = "#218F8B",  
#   "4-3" = "#1E9A89",  
#   "5-3" = "#22A384",  
#   "1-4" = "#28AD7F",  
#   "2-4" = "#36B677",  
#   "3-4" = "#48BF6D",  
#   "4-4" = "#5DC861",  
#   "5-4" = "#75CF52",  
#   "1-5" = "#8ED542",  
#   "2-5" = "#AADA31",  
#   "3-5" = "#C5DF23",  
#   "4-5" = "#E1E324",  
#   "5-5" = "#FDE725"   # high x, high y
# )
# 
# 
# 
# bi_scale_fill_custom <- function(palette, dim = 5, ...) {
#   ggplot2::scale_fill_manual(values = palette, ...)
# }
# 
# #Get persistence vs gain-loss maps
# for(p in 1:5){
#   # Cut raster data by biclass breaks
#   #Cut raster data by biclass breaks
#   rast_bi_class_x <- bi_class_custom_fisher(plot_dats[[p]], x = persist_prop, y = gain_loss, 
#                               style = "fisher", dim = 5)
#   bi_class_breaks_x = levels(as.factor(rast_bi_class_x$x_class))
#   rast_bi_class_bi_y = cut(plot_dats[[p]]$gain_loss, breaks = c(-1,-0.5,-0.0001,0.0001,0.5,1))
#   bi_class_breaks_y = levels(as.factor(rast_bi_class_bi_y))
#   rast_bi_class = rast_bi_class_x
#   # rast_bi_class$bi_y = rast_bi_class_y$bi_y
#   rast_bi_class$bi_y = rast_bi_class_bi_y
#   rast_bi_class$bi_class = paste0(
#     as.integer(rast_bi_class$x_class),"-",as.integer(rast_bi_class$bi_y))
#   
#   
#   #Get biclass map
#   map_bi_class = ggplot() +
#     geom_raster(data = p_dat , aes(x = x, y = y, fill = bivariate_category)) +
#     geom_sf(data = shp_afr, fill = NA, color = "black", size = 0.5) +
#     coord_sf(crs = st_crs(4326),
#              xlim = c(raster_extent[1], raster_extent[2]), 
#              ylim = c(raster_extent[3], raster_extent[4])) +
#     bi_scale_fill_custom(palette = bi_palette_4x4) +
#     labs(
#       title = nbs_titles[p],
#       x = "",
#       y = ""
#     ) +
#     theme_bw() +
#     theme(panel.grid.major = element_blank(),
#           panel.grid.minor = element_blank(),
#           plot.background = element_rect(fill = 'white'),
#           plot.title = element_text(size = 8, hjust = 0, 
#                                     margin = margin(0.1, 0, 0.1, 0, unit = "cm")),
#           axis.ticks = element_blank(),
#           axis.text.x = element_blank(),
#           axis.text.y = element_blank(),
#           axis.text = element_text(margin = margin(0, 0, 0, 0)),
#           plot.margin = unit(c(0, 0, 0, 0), "cm"),
#           legend.box.margin = margin(unit(c(0, 0, 0, 0), "cm")),
#           legend.margin = margin(unit(c(0, 0, 0, 0), "cm")),
#           legend.box.spacing = unit(0.1, "cm"),
#           legend.text = element_text(size = 6, 
#                                      margin = margin(0,0,0,0.1, unit = "cm")),
#           legend.key.height = unit(0.25, 'cm'),
#           legend.key.width = unit(0.1, 'cm'),
#           legend.title = element_blank(),
#           legend.ticks = element_blank(),
#           panel.spacing = unit(0, "cm"))
#   
#   eval(parse(text = paste0("
#                            map_persist_gain_loss_",nbs_types[p]," = map_bi_class
#                            ")))
# }
# 
# 
# # Create legend
# bi_class_breaks_x
# bi_class_breaks_x = c("0.64-0.78","0.78-0.86","0.86-0.91","0.91-0.95","0.95-1")
# bi_class_breaks_y
# bi_class_breaks_y= c("-1--0.5","-0.5-0","0","0-0.5","0.5-1")
# legend_labs = data.frame(
#   bi_x = bi_class_breaks_x,
#   bi_y = bi_class_breaks_y)
# legend_persist_gain_rich = bi_legend(pal = custom_pal,
#                                      dim = 5,
#                                      xlab = "Persistence",
#                                      ylab = "Gain-Loss",
#                                      breaks = legend_labs,
#                                      size = 5,
#                                      arrows = F) +
#   theme(axis.ticks = element_blank(),
#         axis.text.x = element_text(angle = 90))










#Get persistence vs future species richness
for(p in 1:5){
  print(quantile(plot_dats[[p]]$persist, probs = seq(0,1,0.2)))
}
for(p in 1:5){
  print(quantile(plot_dats[[p]]$rich_fut/max(plot_dats[[p]]$rich_fut, na.rm=T), probs = seq(0,1,0.2)))
}


plot_dats[[p]]$rich_fut/max(plot_dats[[p]]$rich_fut, na.rm=T)

for(p in 1:5){
  #Cut raster data by biclass breaks
  rast_bi_class_bi_x = cut(plot_dats[[p]]$persist_prop, breaks = c(0,0.89999,0.9,1))
  levels(as.factor(rast_bi_class_bi_x))
  rast_bi_class_bi_y = cut(plot_dats[[p]]$rich_fut/max(plot_dats[[p]]$rich_fut, na.rm=T), breaks = c(0,0.499999,0.5,1))
  levels(as.factor(rast_bi_class_bi_y))
  rast_bi_class = plot_dats[[p]]
  rast_bi_class$bi_x = rast_bi_class_bi_x
  rast_bi_class$bi_y = rast_bi_class_bi_y
  rast_bi_class$bi_class = paste0(
    as.integer(rast_bi_class$bi_x),"-",as.integer(rast_bi_class$bi_y))
  
  #Get biclass map
  map_bi_class = ggplot() +
    geom_raster(data = rast_bi_class , aes(x = x, y = y, fill = bi_class)) +
    geom_sf(data = shp_afr, fill = NA, color = "black", size = 0.5) +
    coord_sf(crs = st_crs(4326),
             xlim = c(raster_extent[1], raster_extent[2]), 
             ylim = c(raster_extent[3], raster_extent[4])) +
    bi_scale_fill(pal = "BlueOr", dim = 4) +
    labs(
      title = nbs_titles[p],
      x = "",
      y = ""
    ) +
    theme_bw() +
    theme(panel.grid.major = element_blank(),
          panel.grid.minor = element_blank(),
          plot.background = element_rect(fill = 'white'),
          plot.title = element_text(size = 8, hjust = 0, 
                                    margin = margin(0.1, 0, 0.1, 0, unit = "cm")),
          axis.ticks = element_blank(),
          axis.text.x = element_blank(),
          axis.text.y = element_blank(),
          axis.text = element_text(margin = margin(0, 0, 0, 0)),
          plot.margin = unit(c(0, 0, 0, 0), "cm"),
          legend.box.margin = margin(unit(c(0, 0, 0, 0), "cm")),
          legend.margin = margin(unit(c(0, 0, 0, 0), "cm")),
          legend.box.spacing = unit(0.1, "cm"),
          legend.text = element_text(size = 6, 
                                     margin = margin(0,0,0,0.1, unit = "cm")),
          legend.key.height = unit(0.25, 'cm'),
          legend.key.width = unit(0.1, 'cm'),
          legend.title = element_blank(),
          legend.ticks = element_blank(),
          panel.spacing = unit(0, "cm"))
  
  #Assign ggplot object a name
  eval(parse(text = paste0("
                           map_persist_futrich_",nbs_types[p]," = map_bi_class
                           ")))
}


# Create legend
legend_labs = list(bi_x = c(0,0.9,1),
                   bi_y = c(0,0.5,1))
legend_persist_futrich = bi_legend(pal = "BlueOr",
                                     dim = 3,
                                     xlab = "Persistence",
                                     ylab = "Future richness",
                                     breaks = legend_labs,
                                     size = 5,
                                     arrows = F) +
  theme(axis.ticks = element_blank(),
        axis.text.x = element_text(angle = 90))


#Bivariate plots of persistence vs future richness
gg_persist_rich_fut = ggarrange(
  map_persist_futrich_afforest_alien + theme(legend.position = 'none'),
  map_persist_futrich_afforest_native + theme(legend.position = 'none'),
  map_persist_futrich_agrofor_alien + theme(legend.position = 'none'),
  map_persist_futrich_agrofor_native + theme(legend.position = 'none'),
  map_persist_futrich_restor + theme(legend.position = 'none'),
  legend_persist_futrich,
  widths = c(1,1,1,1,1,1),
  ncol = 6) +
  theme(plot.background = element_rect(fill = 'white'))
ggsave('Output/Figures/Figure_bivar_persist_futrich.png', gg_persist_rich_fut, device = 'png', 
       width = 16, height = 3, units = 'cm')











#Get persistence vs species richness change vs gain-loss
for(p in 1:5){
  print(quantile(plot_dats[[p]]$persist_prop, probs = seq(0,1,0.33)))
}
for(p in 1:5){
  print(quantile(plot_dats[[p]]$rich_chg_prop, probs = seq(0,1,0.2)))
}
for(p in 1:5){
  print(quantile(plot_dats[[p]]$gain_loss, probs = seq(0,1,0.2)))
}

for(p in 1:5){
  #Cut raster data by biclass breaks
  rast_bi_class_bi_x = cut(plot_dats[[p]]$persist_prop, breaks = c(0,0.89999,0.9,1))
  levels(as.factor(rast_bi_class_bi_x))
  rast_bi_class_bi_y = cut(plot_dats[[p]]$rich_chg_prop, breaks = c(0,0.999,1,6.1))
  levels(as.factor(rast_bi_class_bi_y))
  rast_bi_class = plot_dats[[p]]
  rast_bi_class$bi_x = rast_bi_class_bi_x
  rast_bi_class$bi_y = rast_bi_class_bi_y
  rast_bi_class$bi_class = paste0(
    as.integer(rast_bi_class$bi_x),"-",as.integer(rast_bi_class$bi_y))
  summary(as.factor(rast_bi_class$bi_class))
  
  #Get gains-losses dataset
  df_gain_loss = data.frame(x = plot_dats[[p]]$x,
                            y= plot_dats[[p]]$y,
                            gain_loss = plot_dats[[p]]$gain_loss)
  df_gain_loss = df_gain_loss %>% 
    filter(gain_loss<0)
  
  #Get biclass map
  map_bi_class = ggplot() +
    geom_raster(data = rast_bi_class , aes(x = x, y = y, fill = bi_class)) +
    geom_sf(data = shp_afr, fill = NA, color = "black", size = 0.5) +
    coord_sf(crs = st_crs(4326),
             xlim = c(raster_extent[1], raster_extent[2]), 
             ylim = c(raster_extent[3], raster_extent[4])) +
    bi_scale_fill(pal = "BlueOr", dim = 3) +
    labs(
      title = nbs_titles[p],
      x = "",
      y = ""
    ) +
    #Add points for pixels in which losses > gains
    # geom_point(data = df_gain_loss, aes(x = x, y = y), color = "yellow", shape = '.',
    #            size = 0.01, alpha = 0.1) +
    theme_bw() +
    theme(panel.grid.major = element_blank(),
          panel.grid.minor = element_blank(),
          plot.background = element_rect(fill = 'white'),
          plot.title = element_text(size = 6, hjust = 0, 
                                    margin = margin(0.1, 0, 0.1, 0, unit = "cm")),
          axis.ticks = element_blank(),
          axis.text.x = element_blank(),
          axis.text.y = element_blank(),
          axis.text = element_text(margin = margin(0, 0, 0, 0)),
          plot.margin = unit(c(0, 0, 0, 0), "cm"),
          legend.box.margin = margin(unit(c(0, 0, 0, 0), "cm")),
          legend.margin = margin(unit(c(0, 0, 0, 0), "cm")),
          legend.box.spacing = unit(0.1, "cm"),
          legend.text = element_text(size = 6, 
                                     margin = margin(0,0,0,0.1, unit = "cm")),
          legend.key.height = unit(0.25, 'cm'),
          legend.key.width = unit(0.1, 'cm'),
          legend.title = element_blank(),
          legend.ticks = element_blank(),
          panel.spacing = unit(0, "cm"))
  
  #Assign ggplot object a name
  eval(parse(text = paste0("
                           map_persist_rich_fut_",nbs_types[p]," = map_bi_class
                           ")))
  
  #Assign rast_bi_class raster a name
}


# Create legend
legend_labs = list(bi_x = c("0-0.9","","0.9-1"),
                   bi_y = c("0-1","1","1-6"))
legend_persist_rich_fut = bi_legend(pal = "BlueOr",
                                     dim = 3,
                                     xlab = "Persistence",
                                     ylab = "Richness change (Fut/Present)",
                                     breaks = legend_labs,
                                     size = 5,
                                     arrows = F) +
  theme(axis.ticks = element_blank(),
        axis.text.x = element_text(angle = 90))


#Bivariate plots of persistence vs future richness
gg_persist_rich_fut = ggarrange(
  map_persist_rich_fut_afforest_alien + theme(legend.position = 'none'),
  map_persist_rich_fut_afforest_native + theme(legend.position = 'none'),
  map_persist_rich_fut_agrofor_alien + theme(legend.position = 'none'),
  map_persist_rich_fut_agrofor_native + theme(legend.position = 'none'),
  map_persist_rich_fut_restor + theme(legend.position = 'none'),
  legend_persist_rich_fut,
  widths = c(1,1,1,1,1,1),
  ncol = 6) +
  theme(plot.background = element_rect(fill = 'white'))
ggsave('Output/Figures/Figure_bivar_persist_richfut_gainloss2.png', gg_persist_rich_fut, device = 'png', 
       width = 16, height = 3, units = 'cm')


#### Identify 6 scenario types based on persistence vs richness change (opportunity 
#### space) and create separate rasters for these.
# Scenarios:
# Low persistence, richness change decrease
# Low persistence, no richness change
# Low persistence, richness change increase
# High persistence, richness change decrease
# High persistence, no richness change
# High persistence, richness change increase

# Create empty raster
rast_scenarios = rasts_afforest_alien$persist_prop
rast_scenarios[] = NA

# Set persistence and richness change thresholds
persistThresh = 0.9
richChgThresh = 1

# Create rasters for each of the six scenarios
rast_scen_pL_rL = rast_scenarios
rast_scen_pL_rL[rasts_afforest_alien$persist_prop<persistThresh & 
                  rasts_afforest_alien$rich_chg_prop<richChgThresh] <- 1
names(rast_scen_pL_rL) = 'pL_rL'
rast_scen_pL_rUchg = rast_scenarios
rast_scen_pL_rUchg[rasts_afforest_alien$persist_prop<persistThresh & 
                  rasts_afforest_alien$rich_chg_prop==richChgThresh] <- 1
names(rast_scen_pL_rUchg) = 'pL_rUchg'
rast_scen_pL_rH = rast_scenarios
rast_scen_pL_rH[rasts_afforest_alien$persist_prop<persistThresh & 
                  rasts_afforest_alien$rich_chg_prop>richChgThresh] <- 1
names(rast_scen_pL_rH) = 'pL_rH'

rast_scen_pH_rL = rast_scenarios
rast_scen_pH_rL[rasts_afforest_alien$persist_prop>=persistThresh & 
                  rasts_afforest_alien$rich_chg_prop<richChgThresh] <- 1
names(rast_scen_pH_rL) = 'pH_rL'
rast_scen_pH_rUchg = rast_scenarios
rast_scen_pH_rUchg[rasts_afforest_alien$persist_prop>=persistThresh & 
                     rasts_afforest_alien$rich_chg_prop==richChgThresh] <- 1
names(rast_scen_pH_rUchg) = 'pH_rUchg'
rast_scen_pH_rH = rast_scenarios
rast_scen_pH_rH[rasts_afforest_alien$persist_prop>=persistThresh & 
                  rasts_afforest_alien$rich_chg_prop>richChgThresh] <- 1
names(rast_scen_pH_rH) = 'pH_rH'

# Get gains and losses rasters
rast_scen_pL_rL_gain = rasts_afforest_alien$gain_prop
rast_scen_pL_rL_gain = mask(rast_scen_pL_rL_gain, rast_scen_pL_rL)
names(rast_scen_pL_rL_gain) = 'pL_rL_gain'
rast_scen_pL_rUchg_gain = rasts_afforest_alien$gain_prop
rast_scen_pL_rUchg_gain = mask(rast_scen_pL_rUchg_gain, rast_scen_pL_rUchg)
names(rast_scen_pL_rUchg) = 'pL_rUchg'
rast_scen_pL_rH_gain = rasts_afforest_alien$gain_prop
rast_scen_pL_rH_gain = mask(rast_scen_pL_rH_gain, rast_scen_pL_rH)
names(rast_scen_pL_rH_gain) = 'pL_rH_gain'
rast_scen_pH_rL_gain = rasts_afforest_alien$gain_prop
rast_scen_pH_rL_gain = mask(rast_scen_pH_rL_gain, rast_scen_pH_rL)
names(rast_scen_pH_rL_gain) = 'pH_rL_gain'
rast_scen_pH_rUchg_gain = rasts_afforest_alien$gain_prop
rast_scen_pH_rUchg_gain = mask(rast_scen_pH_rUchg_gain, rast_scen_pH_rUchg)
names(rast_scen_pH_rUchg_gain) = 'pH_rUchg_gain'
rast_scen_pH_rH_gain = rasts_afforest_alien$gain_prop
rast_scen_pH_rH_gain = mask(rast_scen_pH_rH_gain, rast_scen_pH_rH)
names(rast_scen_pH_rH_gain) = 'pH_rH_gain'

# Put all scenario rasters into a stack
rast_scenarios_gain = rast(list(rast_scen_pL_rL_gain, rast_scen_pL_rUchg_gain, rast_scen_pL_rH_gain,
                           rast_scen_pH_rL_gain, rast_scen_pH_rUchg_gain, rast_scen_pH_rH_gain))


# Get gains and losses rasters
rast_scen_pL_rL_loss = rasts_afforest_alien$loss_prop
rast_scen_pL_rL_loss = mask(rast_scen_pL_rL_loss, rast_scen_pL_rL)
names(rast_scen_pL_rL_loss) = 'pL_rL_loss'
rast_scen_pL_rUchg_loss = rasts_afforest_alien$loss_prop
rast_scen_pL_rUchg_loss = mask(rast_scen_pL_rUchg_loss, rast_scen_pL_rUchg)
names(rast_scen_pL_rUchg) = 'pL_rUchg'
rast_scen_pL_rH_loss = rasts_afforest_alien$loss_prop
rast_scen_pL_rH_loss = mask(rast_scen_pL_rH_loss, rast_scen_pL_rH)
names(rast_scen_pL_rH_loss) = 'pL_rH_loss'
rast_scen_pH_rL_loss = rasts_afforest_alien$loss_prop
rast_scen_pH_rL_loss = mask(rast_scen_pH_rL_loss, rast_scen_pH_rL)
names(rast_scen_pH_rL_loss) = 'pH_rL_loss'
rast_scen_pH_rUchg_loss = rasts_afforest_alien$loss_prop
rast_scen_pH_rUchg_loss = mask(rast_scen_pH_rUchg_loss, rast_scen_pH_rUchg)
names(rast_scen_pH_rUchg_loss) = 'pH_rUchg_loss'
rast_scen_pH_rH_loss = rasts_afforest_alien$loss_prop
rast_scen_pH_rH_loss = mask(rast_scen_pH_rH_loss, rast_scen_pH_rH)
names(rast_scen_pH_rH_loss) = 'pH_rH_loss'

# Put all scenario rasters into a stack
rast_scenarios_loss = rast(list(rast_scen_pL_rL_loss, rast_scen_pL_rUchg_loss, rast_scen_pL_rH_loss,
                                rast_scen_pH_rL_loss, rast_scen_pH_rUchg_loss, rast_scen_pH_rH_loss))



      legend_lab = 'Richness'
      fig_title = ''
      leg_min = 0
     
      rst = rast_scen_pL_rUchg_gain
      # Get the extent (bounding box) of the raster
      raster_extent = ext(rst)
      
      leg_max = max(minmax(rast_scenarios_gain))
      
      #Convert raster data to data frame
      plot_dat = rst %>% as.data.frame(xy = TRUE)
      names(plot_dat)[3] = 'var'
      
      # Create map figure
      ggplot() +
        geom_raster(data = plot_dat,
                    aes(x = x, y = y, fill = var)) +
        geom_sf(data = shp_afr, fill = NA, color = "black", size = 0.5) +
        coord_sf(crs = st_crs(4326),
                 xlim = c(raster_extent[1], raster_extent[2]), 
                 ylim = c(raster_extent[3], raster_extent[4])) +
        labs(
          title = fig_title,
          x = "",
          y = ""
        )  +
        theme_bw() +
        theme(panel.grid.major = element_blank(),
              panel.grid.minor = element_blank(),
              plot.background = element_rect(fill = 'white'),
              plot.title = element_text(size = 8, hjust = 0, 
                                        margin = margin(0.1, 0, 0.1, 0, unit = "cm")),
              axis.ticks = element_blank(),
              axis.text.x = element_blank(),
              axis.text.y = element_blank(),
              axis.text = element_text(margin = margin(0, 0, 0, 0)),
              plot.margin = unit(c(0, 0, 0, 0), "cm"),
              legend.box.margin = margin(unit(c(0, 0, 0, 0), "cm")),
              legend.margin = margin(unit(c(0, 0, 0, 0), "cm")),
              legend.box.spacing = unit(0.1, "cm"),
              legend.text = element_text(size = 6, 
                                         margin = margin(0,0,0,0.1, unit = "cm")),
              legend.key.height = unit(0.25, 'cm'),
              legend.key.width = unit(0.1, 'cm'),
              legend.title = element_blank(),
              legend.ticks = element_blank(),
              panel.spacing = unit(0, "cm")) + 
          scale_fill_gradientn(colours = 
                                 c('#f5f5f5','#c7eae5','#5ab4ac','#01665e'),
                               na.value = "white",
                               name = legend_lab, 
                               limits = c(leg_min,leg_max),
                               transform = 'log1p') 
      
      
      
      
      
      rst = rast_scen_pL_rUchg_loss
      # Get the extent (bounding box) of the raster
      raster_extent = ext(rst)
      
      leg_max = max(minmax(rast_scenarios_loss))
      
      #Convert raster data to data frame
      plot_dat = rst %>% as.data.frame(xy = TRUE)
      names(plot_dat)[3] = 'var'
      
      # Create map figure
      ggplot() +
        geom_raster(data = plot_dat,
                    aes(x = x, y = y, fill = var)) +
        geom_sf(data = shp_afr, fill = NA, color = "black", size = 0.5) +
        coord_sf(crs = st_crs(4326),
                 xlim = c(raster_extent[1], raster_extent[2]), 
                 ylim = c(raster_extent[3], raster_extent[4])) +
        labs(
          title = fig_title,
          x = "",
          y = ""
        )  +
        theme_bw() +
        theme(panel.grid.major = element_blank(),
              panel.grid.minor = element_blank(),
              plot.background = element_rect(fill = 'white'),
              plot.title = element_text(size = 8, hjust = 0, 
                                        margin = margin(0.1, 0, 0.1, 0, unit = "cm")),
              axis.ticks = element_blank(),
              axis.text.x = element_blank(),
              axis.text.y = element_blank(),
              axis.text = element_text(margin = margin(0, 0, 0, 0)),
              plot.margin = unit(c(0, 0, 0, 0), "cm"),
              legend.box.margin = margin(unit(c(0, 0, 0, 0), "cm")),
              legend.margin = margin(unit(c(0, 0, 0, 0), "cm")),
              legend.box.spacing = unit(0.1, "cm"),
              legend.text = element_text(size = 6, 
                                         margin = margin(0,0,0,0.1, unit = "cm")),
              legend.key.height = unit(0.25, 'cm'),
              legend.key.width = unit(0.1, 'cm'),
              legend.title = element_blank(),
              legend.ticks = element_blank(),
              panel.spacing = unit(0, "cm")) + 
        scale_fill_gradientn(colours = 
                               c('#f5f5f5','#f6e8c3','#d8b365','#8c510a'),
                             na.value = "white",
                             name = legend_lab, 
                             limits = c(leg_min,leg_max),
                             transform = 'log1p')


#**********************************************************************************
#### Plotting ####
#**********************************************************************************
# For each NbS type, create plots of:
# Species richness contemporary 
# Species richness 2 degrees; 
# Change in species richness 
# Species persistence 
# Species turnover 
# Loss/Gain ratio or gain minus losses (0=no difference between losses and gains / >0 more gains then losses / <0 more losses then gains - or something like this)
# Persistence against loss-gain ratio
# Loss
# Gain

#Plot of contemporary richness for all NbS types
gg_rich_bsl = ggarrange(
  map_afforest_alien_rich,
  map_afforest_native_rich,
  map_agrofor_alien_rich,
  map_agrofor_native_rich,
  map_restor_rich,
  align = "hv",
  ncol = 5) +
  theme(plot.background = element_rect(fill = 'white'),
        plot.title = element_text(size = 1))
ggsave('Output/Figures/Figure_richness_1deg.png', gg_rich_bsl, device = 'png', 
       width = 16, height = 3, units = 'cm')


#Plot of future richness for all NbS types
gg_rich_fut = ggarrange(
  map_afforest_alien_rich_fut,
  map_afforest_native_rich_fut,
  map_agrofor_alien_rich_fut,
  map_agrofor_native_rich_fut,
  map_restor_rich_fut,
  align = "hv",
  ncol = 5) +
  theme(plot.background = element_rect(fill = 'white'),
        plot.title = element_text(size = 1))
ggsave('Output/Figures/Figure_richness_2deg.png', gg_rich_fut, device = 'png', 
       width = 16, height = 3, units = 'cm')


#Plot of change in species richness for all NbS types
gg_rich_chg = ggarrange(
  map_afforest_alien_rich_chg,
  map_afforest_native_rich_chg,
  map_agrofor_alien_rich_chg,
  map_agrofor_native_rich_chg,
  map_restor_rich_chg,
  align = "hv",
  ncol = 5) +
  theme(plot.background = element_rect(fill = 'white'),
        plot.title = element_text(size = 1))
ggsave('Output/Figures/Figure_richness_chg.png', gg_rich_chg, device = 'png', 
       width = 16, height = 3, units = 'cm')


#Plot of species persistence for all NbS types
gg_persist = ggarrange(
  map_afforest_alien_persist,
  map_afforest_native_persist,
  map_agrofor_alien_persist,
  map_agrofor_native_persist,
  map_restor_persist,
  align = "hv",
  ncol = 5) +
  theme(plot.background = element_rect(fill = 'white'),
        plot.title = element_text(size = 1))
ggsave('Output/Figures/Figure_persist.png', gg_persist, device = 'png', 
       width = 16, height = 3, units = 'cm')


#Plot of turnover for all NbS types
#Extract the legend from the plot
legend_turnover = get_legend(map_afforest_alien_turnover +
                                theme(
                                  legend.title = element_text(size = 6),
                                  legend.text = element_text(size = 6, margin = 
                                                               margin(l = 0.1, unit = "cm")),
                                  legend.key.height = unit(0.25, 'cm'),
                                  legend.key.width = unit(0.1, 'cm'))) 
gg_turnover = ggarrange(
  map_afforest_alien_turnover + theme(legend.position = 'none'),
  map_afforest_native_turnover + theme(legend.position = 'none'),
  map_agrofor_alien_turnover + theme(legend.position = 'none'),
  map_agrofor_native_turnover + theme(legend.position = 'none'),
  map_restor_turnover + theme(legend.position = 'none'),
  legend_turnover,
  widths = c(1,1,1,1,1,0.5),
  ncol = 6) +
  theme(plot.background = element_rect(fill = 'white'),
        plot.title = element_text(size = 1))
ggsave('Output/Figures/Figure_turnover.png', gg_turnover, device = 'png', 
       width = 16, height = 3, units = 'cm')


#Plot of gain - loss for all NbS types
#Extract the legend from the plot
legend_gain_loss = get_legend(map_afforest_alien_gain_loss +
                                theme(
                                  legend.title = element_text(size = 6),
                                  legend.text = element_text(size = 6, margin = 
                                                               margin(l = 0.1, unit = "cm")),
                                  legend.key.height = unit(0.25, 'cm'),
                                  legend.key.width = unit(0.1, 'cm'))) 
gg_gain_loss = ggarrange(
  map_afforest_alien_gain_loss + theme(legend.position = 'none'),
  map_afforest_native_gain_loss + theme(legend.position = 'none'),
  map_agrofor_alien_gain_loss + theme(legend.position = 'none'),
  map_agrofor_native_gain_loss + theme(legend.position = 'none'),
  map_restor_gain_loss + theme(legend.position = 'none'),
  legend_gain_loss,
  align = "hv",
  widths = c(1,1,1,1,1,0.5),
  ncol = 6) +
  theme(plot.background = element_rect(fill = 'white'))
ggsave('Output/Figures/Figure_gain_loss.png', gg_gain_loss, device = 'png', 
       width = 16, height = 3, units = 'cm')


#Bivariate plots of persistence vs gain-loss
gg_persist_gain_loss = ggarrange(
  map_persist_gain_loss_afforest_alien + theme(legend.position = 'none'),
  map_persist_gain_loss_afforest_native + theme(legend.position = 'none'),
  map_persist_gain_loss_agrofor_alien + theme(legend.position = 'none'),
  map_persist_gain_loss_agrofor_native + theme(legend.position = 'none'),
  map_persist_gain_loss_restor + theme(legend.position = 'none'),
  legend_persist_gain_rich,
  widths = c(1,1,1,1,1,1),
  ncol = 6) +
  theme(plot.background = element_rect(fill = 'white'))
ggsave('Output/Figures/Figure_bivar_persist_gainloss.png', gg_persist_gain_loss, device = 'png', 
       width = 16, height = 3, units = 'cm')




#Bivariate plots of proportional richness change vs turnover
gg_rich_chg_turnover = ggarrange(
  map_rich_chg_turnover_afforest_alien + theme(legend.position = 'none'),
  map_rich_chg_turnover_afforest_native + theme(legend.position = 'none'),
  map_rich_chg_turnover_agrofor_alien + theme(legend.position = 'none'),
  map_rich_chg_turnover_agrofor_native + theme(legend.position = 'none'),
  map_rich_chg_turnover_restor + theme(legend.position = 'none'),
  legend_rich_chg_turnover,
  widths = c(1,1,1,1,1,1),
  ncol = 6) +
  theme(plot.background = element_rect(fill = 'white'))
ggsave('Output/Figures/Figure_bivar_rich_chg_turnover.png', gg_rich_chg_turnover, 
       device = 'png', width = 16, height = 3, units = 'cm')


#Plot of loss for all NbS types
#Extract the legend from the plot
legend_loss = get_legend(map_afforest_alien_loss +
                               theme(
                                 legend.title = element_text(size = 6),
                                 legend.text = element_text(size = 6, margin = 
                                                              margin(l = 0.1, unit = "cm")),
                                 legend.key.height = unit(0.25, 'cm'),
                                 legend.key.width = unit(0.1, 'cm'))) 
gg_loss = ggarrange(
  map_afforest_alien_loss + theme(legend.position = 'none'),
  map_afforest_native_loss + theme(legend.position = 'none'),
  map_agrofor_alien_loss + theme(legend.position = 'none'),
  map_agrofor_native_loss + theme(legend.position = 'none'),
  map_restor_loss + theme(legend.position = 'none'),
  legend_loss,
  widths = c(1,1,1,1,1,0.5),
  ncol = 6) +
  theme(plot.background = element_rect(fill = 'white'),
        plot.title = element_text(size = 1))
ggsave('Output/Figures/Figure_loss.png', gg_loss, device = 'png', 
       width = 16, height = 3, units = 'cm')



#Plot of gain for all NbS types
#Extract the legend from the plot
legend_gain = get_legend(map_afforest_alien_gain +
                           theme(
                             legend.title = element_text(size = 6),
                             legend.text = element_text(size = 6, margin = 
                                                          margin(l = 0.1, unit = "cm")),
                             legend.key.height = unit(0.25, 'cm'),
                             legend.key.width = unit(0.1, 'cm'))) 
gg_gain = ggarrange(
  map_afforest_alien_gain + theme(legend.position = 'none'),
  map_afforest_native_gain + theme(legend.position = 'none'),
  map_agrofor_alien_gain + theme(legend.position = 'none'),
  map_agrofor_native_gain + theme(legend.position = 'none'),
  map_restor_gain + theme(legend.position = 'none'),
  legend_gain,
  widths = c(1,1,1,1,1,0.5),
  ncol = 6) +
  theme(plot.background = element_rect(fill = 'white'),
        plot.title = element_text(size = 1))
ggsave('Output/Figures/Figure_gain.png', gg_gain, device = 'png', 
       width = 16, height = 3, units = 'cm')




#*************************************************************************************
#### Temperature vs Precipitation vs richness scatterplot ####
#*************************************************************************************

facet_labels <- c("afforest_alien" = "Afforestation (alien)", 
                  "afforest_native" = "Afforestation (native)", 
                  "agrofor_alien" = "Agroforestry (alien)", 
                  "agrofor_native" = "Agroforestry (native)",
                  "restor_native" = "Restoration (native)")

fig_temp_prec_rich = ggplot(plot_dat, aes(temp_bsl, prec_bsl)) +
  geom_point(aes(colour = rich_scaled, size = rich_scaled), alpha = 0.1) +
  scale_size_continuous(range = c(0.1, 2), guide = 'none') +
  scale_colour_gradientn(colours = 
                           c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'),
                         na.value = "white",
                         name = 'Richness \nscaled') +
  # scale_colour_viridis_c(name = 'Richness \nscaled') +
  labs(x = 'Mean Annual Temperature °C', y = 'Annual Precipitation (mm)') +
  facet_wrap(~nbs_type_native_alien, ncol = 2, 
             labeller = labeller(nbs_type_native_alien = facet_labels)) +
  theme_bw() +
  theme(text = element_text(colour = "black"),
        panel.grid.minor = element_blank(),
        plot.background = element_rect(fill = 'white'),
        strip.text = element_text(size = 10, angle = 0, vjust = 1),
        axis.title = element_text(size = 10, angle = 0, vjust = 1),
        axis.text.x = element_text(size = 8, angle = 0, vjust = 1),
        axis.text.y = element_text(size = 8, angle = 0, hjust = 1),
        plot.margin = unit(c(0, 0, 0, 0), "lines"))

ggsave('Output/Figures/Figure_temp_prec_richness.png', fig_temp_prec_rich,
       device = 'png', width = 15, height = 16, units = 'cm')


#*************************************************************************************
#### Mean and error plots ####
#*************************************************************************************


mean_and_error_fun = function(measure, ylab){
  eval(parse(text = 
               paste0("
                      df.summary <- plot_dat %>%
    group_by(nbs_type_native_alien) %>%
    summarise(
      # sd = 1.96 * sd(",measure,", na.rm = TRUE) / sqrt(n()),
      sd = sd(",measure,", na.rm = TRUE),
      measure = mean(",measure,"),
      min_measure = min(",measure,"),
      count = n()
    ) %>%
    mutate(
      ymin = measure - sd, 
      ymin = ifelse(ymin<0 & min_measure>=0, 0, ymin),
      ymax = measure + sd)
  
  ggplot(plot_dat, aes(nbs_type_native_alien, ",measure,")) +
    geom_jitter(colour = 'gray', alpha = 0.1, size = 0.5, shape = '.') +  #position = position_jitter(0.2),
    geom_pointrange(aes(x = nbs_type_native_alien, y = measure,
      ymin = ymin, ymax = ymax),  fatten = 0.5,
                    data = df.summary, inherit.aes = F) +
    # ylim(c(-1,1)) +
    # scale_size_continuous(range = c(0.5,1.5)) +
    # geom_text(dat = df.summary, vjust = -1,
    #           aes(x = nbs_type_native_alien, y = rich_chg_prop, label = count)) +
    labs(y = '",ylab,"') +
    scale_x_discrete(labels = c('Afforestation (alien)','Afforestation (native)', 
    'Agroforestry (alien)','Agroforestry (native)','Restoration (native)')) +
    theme_bw() +
    theme(panel.grid.major = element_line(linewidth = 0.2),
          panel.grid.minor = element_blank(),
          plot.background = element_rect(fill = 'white'),
          plot.margin = unit(c(0.1, 0.1, 0.1, 0.1), 'cm'),
          panel.spacing = unit(0, 'cm'),
          axis.title.x = element_blank(),
          axis.title.y = element_text(size = 6),
          axis.ticks = element_blank(),
          axis.text.x = element_text(size = 4, angle = 90, vjust = 0.5, hjust = 1),
          axis.text.y = element_text(size = 4, angle = 0, hjust = 1))
                      ")))
  
}


# For each NbS type, create plots of:
# Species richness contemporary 
# Species richness 2 degrees; 
# Change in species richness 
# Species persistence 
# Species turnover 
# Loss/Gain ratio or gain minus losses (0=no difference between losses and gains / >0 more gains then losses / <0 more losses then gains - or something like this)
# Persistence against loss-gain ratio
# Loss
# Gain

bars_scatter_rich_bsl = 
  mean_and_error_fun('rich_bsl', ylab = 'Species \nrichness 1°C') + 
  theme(axis.text.x = element_blank())

bars_scatter_rich_fut = 
  mean_and_error_fun('rich_fut', ylab = 'Species \nrichness 2°C') + 
  theme(axis.text.x = element_blank())

bars_scatter_rich_chg = 
  mean_and_error_fun('rich_chg_prop', ylab = 'Relative species \nrichness change') + 
  theme(axis.text.x = element_blank()) +
  ylim(c(-1,1))

bars_scatter_turnover = 
  mean_and_error_fun('turnover', ylab = 'Turnover\n') + 
  theme(axis.text.x = element_blank())

bars_scatter_persist = 
  mean_and_error_fun('persist_prop', ylab = 'Persistence \n(proportion)') + 
  theme(axis.text.x = element_blank())

bars_scatter_gain_loss = 
  mean_and_error_fun('gain_loss', ylab = 'Gain - Loss \n(proportion)') + 
  theme(axis.text.x = element_blank())

bars_scatter_gain = 
  mean_and_error_fun('gain_prop', ylab = 'Gain proportion\n') + 
  theme(axis.text.x = element_blank())

bars_scatter_loss = 
  mean_and_error_fun('loss_prop', ylab = 'Loss proportion\n')


bars_scatter = plot_grid(
  bars_scatter_rich_bsl,
  bars_scatter_rich_fut,
  bars_scatter_rich_chg,
  bars_scatter_turnover,
  bars_scatter_persist,
  bars_scatter_gain_loss,
  bars_scatter_gain,
  bars_scatter_loss,
  rel_heights = c(rep(0.6,7),1),
  ncol = 1) + 
  theme(plot.background = element_rect(fill = 'white'))
ggsave('Output/Figures/Figure_bars_scatter.png', bars_scatter, 
       device = 'png', width = 6,
       height = 18, units = 'cm')
