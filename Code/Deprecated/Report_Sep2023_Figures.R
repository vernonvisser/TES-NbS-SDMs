pacman::p_load(tidyverse, terra, sf, enmSdmX, covsel, blockCV, 
               ggpubr, maps, dismo, cowplot, rmaxent, radiant.data)


outputDir = 'Output/Maxent_models/Calanthe_sylvatica/'
tax_file_name = "Calanthe_sylvatica"
taxon_name= "Calanthe_sylvatica"
tax_name = "Calanthe_sylvatica"
reg_params = seq(0,5,1)
results_RP = read.csv(paste0(outputDir,"/results_RP.csv"))
reg_param_best = which(results_RP$auc_mean==max(results_RP$auc_mean, na.rm = T))[1]

gcm = "CCCma-CanESM2"

#Read in raster stack
rastNA = rast("Output/rastNA.tif")
env_stack = rast(paste0("Output/Predictors/env_stack_bsl1_soil.tif"))
env_stack = terra::mask(env_stack, rastNA)


#Get species occurrence data
pres = read.csv(paste0("Output/GBIF_cleaned/",taxon_name,".csv"))
#Check that there are not duplicate occurrences in the same raster pixels
pres_ids = terra::extract(rastNA, cbind(pres$lon, pres$lat)) #Extract IDs for occurrences
# summary(duplicated(pres_ids))
pres = pres[!duplicated(pres_ids) & !is.na(pres_ids),] 


#Get predicted distribution
pred_file = list.files(outputDir)
pred_file = pred_file[grep(paste0(taxon_name,'_gcm',gcms[1],'_bsl','_fullExtent.tif'), pred_file)][1]
pred_rast = rast(paste0(outputDir,"/",pred_file))
#Get +4 deg  predicted distribution
pred_file = list.files(outputDir)
pred_file = pred_file[grep(paste0(taxon_name,'_gcm',gcms[1],'_4.0deg','_fullExtent.tif'), pred_file)][1]
pred_rast_4deg = rast(paste0(outputDir,"/",pred_file))

#Plot predicted distribution to png
#----------------------------------
pred_rast_df = as.data.frame(pred_rast, xy = T)
names(pred_rast_df)[3] = 'layer'
gg_prob_map = ggplot() +
  geom_raster(data = pred_rast_df, aes(x = x, y = y, fill = layer)) +
  scale_fill_gradientn(colours = c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'),
                       na.value = "transparent",
                       name='Suitability', limits=c(0,1), breaks=c(0.25,0.5,0.75)) +
  guides(fill = guide_colourbar(title.hjust = 0.5, title.position='top',
                                barheight = 0.5)) +
  borders(colour = "black", linewidth = 0.1) +
  coord_sf(datum=st_crs(3857), expand = FALSE, xlim = ext(pred_rast)[1:2], 
           ylim = ext(pred_rast)[3:4]) +
  theme_bw() +
  theme(text = element_text(colour = "black"),
        panel.grid.major = element_blank(),
        panel.grid.minor = element_blank(),
        plot.margin = ggplot2::margin(6, 0, 3, 3, "pt"),
        legend.position = "bottom",
        legend.text = element_text(size = 10, colour = "black"),
        legend.title = element_text(size = 12, colour = "black"),
        legend.margin = ggplot2::margin(0, 0, 6, 0, "pt"),
        strip.text = element_text(size = 12, colour = "black"),
        axis.ticks.y = element_line(linewidth=0.2),
        axis.ticks.x.bottom = element_line(linewidth=0.2),
        axis.text = element_text(size = 10, colour = "black"),
        axis.text.y = element_text(angle = 0, hjust = 0.5)) +
  labs(x = NULL, y = NULL, title = "Predicted suitability")



#Get occurrences map
pres$suitability = terra::extract(pred_rast, cbind(pres$lon, pres$lat))$maxent
gg_pres_map = ggplot() +
  geom_point(data = pres, aes(lon, lat), 
             size = 1, shape = 21, fill = "black") +
  borders(colour = "black", linewidth = 0.1) +
  coord_sf(datum=st_crs(3857), expand = FALSE, 
           xlim = ext(env_stack)[1:2], 
           ylim = ext(env_stack)[3:4]) +
  theme_bw() +
  theme(text = element_text(colour = "black"),
        panel.grid.major = element_blank(),
        panel.grid.minor = element_blank(),
        plot.margin = ggplot2::margin(6, 0, 3, 3, "pt"),
        legend.position = "none",
        legend.text = element_text(size = 10, colour = "black"),
        legend.title = element_text(size = 12, colour = "black"),
        strip.text = element_text(size = 12, colour = "black"),
        axis.ticks.y = element_line(linewidth=0.2),
        axis.ticks.x.bottom = element_line(linewidth=0.2),
        axis.text = element_text(size = 10, colour = "black"),
        axis.text.y = element_text(angle = 0, hjust = 0.5)) +
  labs(x = NULL, y = NULL, title = "Occurrences")

#Get binary bsl predicted distribution
results_summary = read.csv(paste0(outputDir,"/SDM_results.csv"))
pred_binary = pred_rast
pred_binary[pred_binary>=results_summary$thresh_max_sens_spec] = 1 #Convert values above threshold to 1
pred_binary[pred_binary<results_summary$thresh_max_sens_spec] = 0 #Convert values below threshold to 0
# writeRaster(pred_binary, paste0(outputDir,'/',paste0(tax_file_name,'_binary'),'.tif'), overwrite = T) #Write binary raster
# pred_binary = ifel(is.na(mess_neg100), mess_neg100, pred_binary)
pred_binary_df = as.data.frame(pred_binary, xy = T) #Convert binary raster to data.frame for ggplot
names(pred_binary_df)[3] = 'layer'
pred_binary_df$layer = as.factor(pred_binary_df$layer) #Convert "layer" to factor
#Plot
gg_binary_map = ggplot() +
  geom_raster(data = pred_binary_df, aes(x = x, y = y, fill = layer)) +
  scale_fill_manual(values = c('#2c7bb6','#d7191c'), 
                    labels = c("Absent","Present"),
                    na.value = "transparent",
                    name=NULL) +
  # geom_point(data = na.omit(pres), aes(ave_long_d, ave_lat_de, fill = binary), size = 2, shape=21, colour = "black", show.legend = F) +
  borders(colour = "black", linewidth = 0.1) +
  coord_sf(datum=st_crs(3857), expand = FALSE, xlim = ext(env_stack)[1:2], ylim = ext(env_stack)[3:4]) +
  theme_bw() +
  theme(text = element_text(colour = "black"),
        panel.grid.major = element_blank(),
        panel.grid.minor = element_blank(),
        plot.margin = ggplot2::margin(6, 0, 3, 3, "pt"),
        legend.position = "bottom",
        legend.text = element_text(size = 10, colour = "black"),
        legend.title = element_text(size = 12, colour = "black"),
        strip.text = element_text(size = 12, colour = "black"),
        axis.ticks.y = element_line(linewidth=0.2),
        axis.ticks.x.bottom = element_line(linewidth=0.2),
        axis.text = element_text(size = 10, colour = "black"),
        axis.text.y = element_text(angle = 0, hjust = 0.5)) +
  labs(x = NULL, y = NULL, title = "Contemporary climate")


#Get binary +4 deg predicted distribution
results_summary = read.csv(paste0(outputDir,"/SDM_results.csv"))
pred_binary_4deg = pred_rast_4deg
pred_binary_4deg[pred_binary_4deg>=results_summary$thresh_max_sens_spec] = 1 #Convert values above threshold to 1
pred_binary_4deg[pred_binary_4deg<results_summary$thresh_max_sens_spec] = 0 #Convert values below threshold to 0
# writeRaster(pred_binary_4deg, paste0(outputDir,'/',paste0(tax_file_name,'_binary'),'.tif'), overwrite = T) #Write binary raster
# pred_binary_4deg = ifel(is.na(mess_neg100), mess_neg100, pred_binary_4deg)
pred_binary_4deg_df = as.data.frame(pred_binary_4deg, xy = T) #Convert binary raster to data.frame for ggplot
names(pred_binary_4deg_df)[3] = 'layer'
pred_binary_4deg_df$layer = as.factor(pred_binary_4deg_df$layer) #Convert "layer" to factor
#Plot
gg_binary_4deg_map = ggplot() +
  geom_raster(data = pred_binary_4deg_df, aes(x = x, y = y, fill = layer)) +
  scale_fill_manual(values = c('#2c7bb6','#d7191c'), 
                    labels = c("Absent","Present"),
                    na.value = "transparent",
                    name=NULL) +
  # geom_point(data = na.omit(pres), aes(ave_long_d, ave_lat_de, fill = binary), size = 2, shape=21, colour = "black", show.legend = F) +
  borders(colour = "black", linewidth = 0.1) +
  coord_sf(datum=st_crs(3857), expand = FALSE, xlim = ext(env_stack)[1:2], ylim = ext(env_stack)[3:4]) +
  theme_bw() +
  theme(text = element_text(colour = "black"),
        panel.grid.major = element_blank(),
        panel.grid.minor = element_blank(),
        plot.margin = ggplot2::margin(6, 0, 3, 3, "pt"),
        legend.position = "bottom",
        legend.text = element_text(size = 10, colour = "black"),
        legend.title = element_text(size = 12, colour = "black"),
        strip.text = element_text(size = 12, colour = "black"),
        axis.ticks.y = element_line(linewidth=0.2),
        axis.ticks.x.bottom = element_line(linewidth=0.2),
        axis.text = element_text(size = 10, colour = "black"),
        axis.text.y = element_text(angle = 0, hjust = 0.5)) +
  labs(x = NULL, y = NULL, title = "+4 deg climate")


#Get change in predicted distribution
pred_never_occ = pred_binary + pred_binary_4deg
pred_chg = pred_binary_4deg - pred_binary
pred_chg[pred_never_occ==0] = 2
pred_chg_df = as.data.frame(pred_chg, xy = T) #Convert binary raster to data.frame for ggplot
names(pred_chg_df)[3] = 'layer'
pred_chg_df$layer = as.factor(pred_chg_df$layer) #Convert "layer" to factor
#Plot
gg_chg_map = ggplot() +
  geom_raster(data = pred_chg_df, aes(x = x, y = y, fill = layer)) +
  scale_fill_manual(values = c('#dfc27d','#ffffbf','#80cdc1',NA), 
                    labels = c("Decline","No change","Gain",""),
                    na.value = "transparent",
                    name=NULL) +
  # geom_point(data = na.omit(pres), aes(ave_long_d, ave_lat_de, fill = binary), size = 2, shape=21, colour = "black", show.legend = F) +
  borders(colour = "black", linewidth = 0.1) +
  coord_sf(datum=st_crs(3857), expand = FALSE, xlim = ext(env_stack)[1:2], ylim = ext(env_stack)[3:4]) +
  theme_bw() +
  theme(text = element_text(colour = "black"),
        panel.grid.major = element_blank(),
        panel.grid.minor = element_blank(),
        plot.margin = ggplot2::margin(6, 0, 3, 3, "pt"),
        legend.position = "bottom",
        legend.text = element_text(size = 10, colour = "black"),
        legend.title = element_text(size = 12, colour = "black"),
        strip.text = element_text(size = 12, colour = "black"),
        axis.ticks.y = element_line(linewidth=0.2),
        axis.ticks.x.bottom = element_line(linewidth=0.2),
        axis.text = element_text(size = 10, colour = "black"),
        axis.text.y = element_text(angle = 0, hjust = 0.5)) +
  labs(x = NULL, y = NULL, title = "Change")



gg_maps = plot_grid(gg_pres_map, gg_prob_map,
                    gg_binary_map, gg_binary_4deg_map, 
                    gg_chg_map, ncol = 2, align = "h", axis = "bt") + bgcolor("white")

ggsave(gg_maps, filename = "Reports/Fig_Example_Chg_Distrib.png", device = "png",
       width = 16, height = 21, units = 'cm')


####################################################################################







#Function for binary predicted distribution map
fn_binary_map = function(outputDir, pred_rast){
  results_summary = read.csv(paste0(outputDir,"/SDM_results.csv"))
  pred_binary = rast(pred_rast)
  pred_binary[pred_binary>=results_summary$thresh_max_sens_spec] = 1 #Convert values above threshold to 1
  pred_binary[pred_binary<results_summary$thresh_max_sens_spec] = 0 #Convert values below threshold to 0
  pred_binary_df = as.data.frame(pred_binary, xy = T) #Convert binary raster to data.frame for ggplot
  names(pred_binary_df)[3] = 'layer'
  pred_binary_df$layer = as.factor(pred_binary_df$layer) #Convert "layer" to factor
  #Plot
  gg_binary_map = ggplot() +
    geom_raster(data = pred_binary_df, aes(x = x, y = y, fill = layer)) +
    scale_fill_manual(values = c('#2c7bb6','#d7191c'), 
                      labels = c("Absent","Present"),
                      na.value = "transparent",
                      name=NULL) +
    borders(colour = "black", linewidth = 0.1) +
    coord_sf(datum=st_crs(3857), expand = FALSE, xlim = ext(env_stack)[1:2], ylim = ext(env_stack)[3:4]) +
    guides(fill = "none") +
    theme_bw() +
    theme(text = element_text(colour = "black"),
          panel.grid.major = element_blank(),
          panel.grid.minor = element_blank(),
          plot.margin = ggplot2::margin(3, 0, 2, 0, "pt"),
          legend.position = "bottom",
          legend.text = element_text(size = 10, colour = "black"),
          legend.title = element_text(size = 12, colour = "black"),
          strip.text = element_text(size = 12, colour = "black"),
          axis.ticks = element_blank(),
          axis.text = element_blank()) +
    labs(x = NULL, y = NULL, title = NULL)
  return(gg_binary_map)
}

#Fucntion for summed species richness map
fn_rich_map = function(pred_rich){
  pred_rich_df = as.data.frame(pred_rich, xy = T) #Convert binary raster to data.frame for ggplot
  names(pred_rich_df)[3] = 'layer'
  #Plot
  gg_rich_map = ggplot() +
    geom_raster(data = pred_rich_df, aes(x = x, y = y, fill = layer)) +
    scale_fill_gradientn(colours = c('#edf8e9','#bae4b3','#74c476','#31a354','#006d2c'), 
                         na.value = "transparent",
                         breaks = seq(0,16,4), limits = c(0,16),
                         name='# spp') +
    guides(fill = guide_colourbar(title.hjust = 0.5, title.position='top',
                                  barheight = 0.5)) +
    borders(colour = "black", linewidth = 0.1) +
    coord_sf(datum=st_crs(3857), expand = FALSE, 
             xlim = ext(pred_rich)[1:2], 
             ylim = ext(pred_rich)[3:4]) +
    theme_bw() +
    theme(text = element_text(colour = "black"),
          panel.grid.major = element_blank(),
          panel.grid.minor = element_blank(),
          plot.margin = ggplot2::margin(2, 0, 3, 0, "pt"),
          legend.position = "bottom",
          legend.text = element_text(size = 8, colour = "black"),
          legend.title = element_text(size = 10, colour = "black"),
          legend.margin = ggplot2::margin(0, 0, 0, 0, "pt"),
          legend.box.margin = ggplot2::margin(0, 0, 0, 0, "pt"),
          strip.text = element_text(size = 12, colour = "black"),
          axis.ticks = element_blank(),
          axis.text = element_blank()) +
    labs(x = NULL, y = NULL, title = NULL)
  return(gg_rich_map)
}





gg_bsl1 = fn_binary_map(outputDir = "Output/Maxent_models/Calanthe_sylvatica/", 
              pred_rast = "Output/Maxent_models/Calanthe_sylvatica/Calanthe_sylvatica_gcmCCCma-CanESM2_bsl_fullExtent.tif")
gg_bsl2 = fn_binary_map(outputDir = "Output/Maxent_models/Callilepis_laureola/", 
              pred_rast = "Output/Maxent_models/Callilepis_laureola/Callilepis_laureola_gcmCCCma-CanESM2_bsl_fullExtent.tif")
gg_bsl3 = fn_binary_map(outputDir = "Output/Maxent_models/Calodendrum_capense/", 
              pred_rast = "Output/Maxent_models/Calodendrum_capense/Calodendrum_capense_gcmCCCma-CanESM2_bsl_fullExtent.tif")

gg_4deg1 = fn_binary_map(outputDir = "Output/Maxent_models/Calanthe_sylvatica/", 
                        pred_rast = "Output/Maxent_models/Calanthe_sylvatica/Calanthe_sylvatica_gcmCCCma-CanESM2_4.0deg_fullExtent.tif")
gg_4deg2 = fn_binary_map(outputDir = "Output/Maxent_models/Callilepis_laureola/", 
                        pred_rast = "Output/Maxent_models/Callilepis_laureola/Callilepis_laureola_gcmCCCma-CanESM2_4.0deg_fullExtent.tif")
gg_4deg3 = fn_binary_map(outputDir = "Output/Maxent_models/Calodendrum_capense/", 
                        pred_rast = "Output/Maxent_models/Calodendrum_capense/Calodendrum_capense_gcmCCCma-CanESM2_4.0deg_fullExtent.tif")


# Get summed species richness maps
spp_files = list.files("Output/Maxent_models/")
spp_files = spp_files[spp_files!="counter.RData"]
pred_sum_bsl = 
  app(rast(paste0("Output/Maxent_models/",spp_files,"/",spp_files,"_binary.tif")),
      "sum", na.rm = T)
  # rast("Output/Maxent_models/Calanthe_sylvatica/Calanthe_sylvatica_binary.tif") +
  # rast("Output/Maxent_models/Callilepis_laureola/Callilepis_laureola_binary.tif") +
  # rast("Output/Maxent_models/Calodendrum_capense/Calodendrum_capense_binary.tif")
pred_sum_4deg = 
  app(
    rast(paste0("Output/Maxent_models/",spp_files,"/",spp_files,"_binary_4.0deg_fullExtent.tif")),
    "sum", na.rm = T)
  # rast("Output/Maxent_models/Calanthe_sylvatica/Calanthe_sylvatica_binary_4.0deg_fullExtent.tif") +
  # rast("Output/Maxent_models/Callilepis_laureola/Callilepis_laureola_binary_4.0deg_fullExtent.tif") +
  # rast("Output/Maxent_models/Calodendrum_capense/Calodendrum_capense_binary_4.0deg_fullExtent.tif")


gg_rich_bsl = fn_rich_map(pred_rich = pred_sum_bsl)
gg_rich_4deg = fn_rich_map(pred_rich = pred_sum_4deg)


gg_bsl_4deg = plot_grid(gg_bsl1, gg_4deg1, 
                        gg_bsl2, gg_4deg2, 
                        gg_bsl3, gg_4deg3, 
                        gg_rich_bsl, gg_rich_4deg,
                        rel_heights = c(1,1,1,1.45),
                        ncol = 2, align = "v", axis = "lr") + bgcolor("white")

ggsave(gg_bsl_4deg, filename = "Reports/Fig_Example_bsl_4deg_binary.png", 
       device = "png",
       width = 12, height = 16, units = 'cm')



#Calculate change in richness
pred_chg = pred_sum_4deg - pred_sum_bsl
pred_chg = (pred_chg - minmax(pred_chg)[1]) / (minmax(pred_chg)[2] - minmax(pred_chg)[1])

pred_chg_df = as.data.frame(pred_chg, xy = T) #Convert binary raster to data.frame for ggplot
names(pred_chg_df)[3] = 'layer'

gg_chg_map = ggplot() +
  geom_raster(data = pred_chg_df, aes(x = x, y = y, fill = layer)) +
  scale_fill_gradient2(low = '#a6611a', mid = '#f5f5f5', high = '#018571', 
                       midpoint = 0.5, na.value = "transparent",
                       name = "Relativised change in richness") +
  borders(colour = "black", linewidth = 0.1) +
  coord_sf(datum=st_crs(3857), expand = FALSE, xlim = ext(env_stack)[1:2], ylim = ext(env_stack)[3:4]) +
  theme_bw() +
  theme(text = element_text(colour = "black"),
        panel.grid.major = element_blank(),
        panel.grid.minor = element_blank(),
        plot.margin = ggplot2::margin(6, 6, 6, 6, "pt"),
        legend.position = "bottom",
        legend.text = element_text(size = 10, colour = "black"),
        legend.title = element_text(size = 12, colour = "black"),
        strip.text = element_text(size = 12, colour = "black"),
        axis.ticks.y = element_line(linewidth=0.2),
        axis.ticks.x.bottom = element_line(linewidth=0.2),
        axis.text = element_text(size = 10, colour = "black"),
        axis.text.y = element_text(angle = 0, hjust = 0.5)) +
  labs(x = NULL, y = NULL, title = "Restoration persistence under 4 deg warming")
gg_chg_map
ggsave(gg_chg_map, filename = "Reports/Fig_Example_Restoration_Change.png", device = "png",
       width = 12, height = 12, units = 'cm')
