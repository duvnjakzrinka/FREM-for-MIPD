# Helper: filter a dataset to rows where EXACTLY the named variables differ
# from the base scenario and all other variable_1..variable_4 slots are NA.
#
# Arguments:
#   df    : the data frame to filter (e.g. combined_results_a_priori)
#   ...   : one or more quoted variable names to match, e.g.
#           "CL_spread"  or  "RUV_PK_cv", "COV2_missing_cat"
#
# How it works:
#   It looks at all columns whose name starts with "variable_" and applies
#   two conditions per row:
#
#   Step 1 – has_all:
#     Counts how many variable_* cells match ANY of the requested names.
#     This must equal the number of names passed in, ensuring every
#     requested variable is present somewhere in that row.
#
#   Step 2 – n_non_na:
#     Counts total non-NA variable_* cells per row. This must also equal
#     the number of names passed in, ensuring no extra differing variables
#     are present (i.e. remaining slots are NA).
#
# Both conditions together guarantee: exactly these variables differ, nothing else.
#
# Example usage:
#   # Univariate: ONLY CL_spread differs (variable_2..4 are NA)
#   only_vars(combined_results_a_priori, "CL_spread")
#
#   # Bivariate: ONLY RUV_PK_cv AND COV2_missing_cat differ
#   only_vars(combined_results_a_priori, "RUV_PK_cv", "COV2_missing_cat")
#
#   # Pipe-friendly:
#   combined_results_a_priori |> only_vars("CL_spread")
#
#   # Directly in ggplot:
#   ggplot(only_vars(combined_results_a_priori, "CL_spread"), aes(x = CL_spread, ...))
#
#   # Include base scenario (default):
#   only_vars(combined_results_a_priori, "CL_spread", include_base = TRUE)
#
#   # Exclude base scenario:
#   only_vars(combined_results_a_priori, "CL_spread", include_base = FALSE)

only_vars <- function(df, ..., include_base = TRUE) {
  requested <- c(...)

  var_cols <- df |> select(starts_with("variable_"))

  has_all <- var_cols |>
    mutate(across(everything(), ~ !is.na(.) & . %in% requested)) |>
    rowSums() == length(requested)

  n_non_na <- var_cols |>
    mutate(across(everything(), ~ !is.na(.))) |>
    rowSums()

  is_match <- has_all & n_non_na == length(requested)

  if (include_base) {
    is_base <- n_non_na == 0
    is_match <- is_match | is_base
  }

  df[is_match, ]
}