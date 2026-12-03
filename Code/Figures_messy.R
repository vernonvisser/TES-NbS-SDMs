#**********************************************************************
#### Create plot of ####
#**********************************************************************

#pacman allows easy load/install of packages 
if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, terra, biscale, cowplot, ggpubr, sf)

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


#**********************************************************************
#### Multiplot figure ####
# For each NbS type, create plots of 
# 1. richness, 
# 2. bivariate richness change vs turnover,
# 3. persistence,
# 4. loss,
# 5. gain

#Get countries map
#Get map of Africa and Madagascar
data(countriesLow)
shp_afr = countriesLow[countriesLow$continent=='Africa' & 
                         !is.na(countriesLow$continent),]
shp_afr = st_as_sf(shp_afr)



nbs_type = 'agrofor'
native_alien = 'native'
temp = "2.0"


get_rasters = function(nbs_type, native_alien, temp = "2.0"){
  #Get baseline richness map
  rast_rich_bsl = rast(paste0("Output/Rasters_for_figures/richness_",nbs_type,"_",
                              native_alien,"_1deg.tif"))
  names(rast_rich_bsl) = 'rich_bsl'
  
  #Get future richness map
  rast_rich_fut = rast(paste0("Output/Rasters_for_figures/richness_",nbs_type,"_",
                              native_alien,"_",temp,"deg.tif"))
  names(rast_rich_fut) = 'rich_fut'
  
  
  #Get proportional richness change
  rast_rich_prop_chg = c(rast_rich_fut - rast_rich_bsl) #/ rast_rich_bsl
  # rast_rich_prop_chg[rast_rich_prop_chg==Inf] = c(rast_rich_fut - rast_rich_bsl)[rast_rich_prop_chg==Inf]
  names(rast_rich_prop_chg) = 'rich_prop_chg'
  
  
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
  if(nbs_type=='restor'){
    rast_loss_prop = rast(paste0("Output/Rasters_for_figures/loss_",nbs_type,"_1_to_",
                                 temp,"_deg.tif")) /
      rast_rich_bsl
  } else {
    rast_loss_prop = rast(paste0("Output/Rasters_for_figures/loss_",nbs_type,"_1_to_",
                                 temp,"deg_",native_alien,".tif"))
    rast_loss_prop[rast_loss_prop>rast_rich_bsl] = 
      rast_rich_bsl[rast_loss_prop>rast_rich_bsl]
    rast_loss_prop[rast_rich_bsl==0] = NA
    rast_loss_prop = rast_loss_prop / rast_rich_bsl
  }
  names(rast_loss_prop) = 'loss_prop'
  
  #Get gain
  if(nbs_type=='restor'){
    rast_gain_prop = rast(paste0("Output/Rasters_for_figures/gain_",nbs_type,"_1_to_",
                                 temp,"_deg.tif")) /
      rast_rich_bsl
  } else {
    rast_gain_prop = rast(paste0("Output/Rasters_for_figures/gain_",nbs_type,"_1_to_",
                                 temp,"deg_",native_alien,".tif"))
    rast_gain_prop[rast_gain_prop>rast_rich_bsl] = 
      rast_rich_bsl[rast_gain_prop>rast_rich_bsl]
    rast_gain_prop[rast_rich_bsl==0] = NA
    rast_gain_prop = rast_gain_prop / rast_rich_bsl
  }
  names(rast_gain_prop) = 'gain_prop'
  
  
  #Combine all rasters into a stack
  rast_all = rast(list(rast_rich_bsl, rast_rich_fut, rast_rich_prop_chg, rast_jacc, 
                       rast_persist_prop, rast_loss_prop, rast_gain_prop))
  return(rast_all)
}



rasts_agrofor_native = get_rasters(nbs_type = 'agrofor', native_alien = 'native', 
                                   temp = "2.0")
rasts_agrofor_alien = get_rasters(nbs_type = 'agrofor', native_alien = 'alien', 
                                  temp = "2.0")
rasts_afforest_native = get_rasters(nbs_type = 'afforest', native_alien = 'native', 
                                    temp = "2.0")
rasts_afforest_alien = get_rasters(nbs_type = 'afforest', native_alien = 'alien', 
                                   temp = "2.0")
rasts_restor = get_rasters(nbs_type = 'restor', native_alien = 'native', 
                           temp = "2.0")



plot_map = function(rst, col_scale = 'heat', legend_lab, leg_min, leg_max,
                    viridis_direction = 1){
  # Get the extent (bounding box) of the raster
  raster_extent <- ext(rst)
  
  #Convert raster data to data frame
  plot_dat = rst %>% as.data.frame(xy = TRUE)
  names(plot_dat)[3] = 'var'
  
  #Create map figure
  gg_map = ggplot() +
    geom_raster(data = plot_dat,
                aes(x = x, y = y, fill = var)) +
    geom_sf(data = shp_afr, fill = NA, color = "black", size = 0.5) +
    # coord_quickmap() +
    coord_sf(crs = st_crs(4326),
             xlim = c(raster_extent[1], raster_extent[2]), 
             ylim = c(raster_extent[3], raster_extent[4])) +
    labs(
      # title = "Harvard Forest",
      x = "",
      y = ""
    )  +
    theme_bw() +
    theme(text = element_text(colour = "black"),
          # panel.grid.major = element_blank(),
          panel.grid.minor = element_blank(),
          plot.background = element_rect(fill = 'white'),
          strip.text = element_blank(),#element_blank(margin = margin(0, 0, 0, 0)),
          axis.title = element_blank(),#element_blank(margin = margin(0, 0, 0, 0)),
          axis.ticks = element_blank(),
          axis.text.x.top = element_blank(),
          axis.text.x = element_blank(),#element_text(size = 6, angle = 0, vjust = 1),
          axis.text.y = element_blank(),#element_text(size = 6, angle = 0, hjust = 1),
          plot.margin = unit(c(0, 0, 0, 0), "lines"),  # Set all margins to 0
          axis.text = element_text(margin = margin(0, 0, 0, 0)))
  if(col_scale == 'heat'){
    gg_map_col = gg_map + 
      scale_fill_gradientn(colours = 
                             c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'),
                           na.value = "white",
                           name = legend_lab) 
  } else if(col_scale == 'heat_rev'){
    gg_map_col = gg_map + 
      scale_fill_gradientn(colours = 
                             rev(c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c')),
                           na.value = "white",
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
  #  +
   #, breaks=c(0.25,0.5,0.75)
  
  return(gg_map_col)
}


names(rasts_restor)
min(rasts_restor[['persist_prop']], na.rm = TRUE)
min(rasts_agrofor_alien[['persist_prop']], na.rm = TRUE)

# legend_position = 'right',
# legend.key.width = unit(0.5, "lines"),
# legend.key.height = unit(1, "lines")
# guides(fill = guide_colourbar(title.hjust = 0, title.position='top')) +



for(nbs_type_native_alien in c('agrofor_native','agrofor_alien',
                               'afforest_native','afforest_alien',
                               'restor')){
  eval(parse(text = paste0(
    "
    map_",nbs_type_native_alien,"_rich = 
plot_map(rst = rasts_",nbs_type_native_alien,"[['rich_bsl']], col_scale = 'heat', 
         legend_lab = 'Richness')
map_",nbs_type_native_alien,"_rich_chg =
plot_map(rst = rasts_",nbs_type_native_alien,"[['rich_prop_chg']], col_scale = 'purple_orange', 
         legend_lab = 'Richness \nchange',
         leg_min = -(max(abs(minmax(rasts_",nbs_type_native_alien,"[['rich_prop_chg']])))), 
         leg_max = max(abs(minmax(rasts_",nbs_type_native_alien,"[['rich_prop_chg']]))))
map_",nbs_type_native_alien,"_turnover =
plot_map(rst = 1-rasts_",nbs_type_native_alien,"[['jaccard']], col_scale = 'viridis', 
         legend_lab = 'Turnover',
         leg_min = 0, leg_max = 1)
map_",nbs_type_native_alien,"_persist =
plot_map(rst = rasts_",nbs_type_native_alien,"[['persist_prop']]*100, col_scale = 'viridis', 
         legend_lab = 'Persistence %',
         leg_min = 0, leg_max = 100, viridis_direction = -1)
map_",nbs_type_native_alien,"_loss =
plot_map(rst = rasts_",nbs_type_native_alien,"[['loss_prop']]*100, col_scale = 'viridis', 
         legend_lab = 'Loss %',
         leg_min = 0, leg_max = 100)
map_",nbs_type_native_alien,"_gain =
plot_map(rst = rasts_",nbs_type_native_alien,"[['gain_prop']]*100, col_scale = 'viridis', 
         legend_lab = 'Gain %',
         leg_min = 0, leg_max = 100)
    "
  )))
}






#Combine maps into one plot
map_figure = 
ggarrange(map_agrofor_native_rich + theme(legend.position = "none",
                                          axis.text.y = element_text(size = 4)),
          map_agrofor_alien_rich + theme(legend.position = "none"),
          map_afforest_native_rich + theme(legend.position = "none"),
          map_afforest_alien_rich + theme(legend.position = "none"),
          map_restor_rich + theme(legend.position = "none"),
          
          map_agrofor_native_rich_chg + theme(legend.position = "none",
                                              axis.text.y = element_text(size = 4)),
          map_agrofor_alien_rich_chg + theme(legend.position = "none"),
          map_afforest_native_rich_chg + theme(legend.position = "none"),
          map_afforest_alien_rich_chg + theme(legend.position = "none"),
          map_restor_rich_chg + theme(legend.position = "none"),
          
          map_agrofor_native_turnover + theme(legend.position = "none",
                                              axis.text.y = element_text(size = 4)),
          map_agrofor_alien_turnover + theme(legend.position = "none"),
          map_afforest_native_turnover + theme(legend.position = "none"),
          map_afforest_alien_turnover + theme(legend.position = "none"),
          map_restor_turnover + theme(legend.position = "none"),
          
          map_agrofor_native_persist + theme(legend.position = "none",
                                             axis.text.y = element_text(size = 4)),
          map_agrofor_alien_persist + theme(legend.position = "none"),
          map_afforest_native_persist + theme(legend.position = "none"),
          map_afforest_alien_persist + theme(legend.position = "none"),
          map_restor_persist + theme(legend.position = "none"),
          
          map_agrofor_native_loss + theme(legend.position = "none",
                                          axis.text.y = element_text(size = 4)),
          map_agrofor_alien_loss + theme(legend.position = "none"),
          map_afforest_native_loss + theme(legend.position = "none"),
          map_afforest_alien_loss + theme(legend.position = "none"),
          map_restor_loss + theme(legend.position = "none"),
          
          map_agrofor_native_gain + theme(legend.position = "none",
                                          axis.text.x = element_text(size = 4),
                                          axis.text.y = element_text(size = 4)),
          map_agrofor_alien_gain + theme(legend.position = "none"),
          map_afforest_native_gain + theme(legend.position = "none"),
          map_afforest_alien_gain + theme(legend.position = "none"),
          map_restor_gain + theme(legend.position = "none"),
          # labels = letters[1:6],
          align = "hv",
          # plot.margin = unit(c(0, 0, 0, 0), "cm"),
          ncol = 5, nrow = 6)

# + theme(legend.position = "none")
ggsave('Output/Figures/Figure_maps.png', map_figure, device = 'png', width = 15,
       height = 16, units = 'cm')




library("cowplot")
theme_stuff = theme(plot.title =  element_text(size = 12,
                                               margin = margin(t=3, b=1, unit = "pt"),
                                               hjust = 1),
                    axis.text.x = element_text(size = 6),
                    axis.text.y = element_text(size = 6),
                    plot.margin = unit(c(0, 0, 0, 0), "cm"),
                    legend.box.margin = margin(unit(c(0, 2, 0, 0), "cm")),
                    legend.margin = margin(unit(c(0, 0, 0, 0), "cm")),
                    legend.box.spacing = unit(0.1, "cm"),
                    legend.text = element_text(size = 8, 
                                               margin = margin(l = 0.1, unit = "cm")),
                    legend.key.height = unit(0.5, 'cm'),
                    legend.key.width = unit(0.2, 'cm'),
                    legend.title = element_blank(),
                    panel.grid.major = element_line(linewidth  = 0.2))


blank_plot <- ggplot() +
  theme_void() +  # Use a void theme for a blank plot
  theme(plot.margin = margin(0, 0, 0, 0))  # Remove plot margins

(maps_richness = plot_grid(
  map_afforest_alien_rich + 
    labs(title = 'Afforestation (alien)') +
    theme_stuff,
  map_afforest_native_rich + 
    labs(title = 'Afforestation (native)')  +
    theme_stuff,
  map_agrofor_alien_rich + 
    labs(title = 'Agroforestry (alien)') +
    theme_stuff,
  map_agrofor_native_rich  + 
    labs(title = 'Agroforestry (native)') +
    theme_stuff,
  blank_plot,
  map_restor_rich + 
    labs(title = 'Restoration (native)') +
    theme_stuff,
  nrow = 3, align ='v', label_y = 1,
  labels = c(paste0('(',letters[1:4],')'),'','(e)'), label_size = 10) +
    theme(plot.background = element_rect(fill = 'white')))
ggsave('Output/Figures/Figure_richness.png', maps_richness, device = 'png', width = 15,
       height = 16, units = 'cm')






#*************************************************************************************
#### Scatterplots and barplots ####
#*************************************************************************************

#Get biome map
shp_biome = st_read('C:/Users/Vernon/Dropbox/GIS/Mapping_schemes/Dinerstein_Ecoregions/Ecoregions2017_WGS84.shp')
names(shp_biome)
rast_biome = rasterize(shp_biome, rasts_agrofor_native, field = 'BIOME_NUM')
biome_matches = data.frame(BIOME_NUM = c(1,2,7,9,10,12,13,14),
                           BIOME_NAME = NA)
biome_matches$BIOME_NAME = 
  shp_biome$BIOME_NAME[match(biome_matches$BIOME_NUM, shp_biome$BIOME_NUM)]


#Lancover map
# Define the file paths for the raster files (e.g., GeoTIFF files)
rast_lc_files = list.files("C:/Users/Vernon/Dropbox/GIS/Earth_observations/Land_cover/Dynamic_World/TES_NbS/") %>% 
  str_subset(pattern = '.tif')
# Read all raster files into a list
rasts_lc = lapply(
  paste0("C:/Users/Vernon/Dropbox/GIS/Earth_observations/Land_cover/Dynamic_World/TES_NbS/",
         rast_lc_files), rast)
#Combine all rasters
rast_lc = do.call(mosaic, c(rasts_lc, fun = 'first'))
#Get the majority land cover per climate raster pixel size
rast_lc_agg = terra::resample(rast_lc, rasts_agrofor_native, method = 'med')
# Plot the combined raster to check the result
plot(rast_lc_agg)
lc_matches = data.frame(
  lc_num = 1:8,
  lc_name = c('Water','Trees','Grass','Flooded Veg','Crops','Shrub & scrub','Built','Bare')
)


#Function for getting plot data
get_plot_dat = function(nbs_type, native_alien, temp = "2.0"){
  
  #Get baseline richness map
  rast_rich_bsl = rast(paste0("Output/Rasters_for_figures/richness_",nbs_type,"_",
                              native_alien,"_1deg.tif"))
  names(rast_rich_bsl) = 'rich_bsl'
  
  #Get future richness map
  rast_rich_fut = rast(paste0("Output/Rasters_for_figures/richness_",nbs_type,"_",
                              native_alien,"_",temp,"deg.tif"))
  names(rast_rich_fut) = 'rich_fut'
  
  
  #Get richness change
  rast_rich_chg = c(rast_rich_fut - rast_rich_bsl) #/ rast_rich_bsl
  # rast_rich_prop_chg[rast_rich_prop_chg==Inf] = c(rast_rich_fut - rast_rich_bsl)[rast_rich_prop_chg==Inf]
  names(rast_rich_chg) = 'rast_rich_chg'
  
  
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
  if(nbs_type=='restor'){
    rast_loss_prop = rast(paste0("Output/Rasters_for_figures/loss_",nbs_type,"_1_to_",
                                 temp,"_deg.tif")) /
      rast_rich_bsl
  } else {
    rast_loss_prop = rast(paste0("Output/Rasters_for_figures/loss_",nbs_type,"_1_to_",
                                 temp,"deg_",native_alien,".tif"))
    rast_loss_prop[rast_loss_prop>rast_rich_bsl] = 
      rast_rich_bsl[rast_loss_prop>rast_rich_bsl]
    rast_loss_prop[rast_rich_bsl==0] = NA
    rast_loss_prop = rast_loss_prop / rast_rich_bsl
  }
  names(rast_loss_prop) = 'loss_prop'
  
  #Get gain
  if(nbs_type=='restor'){
    rast_gain_prop = rast(paste0("Output/Rasters_for_figures/gain_",nbs_type,"_1_to_",
                                 temp,"_deg.tif")) /
      rast_rich_bsl
  } else {
    rast_gain_prop = rast(paste0("Output/Rasters_for_figures/gain_",nbs_type,"_1_to_",
                                 temp,"deg_",native_alien,".tif"))
    rast_gain_prop[rast_gain_prop>rast_rich_bsl] = 
      rast_rich_bsl[rast_gain_prop>rast_rich_bsl]
    rast_gain_prop[rast_rich_bsl==0] = NA
    rast_gain_prop = rast_gain_prop / rast_rich_bsl
  }
  names(rast_gain_prop) = 'gain_prop'
  
  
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
    x = crds(rast_rich_bsl, df = T, na.rm = F)$x,
    y = crds(rast_rich_bsl, df = T, na.rm = F)$y,
    rich_bsl = unname(values(rast_rich_bsl)),
    rich_fut = unname(values(rast_rich_fut)),
    rich_chg = unname(values(rast_rich_chg)),
    jacc = unname(values(rast_jacc)),
    persist_prop = unname(values(rast_persist_prop)),
    loss_prop = unname(values(rast_loss_prop)),
    gain_prop = unname(values(rast_gain_prop)),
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
           rich_scaled = rich_bsl / max(rich_bsl, na.rm = T))
  
  #Get biome names
  plot_dat$biome = 
    biome_matches$BIOME_NAME[match(plot_dat$biome_num, biome_matches$BIOME_NUM)]
  
  #Get landcover names
  plot_dat$lc = 
    lc_matches$lc_name[match(plot_dat$lc_num, lc_matches$lc_num)]
  
  plot_dat = plot_dat %>%
    drop_na()
  
  return(plot_dat)
}


plot_dat_agrofor_native = get_plot_dat(nbs_type = "agrofor", 
                                                 native_alien = 'native', temp = "2.0")
plot_dat_agrofor_alien = get_plot_dat(nbs_type = "agrofor", 
                                       native_alien = 'alien', temp = "2.0")
plot_dat_afforest_native = get_plot_dat(nbs_type = "afforest",
                                           native_alien = 'native', temp = "2.0")
plot_dat_afforest_alien = get_plot_dat(nbs_type = "afforest", 
                                        native_alien = 'alien', temp = "2.0")
plot_dat_restor = get_plot_dat(nbs_type = "restor", native_alien = 'native', temp = "2.0")

plot_dat = plot_dat_agrofor_native %>% 
  bind_rows(plot_dat_agrofor_alien,
            plot_dat_afforest_native, plot_dat_afforest_alien,
            plot_dat_restor) %>%
  mutate(nbs_type_native_alien = paste0(nbs_type,'_',native_alien))




labels <- c("afforest_alien" = "Afforestation (alien)", 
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
             labeller = labeller(nbs_type_native_alien = labels)) +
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




ggplot(plot_dat, aes(1-jacc, loss_prop)) +
  geom_point(aes(colour = biome), alpha = 0.5) +
  scale_size_continuous(range = c(0.1, 3)) +
  # scale_colour_viridis_d() +
  facet_wrap(~nbs_type_native_alien, ncol = 2)


df.summary <- plot_dat %>%
  group_by(nbs_type_native_alien, biome) %>%
  summarise(
    sd = 1.96 * sd(persist_prop, na.rm = TRUE) / sqrt(n()),
    persist_prop = mean(persist_prop),
    count = n()
  )

ggplot(plot_dat, aes(biome, persist_prop)) +
  # geom_jitter(color = "darkgray") +  #position = position_jitter(0.2), 
  geom_pointrange(aes(ymin = persist_prop-sd, ymax = persist_prop+sd, size = count), 
                  data = df.summary) +
  scale_size_continuous(range = c(0.5,1.5)) +
  # geom_text(dat = df.summary, vjust = -1,
  #           aes(x = nbs_type_native_alien, y = rich_chg_prop, label = count)) +
  facet_wrap(~nbs_type_native_alien, ncol = 5) +
  theme(axis.text.x = element_text(angle = 90, vjust = 0.5, hjust = 1))



# df.summary <- plot_dat %>%
#   group_by(biome) %>%
#   summarise(
#     sd = 1.96 * sd(persist_prop, na.rm = TRUE) / sqrt(length(persist_prop)),
#     persist_prop = mean(persist_prop)
#   )
# 
# ggplot(plot_dat, aes(biome, persist_prop)) +
#   # geom_jitter(color = "darkgray") +  #position = position_jitter(0.2), 
#   geom_pointrange(aes(ymin = persist_prop-sd, ymax = persist_prop+sd), data = df.summary) +
#   theme(axis.text.x = element_text(angle = 90, vjust = 0.5, hjust = 1))



ggplot(plot_dat, aes(prec_chg, loss_prop)) +
  geom_point(aes(colour = 1-jacc, size = 1-jacc), alpha = 0.5) +
  scale_size_continuous(range = c(0.1, 3)) +
  scale_colour_viridis_c() +
  stat_smooth(method = "lm", 
              formula = y ~ x, 
              geom = "smooth") +
  facet_wrap(~nbs_type)

ggplot(plot_dat, aes(temp_chg, gain_prop)) +
  geom_point(aes(colour = 1-jacc, size = 1-jacc), alpha = 0.5) +
  scale_size_continuous(range = c(0.1, 3)) +
  scale_colour_viridis_c() +
  stat_smooth(method = "lm", 
              formula = y ~ x, 
              geom = "smooth") +
  facet_wrap(~nbs_type)



jacc_vs_persist = ggplot(plot_dat) +
  geom_point(aes(jacc, persist_prop), alpha = 0.5, colour = 'black') + #aes(colour = 1-jacc, size = 1-jacc), 
  # scale_size_continuous(range = c(0.1, 3)) +
  # scale_colour_viridis_c() +
  stat_smooth(aes(x = jacc, y = persist_prop), alpha = 0.5, colour = 'black',
              method = "lm", 
              formula = y ~ x, 
              geom = "smooth") +
  facet_wrap(~nbs_type_native_alien, ncol = 1)



jacc_vs_loss = ggplot(plot_dat) +
  geom_point(aes(jacc, loss_prop), alpha = 0.5, colour = 'red') + #aes(colour = 1-jacc, size = 1-jacc), 
  # scale_size_continuous(range = c(0.1, 3)) +
  # scale_colour_viridis_c() +
  stat_smooth(aes(x = jacc, y = loss_prop), alpha = 0.5, colour = 'red',
              method = "lm", 
              formula = y ~ x, 
              geom = "smooth") +
  facet_wrap(~nbs_type_native_alien, ncol = 1)


jacc_vs_gain = ggplot(plot_dat) +
  geom_point(aes(jacc, gain_prop), alpha = 0.5, colour = 'blue') +
  stat_smooth(aes(x = jacc, y = gain_prop), alpha = 0.5, colour = 'blue',
              method = "lm", 
              formula = y ~ x, 
              geom = "smooth") +
  facet_wrap(~nbs_type_native_alien, ncol = 1)



library(ggpubr)
ggarrange(jacc_vs_persist,
          jacc_vs_loss,
          jacc_vs_gain,
          align = "h",
          # plot.margin = unit(c(0, 0, 0, 0), "cm"),
          ncol = 3)




##############################################################################
#### Overall difference in NbS types in Jaccard, persistence, loss and gain
plot_dat = plot_dat %>% 
  group_by(nbs_type_native_alien) %>% 
  mutate(rich_chg_scaled = rich_chg / max(abs(rich_chg)))

mean_and_error_fun = function(measure, ylab){
  eval(parse(text = 
               paste0("
                      df.summary <- plot_dat %>%
    group_by(nbs_type_native_alien) %>%
    summarise(
      # sd = 1.96 * sd(",measure,", na.rm = TRUE) / sqrt(n()),
      sd = sd(",measure,", na.rm = TRUE),
      measure = mean(",measure,"),
      count = n()
    ) %>%
    mutate(
      ymin = measure - sd, 
      ymin = ifelse(ymin<0, 0, ymin),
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
    theme(
          panel.grid.minor = element_blank(),
          plot.background = element_rect(fill = 'white'),
          axis.title.x = element_blank(),
          axis.title.y = element_text(size = 7),
          axis.ticks = element_blank(),
          axis.text.x = element_text(size = 6, angle = 90, vjust = 0.5, hjust = 1),
          axis.text.y = element_text(size = 6, angle = 0, hjust = 1))
                      ")))
  
}
# mean_and_error_fun('rich_chg_scaled', ylab = 'Richness change (scaled)') 
bars_scatter_turnover = 
  mean_and_error_fun('turnover', ylab = 'Turnover') + theme(axis.text.x = element_blank())
# mean_and_error_fun('persist_prop', ylab = 'Persistence proportion')
bars_scatter_loss = 
  mean_and_error_fun('loss_prop', ylab = 'Loss proportion') + theme(axis.text.x = element_blank())
bars_scatter_gain = 
  mean_and_error_fun('gain_prop', ylab = 'Gain proportion')

bars_scatter = plot_grid(
  bars_scatter_turnover,
  bars_scatter_loss,
  bars_scatter_gain,
  rel_heights = c(0.55,0.55,1),
  ncol = 1) + #, align ='hv', label_y = 1, labels = paste0('(',letters[1:5],')'), label_size = 10
  theme(plot.background = element_rect(fill = 'white'))
ggsave('Output/Figures/Figure_bars_scatter.png', bars_scatter, 
       device = 'png', width = 6,
       height = 10, units = 'cm')


plot_dat %>%
  group_by(nbs_type_native_alien) %>%
  summarise(mean(turnover))

plot_dat %>%
  group_by(nbs_type_native_alien) %>%
  summarise(mean(loss_prop))


##############################################################################
#### Does it makes sense to attribute importance of persistence, loss and gain to Jaccard value?

ggplot(plot_dat, aes(temp_bsl, prec_bsl)) +
  geom_point(aes(colour = loss_prop, size = loss_prop), alpha = 0.5) +
  scale_size_continuous(range = c(0.1, 3)) +
  scale_colour_viridis_c() +
  facet_wrap(~nbs_type)


ggplot(plot_dat_restor, aes(temp_chg, prec_chg)) +
  geom_point(aes(colour = 1-jacc, size = 1-jacc), alpha = 0.5) +
  scale_size_continuous(range = c(0.1, 3)) +
  scale_colour_viridis_c() 
  stat_smooth(method = "lm", 
              formula = y ~ x, 
              geom = "smooth")


ggplot(plot_dat_agrofor, aes(abs(prec_chg), 1-jacc)) +
  geom_point(aes(colour = jacc), alpha = 0.3) +
  # scale_size_continuous(range = c(0.1, 3)) +
  scale_colour_viridis_c() +
  stat_smooth(method = "lm", 
              formula = y ~ x, 
              geom = "smooth")

ggplot(plot_dat_agrofor, aes(temp_chg, rich_chg)) +
  geom_point(aes(colour = jacc), alpha = 0.3) +
  # scale_size_continuous(range = c(0.1, 3)) +
  stat_smooth(method = "lm", 
              formula = y ~ x, 
              geom = "smooth") +
  scale_colour_viridis_c()



#######################################################################################
#Create persistence vs loss maps and persistence vs gain maps
#Create classes
plot_dats = list(plot_dat_afforest_alien, plot_dat_afforest_native,
                 plot_dat_agrofor_alien, plot_dat_agrofor_native,
                 plot_dat_restor)
nbs_types = c('afforest_alien','afforest_native','agrofor_alien','agrofor_native',
              'restor')
raster_extent <- ext(rast_biome)


#Get richness vs turnover maps
for(p in 1:5){
  #Cut raster data by biclass breaks
  rast_bi_class <- bi_class(plot_dats[[p]], x = rich_scaled, y = turnover, 
                            style = "quantile", dim = 3, keep_factors = T)
  #Get biclass map
  map_bi_class = ggplot() +
    geom_raster(data = rast_bi_class , aes(x = x, y = y, fill = bi_class)) +
    geom_sf(data = shp_afr, fill = NA, color = "black", size = 0.5) +
    coord_sf(crs = st_crs(4326),
             xlim = c(raster_extent[1], raster_extent[2]), 
             ylim = c(raster_extent[3], raster_extent[4])) +
    bi_scale_fill(pal = "DkBlue2") +
    labs(
      # title = nbs_labels[p],
      x = "",
      y = ""
    ) +
    theme_bw() +
    theme(legend.position="none",
          panel.grid.minor = element_blank(),
          plot.background = element_rect(fill = 'white'),
          plot.title = element_text(size = 10, hjust = 0),
          strip.text = element_blank(),#element_blank(margin = margin(0, 0, 0, 0)),
          axis.title = element_blank(),#element_blank(margin = margin(0, 0, 0, 0)),
          axis.ticks = element_blank(),
          axis.text.x.top = element_blank(),
          axis.text.x = element_blank(),#element_text(size = 6, angle = 0, vjust = 1),
          axis.text.y = element_blank(),#element_text(size = 6, angle = 0, hjust = 1),
          plot.margin = unit(c(0, 0, 0, 0), "lines"),  # Set all margins to 0
          axis.text = element_text(margin = margin(0, 0, 0, 0)))
  
  eval(parse(text = paste0("
                           map_bi_rich_turnover_",nbs_types[p]," = map_bi_class
                           ")))
}


legend_rich_turnover = bi_legend(pal = "DkBlue2",
                                 dim = 3,
                                 xlab = "Richness (scaled)",
                                 ylab = "Turnover",
                                 size = 5) +
  theme(axis.ticks = element_blank())



#Get persistence vs loss maps
for(p in 1:5){
  #Cut raster data by biclass breaks
  rast_bi_class <- bi_class(plot_dats[[p]], x = persist_prop, y = loss_prop, 
                            style = "quantile", dim = 3, keep_factors = T)
  #Get biclass map
  map_bi_class = ggplot() +
    geom_raster(data = rast_bi_class , aes(x = x, y = y, fill = bi_class)) +
    geom_sf(data = shp_afr, fill = NA, color = "black", size = 0.5) +
    coord_sf(crs = st_crs(4326),
             xlim = c(raster_extent[1], raster_extent[2]), 
             ylim = c(raster_extent[3], raster_extent[4])) +
    bi_scale_fill(pal = "DkBlue2") +
    labs(
      # title = nbs_labels[p],
      x = "",
      y = ""
    ) +
    # bi_theme(base_size = 16) +
    theme_bw() +
    theme(legend.position="none",
          panel.grid.minor = element_blank(),
          plot.background = element_rect(fill = 'white'),
          plot.title = element_text(size = 10, hjust = 0),
          strip.text = element_blank(),#element_blank(margin = margin(0, 0, 0, 0)),
          axis.title = element_blank(),#element_blank(margin = margin(0, 0, 0, 0)),
          axis.ticks = element_blank(),
          axis.text.x.top = element_blank(),
          axis.text.x = element_blank(),#element_text(size = 6, angle = 0, vjust = 1),
          axis.text.y = element_blank(),#element_text(size = 6, angle = 0, hjust = 1),
          plot.margin = unit(c(0, 0, 0, 0), "lines"),  # Set all margins to 0
          axis.text = element_text(margin = margin(0, 0, 0, 0)))
  
  eval(parse(text = paste0("
                           map_bi_class_loss_",nbs_types[p]," = map_bi_class
                           ")))
}

#Get the legend
bi_loss_legend = bi_legend(pal = "DkBlue2",
                    dim = 3,
                    xlab = "Persistence prop.",
                    ylab = "Loss prop.",
                    size = 5) +
  theme(axis.ticks = element_blank())


#Get persistence vs gain maps
for(p in 1:5){
  #Cut raster data by biclass breaks
  rast_bi_class <- bi_class(plot_dats[[p]], x = persist_prop, y = gain_prop, 
                            style = "quantile", dim = 3, keep_factors = T)
  #Get biclass map
  map_bi_class = ggplot() +
    geom_raster(data = rast_bi_class , aes(x = x, y = y, fill = bi_class)) +
    geom_sf(data = shp_afr, fill = NA, color = "black", size = 0.5) +
    coord_sf(crs = st_crs(4326),
             xlim = c(raster_extent[1], raster_extent[2]), 
             ylim = c(raster_extent[3], raster_extent[4])) +
    bi_scale_fill(pal = "DkBlue2") +
    labs(
      # title = nbs_labels[p],
      x = "",
      y = ""
    ) +
    theme_bw() +
    theme(legend.position="none",
          panel.grid.minor = element_blank(),
          plot.background = element_rect(fill = 'white'),
          plot.title = element_text(size = 10, hjust = 0),
          strip.text = element_blank(),#element_blank(margin = margin(0, 0, 0, 0)),
          axis.title = element_blank(),#element_blank(margin = margin(0, 0, 0, 0)),
          axis.ticks = element_blank(),
          axis.text.x.top = element_blank(),
          axis.text.x = element_blank(),#element_text(size = 6, angle = 0, vjust = 1),
          axis.text.y = element_blank(),#element_text(size = 6, angle = 0, hjust = 1),
          plot.margin = unit(c(0, 0, 0, 0), "lines"),  # Set all margins to 0
          axis.text = element_text(margin = margin(0, 0, 0, 0)))
  
  eval(parse(text = paste0("
                           map_bi_class_gain_",nbs_types[p]," = map_bi_class
                           ")))
}

#Get the legend
bi_gain_legend = bi_legend(pal = "DkBlue2",
                           dim = 3,
                           xlab = "Persistence prop.",
                           ylab = "Gain prop.",
                           size = 5) +
  theme(axis.ticks = element_blank())



#Jaccard and persistence vs loss maps and persistence vs gain maps
theme_stuff = theme(plot.title =  element_text(size = 6,
                                               margin = margin(t=3, b=1, unit = "pt"),
                                               hjust = 0.5),
                    axis.text = element_blank(),
                    plot.background = element_rect(fill = 'white'),
                    plot.margin = unit(c(0, 0, 0, 0), "cm"),
                    legend.position = "none",
                    panel.grid.major = element_blank(),
                    panel.border = element_blank())

#Extract the legend from the plot
legend_jacc = get_legend(map_afforest_alien_turnover +
                           theme(
                             legend.title = element_text(size = 8),
                             legend.text = element_text(size = 6, 
                                                        margin = 
                                                          margin(l = 0.1, unit = "cm")),
                             legend.key.height = unit(0.3, 'cm'),
                             legend.key.width = unit(0.1, 'cm'))) 


maps_turnover_persistence = plot_grid(
  map_afforest_alien_turnover +
    labs(title = 'Afforestation (alien)') +
    theme_stuff,
  map_afforest_native_turnover +
    labs(title = 'Afforestation (native)')  +
    theme_stuff,
  map_agrofor_alien_turnover +
    labs(title = 'Agroforestry (alien)') +
    theme_stuff,
  map_agrofor_native_turnover  +
    labs(title = 'Agroforestry (native)') +
    theme_stuff,
  map_restor_turnover +
    labs(title = 'Restoration (native)') +
    theme_stuff,
  legend_jacc,
  map_bi_rich_turnover_afforest_alien + theme_stuff,
  map_bi_rich_turnover_afforest_native + theme_stuff,
  map_bi_rich_turnover_agrofor_alien + theme_stuff,
  map_bi_rich_turnover_agrofor_native + theme_stuff,
  map_bi_rich_turnover_restor + theme_stuff,
  legend_rich_turnover,
  map_bi_class_loss_afforest_alien + theme_stuff,
  map_bi_class_loss_afforest_native + theme_stuff,
  map_bi_class_loss_agrofor_alien + theme_stuff,
  map_bi_class_loss_agrofor_native + theme_stuff,
  map_bi_class_loss_restor + theme_stuff,
  bi_loss_legend, 
  map_bi_class_gain_afforest_alien + theme_stuff,
  map_bi_class_gain_afforest_native + theme_stuff,
  map_bi_class_gain_agrofor_alien + theme_stuff,
  map_bi_class_gain_agrofor_native + theme_stuff,
  map_bi_class_gain_restor + theme_stuff,
  bi_gain_legend,
  # scale = c(rep(1,5),0.1,rep(1,5),0.9,rep(1,5),0.9),
  ncol = 6, nrow = 4) + #, align ='hv', label_y = 1, labels = paste0('(',letters[1:5],')'), label_size = 10
    theme(plot.background = element_rect(fill = 'white'))
ggsave('Output/Figures/Figure_turnover_loss_gain2.png', maps_turnover_persistence, 
       device = 'png', width = 15,
       height = 12, units = 'cm')


# legend.box.margin = margin(unit(c(0, 2, 0, 0), "cm")),
# legend.margin = margin(unit(c(0, 0, 0, 0), "cm")),
# legend.box.spacing = unit(0.1, "cm"),
# legend.text = element_text(size = 8, 
#                            margin = margin(l = 0.1, unit = "cm")),
# legend.key.height = unit(0.5, 'cm'),
# legend.key.width = unit(0.2, 'cm'),
# legend.title = element_blank(),




plot_grid(
  map_bi_rich_turnover_afforest_alien + theme_stuff,
  map_bi_rich_turnover_afforest_native + theme_stuff,
  map_bi_rich_turnover_agrofor_alien + theme_stuff,
  map_bi_rich_turnover_agrofor_native + theme_stuff,
  map_bi_rich_turnover_restor + theme_stuff,
  legend_rich_turnover,
  ncol = 6, nrow = 1) + #, align ='hv', label_y = 1, labels = paste0('(',letters[1:5],')'), label_size = 10
  theme(plot.background = element_rect(fill = 'white'))
















rast_bi_class <- bi_class(plot_dat_restor, x = persist_prop, y = loss_prop,
                          style = "quantile", dim = 3, keep_factors = T)

map_bi_class = ggplot() +
  geom_raster(data = rast_bi_class , aes(x = x, y = y, fill = bi_class)) +
  bi_scale_fill(pal = "DkBlue2") +
  coord_quickmap() +
  labs(
    # title = "Harvard Forest",
    x = "",
    y = ""
    # caption = "Data via NEON Spatio-temporal Teaching Data Subset"
  ) +
  bi_theme(base_size = 16) +
  theme(legend.position="none")

#Get the legend
bi_class_legend = bi_legend(pal = "DkBlue2",
                            dim = 3,
                            xlab = "Persistence proportion",
                            ylab = "Loss proportion",
                            size = 6) +
  theme(axis.ticks = element_blank())

#Construct final plot
(finalPlot =  plot_grid(
  map_bi_class,
  bi_class_legend,
  rel_widths = c(1, .4),
  nrow = 1))

## print final plot
finalPlot










