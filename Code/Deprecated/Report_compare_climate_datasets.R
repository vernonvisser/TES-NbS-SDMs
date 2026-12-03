library(ggplot2)
library(dplyr)

#Get spp names from directory names
sppDir = list.files("Output/Maxent_models/WClim2.5min")

#Get AUC values for each species for each environmental dataset
aucDat = data.frame(
  env = rep(c('WClim2.5min','E2O','WClim15min'), each = 10),
  species = rep(sppDir, 3),
  auc = NA)
for(r in 1:nrow(aucDat)){
  resultsRP = read.csv(paste0("Output/Maxent_models/",aucDat$env[r],"/",aucDat$species[r],"/resultsRP.csv"))
  aucDat$auc[r] = resultsRP$aucMean[which(resultsRP$aucMean==max(resultsRP$aucMean))[1]]
}

aucDat$env = factor(aucDat$env, levels = c('WClim2.5min','WClim15min','E2O'))
aucDat = aucDat %>% arrange(env)


(ggAUCs = ggplot(aucDat, aes(x = env, y = auc, colour = species, group = species)) +
  geom_point() +
  geom_line() +
  scale_colour_discrete(name = "Species") +
  theme_bw() +
  theme(panel.grid.major = element_blank(),
        panel.grid.minor = element_blank(),
        strip.text = element_text(size = 12, colour = "black"),
        axis.text = element_text(size = 10, colour = "black")) +
  labs(x = NULL, y = "AUC"))


library(ggpubr)

ggRast = function(rastDir, legPos){
  predEns = raster(rastDir)
  #Plot predicted distribution to png
  predEns_df = as.data.frame(predEns, xy = T)
  names(predEns_df)[3] = 'layer'
  ggplot() +
    geom_raster(data = predEns_df, aes(x = x, y = y, fill = layer)) +
    scale_fill_gradientn(colours = c('#2c7bb6','#2c7bb6','#abd9e9','#fdae61','#d7191c'), na.value = "transparent",
                         name='Suitability', limits=c(0,1), breaks=c(0.25,0.5,0.75)) +
    guides(fill = guide_colourbar(title.hjust = 0.5, title.position='top')) +
    borders(colour = "black", size = 0.1) +
    coord_quickmap(expand = FALSE, xlim = extent(predEns)[1:2], ylim = extent(predEns)[3:4]) +
    theme_bw() +
    theme(text = element_text(colour = "black"),
          panel.grid.major = element_blank(),
          panel.grid.minor = element_blank(),
          plot.margin = ggplot2::margin(0, 0, 0, 3, "pt"),
          legend.position = legPos,
          legend.text = element_text(size = 10, colour = "black"),
          legend.title = element_text(size = 12, colour = "black"),
          plot.background = element_blank(),
          strip.text = element_text(size = 12, colour = "black"),
          axis.ticks.y = element_line(size=0.2),
          axis.ticks.x.bottom = element_blank(),
          axis.text = element_blank()) +
    labs(x = NULL, y = NULL)
}
ggPradWC2.5 = ggRast("Output/Maxent_models/WClim2.5min/Pinus_radiata/Pinus_radiata_regParam1_ensemble.tif",
                     legPos = "none")
ggPradWC15 = ggRast("Output/Maxent_models/WClim15min/Pinus_radiata/Pinus_radiata_regParam1_ensemble.tif",
                     legPos = "none")
ggPradE2O = ggRast("Output/Maxent_models/E2O/Pinus_radiata/Pinus_radiata_regParam1_ensemble.tif",
                    legPos = "right")
ggVkarWC2.5 = ggRast("Output/Maxent_models/WClim2.5min/Vachellia_karroo/Vachellia_karroo_regParam1_ensemble.tif",
                     legPos = "none")
ggVkarWC15 = ggRast("Output/Maxent_models/WClim15min/Vachellia_karroo/Vachellia_karroo_regParam6_ensemble.tif",
                    legPos = "none")
ggVkarE2O = ggRast("Output/Maxent_models/E2O/Vachellia_karroo/Vachellia_karroo_regParam21_ensemble.tif",
                   legPos = "right")

toprow = ggarrange(ggAUCs, labels = "a")
bottomrow = ggarrange(ggPradWC2.5, ggPradWC15, ggPradE2O,
                      ggVkarWC2.5, ggVkarWC15, ggVkarE2O,
                      ncol = 3, nrow = 2, labels  = c("b","c","d","e","f","g"), 
                      label.x = 0.03, label.y = 0.25, widths = c(0.635,0.635,1))
ggall = ggarrange(toprow, bottomrow, nrow = 2)

ggsave(ggall, filename = "EnvDataSourceComparison.png", device = "png",
       width = 16, height = 16, units = 'cm')

