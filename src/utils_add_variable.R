# =============================================================================
# utils_add_variable.R
# 
# One-time script to add variable_1, variable_2, variable_3, variable_4 to all
# scenario files in config/true_mod_params/. These variables indicate which
# PK parameters differ from the reference scenario (00_base.R).
#
# Usage: source("src/utils_add_variable.R") from the project root
# =============================================================================

library(here)

# --- Configuration ---
params_dir <- here("config", "true_mod_params")
base_file  <- file.path(params_dir, "00_base.R")

# Variables to exclude from comparison
exclude_vars <- c("scenario_description", "scenario_no",
                   "variable_1", "variable_2", "variable_3", "variable_4")

# --- 1. Parse base reference ---
# We create a fresh, isolated R environment (like an empty box) to source the
# base file into. This way, the variables defined in 00_base.R (CL_median,
# VC_spread, etc.) are stored inside base_env and do NOT pollute the global
# workspace. We can later inspect them with get("CL_median", envir = base_env).
# parent = baseenv() means this environment inherits base R functions (like <-)
# but NOT any user variables from the global workspace. This keeps scenario
# variables isolated while still allowing the sourced script to run normally.
base_env <- new.env(parent = baseenv())
source(base_file, local = base_env)

# ls(base_env) lists all variable names that were created when 00_base.R ran
base_vars <- ls(base_env)
base_vars <- setdiff(base_vars, exclude_vars)

cat("Reference file:", base_file, "\n")
cat("Variables tracked:", paste(base_vars, collapse = ", "), "\n\n")

# --- 2. Get ordered variable names from a file (by line of appearance) ---
get_var_order <- function(filepath, var_names) {
  lines <- readLines(filepath)
  positions <- sapply(var_names, function(v) {
    # Match lines like: VAR_NAME <- ...
    idx <- grep(paste0("^\\s*", v, "\\s*<-"), lines)
    if (length(idx) > 0) idx[1] else NA_integer_
  })
  var_names[order(positions)]
}

# --- 3. Process all scenario files ---
scenario_files <- list.files(params_dir, pattern = "\\.R$", full.names = TRUE)

summary_log <- data.frame(file = character(), n_diff = integer(),
                          diffs = character(), stringsAsFactors = FALSE)

for (fpath in scenario_files) {
  fname <- basename(fpath)
  
  # Read file content
  lines <- readLines(fpath)
  
  # Skip if already processed (idempotency check)
  if (any(grepl("^\\s*variable_1\\s*<-", lines))) {
    cat("SKIP (already has variable_1):", fname, "\n")
    next
  }
  
  # Source the scenario file into its own clean environment, just like we did
  # for 00_base.R above. Each scenario gets a fresh environment so that
  # variables from one scenario don't carry over into the next iteration.
  scen_env <- new.env(parent = baseenv())
  source(fpath, local = scen_env)
  
  # Compare every tracked variable between base_env and scen_env.
  # For each variable name (e.g. "CL_spread"), we retrieve its value from both
  # environments using get(). identical() checks whether the two values are
  # exactly the same (type + value). If they differ, that variable name is
  # added to diff_vars.
  diff_vars <- c()
  for (v in base_vars) {
    base_val <- get(v, envir = base_env)
    if (exists(v, envir = scen_env)) {
      scen_val <- get(v, envir = scen_env)
      if (!identical(base_val, scen_val)) {
        diff_vars <- c(diff_vars, v)
      }
    }
  }
  
  # Order by line of appearance in the file
  if (length(diff_vars) > 0) {
    diff_vars <- get_var_order(fpath, diff_vars)
  }
  
  if (length(diff_vars) > 4) {
    warning(sprintf("File %s has %d differences (>4): %s",
                    fname, length(diff_vars), paste(diff_vars, collapse = ", ")))
  }
  
  # Build the new lines to insert
  assign_val <- function(i) {
    if (i <= length(diff_vars)) {
      sprintf('variable_%d <- "%s"', i, diff_vars[i])
    } else {
      sprintf("variable_%d <- NA", i)
    }
  }
  
  new_lines <- c(
    "# variables that are different from the reference scenario 00_base.R",
    assign_val(1),
    assign_val(2),
    assign_val(3),
    assign_val(4)
  )
  
  # Find the scenario_no line and insert after it
  scen_no_idx <- grep('^\\s*scenario_no\\s*<-', lines)
  
  if (length(scen_no_idx) == 0) {
    warning(sprintf("File %s: could not find scenario_no line, skipping.", fname))
    next
  }
  
  insert_after <- scen_no_idx[1]
  
  updated_lines <- c(
    lines[1:insert_after],
    new_lines,
    lines[(insert_after + 1):length(lines)]
  )
  
  writeLines(updated_lines, fpath)
  
  # Log
  diff_str <- if (length(diff_vars) == 0) "(none)" else paste(diff_vars, collapse = ", ")
  summary_log <- rbind(summary_log, data.frame(
    file = fname, n_diff = length(diff_vars), diffs = diff_str,
    stringsAsFactors = FALSE
  ))
  
  cat(sprintf("OK  %-45s  [%d diff] %s\n", fname, length(diff_vars), diff_str))
}

cat("\n--- Summary ---\n")
print(summary_log, right = FALSE, row.names = FALSE)
cat(sprintf("\nProcessed %d files.\n", nrow(summary_log)))
