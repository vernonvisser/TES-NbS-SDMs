#!/bin/bash
# Update system packages
sudo apt update && sudo apt install -y \
    r-base r-base-dev \
    libcurl4-openssl-dev libxml2-dev libssl-dev \
    gdal-bin libgdal-dev libgeos-dev libproj-dev libudunits2-dev

# Install required R packages
Rscript -e "install.packages(c('tidyverse', 'terra', 'sf', 'covsel', 'blockCV', 'maxnet', 'raster'), repos='https://cloud.r-project.org', lib = "/usr/local/lib/R/site-library")"