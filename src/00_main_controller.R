library(yaml)
library(quarto)
library(here)

config <- read_yaml("config/run_control.yml")
scenario_list <- config$scenario_to_run_no
design <- config$design_to_run_no


# Execute scenarios sequentially
for (scenario_id in scenario_list) {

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
  

  ### 1st script to run creates the model code and scaffold dataset
  quarto_render(
    input = "src/01_scenario.qmd",
    output_file = paste0("01_scenario_", scenario_id, "_", design, ".html"), # path not allowed
    execute_params = list(
      "scenario_source_file" = scenario_config_path,
      "design_source_file" = design_config_path,
      "subtitle" = paste0("Scenario ID: ", scenario_id, "<br>Study design: ", design)
  )
  )

  ### execute simulation

  # Define the directory where the model file is located
  model_dir <- here("artifacts", "NONMEM")

  # Define the model file name
  model_file <- paste0(scenario_id, "_", design, "_sim.mod")

  # Create the simple command string
  command_to_run <- paste("execute", model_file) # assumes PsN is in your system PATH

  # Execute PsN (it does not work with system2() function)
  withr::with_dir( # run the command in the correct location
  new = model_dir,  # Temporarily "cd" into this directory
  {
    # This code block is executed from *inside* model_dir
    shell(
      cmd = command_to_run,   # The command string to run in the shell
      wait = TRUE,            # Wait for the run to complete
      intern = FALSE          # This prints output directly to your console
    )
  }
)


  ### execute true dataset postprocessing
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