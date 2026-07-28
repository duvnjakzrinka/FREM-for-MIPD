# ==============================================================================
# Helper Script: Run Main Controller with Multiple Scenario Grids
# ==============================================================================
# This script updates 'config/run_control.yml' with 3 different scenario grid
# configurations sequentially, and executes 'src/00_main_controller.R' for each.

# Load required package for reading and writing YAML configuration files
library(yaml)

# Define the relative path to the configuration file
config_file_path <- "config/run_control.yml"

# Read the existing configuration to preserve all other settings
# (such as parts_to_run, execution options, conc_av, design_to_run_no, etc.)
config_data <- read_yaml(config_file_path)

# Ensure 'generate_scenarios' option is set to TRUE in configuration
config_data$generate_scenarios <- TRUE

# ------------------------------------------------------------------------------
# 1. Define the 3 scenario grid variable configurations
# ------------------------------------------------------------------------------

# Configuration Grid 1:
# Varies COV2_missing_val (11 values) and COV2_CL_corr (9 values)
grid_1 <- list(
  base_file = "00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20.R",
  variables = list(
    COV2_missing_val = list(min = -2.5, max = 2.5, length_out = 11),
    COV1_COV2_corr   = list(min = -0.5, max = 0.9, length_out = 1),
    COV2_CL_corr     = list(min = 0.1,  max = 0.9, length_out = 9),
    CL_spread        = list(min = 80,   max = 80,  length_out = 1),
    RUV_PK_cv        = list(min = 20,   max = 20,  length_out = 1)
  )
)

# Configuration Grid 2:
# Varies COV2_missing_val (11 values) and CL_spread (16 values)
grid_2 <- list(
  base_file = "00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20.R",
  variables = list(
    COV2_missing_val = list(min = -2.5, max = 2.5, length_out = 11),
    COV1_COV2_corr   = list(min = -0.5, max = 0.9, length_out = 1),
    COV2_CL_corr     = list(min = 0.7,  max = 0.9, length_out = 1),
    CL_spread        = list(min = 10,   max = 160, length_out = 16),
    RUV_PK_cv        = list(min = 20,   max = 20,  length_out = 1)
  )
)

# Configuration Grid 3:
# Varies COV2_missing_val (11 values) and RUV_PK_cv (8 values)
grid_3 <- list(
  base_file = "00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20.R",
  variables = list(
    COV2_missing_val = list(min = -2.5, max = 2.5, length_out = 11),
    COV1_COV2_corr   = list(min = -0.5, max = 0.9, length_out = 1),
    COV2_CL_corr     = list(min = 0.7,  max = 0.9, length_out = 1),
    CL_spread        = list(min = 80,   max = 160, length_out = 1),
    RUV_PK_cv        = list(min = 10,   max = 80,  length_out = 8)
  )
)

# grid_4 <- list(
#   base_file = "00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20.R",
#   variables = list(
#     COV2_missing_val = list(min = -2.5, max = 2.5, length_out = 11),
#     COV1_COV2_corr   = list(min = -0.9, max = 0.9, length_out = 10),
#     COV2_CL_corr     = list(min = 0.7,  max = 0.9, length_out = 1),
#     CL_spread        = list(min = 80,   max = 160, length_out = 1),
#     RUV_PK_cv        = list(min = 20,   max = 80,  length_out = 1)
#   )
# )


# Combine all 3 grid configurations into a single list for iteration
scenario_grids <- list(grid_1, grid_2, grid_3)

# ------------------------------------------------------------------------------
# 2. Iterate through each scenario grid configuration and execute controller
# ------------------------------------------------------------------------------

# Loop index counter through each scenario grid configuration
for (i in seq_along(scenario_grids)) {
  
  # Print progress message to console indicating which batch grid is running
  message(sprintf("=== Running Scenario Grid Batch %d of %d ===", i, length(scenario_grids)))
  
  # Assign the current scenario grid structure to the configuration data object
  config_data$scenario_grid <- scenario_grids[[i]]
  
  # Write the updated configuration list back to 'config/run_control.yml'
  write_yaml(config_data, config_file_path)
  
  # Run the main controller script using R's source() function
  # This triggers scenario generation and subsequent execution according to run_control.yml
  source("src/00_main_controller.R")
  
  # Print completion message for the current batch loop iteration
  message(sprintf("=== Finished Scenario Grid Batch %d ===", i))
}
