# Helper: filter a dataset to rows where EXACTLY the named variables differ
# from the base scenario based on the 5-digit binary prefix in scenario_no.
#
# Arguments:
#   df    : the data frame to filter (e.g. combined_results_a_priori)
#   ...   : one or more quoted variable names to match.
#           Supported variables:
#           "COV2_missing_val", "COV1_COV2_corr", "COV2_CL_corr", "CL_spread", "RUV_PK_cv"
#
# How it works:
#   It maps each requested variable to its bit position (1 through 5).
#   It then filters the dataset such that ONLY the requested bits are "1" 
#   and all other bits are "0" (or optionally includes "00000").
#
# Example usage:
#   # Univariate: ONLY CL_spread differs
#   only_vars(combined_results_a_priori, "CL_spread")
#
#   # Bivariate: ONLY RUV_PK_cv AND COV2_missing_val differ
#   only_vars(combined_results_a_priori, "RUV_PK_cv", "COV2_missing_val")
#
#   # Include base scenario (default):
#   only_vars(combined_results_a_priori, "CL_spread", include_base = TRUE)

only_vars <- function(df, ..., include_base = TRUE) {
  requested <- c(...)
  
  # Mapping from variable name to its bit index in the 5-digit prefix
  var_map <- c(
    "COV2_missing_val" = 1,
    "COV1_COV2_corr"   = 2,
    "COV2_CL_corr"     = 3,
    "CL_spread"        = 4,
    "RUV_PK_cv"        = 5
  )
  
  # Check for invalid requested variables
  invalid_vars <- setdiff(requested, names(var_map))
  if (length(invalid_vars) > 0) {
    stop("Invalid variables requested: ", paste(invalid_vars, collapse = ", "))
  }
  
  # Form a regex pattern where non-requested bits MUST be "0",
  # and requested bits can be "0" or "1"
  target_bits <- rep("0", 5)
  for (var in requested) {
    idx <- var_map[[var]]
    target_bits[idx] <- "[01]"  # Can be 0 or 1
  }
  target_pattern <- paste0("^", paste(target_bits, collapse = ""), "___")
  
  # Filter based on regex matching the scenario_no prefix
  df_filtered <- df[grepl(target_pattern, df$scenario_no), ]
  
  if (!include_base) {
    df_filtered <- df_filtered[!grepl("^00000___", df_filtered$scenario_no), ]
  }
  
  df_filtered
}