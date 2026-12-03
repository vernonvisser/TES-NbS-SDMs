sampleRast <- function(x, n, adjArea = TRUE, replace = TRUE, prob = TRUE) {
  
  if (!inherits(x, 'SpatRaster')) x <- terra::rast(x)
  val <- as.vector(x)
  
  # adjust probabilities for cell area and/or cell values
  if (adjArea) {
    
    areas <- terra::cellSize(x, mask=TRUE)
    areas <- areas * (x * 0 + 1) # because "mask" argument does not work as documented 2021-12-26
    
    areas <- as.vector(areas)
    prob <- if (prob) {
      val * areas
    } else {
      areas
    }
    
  } else if (!adjArea & prob) {
    
    if (any(val < 0, na.rm=TRUE)) stop('Some probabilities are < 0.')
    prob <- val
    
  } else if (!adjArea & !prob) {
    
    prob <- rep(1, length(val))
    
  }
  
  cellNum <- 1:terra::ncell(x)
  cellNum <- cellNum[!is.na(val)]
  prob <- prob[!is.na(val)]
  
  # centers of cell
  sites <- sample(cellNum, size=n, replace=replace, prob=prob)
  xy <- terra::xyFromCell(x, sites)
  
  # move within cells
  from <- -0.5 * terra::res(x)[1]
  to <- 0.5 * terra::res(x)[1]
  rands1 <- stats::runif(n, from, to)
  from <- -0.5 * terra::res(x)[2]
  to <- 0.5 * terra::res(x)[2]
  rands2 <- stats::runif(n, from, to)
  
  xy[ , 'x'] <- xy[ , 'x'] + rands1
  xy[ , 'y'] <- xy[ , 'y'] + rands2
  
  return(xy)
  
}