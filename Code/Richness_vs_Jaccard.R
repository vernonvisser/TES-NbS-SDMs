#**********************************************************************
#### Create plot of richness/richness change vs turnover (Jaccard) ####
#**********************************************************************

#pacman allows easy load/install of packages 
if(!"pacman" %in% installed.packages()) install.packages("pacman")

#Load (and install) packages
pacman::p_load(tidyverse, terra)

#Get NbS scenarios list
nbs_scenarios = read.csv('Output/Species_list/Species_list_scenarios.csv')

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

get_rich_jacc_dat = function(nbs_type, temp){
  rast_rich_bsl_pth = paste0("Output/Rasters_for_figures/pred_",nbs_type,"_1deg.tif")
  #Get richness maps
  rast_rich_path = paste0("Output/Rasters_for_figures/pred_",nbs_type,"_",temp,"deg.tif")
  #Get turnover (Jaccard) maps
  rast_jacc_path = paste0("Output/Rasters_for_figures/jaccard_",nbs_type,"_1_to_",
                          temp,"_deg.tif")
  
  rast_rich_bsl = rast(rast_rich_bsl_pth)
  
  rast_rich = rast(rast_rich_path)
  
  rast_jacc = rast(rast_jacc_path)
  
  plot_dat = data.frame(
    nbs_type = nbs_type,
    rich = unname(values(rast_rich)),
    rich_chg = unname(values(rast_rich) - values(rast_rich_bsl)),
    jacc = unname(values(rast_jacc))
  ) %>%
    drop_na() %>%
    mutate(rich_scaled = rich / max(rich))
  
  return(plot_dat)
}


plot_dat_agrofor = get_rich_jacc_dat(nbs_type = "agrofor", temp = "2.0")

plot_dat_afforest = get_rich_jacc_dat(nbs_type = "afforest", temp = "2.0")

plot_dat_restor = get_rich_jacc_dat(nbs_type = "restor", temp = "2.0")

# ggplot(plot_dat_agrofor) +
#   geom_point(aes(rich_chg, jacc, size = rich_scaled, colour = rich), width = 0.1, alpha = 0.1) +
#   scale_size_continuous(range = c(0.5, 3))


plot_dat = plot_dat_agrofor %>%
  bind_rows(plot_dat_afforest, plot_dat_restor)


ggplot(plot_dat) +
  geom_point(aes(rich_chg, jacc, size = rich_scaled, colour = rich_scaled), alpha = 0.1) +
  facet_wrap(~nbs_type, scales = 'free_x') +
  scale_colour_viridis_c() +
  scale_size_continuous(range = c(0.1, 2))


ggplot(plot_dat) +
  geom_point(aes(rich, jacc, size = jacc, colour = rich_chg), alpha = 0.1) +
  scale_colour_viridis_c() +
  facet_wrap(~nbs_type) +
  scale_size_continuous(range = c(0.1, 2))
