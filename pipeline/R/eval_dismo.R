evalu8 <- function(p, a, tr)  #, model, x, tr
{
  # if (!missing(x)) {
  #   p <- predict(model, data.frame(extract(x, p)), ...)
  #   a <- predict(model, data.frame(extract(x, a)), ...)
  # }
  # else if (is.vector(p) & is.vector(a)) {
  # }
  # else {
  #   p <- predict(model, data.frame(p), ...)
  #   a <- predict(model, data.frame(a), ...)
  # }
  p <- stats::na.omit(p)
  a <- stats::na.omit(a)
  np <- length(p)
  na <- length(a)
  if (na == 0 | np == 0) {
    stop("cannot evaluate a model without absence and presence data that are not NA")
  }
  if (missing(tr)) {
    if (length(p) > 1000) {
      tr <- as.vector(quantile(p, 0:1000/1000))
    }
    else {
      tr <- p
    }
    if (length(a) > 1000) {
      tr <- c(tr, as.vector(quantile(a, 0:1000/1000)))
    }
    else {
      tr <- c(tr, a)
    }
    tr <- sort(unique(round(tr, 8)))
    tr <- c(tr - 1e-04, tr[length(tr)] + c(0, 1e-04))
  }
  else {
    tr <- sort(as.vector(tr))
  }
  N <- na + np
  # xc <- new("ModelEvaluation")
  xc <- list()
  xc = c(xc, presence = list(p))
  xc = c(xc, absence = list(a))
  R <- sum(rank(c(p, a))[1:np]) - (np * (np + 1)/2)
  xc = c(xc, auc = list(R/(as.numeric(na) * as.numeric(np))))
  cr <- try(cor.test(c(p, a), c(rep(1, length(p)), rep(0, length(a)))), 
            silent = TRUE)
  if (!inherits(cr, "try-error")) {
    xc = c(xc, cor = list(cr$estimate))
    xc = c(xc, pcor = list(cr$p.value))
  }
  res <- matrix(ncol = 4, nrow = length(tr))
  colnames(res) <- c("tp", "fp", "fn", "tn")
  xc = c(xc, t = list(tr))
  for (i in 1:length(tr)) {
    res[i, 1] <- length(p[p >= tr[i]])
    res[i, 2] <- length(a[a >= tr[i]])
    res[i, 3] <- length(p[p < tr[i]])
    res[i, 4] <- length(a[a < tr[i]])
  }
  xc = c(xc, confusion = list(res))
  a = res[, 1]
  b = res[, 2]
  c = res[, 3]
  d = res[, 4]
  xc = c(xc, np = list(as.integer(np)))
  xc = c(xc, na = list(as.integer(na)))
  xc = c(xc, prevalence = list((a + c)/N))
  xc = c(xc, ODP = list((b + d)/N))
  xc = c(xc, CCR = list((a + d)/N))
  xc = c(xc, TPR = list(a/(a + c)))
  xc = c(xc, TNR = list(d/(b + d)))
  xc = c(xc, FPR = list(b/(b + d)))
  xc = c(xc, FNR = list(c/(a + c)))
  xc = c(xc, PPP = list(a/(a + b)))
  xc = c(xc, NPP = list(d/(c + d)))
  xc = c(xc, MCR = list((b + c)/N))
  xc = c(xc, OR = list((a * d)/(c * b)))
  prA = (a + d)/N
  prY = (a + b)/N * (a + c)/N
  prN = (c + d)/N * (b + d)/N
  prE = prY + prN
  xc = c(xc, kappa = list((prA - prE)/(1 - prE)))
  return(xc)
  
  # xc$presence = p
  # xc@absence = a
  # R <- sum(rank(c(p, a))[1:np]) - (np * (np + 1)/2)
  # xc@auc <- R/(as.numeric(na) * as.numeric(np))
  # cr <- try(cor.test(c(p, a), c(rep(1, length(p)), rep(0, length(a)))), 
  #           silent = TRUE)
  # if (!inherits(cr, "try-error")) {
  #   xc@cor <- cr$estimate
  #   xc@pcor <- cr$p.value
  # }
  # res <- matrix(ncol = 4, nrow = length(tr))
  # colnames(res) <- c("tp", "fp", "fn", "tn")
  # xc@t <- tr
  # for (i in 1:length(tr)) {
  #   res[i, 1] <- length(p[p >= tr[i]])
  #   res[i, 2] <- length(a[a >= tr[i]])
  #   res[i, 3] <- length(p[p < tr[i]])
  #   res[i, 4] <- length(a[a < tr[i]])
  # }
  # xc@confusion = res
  # a = res[, 1]
  # b = res[, 2]
  # c = res[, 3]
  # d = res[, 4]
  # xc@np <- as.integer(np)
  # xc@na <- as.integer(na)
  # xc@prevalence = (a + c)/N
  # xc@ODP = (b + d)/N
  # xc@CCR = (a + d)/N
  # xc@TPR = a/(a + c)
  # xc@TNR = d/(b + d)
  # xc@FPR = b/(b + d)
  # xc@FNR = c/(a + c)
  # xc@PPP = a/(a + b)
  # xc@NPP = d/(c + d)
  # xc@MCR = (b + c)/N
  # xc@OR = (a * d)/(c * b)
  # prA = (a + d)/N
  # prY = (a + b)/N * (a + c)/N
  # prN = (c + d)/N * (b + d)/N
  # prE = prY + prN
  # xc@kappa = (prA - prE)/(1 - prE)
  # return(xc)
}


# if (!isGeneric("threshold")) {
#   setGeneric("threshold", function(x, ...)
#     standardGeneric("threshold"))
# }

# setMethod('threshold', signature(x='ModelEvaluation'),
threshold <- 
          function(x, stat='', sensitivity=0.9) {
            r <- list()
            # maximum kappa
            r$kappa <- x$t[which.max(x$kappa)]
            # maximum sum of the sensitivity (true positive rate) and specificity (true negative rate)
            r$spec_sens <- x$t[which.max(x$TPR + x$TNR)]
            # no omission
            r$no_omission <- x$t[max(which(x$confusion[, 'fn'] == 0))]
            # etc
            
            
            # Suggestions by Diego Nieto-Lugilde		
            # equal prevalence
            r$prevalence = x$t[which.min(abs(x$t - x$prevalence[1]))] 
            # equal sensitivity and specificity
            r$equal_sens_spec <- x$t[which.min(abs(x$TPR - x$TNR))]
            # fixed sensitivity
            r$sensitivity <- x$t[which.min(x$TPR > sensitivity)]
            
            # etc		
            
            r <- data.frame(r)
            rownames(r) <- 'thresholds'
            if (stat != '') {
              stopifnot (stat %in% c('', 'kappa', 'spec_sens', 'no_omission',  'prevalence', 'equal_sens_spec', 'sensitivity')) 
              r[, stat]
            } else {
              r
            }
          }
# )



evalContBoyce <- function(
    pres,
    contrast,
    numBins = 101,
    binWidth = 0.1,
    presWeight = rep(1, length(pres)),
    contrastWeight = rep(1, length(contrast)),
    autoWindow = TRUE,
    method = 'spearman',
    dropZeros = TRUE,
    graph = FALSE,
    table = FALSE,
    na.rm = FALSE,
    ...
) {
  
  # if all NAs
  if (all(is.na(pres)) | all(is.na(contrast)) | all(is.na(presWeight)) | all(is.na(contrastWeight))) return(NA)
  
  # catch errors
  if (binWidth > 1 | binWidth <= 0) stop('Argument "binWidth" must be between 0 and 1.')
  if (length(presWeight) != length(pres)) stop('You must have the same number of presence predictions and presence weights ("pres" and "presWeight").')
  if (length(contrastWeight) != length(contrast)) stop('You must have the same number of absence/background predictions and absence/background weights ("contrast" and "contrastWeight").')
  
  # # remove NAs
  # if (na.rm) {
  
  # cleanedPres <- omnibus::naOmitMulti(pres, presWeight)
  # pres <- cleanedPres[[1]]
  # presWeight <- cleanedPres[[2]]
  
  # cleanedContrast <- omnibus::naOmitMulti(contrast, contrastWeight)
  # contrast <- cleanedContrast[[1]]
  # contrastWeight <- cleanedContrast[[2]]
  
  # }
  
  # right hand side of each class (assumes max value is >0)
  lowest <- if (autoWindow) { min(c(pres, contrast), na.rm=na.rm) } else { 0 }
  highest <- if (autoWindow) { max(c(pres, contrast), na.rm=na.rm) + eps() } else { 1 + eps() }
  
  windowWidth <- binWidth * (highest - lowest)
  
  lows <- seq(lowest, highest - windowWidth, length.out=numBins)
  highs <- seq(lowest + windowWidth + eps(), highest, length.out=numBins)
  
  ##########
  ## MAIN ##
  ##########
  
  ## initiate variables to store predicted/expected (P/E) values
  freqPres <- freqContrast <- rep(NA, length(numBins))
  
  ### tally proportion of test presences/background sites in each class
  for (countClass in 1:numBins) {
    
    # number of presence predictions in this class
    presInBin <- pres >= lows[countClass] & pres < highs[countClass]
    presInBin <- presInBin * presWeight
    freqPres[countClass] <- sum(presInBin, na.rm=na.rm)
    
    # number of background predictions in this class
    bgInBin <- contrast >= lows[countClass] & contrast < highs[countClass]
    bgInBin <- bgInBin * contrastWeight
    freqContrast[countClass] <- sum(bgInBin, na.rm=na.rm)
    
  } # next predicted value class
  
  # mean bin prediction
  meanPred <- rowMeans(cbind(lows, highs))
  
  # add small number to each bin that has 0 background frequency but does have a presence frequency > 0
  if (any(freqPres > 0 & freqContrast == 0)) {
    smallValue <- min(0.5 * c(presWeight[presWeight > 0], contrastWeight[contrastWeight > 0]))
    freqContrast[freqPres > 0 & freqContrast == 0] <- smallValue
  }
  
  # remove classes with 0 presence frequency
  if (dropZeros && 0 %in% freqPres) {
    zeros <- which(freqPres == 0)
    meanPred[zeros] <- NA
    freqPres[zeros] <- NA
    freqContrast[zeros] <- NA
  }
  
  # remove classes with 0 background frequency
  if (any(0 %in% freqContrast)) {
    zeros <- which(freqContrast == 0)
    meanPred[zeros] <- NA
    freqPres[zeros] <- NA
    freqContrast[zeros] <- NA
  }
  
  P <- freqPres / sum(presWeight, na.rm=TRUE)
  E <- freqContrast / sum(contrastWeight, na.rm=TRUE)
  PE <- P / E
  
  # plot
  if (graph) {
    
    # to revert to previous graphical settings
    oldPar <- graphics::par(no.readonly = TRUE)
    on.exit(graphics::par(oldPar))
    
    graphics::par(mfrow=c(1, 2))
    lims <- c(0, max(P, E, na.rm=TRUE))
    plot(E, P, col='white', xlab='Expected', ylab='Predicted', main='P/E\nNumbered from lowest to highest class', xlim=lims, ylim=lims)
    graphics::text(E, P, labels=1:numBins, col=1:20)
    plot(meanPred, PE, type='l', xlab='Mean Prediction in Bin', ylab='P/E Ratio', main='CBI\nNumbered from lowest to highest class')
    graphics::text(meanPred, PE, labels=1:numBins, col='blue')
  }
  
  # remove NAs
  out <- naOmitMulti(meanPred, PE)
  meanPred <- out[[1]]
  PE <- out[[2]]
  
  # calculate continuous Boyce index (cbi)
  cbi <- stats::cor(x=meanPred, y=PE, method=method)
  
  if (table) {
    out <- list(
      table = data.frame(bin = 1:numBins, propPres = P, propExpected = E, PtoERatio = PE),
      cbi = cbi
    )
  } else {
    out <- cbi
  }
  
  out
  
}



naOmitMulti <- function(...) {
  
  x <- list(...)
  
  lengths <- sapply(x, length)
  if (all(lengths != min(lengths))) stop('All vectors must have the same length.')
  
  nas <- lapply(x, FUN=function(u) which(is.na(u)))
  nas <- unlist(nas)
  if (length(nas) > 0) {
    
    nas <- unique(nas)
    for (i in seq_along(x)) x[[i]] <- x[[i]][-nas]
    
  }
  
  if (length(x) == 1) x <- unlist(x)
  
  x
  
}


eps <- function() .Machine$double.eps

