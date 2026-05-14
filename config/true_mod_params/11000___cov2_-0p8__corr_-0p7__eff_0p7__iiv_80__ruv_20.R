scenario_no <- '11000___cov2_-0p8__corr_-0p7__eff_0p7__iiv_80__ruv_20'
scenario_description <- 'cov2_-0p8__corr_-0p7__eff_0p7__iiv_80__ruv_20'
base_model_file <- '00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20.R'

# Define scenario description
# variables that are different from the reference scenario 000_base.R

# Definition of true PK parameters
CL_median <- 4 # L/h
VC_median <- 40 # L



# distribution of CL and VC
PK_dist <- "lognorm" # "norm" for normal distribution and "lognorm" for log-normal distribution


# IIV in PK parameters
CL_spread <- 80 # CV% for lognorm or sd for norm
VC_spread <- 20 # CV% for lognorm or sd for norm
CL_VC_corr <- 0.4


# distribution of covariates (defined for normal dist, but if log-normal is chosen it will be converted afterwards)

# COV2 will be missing for all subjects
#appropriate_COV2_dis = TRUE # if FALSE, distribution in the code will be different from the one in the simulation
COV2_dist <- "norm" # "norm" for normal distribution and "lognorm" for log-normal distribution
COV2_center <- 70 # mean for normal distribution, median for log-normal distribution
COV2_spread <- 25 # sd for normal distribution, CV for log-normal
# value so +/- 2sd covers 95% of population (if normal dist is chosen it will be double-checked that the values below 0 are not simulated)
# (also the boundary of 0 will be set during simulation)

# value of COV2 that will be missing (number of standard deviations away from the mean)
COV2_missing_val <- -0.8 # (e.g. 0 for mean, -2 for -2 SD, 1.5 for +1.5 SD)

COV1_dist <- "norm" # "norm" for normal distribution and "lognorm" for log-normal distribution
COV1_center <- 50
COV1_spread <- 10


# correlations between covariates and PK parameters - assuming linear relationship
COV1_COV2_corr <- -0.7

COV2_CL_corr <- 0.7
COV2_VC_corr <- 0.4

COV1_VC_corr <- -0.4 
COV1_CL_corr <- -0.3



# proportional RUV for PK observations
RUV_PK_cv <- 20 # %, CV

# additive RUV for covariate two (that will be missing)
RUV_COV2_sigma <- "0.0000001 FIX" # SD
