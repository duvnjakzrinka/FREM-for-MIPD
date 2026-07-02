library(nlmixr2)
library(rxode2)
library(units)

set.seed(123)
rxSetSeed(123)

# model definition --------------------------------------------------------

mod_no_IIV <- function() {
  
  ########### PART 1: INITIALS
  # initial parameters - parameter values to simulate (or initials for model fitting)
  ini({ 
  })
  
  ########### PART 2: MODEL
  model({
    # model parameter definition
    CL <- ICL
    V <- IV
    
    # Analytical solution for 1-compartment model automatically recognised
    c1 <- linCmt() 
  })
}

# check that everything was parsed properly
#rxode2(mod_no_IIV)
