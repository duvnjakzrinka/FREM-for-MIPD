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

  # Helper function to generate numeric sequence from variable specification
  get_var_sequence <- function(v) {
    if (is.null(v)) return(numeric(0))
    if (is.numeric(v) && length(v) == 1) return(v)
    
    step_val <- if (!is.null(v$by)) {
      v$by
    } else if (!is.null(v$step)) {
      v$step
    } else if (!is.null(v$length_out) && v$length_out < 1) {
      v$length_out
    } else {
      NULL
    }
    
    if (!is.null(step_val)) {
      round(seq(from = v$min, to = v$max, by = step_val), 4)
    } else if (!is.null(v$length_out)) {
      round(seq(from = v$min, to = v$max, length.out = as.integer(v$length_out)), 4)
    } else {
      round(v$min, 4)
    }
  }

  # Extract primary sweep variable: COV2_missing_val
  cov2_cfg <- if (!is.null(grid_cfg$COV2_missing_val)) {
    grid_cfg$COV2_missing_val
  } else if (!is.null(grid_cfg$primary_variable)) {
    grid_cfg$primary_variable
  } else if (!is.null(grid_cfg$variables$COV2_missing_val)) {
    grid_cfg$variables$COV2_missing_val
  } else {
    list(min = b_cov2, max = b_cov2, by = 1)
  }
  cov2_vals <- get_var_sequence(cov2_cfg)

  # Secondary variables (excluding COV2_missing_val if present)
  sec_vars <- grid_cfg$variables
  if (!is.null(sec_vars)) {
    sec_vars <- sec_vars[names(sec_vars) != "COV2_missing_val"]
  } else {
    sec_vars <- list()
  }

  # Default values from base model for the 4 secondary variables
  default_vals <- list(
    COV1_COV2_corr = b_corr,
    COV2_CL_corr   = b_eff,
    CL_spread      = b_iiv,
    RUV_PK_cv      = b_ruv
  )

  # Build grid slices:
  # Cross each secondary variable with COV2_missing_val while holding the other 3 at default values.
  # Combinations among the 4 secondary variables are not tested.
  grid_parts <- list()

  # Baseline slice: COV2_missing_val varying across its range with all others at default
  grid_parts[[length(grid_parts) + 1]] <- data.frame(
    COV2_missing_val = cov2_vals,
    COV1_COV2_corr   = b_corr,
    COV2_CL_corr     = b_eff,
    CL_spread        = b_iiv,
    RUV_PK_cv        = b_ruv
  )

  for (v_name in names(sec_vars)) {
    v_seq <- get_var_sequence(sec_vars[[v_name]])

    part <- expand.grid(
      COV2_missing_val = cov2_vals,
      val              = v_seq
    )
    names(part)[names(part) == "val"] <- v_name

    for (other_var in names(default_vals)) {
      if (other_var != v_name && !other_var %in% names(part)) {
        part[[other_var]] <- default_vals[[other_var]]
      }
    }

    part <- part[, c("COV2_missing_val", "COV1_COV2_corr", "COV2_CL_corr", "CL_spread", "RUV_PK_cv")]
    grid_parts[[length(grid_parts) + 1]] <- part
  }

  df_grid <- bind_rows(grid_parts) |> distinct()

  fmt_val <- function(x) str_replace_all(as.character(round(x, 4)), "\\.", "p")

  # === Determine Binaries & Metadata ===
  df_meta <- df_grid |>
    mutate(
      bit1 = ifelse(abs(COV2_missing_val - b_cov2) > 1e-6, "1", "0"),
      bit2 = ifelse(abs(COV1_COV2_corr - b_corr) > 1e-6, "1", "0"),
      bit3 = ifelse(abs(COV2_CL_corr - b_eff) > 1e-6, "1", "0"),
      bit4 = ifelse(abs(CL_spread - b_iiv) > 1e-6, "1", "0"),
      bit5 = ifelse(abs(RUV_PK_cv - b_ruv) > 1e-6, "1", "0"),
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
