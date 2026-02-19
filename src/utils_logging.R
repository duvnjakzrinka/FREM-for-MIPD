# Global logging variables
log_buffer <- character()
log_has_error <- FALSE
log_file_path <- NULL

init_logging <- function() {
  log_dir <- "output/logs"
  # define filename but don't create it yet
  log_file_path <<- file.path(log_dir, paste0("run_log_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".txt"))
  
  # Reset buffer and state
  log_buffer <<- character()
  log_has_error <<- FALSE
}

log_msg <- function(message, type = "INFO") {
  timestamp <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  formatted_message <- paste0("[", timestamp, "] [", type, "] ", message)
  
  # Always print to console
  message(formatted_message)
  
  # File logging logic (Lazy Write)
  if (type == "ERROR") {
    # If this is the first error, write everything buffered so far
    if (!log_has_error) {
      log_has_error <<- TRUE
      
      # Ensure directory exists just in case utils_setup didn't run or wasn't included
      log_dir <- dirname(log_file_path)
      if (!dir.exists(log_dir)) dir.create(log_dir, recursive = TRUE)
      
      # Write buffer
      writeLines(log_buffer, log_file_path)
    }
    # Append current error
    cat(formatted_message, "\n", file = log_file_path, append = TRUE)
    
  } else {
    # If we are already in error state, keep writing to file
    if (log_has_error) {
      cat(formatted_message, "\n", file = log_file_path, append = TRUE)
    } else {
      # Otherwise buffer in memory
      log_buffer <<- c(log_buffer, formatted_message)
    }
  }
}
