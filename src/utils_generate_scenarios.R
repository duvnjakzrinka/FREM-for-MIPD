suppressPackageStartupMessages({
  library(yaml)
  library(dplyr)
  library(stringr)
  library(here)
})

generate_scenarios_from_grid <- function(config_path = here("config/run_control.yml")) {
  
  config <- read_yaml(config_path)
  if (is.null(config$generate_scenarios) || config$generate_scenarios != TRUE) return(invisible(NULL))
  
  grid_cfg <- config$scenario_grid
  base_file_name <- grid_cfg$base_file
  base_file_path <- here("config/base_models", base_file_name)
  
  if (!file.exists(base_file_path)) stop(paste("Base template file not found:", base_file_path))
  
  # === Extract single source of truth from base file ===
  base_env <- new.env()
  source(base_file_path, local = base_env)
  b_cov2 <- base_env$COV2_missing_val
  b_corr <- base_env$COV1_COV2_corr
  b_eff  <- base_env$COV2_CL_corr
  b_iiv  <- base_env$CL_spread
  b_ruv  <- base_env$RUV_PK_cv

  # Support base model parsing: filename pattern and in-file variables
  fn_match <- str_match(base_file_name, "^([0-9]+)_(.*)\\.R$")
  fn_base_no <- if (!is.na(fn_match[1, 2])) fn_match[1, 2] else "01"
  fn_base_desc <- if (!is.na(fn_match[1, 3])) fn_match[1, 3] else "base"

  base_model_no <- if (exists("base_model_no", envir = base_env)) as.character(base_env$base_model_no) else fn_base_no
  base_model_description <- if (exists("base_model_description", envir = base_env)) as.character(base_env$base_model_description) else fn_base_desc
  base_model <- paste0(base_model_no, "_", base_model_description)

  # === Create Grid ===
  vars_list <- lapply(grid_cfg$variables, function(v) round(seq(from = v$min, to = v$max, length.out = v$length_out), 2))
  df_grid <- expand.grid(vars_list)
  
  fmt_val <- function(x) str_replace_all(as.character(x), "\\.", "p")
  
  # === Determine Binaries & Metadata ===
  df_meta <- df_grid |>
    mutate(
      bit1 = ifelse(abs(COV2_missing_val - b_cov2) > 1e-9, "1", "0"),
      bit2 = ifelse(abs(COV1_COV2_corr - b_corr) > 1e-9, "1", "0"),
      bit3 = ifelse(abs(COV2_CL_corr - b_eff) > 1e-9, "1", "0"),
      bit4 = ifelse(abs(CL_spread - b_iiv) > 1e-9, "1", "0"),
      bit5 = ifelse(abs(RUV_PK_cv - b_ruv) > 1e-9, "1", "0"),
      task_code = paste0(bit1, bit2, bit3, bit4, bit5),
      prefix = paste0(base_model_no, "_", task_code),
      desc_str = sprintf("cov2_%s__corr_%s__eff_%s__iiv_%s__ruv_%s",
                         fmt_val(COV2_missing_val), fmt_val(COV1_COV2_corr),
                         fmt_val(COV2_CL_corr), fmt_val(CL_spread), fmt_val(RUV_PK_cv)),
      file_name = paste0(prefix, "___", desc_str, ".R")
    )
  
  # === Read Template, Clear Old Lines, and Write Outputs ===
  base_lines <- readLines(base_file_path)
  drop_patterns <- c("^scenario_description", "^scenario_no", "^variable_[1-4]", "^base_model_file", "^base_model_no", "^base_model_description", "^base_model")
  base_lines <- base_lines[!str_detect(base_lines, paste(drop_patterns, collapse="|"))]
  
  output_dir <- here("config/true_mod_params")
  if (!dir.exists(output_dir)) dir.create(output_dir)
  
  for (i in 1:nrow(df_meta)) {
    row <- df_meta[i, ]
    new_script <- base_lines
    
    metadata_lines <- c(
      paste0("base_model_no <- '", base_model_no, "'"),
      paste0("base_model_description <- '", base_model_description, "'"),
      paste0("base_model <- '", base_model, "'"),
      paste0("base_model_file <- '", base_file_name, "'"),
      paste0("scenario_no <- '", sub("\\.R$", "", row$file_name), "'"),
      paste0("scenario_description <- '", row$desc_str, "'"), ""
    )
    
    # Inject new assigned numbers securely via regex
    new_script <- str_replace(new_script, "(COV2_missing_val\\s*<-\\s*)(-?[0-9.]+)", paste0("\\1", row$COV2_missing_val))
    new_script <- str_replace(new_script, "(COV1_COV2_corr\\s*<-\\s*)(-?[0-9.]+)", paste0("\\1", row$COV1_COV2_corr))
    new_script <- str_replace(new_script, "(COV2_CL_corr\\s*<-\\s*)(-?[0-9.]+)", paste0("\\1", row$COV2_CL_corr))
    new_script <- str_replace(new_script, "(CL_spread\\s*<-\\s*)([0-9.]+)", paste0("\\1", row$CL_spread))
    new_script <- str_replace(new_script, "(RUV_PK_cv\\s*<-\\s*)([0-9.]+)", paste0("\\1", row$RUV_PK_cv))
    
    final_content <- c(metadata_lines, new_script)
    writeLines(final_content, file.path(output_dir, row$file_name))
  }
  print(paste("Generated", nrow(df_meta), "scenario files."))
  return(invisible(df_meta$file_name))
}

# === TEMPORARY TEST ===
# if (sys.nframe() == 0 || interactive()) {
#   message("Running temporary test to verify scenario generation...")
  
#   gen_files <- generate_scenarios_from_grid()
  
#   if (!is.null(gen_files) && length(gen_files) > 0) {
#     message(sprintf("Generated %d .R files", length(gen_files)))
#     message("First 10 generated files:")
#     print(head(gen_files, n = 10))
#   } else {
#     message("No files generated (generate_scenarios might be FALSE in config or grid was empty).")
#   }
# }
