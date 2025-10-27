library(yaml)
library(quarto)
library(here)
source("src/utils_execute_NONMEM.R")

config <- read_yaml("config/run_control.yml")
scenario_list <- config$scenario_to_run_no
design <- config$design_to_run_no
conc_av_list <- config$conc_av


# Execute scenarios sequentially
for (scenario_id in scenario_list) {

  ######################################
  ### SETUP ###
  # dynamically find the matching scenario script in the config folder
  scenario_config_path <- list.files(
    path = "config/true_mod_params/",
    pattern = paste0(scenario_id, "_"),
    full.names = TRUE
  )

  # study design - at the moment same for all scenarios
  # later loop in a loop could be designed if there are multiple designs to run 
  # however each study design already contains sub-scenarios depending on the number of concentrations available
  design_config_path <- list.files(
    path = "config/study_design/",
    pattern = paste0(design, "_"),
    full.names = TRUE
  )
  
  ######################################
  ### SCRIPT 1 ###
  ### creates the model code and scaffold dataset
  quarto_render(
    input = "src/01_scenario.qmd",
    output_file = paste0("01_scenario_", scenario_id, "_", design, ".html"), # path not allowed
    execute_params = list(
      "scenario_source_file" = scenario_config_path,
      "design_source_file" = design_config_path,
      "subtitle" = paste0("Scenario ID: ", scenario_id, "<br>Study design: ", design)
    )
  )

  ######################################
  ### DATA SIMULATION ###

  execute_nonmem(
    model_type = "sim",
    scenario_id = scenario_id,
    design_id = design,
    conc_av = "all"
  )

  
  ######################################
  ### SCRIPT 2 ###
  # true dataset postprocessing
  quarto_render(
    input = "src/02_scenario_data.qmd",
    output_file = paste0("02_scenario_data_", scenario_id, "_", design, ".html"), # path not allowed
    execute_params = list(
      "scenario_source_file" = scenario_config_path,
      "design_source_file" = design_config_path,
      "subtitle" = paste0("Scenario ID: ", scenario_id, "<br>Study design: ", design)
    )
  )


  ######################################
  ### FREM PREDICTION ###

  for (conc_av in conc_av_list) {
    execute_nonmem(
      model_type = "FREM",
      scenario_id = scenario_id,
      design_id = design,
      conc_av = conc_av
    )
  }


  ######################################
  ### FEM PREDICTION ###

  for (conc_av in conc_av_list) {
    execute_nonmem(
      model_type = "FEM",
      scenario_id = scenario_id,
      design_id = design,
      conc_av = conc_av
    )
  }

  ######################################
  ### SCRIPT 3 ###
  # results processing for one scenario and subscenario
  for (conc_av in conc_av_list) {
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
  



}


######################################
### SCRIPT 4 ###
# synthesis of results across scenarios
quarto_render(
  input = "src/04_results_all.qmd",
  output_file = "04_results_all.html", 
  execute_params = list(
  
  )
)