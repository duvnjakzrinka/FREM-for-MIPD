library(yaml)
library(quarto)
library(here)
library(stringr) # tidyverse package for string manipulation

source("src/utils_execute_NONMEM.R")
source("src/utils_setup.R")
source("src/utils_logging.R")
source("src/utils_generate_scenarios.R")

# -------------------------------------------------------------------------
# INITIALIZATION
# -------------------------------------------------------------------------
# Setup folder structure
setup_project_folders()

# Initialize logging (sets filename, clears buffer)
init_logging()

# Detach MASS if it is attached in the current R session to avoid masking dplyr::select
if ("package:MASS" %in% search()) {
  try(detach("package:MASS", unload = TRUE, force = TRUE), silent = TRUE)
}

# -------------------------------------------------------------------------
# RUN SETUP
# -------------------------------------------------------------------------

# Generate scenarios if requested
config <- read_yaml("config/run_control.yml")
if (!is.null(config$generate_scenarios) && config$generate_scenarios) {
  log_msg("generate_scenarios is TRUE. Generating scenarios and overriding scenario_to_run_no.")
  
  # Generate scenario files from grid search configuration
  scenario_files <- generate_scenarios_from_grid()
  
  # Standardize scenario list using tidyverse stringr and native pipe |>
  # 1. str_remove("\\.R$"): Strip the .R extension from filenames
  # 2. unique(): Keep unique scenario names
  # 3. sort(): Alphabetically sort scenario names
  scenario_list <- scenario_files |>
    str_remove("\\.R$") |>
    unique() |>
    sort()
    
  log_msg(paste("Generated scenarios to run:", paste(scenario_list, collapse = ", ")))
} else {
  # Load scenario list from run_control.yml configuration
  scenario_list <- config$scenario_to_run_no
  
  # If "all" is specified, fetch all scenario IDs from config/true_mod_params
  if (any(scenario_list == "all")) {
    # Find all scenario parameter files in config directory matching pattern
    scenario_files <- list.files("config/true_mod_params", pattern = "^([0-9]+_)?[01]{5}___.*\\.R$")
    
    # Strip extension, remove duplicates, and sort using tidyverse pipeline
    scenario_list <- scenario_files |>
      str_remove("\\.R$") |>
      unique() |>
      sort()
      
    log_msg(paste("Expanded 'all' to scenarios:", paste(scenario_list, collapse = ", ")))
  } else {
    # Remove any trailing '.R' extension from user-configured scenario IDs
    # using tidyverse str_remove with native pipe |>
    scenario_list <- scenario_list |>
      str_remove("\\.R$")
  }
}

design <- config$design_to_run_no
conc_av_list <- config$conc_av

# Filter out scenarios that already have required outputs generated.
# For generated scenarios, use NONMEM table presence as the source of truth.
# For non-generated scenarios, check summary CSV table presence in output/tables/per_scenario.
scenarios_to_keep <- c()
for (scen in scenario_list) {
  missing_any <- FALSE

  if (!is.null(config$generate_scenarios) && config$generate_scenarios) {
    # Required NONMEM tables for this scenario:
    # 1) simulation table used by 02_scenario_data
    sim_tab <- file.path("artifacts", "NONMEM", paste0(scen, "_", design, "_sim.tab"))
    if (!file.exists(sim_tab)) {
      missing_any <- TRUE
    }

    # 2) FREM/FEM prediction tables for each requested concentration availability
    if (!missing_any) {
      for (cav in conc_av_list) {
        frem_tab <- file.path("artifacts", "NONMEM", paste0(scen, "_", design, "_", cav, "_FREM.tab"))
        fem_tab <- file.path("artifacts", "NONMEM", paste0(scen, "_", design, "_", cav, "_FEM.tab"))

        if (!file.exists(frem_tab) || !file.exists(fem_tab)) {
          missing_any <- TRUE
          break
        }
      }
    }
  } else {
    for (cav in conc_av_list) {
      res_path <- file.path("output", "tables", "per_scenario", paste0("summary_", scen, "_", design, "_", cav, ".csv"))
      if (!file.exists(res_path)) {
        missing_any <- TRUE
        break
      }
    }
  }

  if (missing_any) {
    scenarios_to_keep <- c(scenarios_to_keep, scen)
  }
}

if (length(scenarios_to_keep) < length(scenario_list)) {
  log_msg(paste("Skipping", length(scenario_list) - length(scenarios_to_keep), "scenarios that already have all summary results generated."))
}
scenario_list <- scenarios_to_keep

# Determine which parts to run.
# Keep user-configured parts_to_run even when scenario generation is enabled.
parts_to_run <- config$parts_to_run
if (is.null(parts_to_run)) parts_to_run <- "all"

prediction_interval <- if (!is.null(config$prediction_interval)) config$prediction_interval else FALSE
generate_pk_profile_plots <- if (!is.null(config$generate_pk_profile_plots)) config$generate_pk_profile_plots else FALSE

log_msg(paste("Run started. Logs (if errors occur) will be saved to:", log_file_path))
log_msg(paste("Scenarios to run:", paste(scenario_list, collapse = ", ")))
log_msg(paste("Parts to run:", paste(parts_to_run, collapse = ", ")))
log_msg(paste("Prediction intervals enabled:", prediction_interval))
log_msg(paste("Generate PK profile plots enabled:", generate_pk_profile_plots))

# -------------------------------------------------------------------------
# SCENARIO EXECUTION (Steps 1-6)
# -------------------------------------------------------------------------

run_single_scenario <- function(scenario_id, current_idx = NULL, total_scens = NULL) {
  
  progress_str <- if (!is.null(current_idx) && !is.null(total_scens)) paste0(" (", current_idx, "/", total_scens, ")") else ""
  
  log_msg(paste("--------------------------------------------------"))
  log_msg(paste0("Starting Scenario ID: ", scenario_id, progress_str))

  ######################################
  ### SETUP ###
  # dynamically find the matching scenario script in the config folder
  scenario_config_path <- list.files(
    path = "config/true_mod_params/",
    pattern = paste0("^", scenario_id, "\\.R$"),  # exactly matches the file name since scenario_id is the whole name
    full.names = TRUE
  )

  # study design - at the moment same for all scenarios
  # later loop in a loop could be designed if there are multiple designs to run 
  # however each study design already contains sub-scenarios depending on the number of concentrations available
  design_config_path <- list.files(
    path = "config/study_design/",
    pattern = paste0("^", design, "_"),  # ^ anchors to start of filename
    full.names = TRUE
  )
  
  ######################################
  ### SCRIPT 1 ###
  ### creates the model code and scaffold dataset
  if ("all" %in% parts_to_run || "results_production" %in% parts_to_run) {
    tryCatch({
      log_msg(paste("Step 1: Running 01_scenario.R for Scenario", scenario_id))
      params <- list(
        scenario_source_file = scenario_config_path,
        design_source_file = design_config_path,
        subtitle = paste0("Scenario ID: ", scenario_id, "<br>Study design: ", design)
      )
      source("src/01_scenario.R", local = environment())
      log_msg("Step 1 completed successfully.")
      
    }, error = function(e) {
      log_msg(paste("Error in Step 1 (01_scenario.R) for Scenario", scenario_id, ":", e$message), type = "ERROR")
    })
  }

  ######################################
  ### DATA SIMULATION ###

  if ("all" %in% parts_to_run || "results_production" %in% parts_to_run) {
    tryCatch({
      log_msg(paste("Step 2: Running Data Simulation (NONMEM) for Scenario", scenario_id))
      
      execute_nonmem(
        model_type = "sim",
        scenario_id = scenario_id,
        design_id = design,
        conc_av = "all"
      )
      log_msg("Step 2 completed successfully.")
      
    }, error = function(e) {
      log_msg(paste("Error in Step 2 (Data Simulation) for Scenario", scenario_id, ":", e$message), type = "ERROR")
    })
  }

  
  ######################################
  ### SCRIPT 2 ###
  # true dataset postprocessing
  if ("all" %in% parts_to_run || "results_production" %in% parts_to_run) {
    tryCatch({
      log_msg(paste("Step 3: Running 02_scenario_data.R for Scenario", scenario_id))
      params <- list(
        scenario_source_file = scenario_config_path,
        design_source_file = design_config_path,
        subtitle = paste0("Scenario ID: ", scenario_id, "<br>Study design: ", design)
      )
      source("src/02_scenario_data.R", local = environment())
      log_msg("Step 3 completed successfully.")
      
    }, error = function(e) {
      log_msg(paste("Error in Step 3 (02_scenario_data.R) for Scenario", scenario_id, ":", e$message), type = "ERROR")
    })
  }


  ######################################
  ### FREM PREDICTION ###

  if ("all" %in% parts_to_run || "results_production" %in% parts_to_run) {
    log_msg(paste("Step 4: Starting FREM Predictions for Scenario", scenario_id))
    for (conc_av in conc_av_list) {
      tryCatch({
        log_msg(paste("  - FREM run for conc_av:", conc_av))
        execute_nonmem(
          model_type = "FREM",
          scenario_id = scenario_id,
          design_id = design,
          conc_av = conc_av
        )
      }, error = function(e) {
        log_msg(paste("Error in FREM prediction (conc_av:", conc_av, ") for Scenario", scenario_id, ":", e$message), type = "ERROR")
        # NOTE: We do not set scenario_ok -> FALSE here, as other conc_av might succeed
      })
    }
  }


  ######################################
  ### FEM PREDICTION ###

  if ("all" %in% parts_to_run || "results_production" %in% parts_to_run) {
    log_msg(paste("Step 5: Starting FEM Predictions for Scenario", scenario_id))
    for (conc_av in conc_av_list) {
      tryCatch({
        log_msg(paste("  - FEM run for conc_av:", conc_av))
        execute_nonmem(
          model_type = "FEM",
          scenario_id = scenario_id,
          design_id = design,
          conc_av = conc_av
        )
      }, error = function(e) {
        log_msg(paste("Error in FEM prediction (conc_av:", conc_av, ") for Scenario", scenario_id, ":", e$message), type = "ERROR")
      })
    }
  }

  ######################################
  ### SCRIPT 3 ###
  # results processing for one scenario and subscenario
  if ("all" %in% parts_to_run || "results_production" %in% parts_to_run || "results_analysis" %in% parts_to_run) {
    log_msg(paste("Step 6: Running scenario results for Scenario", scenario_id))
    for (conc_av in conc_av_list) {
      tryCatch({
        log_msg(paste("  - Processing results for conc_av:", conc_av))
        params <- list(
          scenario_source_file = scenario_config_path,
          design_source_file = design_config_path,
          conc_av = conc_av
        )
        source("src/03_scenario_results.R", local = environment())

        if (isTRUE(prediction_interval)) {
          log_msg(paste("  - Deriving prediction intervals for conc_av:", conc_av))
          source("src/03_scenario_results_prediction_interval.R", local = environment())
        }
      }, error = function(e) {
        log_msg(paste("Error in Step 6 (Results) for Scenario", scenario_id, "conc_av", conc_av, ":", e$message), type = "ERROR")
      })
    }

    if (isTRUE(generate_pk_profile_plots)) {
      tryCatch({
        tab_frem_1 <- file.path("artifacts", "NONMEM", paste0(scenario_id, "_", design, "_1_FREM.tab"))
        tab_fem_1  <- file.path("artifacts", "NONMEM", paste0(scenario_id, "_", design, "_1_FEM.tab"))
        vbundle    <- file.path("artifacts", "varcov", paste0(scenario_id, "_", design, "_varcov_bundle.rds"))

        if (!file.exists(tab_frem_1) || !file.exists(tab_fem_1) || !file.exists(vbundle)) {
          log_msg(paste("  - Skipping PK profile key plots for Scenario", scenario_id, "(missing 1_FREM.tab, 1_FEM.tab, or varcov_bundle.rds)"), type = "WARNING")
        } else {
          log_msg(paste("  - Rendering PK profile key plots for Scenario", scenario_id))
          output_html_name <- paste0("03_scenario_key_plots_pk_profile_", scenario_id, ".html")
          quarto_render(
            input = "src/03_scenario_key_plots_pk_profile.qmd",
            output_file = output_html_name,
            execute_params = list(
              scenario_source_file = scenario_config_path,
              design_source_file = design_config_path,
              subtitle = paste0("Scenario ID: ", scenario_id, "<br>Study design: ", design)
            )
          )
          log_msg(paste0("  - PK profile key plots completed successfully: ", output_html_name))
        }
      }, error = function(e) {
        log_msg(paste("Error generating PK profile key plots for Scenario", scenario_id, ":", e$message), type = "ERROR")
      })
    }
  }
  



}


# Execute scenario-level workflows (Steps 1 through 6) if requested
if (any(c("all", "results_production", "results_analysis") %in% parts_to_run)) {
  total_scenarios <- length(scenario_list)

  for (i in seq_along(scenario_list)) {
    scenario_id <- scenario_list[i]
    run_single_scenario(scenario_id, i, total_scenarios)
    log_msg(paste0("Finished Scenario ID: ", scenario_id, " (", i, "/", total_scenarios, ")"))
  }
}

######################################
### SCRIPT 4 ###
# synthesis of results across scenarios
if ("all" %in% parts_to_run || "across_scenarios" %in% parts_to_run) {
  log_msg(paste("Step 7: Running final synthesis (04_merge_results_across_scenarios.R)"))
  tryCatch({
    source("src/04_merge_results_across_scenarios.R", local = environment())
    log_msg("Final synthesis completed - summary_scenario_results.csv generated.")
  }, error = function(e) {
    log_msg(paste("Error in Step 7 (Final Synthesis - CSV):", e$message), type = "ERROR")
  })
}

######################################
### SCRIPT 5 ###
# global results reporting across scenarios
if ("all" %in% parts_to_run || "across_scenarios" %in% parts_to_run) {
  log_msg(paste("Step 8: Running global reporting (05_results_global)"))
  tryCatch({
    if (file.exists("src/05_results_global.R")) {
      source("src/05_results_global.R", local = environment())
      log_msg("Global results script completed successfully.")
    } else if (file.exists("src/05_results_global.qmd")) {
      # Identify all distinct base models to generate separate reports for
      base_models_to_report <- character(0)

      # 1. Check summary_scenario_results.csv for all distinct base models
      sum_table_path <- here("output/tables/summary_scenario_results.csv")
      if (file.exists(sum_table_path)) {
        sum_df <- tryCatch(read.csv(sum_table_path), error = function(e) NULL)
        if (!is.null(sum_df) && nrow(sum_df) > 0) {
          if ("base_model" %in% names(sum_df)) {
            bm_vals <- unique(na.omit(as.character(sum_df$base_model)))
            bm_vals <- bm_vals[nzchar(bm_vals)]
            if (length(bm_vals) > 0) {
              base_models_to_report <- bm_vals
            }
          }
          if (length(base_models_to_report) == 0 && all(c("base_model_no", "base_model_description") %in% names(sum_df))) {
            bm_vals <- unique(na.omit(paste0(sum_df$base_model_no, "_", sum_df$base_model_description)))
            bm_vals <- bm_vals[bm_vals != "NA_NA" & nzchar(bm_vals)]
            if (length(bm_vals) > 0) {
              base_models_to_report <- bm_vals
            }
          }
        }
      }

      # 2. If no base models found in summary table, infer from scenario_grid config
      if (length(base_models_to_report) == 0 && !is.null(config$scenario_grid$base_file)) {
        base_models_to_report <- sub("\\.R$", "", config$scenario_grid$base_file)
      }

      # 3. If still empty, infer from scenario_list or base_models directory
      if (length(base_models_to_report) == 0 && length(scenario_list) > 0) {
        scen_prefixes <- unique(na.omit(stringr::str_extract(scenario_list, "^[0-9]+")))
        matched_bms <- character(0)
        for (pfx in scen_prefixes) {
          bm_files <- list.files("config/base_models", pattern = paste0("^", pfx, "_.*\\.R$"), full.names = FALSE)
          if (length(bm_files) > 0) {
            matched_bms <- c(matched_bms, sub("\\.R$", "", bm_files[1]))
          }
        }
        if (length(matched_bms) > 0) {
          base_models_to_report <- unique(matched_bms)
        }
      }

      # 4. Fallback if no specific base model could be determined
      if (length(base_models_to_report) == 0) {
        base_models_to_report <- "global"
      }

      log_msg(paste0("Generating separate global results report(s) for base model(s): ", paste(base_models_to_report, collapse = ", ")))

      for (bm_tag in base_models_to_report) {
        output_html_name <- if (bm_tag == "global") {
          "05_results_global.html"
        } else {
          paste0("05_results_global_", bm_tag, ".html")
        }

        log_msg(paste0("Rendering global results for base scenario '", bm_tag, "' -> ", output_html_name))
        quarto_render(
          input = "src/05_results_global.qmd",
          output_file = output_html_name,
          execute_params = list(
            base_model = if (bm_tag == "global") NULL else bm_tag
          )
        )
        log_msg(paste0("Global results report completed successfully: ", output_html_name))
      }
    }
  }, error = function(e) {
    log_msg(paste("Error in Step 8 (Global Results):", e$message), type = "ERROR")
  })
}

log_msg("Run workflow completed.")
