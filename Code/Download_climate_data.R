#******************************************************************************************
#### Load (and install) packages #### 
#******************************************************************************************
if(!"devtools" %in% installed.packages()) install.packages("devtools")
if(!"pacman" %in% installed.packages()) install.packages("pacman")
pacman::p_load(tidyverse, rvest, httr, pbapply, stringi)

# #******************************************************************************************
# #### Read in inventories of climate scenarios #### 
# #******************************************************************************************
inventory_clim_rcp45 = read.csv('Data/Spatial/Nbs-climate-data/inventory_clim_rcp45.csv') #Monthly means
inventory_clim_rcp85 = read.csv('Data/Spatial/Nbs-climate-data/inventory_clim_rcp85.csv') #Monthly means
# inventory_yearmean_rcp45 = read.csv('Data/Spatial/Nbs-climate-data/inventory_yearmean_rcp45.csv') #Year means
# inventory_yearmean_rcp85 = read.csv('Data/Spatial/Nbs-climate-data/inventory_yearmean_rcp85.csv') #Year means
# 
# #******************************************************************************************
# #### Keep only scenarios for which there is data for all necessary variables #### 
# #******************************************************************************************
names(inventory_clim_rcp45)
# names(inventory_yearmean_rcp45)

# clim rcp45
inventory_clim_rcp45_1.0 = inventory_clim_rcp45 %>%
  filter(if_all(X1.0.tasmax:X1.0.pr, ~ !is.na(.x)))
inventory_clim_rcp45_1.5 = inventory_clim_rcp45 %>%
  filter(if_all(X1.5.tasmax:X1.5.pr, ~ !is.na(.x)))
inventory_clim_rcp45_2.0 = inventory_clim_rcp45 %>%
  filter(if_all(X2.0.tasmax:X2.0.pr, ~ !is.na(.x)))
inventory_clim_rcp45_3.0 = inventory_clim_rcp45 %>%
  filter(if_all(X3.0.tasmax:X3.0.pr, ~ !is.na(.x)))
inventory_clim_rcp45_4.0 = inventory_clim_rcp45 %>%
  filter(if_all(X4.0.tasmax:X4.0.pr, ~ !is.na(.x)))

# clim rcp85
inventory_clim_rcp85_1.0 = inventory_clim_rcp85 %>%
  filter(if_all(X1.0.tasmax:X1.0.pr, ~ !is.na(.x)))
inventory_clim_rcp85_1.5 = inventory_clim_rcp85 %>%
  filter(if_all(X1.5.tasmax:X1.5.pr, ~ !is.na(.x)))
inventory_clim_rcp85_2.0 = inventory_clim_rcp85 %>%
  filter(if_all(X2.0.tasmax:X2.0.pr, ~ !is.na(.x)))
inventory_clim_rcp85_3.0 = inventory_clim_rcp85 %>%
  filter(if_all(X3.0.tasmax:X3.0.pr, ~ !is.na(.x)))
inventory_clim_rcp85_4.0 = inventory_clim_rcp85 %>%
  filter(if_all(X4.0.tasmax:X4.0.pr, ~ !is.na(.x)))
# 
# # yearmean rcp45
# inventory_yearmean_rcp45_1.0 = inventory_yearmean_rcp45 %>%
#   filter(if_all(X1.0.tas:X1.0.pr, ~ !is.na(.x)))
# inventory_yearmean_rcp45_1.5 = inventory_yearmean_rcp45 %>%
#   filter(if_all(X1.5.tas:X1.5.pr, ~ !is.na(.x)))
# inventory_yearmean_rcp45_2.0 = inventory_yearmean_rcp45 %>%
#   filter(if_all(X2.0.tas:X2.0.pr, ~ !is.na(.x)))
# inventory_yearmean_rcp45_3.0 = inventory_yearmean_rcp45 %>%
#   filter(if_all(X3.0.tas:X3.0.pr, ~ !is.na(.x)))
# inventory_yearmean_rcp45_4.0 = inventory_yearmean_rcp45 %>%
#   filter(if_all(X4.0.tas:X4.0.pr, ~ !is.na(.x)))
# 
# # yearmean rcp85
# inventory_yearmean_rcp85_1.0 = inventory_yearmean_rcp85 %>%
#   filter(if_all(X1.0.tas:X1.0.pr, ~ !is.na(.x)))
# inventory_yearmean_rcp85_1.5 = inventory_yearmean_rcp85 %>%
#   filter(if_all(X1.5.tas:X1.5.pr, ~ !is.na(.x)))
# inventory_yearmean_rcp85_2.0 = inventory_yearmean_rcp85 %>%
#   filter(if_all(X2.0.tas:X2.0.pr, ~ !is.na(.x)))
# inventory_yearmean_rcp85_3.0 = inventory_yearmean_rcp85 %>%
#   filter(if_all(X3.0.tas:X3.0.pr, ~ !is.na(.x)))
# inventory_yearmean_rcp85_4.0 = inventory_yearmean_rcp85 %>%
#   filter(if_all(X4.0.tas:X4.0.pr, ~ !is.na(.x)))
# 
# # Check that variables are available for both climatology and yearmean
# inventory_clim_rcp45_1.0 = inventory_clim_rcp45_1.0[
#   inventory_clim_rcp45_1.0$X %in% inventory_yearmean_rcp45_1.0$X,]
# inventory_clim_rcp45_1.5 = inventory_clim_rcp45_1.5[
#   inventory_clim_rcp45_1.5$X %in% inventory_yearmean_rcp45_1.5$X,]
# inventory_clim_rcp45_2.0 = inventory_clim_rcp45_2.0[
#   inventory_clim_rcp45_2.0$X %in% inventory_yearmean_rcp45_2.0$X,]
# inventory_clim_rcp45_3.0 = inventory_clim_rcp45_3.0[
#   inventory_clim_rcp45_3.0$X %in% inventory_yearmean_rcp45_3.0$X]
# inventory_clim_rcp45_4.0 = inventory_clim_rcp45_4.0[
#   inventory_clim_rcp45_4.0$X %in% inventory_yearmean_rcp45_4.0$X,]
# inventory_clim_rcp85_1.0 = inventory_clim_rcp85_1.0[
#   inventory_clim_rcp85_1.0$X %in% inventory_yearmean_rcp85_1.0$X,]
# inventory_clim_rcp85_1.5 = inventory_clim_rcp85_1.5[
#   inventory_clim_rcp85_1.5$X %in% inventory_yearmean_rcp85_1.5$X,]
# inventory_clim_rcp85_2.0 = inventory_clim_rcp85_2.0[
#   inventory_clim_rcp85_2.0$X %in% inventory_yearmean_rcp85_2.0$X,]
# inventory_clim_rcp85_3.0 = inventory_clim_rcp85_3.0[
#   inventory_clim_rcp85_3.0$X %in% inventory_yearmean_rcp85_3.0$X,]
# inventory_clim_rcp85_4.0 = inventory_clim_rcp85_4.0[
#   inventory_clim_rcp85_4.0$X %in% inventory_yearmean_rcp85_4.0$X,]
# 
#******************************************************************************************
#### Collate list of common scenarios available across all inventories ####
#******************************************************************************************
scenarios_dat = data.frame(
  scenario = c(inventory_clim_rcp45_1.0$X,
               inventory_clim_rcp45_1.5$X,
               inventory_clim_rcp45_2.0$X,
               inventory_clim_rcp45_3.0$X,
               inventory_clim_rcp45_4.0$X,
               inventory_clim_rcp85_1.0$X,
               inventory_clim_rcp85_1.5$X,
               inventory_clim_rcp85_2.0$X,
               inventory_clim_rcp85_3.0$X,
               inventory_clim_rcp85_4.0$X),
  rcp = c(rep('rcp45', nrow(inventory_clim_rcp45_1.0)),
          rep('rcp45', nrow(inventory_clim_rcp45_1.5)),
          rep('rcp45', nrow(inventory_clim_rcp45_2.0)),
          rep('rcp45', nrow(inventory_clim_rcp45_3.0)),
          rep('rcp45', nrow(inventory_clim_rcp45_4.0)),
          rep('rcp85', nrow(inventory_clim_rcp85_1.0)),
          rep('rcp85', nrow(inventory_clim_rcp85_1.5)),
          rep('rcp85', nrow(inventory_clim_rcp85_2.0)),
          rep('rcp85', nrow(inventory_clim_rcp85_3.0)),
          rep('rcp85', nrow(inventory_clim_rcp85_4.0))),
  deg = c(rep('1.0', nrow(inventory_clim_rcp45_1.0)),
          rep('1.5', nrow(inventory_clim_rcp45_1.5)),
          rep('2.0', nrow(inventory_clim_rcp45_2.0)),
          rep('3.0', nrow(inventory_clim_rcp45_3.0)),
          rep('4.0', nrow(inventory_clim_rcp45_4.0)),
          rep('1.0', nrow(inventory_clim_rcp85_1.0)),
          rep('1.5', nrow(inventory_clim_rcp85_1.5)),
          rep('2.0', nrow(inventory_clim_rcp85_2.0)),
          rep('3.0', nrow(inventory_clim_rcp85_3.0)),
          rep('4.0', nrow(inventory_clim_rcp85_4.0)))
)

scenarios_dat = scenarios_dat %>%
  arrange(scenario, rcp,deg) #179 rows

# Get names of global and regional models
# Use gsub to match and insert a special delimiter after ".r2" or ".v1"
scenarios_dat$scenario_split = gsub("(\\.r2|\\.v1|\\.v2)", "\\1#", scenarios_dat$scenario)
# Now split at the newly inserted '#' symbol
scenarios_split = strsplit(scenarios_dat$scenario_split, "#-")
# Convert the list back to a data frame
scenarios_df = do.call(rbind, lapply(scenarios_split, rbind))
colnames(scenarios_df) <- c("global_model", "regional_model")
# Add the global and regional model names back to scenarios_dat
scenarios_dat = scenarios_dat %>% bind_cols(scenarios_df) %>%
  dplyr::select(scenario, global_model, regional_model, rcp, deg)


write.csv(scenarios_dat,
          'Data/Spatial/Nbs-climate-data/scenarios_to_model.csv', row.names = F)


#******************************************************************************************
#### Download files #### 
#******************************************************************************************
# Create directories
rcps = c('rcp45', 'rcp85')
degs = c('1.0','1.5','2.0','3.0','4.0')
vars_month = c("PRCPTOT","TN","TX")
vars_year = c('CDD','CWD','PRCPTOT','R10mm','R20mm','R50mm','Rx1day','Rx5day',
              'SDII','TG','TN','TNn','TX','TXx','huss','pet-tho','ps','rlds',
              'rsds','sfcWind')
dir.create("Data/Spatial/Nbs-climate-data/month/")
dir.create("Data/Spatial/Nbs-climate-data/year/")
scenario_dirs = list.dirs(path = 'Data/Spatial/Nbs-climate-data/month/', recursive = T)
for(d in degs){
  if(!paste0("Data/Spatial/Nbs-climate-data/month/",d) %in% scenario_dirs){
    dir.create(paste0("Data/Spatial/Nbs-climate-data/month/",d))}
  for(v in vars_month){
    if(!paste0("Data/Spatial/Nbs-climate-data/month/",d,"/",v) %in% scenario_dirs){
      dir.create(paste0("Data/Spatial/Nbs-climate-data/month/",d,"/",v))}
  }
}
scenario_dirs = list.dirs(path = 'Data/Spatial/Nbs-climate-data/year/', recursive = T)
for(d in degs){
  if(!paste0("Data/Spatial/Nbs-climate-data/year/",d) %in% scenario_dirs){
    dir.create(paste0("Data/Spatial/Nbs-climate-data/year/",d))}
  for(v in vars_year){
    if(!paste0("Data/Spatial/Nbs-climate-data/year/",d,"/",v) %in% scenario_dirs){
      dir.create(paste0("Data/Spatial/Nbs-climate-data/year/",d,"/",v))}
  }
}



# Download climatology (monthly) files for each rcp and degs (only for PRCPTOT, TN (tmin) and TX (tmax))
for(d in degs){
  for(v in c("PRCPTOT","TN","TX")){
    URL <- paste0("https://web.csag.uct.ac.za/~wolski/water-towers/cordex-biascorrected/gwl/climatology/",
                  d,"/",v,"/mon/")
    
    pg <- read_html(URL)
    nc_files = grep(".nc", html_attr(html_nodes(pg, "a[href]"), "href"), value=TRUE)
    
    invisible(pbsapply(nc_files, function(nc_file) {
      GET(URL %s+% nc_file, write_disk(
        paste0("Data/Spatial/Nbs-climate-data/month/",d,"/",v,"/",nc_file),
        overwrite = T
      ))}))
  }
}


# Download annual mean (year) files for each rcp and degs (for all climate vars)
for(d in degs){
  for(v in c('CDD','CWD','PRCPTOT','R10mm','R20mm','R50mm','Rx1day','Rx5day',
             'SDII','TG','TN','TNn','TX','TXx','huss','pet-tho','ps','rlds',
             'rsds','sfcWind')){ #"huss","pr","ps","rlds","rsds","sfcWind","tas","tasmax","tasmin"
    URL <- paste0("https://web.csag.uct.ac.za/~wolski/water-towers/cordex-biascorrected/gwl/climatology/",
                  d,"/",v,"/year/")
    
    pg <- read_html(URL)
    nc_files = grep(".nc", html_attr(html_nodes(pg, "a[href]"), "href"), value=TRUE)
    
    invisible(pbsapply(nc_files, function(nc_file) {
      GET(URL %s+% nc_file, write_disk(
        paste0("Data/Spatial/Nbs-climate-data/year/",d,"/",v,"/",nc_file),
        overwrite = T
      ))}))
  }
}

