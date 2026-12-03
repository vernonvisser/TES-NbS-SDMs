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
#### Identify 6 scenario types based on persistence vs richness change ####
#### (opportunity space) and create separate rasters for these.
#**********************************************************************************
# Scenarios:
# Low persistence, richness change decrease
# Low persistence, no richness change
# Low persistence, richness change increase
# High persistence, richness change decrease
# High persistence, no richness change
# High persistence, richness change increase

get_scens = function(rst_persist){
  # Create empty raster
  rast_scenarios = rst_persist
  rast_scenarios[] = NA
  
  # Set persistence and richness change thresholds
  persistThresh = 0.9
  richChgThresh = 1
  
  # Create rasters for each of the six scenarios
  rast_scen_pL_rDec = rast_scenarios
  rast_scen_pL_rDec[rasts_afforest_alien$persist_prop<persistThresh & 
                      rasts_afforest_alien$rich_chg_prop<richChgThresh] <- 1
  names(rast_scen_pL_rDec) = 'pL_rDec'
  rast_scen_pL_rUchg = rast_scenarios
  rast_scen_pL_rUchg[rasts_afforest_alien$persist_prop<persistThresh & 
                       rasts_afforest_alien$rich_chg_prop==richChgThresh] <- 1
  names(rast_scen_pL_rUchg) = 'pL_rUchg'
  rast_scen_pL_rInc = rast_scenarios
  rast_scen_pL_rInc[rasts_afforest_alien$persist_prop<persistThresh & 
                      rasts_afforest_alien$rich_chg_prop>richChgThresh] <- 1
  names(rast_scen_pL_rInc) = 'pL_rInc'
  
  rast_scen_pH_rDec = rast_scenarios
  rast_scen_pH_rDec[rasts_afforest_alien$persist_prop>=persistThresh & 
                      rasts_afforest_alien$rich_chg_prop<richChgThresh] <- 1
  names(rast_scen_pH_rDec) = 'pH_rDec'
  rast_scen_pH_rUchg = rast_scenarios
  rast_scen_pH_rUchg[rasts_afforest_alien$persist_prop>=persistThresh & 
                       rasts_afforest_alien$rich_chg_prop==richChgThresh] <- 1
  names(rast_scen_pH_rUchg) = 'pH_rUchg'
  rast_scen_pH_rInc = rast_scenarios
  rast_scen_pH_rInc[rasts_afforest_alien$persist_prop>=persistThresh & 
                      rasts_afforest_alien$rich_chg_prop>richChgThresh] <- 1
  names(rast_scen_pH_rInc) = 'pH_rInc'
  
  # Get gains rasters
  rast_scen_pL_rDec_gain = rasts_afforest_alien$gain_prop
  rast_scen_pL_rDec_gain = mask(rast_scen_pL_rDec_gain, rast_scen_pL_rDec)
  names(rast_scen_pL_rDec_gain) = 'pL_rDec_gain'
  rast_scen_pL_rUchg_gain = rasts_afforest_alien$gain_prop
  rast_scen_pL_rUchg_gain = mask(rast_scen_pL_rUchg_gain, rast_scen_pL_rUchg)
  names(rast_scen_pL_rUchg_gain) = 'pL_rUchg'
  rast_scen_pL_rInc_gain = rasts_afforest_alien$gain_prop
  rast_scen_pL_rInc_gain = mask(rast_scen_pL_rInc_gain, rast_scen_pL_rInc)
  names(rast_scen_pL_rInc_gain) = 'pL_rInc_gain'
  rast_scen_pH_rDec_gain = rasts_afforest_alien$gain_prop
  rast_scen_pH_rDec_gain = mask(rast_scen_pH_rDec_gain, rast_scen_pH_rDec)
  names(rast_scen_pH_rDec_gain) = 'pH_rDec_gain'
  rast_scen_pH_rUchg_gain = rasts_afforest_alien$gain_prop
  rast_scen_pH_rUchg_gain = mask(rast_scen_pH_rUchg_gain, rast_scen_pH_rUchg)
  names(rast_scen_pH_rUchg_gain) = 'pH_rUchg_gain'
  rast_scen_pH_rInc_gain = rasts_afforest_alien$gain_prop
  rast_scen_pH_rInc_gain = mask(rast_scen_pH_rInc_gain, rast_scen_pH_rInc)
  names(rast_scen_pH_rInc_gain) = 'pH_rInc_gain'
  
  # Put all scenario rasters into a stack
  rast_scenarios_gain = rast(list(rast_scen_pL_rDec_gain, rast_scen_pL_rUchg_gain, rast_scen_pL_rInc_gain,
                                  rast_scen_pH_rDec_gain, rast_scen_pH_rUchg_gain, rast_scen_pH_rInc_gain))
  
  
  # Get gains and losses rasters
  rast_scen_pL_rDec_loss = rasts_afforest_alien$loss_prop
  rast_scen_pL_rDec_loss = mask(rast_scen_pL_rDec_loss, rast_scen_pL_rDec)
  names(rast_scen_pL_rDec_loss) = 'pL_rDec_loss'
  rast_scen_pL_rUchg_loss = rasts_afforest_alien$loss_prop
  rast_scen_pL_rUchg_loss = mask(rast_scen_pL_rUchg_loss, rast_scen_pL_rUchg)
  names(rast_scen_pL_rUchg_loss) = 'pL_rUchg'
  rast_scen_pL_rInc_loss = rasts_afforest_alien$loss_prop
  rast_scen_pL_rInc_loss = mask(rast_scen_pL_rInc_loss, rast_scen_pL_rInc)
  names(rast_scen_pL_rInc_loss) = 'pL_rInc_loss'
  rast_scen_pH_rDec_loss = rasts_afforest_alien$loss_prop
  rast_scen_pH_rDec_loss = mask(rast_scen_pH_rDec_loss, rast_scen_pH_rDec)
  names(rast_scen_pH_rDec_loss) = 'pH_rDec_loss'
  rast_scen_pH_rUchg_loss = rasts_afforest_alien$loss_prop
  rast_scen_pH_rUchg_loss = mask(rast_scen_pH_rUchg_loss, rast_scen_pH_rUchg)
  names(rast_scen_pH_rUchg_loss) = 'pH_rUchg_loss'
  rast_scen_pH_rInc_loss = rasts_afforest_alien$loss_prop
  rast_scen_pH_rInc_loss = mask(rast_scen_pH_rInc_loss, rast_scen_pH_rInc)
  names(rast_scen_pH_rInc_loss) = 'pH_rInc_loss'
  
  # Put all scenario rasters into a stack
  rast_scenarios_loss = rast(list(rast_scen_pL_rDec_loss, rast_scen_pL_rUchg_loss, rast_scen_pL_rInc_loss,
                                  rast_scen_pH_rDec_loss, rast_scen_pH_rUchg_loss, rast_scen_pH_rInc_loss))
  
  return(list(rast_scenarios_gain, rast_scenarios_loss))
}

# Get six scenarios for each NbS type
scens_affA = get_scens(rasts_afforest_alien$persist_prop)
scens_affN = get_scens(rasts_afforest_native$persist_prop)
scens_agrA = get_scens(rasts_agrofor_alien$persist_prop)
scens_agrN = get_scens(rasts_agrofor_native$persist_prop)
scens_restor = get_scens(rasts_restor$persist_prop)

#**********************************************************************************
#### Plotting ####
#**********************************************************************************


cols_gain = c('#c7eae5','#5ab4ac','#01665e') #'#f5f5f5',
cols_loss = c('#f6e8c3','#d8b365','#8c510a') #'#f5f5f5',

# rst = rast_scen_pL_rUchg_gain

plot_scens = function(rst, cols = cols_gain, 
                     rast_scenarios = rast_scenarios_gain){
  # Get the extent (bounding box) of the raster
  raster_extent = ext(rst)
  # Get maximum value across all six scenarios
  leg_max = max(minmax(rast_scenarios))
  
  #Convert raster data to data frame
  plot_dat = rst %>% as.data.frame(xy = TRUE)
  names(plot_dat)[3] = 'var'
  
  # Create map figure
  gg_map = ggplot() +
    geom_raster(data = plot_dat,
                aes(x = x, y = y, fill = var)) +
    geom_sf(data = shp_afr, fill = NA, color = "black", size = 0.1) +
    scale_size_identity() +
    coord_sf(crs = st_crs(4326),
             xlim = c(raster_extent[1], raster_extent[2]), 
             ylim = c(raster_extent[3], raster_extent[4])) +
    labs(
      title = names(rst),
      x = "",
      y = ""
    )  +
    theme_bw() +
    theme(panel.grid.major = element_blank(),
          panel.grid.minor = element_blank(),
          plot.background = element_rect(fill = 'white'),
          plot.title = element_text(size = 4, hjust = 0, 
                                    margin = margin(0.01, 0, 0.01, 0, unit = "cm")),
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
    scale_fill_gradientn(colours = cols,
                         na.value = "gray20",
                         limits = c(1, leg_max),
                         transform = 'log1p') 
  return(gg_map)
}


# scens_affA
# scens_affN
# scens_agrA
# scens_agrN 
# scens_restor

# Get afforestation alien
for(s in 1:6){
  gg_map_gain = plot_scens(scens_affA[[1]][[s]])
  assign(paste0('gg_gain',s), gg_map_gain)
  gg_map_loss = plot_scens(scens_affA[[2]][[s]], cols = cols_loss)
  assign(paste0('gg_loss',s), gg_map_loss)
}

gg_gain_loss = ggarrange(
  gg_gain1 + theme(legend.position = 'none'),
  gg_gain2 + theme(legend.position = 'none'),
  gg_gain3 + theme(legend.position = 'none'),
  gg_gain4 + theme(legend.position = 'none'),
  gg_gain5 + theme(legend.position = 'none'),
  gg_gain6 ,
  gg_loss1 + theme(legend.position = 'none'),
  gg_loss2 + theme(legend.position = 'none'),
  gg_loss3 + theme(legend.position = 'none'),
  gg_loss4 + theme(legend.position = 'none'),
  gg_loss5 + theme(legend.position = 'none'),
  gg_loss6, # + theme(plot.margin = unit(c(0, 0.1, 0, 0), "cm"))
  widths = c(1,1,1,1,1,1.1),
  # heights = c(rep(1,5),1.4,rep(1,5),1.4),
  ncol = 6, nrow = 2) +
  theme(plot.background = element_rect(fill = 'white'))
gg_gain_loss

ggsave('Output/Figures/Figure_scenarios_affA.png', gg_gain_loss, device = 'png', 
       width = 16, height = 6, units = 'cm')





# Get restoration
for(s in 1:6){
  gg_map = plot_scens(scens_restor[[1]][[s]])
  assign(paste0('gg_gain',s), gg_map)
  gg_map = plot_scens(scens_restor[[2]][[s]], cols = cols_loss)
  assign(paste0('gg_loss',s), gg_map)
}

gg_gain_loss = ggarrange(
  gg_gain1 + theme(legend.position = 'none'),
  gg_gain2 + theme(legend.position = 'none'),
  gg_gain3 + theme(legend.position = 'none'),
  gg_gain4 + theme(legend.position = 'none'),
  gg_gain5 + theme(legend.position = 'none'),
  gg_gain6 ,
  gg_loss1 + theme(legend.position = 'none'),
  gg_loss2 + theme(legend.position = 'none'),
  gg_loss3 + theme(legend.position = 'none'),
  gg_loss4 + theme(legend.position = 'none'),
  gg_loss5 + theme(legend.position = 'none'),
  gg_loss6, # + theme(plot.margin = unit(c(0, 0.1, 0, 0), "cm"))
  widths = c(1,1,1,1,1,1.1),
  # heights = c(rep(1,5),1.4,rep(1,5),1.4),
  ncol = 6, nrow = 2) +
  theme(plot.background = element_rect(fill = 'white'))
gg_gain_loss

ggsave('Output/Figures/Figure_scenarios_restor.png', gg_gain_loss, device = 'png', 
       width = 16, height = 6, units = 'cm')
