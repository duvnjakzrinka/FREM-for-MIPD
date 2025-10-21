library(yaml)
library(quarto)

config <- read_yaml("config/run_control.yml")
scenario_list <- config$scenario_to_run_no


# Execute scenarios sequentially
for (scenario_id in scenario_list) {

  # dynamically find the matching scenario script in the config folder
  file_pattern <- paste0(scenario_id, "_")
  scenario_config_path <- list.files(
    path = "config/true_mod_params/",
    pattern = file_pattern,
    full.names = TRUE
  )

  # 1st script to run creates the model code and datasets
  quarto_render(
    input = "src/01_scenario.qmd",
    output_file = paste0("01_scenario_", scenario_id, ".html"), # path not allowed
    execute_params = list(
      "scenario_source_file" = scenario_config_path
    )
  )

  # execute simulation
  ### PLACEHOLDER ###

  # execute true dataset postprocessing
  quarto_render(
    input = "src/02_scenario_data.qmd",
    output_file = paste0("01_scenario_", scenario_id, ".html"), # path not allowed
    execute_params = list(
      "scenario_source_file" = scenario_config_path
    )
  )

}