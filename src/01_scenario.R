# Scenario definition.
# Computes multivariate normal parameters, sets up conditional covariance matrices,
# generates scaffold datasets, and produces NONMEM model files (.mod).

if (!exists("params")) {
  stop("This script expects a params list with scenario_source_file and design_source_file.")
}

library(here)
library(dplyr)
library(tidyr)
library(stringr)

source(here("src/utils_conversions.R"))
source(here("src/utils_replace_tokens.R"))
source(here(params$design_source_file))
source(here(params$scenario_source_file))

# Sigma conversion is used by NONMEM template token replacement.
RUV_PK_var <- trans_cv_to_var_simplified(RUV_PK_cv)

# Convert the scenario inputs into the variance-covariance objects used downstream.
if (PK_dist == "lognorm") {
  CL_var <- trans_cv_to_var(CL_spread)
  VC_var <- trans_cv_to_var(VC_spread)
  CL_mean <- 0
  VC_mean <- 0
} else {
  CL_var <- CL_spread^2
  VC_var <- VC_spread^2
  CL_mean <- CL_median
  VC_mean <- VC_median
}
CL_VC_cov <- trans_corr_to_cov(CL_VC_corr, CL_var, VC_var)

COV1_var <- ifelse(COV1_dist == "lognorm", trans_cv_to_var(COV1_spread), COV1_spread^2)
COV1_mean <- ifelse(COV1_dist == "lognorm", 0, COV1_center)

COV2_var <- ifelse(COV2_dist == "lognorm", trans_cv_to_var(COV2_spread), COV2_spread^2)
COV2_mean <- ifelse(COV2_dist == "lognorm", 0, COV2_center)

COV1_COV2_cov <- trans_corr_to_cov(COV1_COV2_corr, COV1_var, COV2_var)

if (COV2_dist == "lognorm") {
  COV2_log_shift <- COV2_missing_val * sqrt(COV2_var)
  COV2_missing_value <- COV2_center * exp(COV2_log_shift)
  COV2_known_val <- COV2_log_shift
} else {
  COV2_missing_value <- COV2_center + COV2_missing_val * sqrt(COV2_var)
  COV2_known_val <- COV2_missing_value
}

CL_COV1_cov <- trans_corr_to_cov(COV1_CL_corr, CL_var, COV1_var)
CL_COV2_cov <- trans_corr_to_cov(COV2_CL_corr, CL_var, COV2_var)
VC_COV1_cov <- trans_corr_to_cov(COV1_VC_corr, VC_var, COV1_var)
VC_COV2_cov <- trans_corr_to_cov(COV2_VC_corr, VC_var, COV2_var)

frem_means <- c(CL_mean, VC_mean, COV1_mean, COV2_mean)
names(frem_means) <- c("CL", "VC", "COV1", "COV2")

frem_matrix <- matrix(c(
  CL_var,      CL_VC_cov,   CL_COV1_cov,   CL_COV2_cov,
  CL_VC_cov,   VC_var,      VC_COV1_cov,   VC_COV2_cov,
  CL_COV1_cov, VC_COV1_cov, COV1_var,      COV1_COV2_cov,
  CL_COV2_cov, VC_COV2_cov, COV1_COV2_cov, COV2_var
), nrow = 4, byrow = TRUE)
colnames(frem_matrix) <- c("CL", "VC", "COV1", "COV2")
rownames(frem_matrix) <- colnames(frem_matrix)

FFEM <- compute_conditional_mvnorm(
  joint_mean = frem_means,
  joint_cov = frem_matrix,
  target_vars = c("CL", "VC"),
  known_vars = c("COV1", "COV2"),
  known_values = c("COV1" = frem_means[["COV1"]], "COV2" = frem_means[["COV2"]])
)

# These FFEM-derived quantities are required by template token replacement.
COV1_CL_effect <- as.numeric(FFEM$coefficients["CL", "COV1"])
COV1_VC_effect <- as.numeric(FFEM$coefficients["VC", "COV1"])
COV2_CL_effect <- as.numeric(FFEM$coefficients["CL", "COV2"])
COV2_VC_effect <- as.numeric(FFEM$coefficients["VC", "COV2"])
omega_block_fem <- paste(as.numeric(FFEM$conditional_cov[upper.tri(FFEM$conditional_cov, diag = TRUE)]), collapse = " ")

# Conditional distribution used by simulation template token replacement.
cond <- compute_conditional_mvnorm(
  joint_mean = frem_means,
  joint_cov = frem_matrix,
  target_vars = c("CL", "VC", "COV1"),
  known_vars = c("COV2"),
  known_values = c("COV2" = COV2_known_val)
)

CL_ln_cond_shift <- cond$conditional_mean[["CL"]]
VC_ln_cond_shift <- cond$conditional_mean[["VC"]]
CL_n_cond <- cond$conditional_mean[["CL"]]
VC_n_cond <- cond$conditional_mean[["VC"]]
COV1_n_cond <- cond$conditional_mean[["COV1"]]

omega_block_sim <- paste(as.numeric(cond$conditional_cov[upper.tri(cond$conditional_cov, diag = TRUE)]), collapse = " ")
omega_COV1_sim <- as.numeric(cond$conditional_cov["COV1", "COV1"])
omega_CL_COV1_sim <- as.numeric(cond$conditional_cov["CL", "COV1"])
omega_VC_COV1_sim <- as.numeric(cond$conditional_cov["VC", "COV1"])

red_FREM <- compute_conditional_mvnorm(
  joint_cov = frem_matrix,
  target_vars = c("CL", "VC", "COV2"),
  known_vars = c("COV1")
)

# Required FREM omega block token.
omega_block_frem <- paste(as.numeric(frem_matrix[upper.tri(frem_matrix, diag = TRUE)]), collapse = " ")

dir.create(here("artifacts", "varcov"), recursive = TRUE, showWarnings = FALSE)
dir.create(here("artifacts", "data"), recursive = TRUE, showWarnings = FALSE)
dir.create(here("artifacts", "NONMEM"), recursive = TRUE, showWarnings = FALSE)

varcov_bundle <- list(
  scenario_no = scenario_no,
  design_no = design_no,
  scenario_description = scenario_description,
  design_description = design_description,
  base_model_no = if (exists("base_model_no")) base_model_no else NA,
  base_model_description = if (exists("base_model_description")) base_model_description else NA,
  base_model = if (exists("base_model")) base_model else NA,
  base_model_file = if (exists("base_model_file")) base_model_file else NA,
  dose_amt = dose_amt,
  dosing_times = dosing_times,
  obs_times = obs_times,
  no_id = no_id,
  no_cov = no_cov,
  frem_means = frem_means,
  frem_matrix = frem_matrix,
  FFEM = FFEM,
  red_FREM = red_FREM,
  cond = cond
)

saveRDS(varcov_bundle, here("artifacts", "varcov", paste0(scenario_no, "_", design_no, "_varcov_bundle.rds")))

# Scaffold data generation for the NONMEM simulation model.
dose_data <- expand_grid(
  ID = seq_len(no_id),
  TIME = dosing_times
) %>%
  mutate(
    EVID = 1,
    AMT = as.character(dose_amt),
    DV = ".",
    FREMTYPE = 0
  )

PK_data <- expand_grid(
  ID = seq_len(no_id),
  TIME = obs_times
) %>%
  mutate(
    EVID = 0,
    AMT = ".",
    DV = ".",
    FREMTYPE = 0
  )

COV_data <- expand_grid(
  ID = seq_len(no_id),
  FREMTYPE = seq_len(no_cov)
) %>%
  mutate(
    TIME = 0,
    EVID = 0,
    AMT = ".",
    DV = "."
  )

scaffold_data <- bind_rows(dose_data, PK_data) %>%
  bind_rows(COV_data) %>%
  arrange(ID, TIME, FREMTYPE) %>%
  mutate(COV2 = COV2_missing_value)

scaffold_data_no <- paste0(scenario_no, "_", design_no)
write.csv(
  scaffold_data,
  file = here(paste0("artifacts/data/scaffold_data_", scaffold_data_no, ".csv")),
  row.names = FALSE,
  quote = FALSE
)

# Generate the NONMEM model code used in later production steps.
if (PK_dist == "lognorm" && COV2_dist == "norm") {
  temp_NM_sim  <- readLines(here("config/NONMEM_templates/PK_ln_cov_n_00_00_all_sim.mod"))
  temp_NM_FREM <- readLines(here("config/NONMEM_templates/PK_ln_cov_n_00_00_0_FREM.mod"))
  temp_NM_FEM  <- readLines(here("config/NONMEM_templates/PK_ln_cov_n_00_00_0_FEM.mod"))
} else if (PK_dist == "norm" && COV2_dist == "norm") {
  temp_NM_sim  <- readLines(here("config/NONMEM_templates/PK_n_cov_n_00_00_all_sim.mod"))
  temp_NM_FREM <- readLines(here("config/NONMEM_templates/PK_n_cov_n_00_00_0_FREM.mod"))
  temp_NM_FEM  <- readLines(here("config/NONMEM_templates/PK_n_cov_n_00_00_0_FEM.mod"))
} else {
  stop(paste0(
    "Unsupported distribution combination: PK_dist = '", PK_dist,
    "', COV2_dist = '", COV2_dist, "'. ",
    "Currently only combinations with COV2_dist == 'norm' and PK_dist in c('lognorm', 'norm') are supported."
  ))
}

NM_sim_code <- replace_tokens(temp_NM_sim)
writeLines(NM_sim_code, here("artifacts/NONMEM/", paste0(scenario_no, "_", design_no, "_all_sim.mod")))

for (no_conc_av in 0:2) {
  writeLines(replace_tokens(temp_NM_FREM), here("artifacts/NONMEM/", paste0(scenario_no, "_", design_no, "_", no_conc_av, "_FREM.mod")))
  writeLines(replace_tokens(temp_NM_FEM), here("artifacts/NONMEM/", paste0(scenario_no, "_", design_no, "_", no_conc_av, "_FEM.mod")))
}
