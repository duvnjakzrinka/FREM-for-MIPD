library(yaml)
library(quarto)
library(here)
library(doParallel)
library(foreach)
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
    scenario_files <- list.files("config/true_mod_params", pattern = "^[01]{5}___.*\\.R$")
    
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
# For non-generated scenarios, keep the existing raw_results CSV check.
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
      res_path <- file.path("output", "results", paste0("raw_results_", scen, "_", design, "_", cav, ".csv"))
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
  log_msg(paste("Skipping", length(scenario_list) - length(scenarios_to_keep), "scenarios that already have all raw_results generated."))
}
scenario_list <- scenarios_to_keep

# Determine which parts to run.
# Keep user-configured parts_to_run even when scenario generation is enabled.
parts_to_run <- config$parts_to_run
if (is.null(parts_to_run)) parts_to_run <- "all"

  results_type <- config$results_type
  if (is.null(results_type) || !nzchar(results_type)) {
    results_type <- "plots"
  }

log_msg(paste("Run started. Logs (if errors occur) will be saved to:", log_file_path))
log_msg(paste("Scenarios to run:", paste(scenario_list, collapse = ", ")))
log_msg(paste("Parts to run:", paste(parts_to_run, collapse = ", ")))

# -------------------------------------------------------------------------
# PARALLEL CONFIGURATION
# -------------------------------------------------------------------------
if (!is.null(config$execution) && config$execution$parallel == TRUE) {
  threads <- config$execution$threads
  if (threads == "auto") {
    num_workers <- parallel::detectCores() - 1
    if(num_workers < 1) num_workers <- 1
  } else {
    num_workers <- as.numeric(threads)
  }
  cl <- makeCluster(num_workers)
  registerDoParallel(cl)
  log_msg(paste("Parallel execution enabled with", num_workers, "workers using doParallel."))
} else {
  log_msg("Sequential execution enabled.")
}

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
  if ("all" %in% parts_to_run || "results_production" %in% parts_to_run || "results_analysis" %in% parts_to_run) {
    tryCatch({
      if (identical(tolower(results_type), "numerical")) {
        log_msg(paste("Step 1: Running 01_scenario_fast.R for Scenario", scenario_id))
        params <- list(
          scenario_source_file = scenario_config_path,
          design_source_file = design_config_path,
          subtitle = paste0("Scenario ID: ", scenario_id, "<br>Study design: ", design)
        )
        source("src/01_scenario_fast.R", local = environment())
      } else {
        log_msg(paste("Step 1: Running 01_scenario.qmd for Scenario", scenario_id))
        quarto_render(
          input = "src/01_scenario.qmd",
          output_file = paste0("01_scenario_", scenario_id, "_", design, ".html"), # path not allowed
          execute_params = list(
            "scenario_source_file" = scenario_config_path,
            "design_source_file" = design_config_path,
            "subtitle" = paste0("Scenario ID: ", scenario_id, "<br>Study design: ", design)
          )
        )
      }
      log_msg("Step 1 completed successfully.")
      
    }, error = function(e) {
      log_msg(paste("Error in Step 1 (01_scenario.qmd) for Scenario", scenario_id, ":", e$message), type = "ERROR")
    })
  }

  ######################################
  ### DATA SIMULATION ###

  if ("all" %in% parts_to_run || "results_production" %in% parts_to_run || "results_analysis" %in% parts_to_run) {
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
  if ("all" %in% parts_to_run || "results_production" %in% parts_to_run || "results_analysis" %in% parts_to_run) {
    tryCatch({
      if (identical(tolower(results_type), "numerical")) {
        log_msg(paste("Step 3: Running 02_scenario_data_fast.R for Scenario", scenario_id))
        params <- list(
          scenario_source_file = scenario_config_path,
          design_source_file = design_config_path,
          subtitle = paste0("Scenario ID: ", scenario_id, "<br>Study design: ", design)
        )
        source("src/02_scenario_data_fast.R", local = environment())
      } else {
        log_msg(paste("Step 3: Running 02_scenario_data.qmd for Scenario", scenario_id))
        quarto_render(
          input = "src/02_scenario_data.qmd",
          output_file = paste0("02_scenario_data_", scenario_id, "_", design, ".html"), # path not allowed
          execute_params = list(
            "scenario_source_file" = scenario_config_path,
            "design_source_file" = design_config_path,
            "subtitle" = paste0("Scenario ID: ", scenario_id, "<br>Study design: ", design)
          )
        )
      }
      log_msg("Step 3 completed successfully.")
      
    }, error = function(e) {
      log_msg(paste("Error in Step 3 (02_scenario_data.qmd) for Scenario", scenario_id, ":", e$message), type = "ERROR")
    })
  }


  ######################################
  ### FREM PREDICTION ###

  if ("all" %in% parts_to_run || "results_production" %in% parts_to_run || "results_analysis" %in% parts_to_run) {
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

  if ("all" %in% parts_to_run || "results_production" %in% parts_to_run || "results_analysis" %in% parts_to_run) {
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
    log_msg(paste("Step 6: Running scenario results for Scenario", scenario_id, "using", results_type, "results"))
    for (conc_av in conc_av_list) {
      tryCatch({
        log_msg(paste("  - Processing results for conc_av:", conc_av))
        if (identical(tolower(results_type), "numerical")) {
          params <- list(
            scenario_source_file = scenario_config_path,
            design_source_file = design_config_path,
            conc_av = conc_av
          )
          source("src/03_scenario_results_fast.R", local = environment())
        } else {
          quarto_render(
            input = "src/03_scenario_results.qmd",
            output_file = paste0("03_scenario_results_", scenario_id, "_", design, "_", conc_av, ".html"),
            execute_params = list(
              "scenario_source_file" = scenario_config_path,
              "design_source_file" = design_config_path,
              "conc_av" = conc_av,
              "subtitle" = paste0(
                "Scenario ID: ", scenario_id, 
                "<br>Study design: ", design,
                "<br>Number of concentrations available: ", conc_av
              )
            )
          )
        }

        # Render 03_scenario_key_plots.qmd to output/src/ with file and scenario name
        log_msg(paste("  - Rendering 03_scenario_key_plots.qmd for conc_av:", conc_av))
        quarto_render(
          input = "src/03_scenario_key_plots.qmd",
          output_file = paste0("03_scenario_key_plots_", scenario_id, "_", design, "_", conc_av, ".html"),
          execute_params = list(
            "scenario_source_file" = scenario_config_path,
            "design_source_file" = design_config_path,
            "conc_av" = conc_av,
            "subtitle" = paste0(
              "Scenario ID: ", scenario_id, 
              "<br>Study design: ", design,
              "<br>Number of concentrations available: ", conc_av
            )
          )
        )
      }, error = function(e) {
        log_msg(paste("Error in Step 6 (Results) for Scenario", scenario_id, "conc_av", conc_av, ":", e$message), type = "ERROR")
      })
    }
  }
  



}


# Execute scenarios sequentially or in parallel
total_scenarios <- length(scenario_list)

if (!is.null(config$execution) && config$execution$parallel == TRUE) {
  foreach(i = seq_along(scenario_list), .packages = c("quarto", "here", "yaml")) %dopar% {
    scenario_id <- scenario_list[i]
    # Re-source necessary files inside the worker environment
    source("src/utils_execute_NONMEM.R")
    source("src/utils_logging.R")
    run_single_scenario(scenario_id, i, total_scenarios)
    log_msg(paste0("Finished Scenario ID: ", scenario_id, " (", i, "/", total_scenarios, ")"))
  }
  stopCluster(cl)
} else {
  for (i in seq_along(scenario_list)) {
    scenario_id <- scenario_list[i]
    run_single_scenario(scenario_id, i, total_scenarios)
    log_msg(paste0("Finished Scenario ID: ", scenario_id, " (", i, "/", total_scenarios, ")"))
  }
}

######################################
### SCRIPT 4 ###
# synthesis of results across scenarios
if ("all" %in% parts_to_run || "results_analysis" %in% parts_to_run || "results_summary" %in% parts_to_run) {
  log_msg(paste("Step 7: Running final synthesis (04_results_all.qmd)"))
  tryCatch({
    quarto_render(
      input = "src/04_results_all.qmd",
      output_file = "04_results_all.html"
    )
    log_msg("Final synthesis completed - csv. file generated.")
  }, error = function(e) {
    log_msg(paste("Error in Step 7 (Final Synthesis - CSV):", e$message), type = "ERROR")
  })
}

######################################
### SCRIPT 5 ###
# synthesis of results across scenarios - plots
if ("all" %in% parts_to_run || "results_analysis" %in% parts_to_run || "results_summary" %in% parts_to_run) {
  log_msg(paste("Step 8: Running final synthesis (05_results_all_plots.qmd)"))

  tryCatch({
    quarto_render(
      input = "src/05_results_all_plots.qmd",
      output_file = "05_results_all_plots.html"
    )
    log_msg("Final synthesis completed - plots generated.")
  }, error = function(e) {
    log_msg(paste("Error in Step 7 (Final Synthesis - Plots):", e$message), type = "ERROR")
  })
}

log_msg("Run workflow completed.")
