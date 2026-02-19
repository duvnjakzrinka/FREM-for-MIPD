#' Run a NONMEM model using PsN's execute command
#'
#' This function constructs a model file name and execution command,
#' changes the working directory to the model directory, and then
#' executes the model using PsN via the shell.
#'
#' @param model_type A string specifying the model type (i.e., "sim", "FREM", or "FEM").
#' @param scenario_id A string for the scenario identifier.
#' @param design_id A string for the design identifier.
#' @param conc_av string or integer indicating dataset with how many drug concentrations availble is provided.
#'
#' @return Invisible NULL. The function is called for its side effect
#'         of running a model, which prints output to the console.
#' @export
#'
#' @examples
#' \donotrun{
#' # Assuming 'here' is setup and PsN 'execute' is in your PATH
#' # And scenario_id and design are defined, e.g.:
#' # scenario_id <- "01"
#' # design <- "01"
#' # execute_nonmem(model_type = "sim", scenario_id = "01", design_id = "01")
#' }
#' 

execute_nonmem <- function(model_type, scenario_id, design_id, conc_av) {
  
  # Ensure the 'here' package is available if you use here()
  # If not loaded, you might need to call here::here()
  
  # Define the directory where the model file is located
  model_dir <- here::here("artifacts", "NONMEM")
  
  # Define the model file name using the function arguments
  model_file <- paste0(scenario_id, "_", design_id, "_", conc_av, "_", model_type, ".mod")
  
  # Create the simple command string (delete the run directory)
  command_to_run <- paste("execute -clean=5 -nm_output=", model_file) # assumes PsN is in your system PATH
  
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
}