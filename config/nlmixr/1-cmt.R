library(nlmixr2)
library(rxode2)
library(units)

set.seed(123)
rxSetSeed(123)


# model definition --------------------------------------------------------


# model with IIV # OMEGA BLOCK HARDCODED TO SCENARIO 00000 !!!!!
mod_IIV <- function() {
  
  ########### PART 1: INITIALS
  
  # initial parameters - parameter values to simulate (or initials for model fitting)
  ini({ 
    
    ## PK model parameters
    
    # inter-individual variability
    eta.cl + eta.v ~ c(0.2506,
                       0.0186, 0.0309) ## cov(eta.cl, eta.v), var(eta.v)
    
  })
  
  ########### PART 2: MODEL
  
  model({
    
    # model parameter definition
    CL <- ICL * exp(eta.cl)
    V <- IV * exp(eta.v)
    
    # ODEs
    d/dt(central) <- -(CL/V)*central
    
    # concentration definition
    c1 <- central/V
    
  })
  
}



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
    
    # Analytical solution for 1-compartment model
    # (Automatically handles dosing from the event table and divides by V)
    c1 <- linCmt() 
    
  })
  
}

# check that everything was parsed properly
#rxode2(mod_no_IIV)

