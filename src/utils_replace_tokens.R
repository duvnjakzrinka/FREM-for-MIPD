replace_tokens <- function(template_lines) {
  # Extract all tokens in the format {{token_name}} from the template
  # str_extract_all() finds all matches of the pattern {{...}}
  # unlist() flattens the list result into a character vector
  # unique() removes duplicate tokens
  toks <- template_lines |>
    str_extract_all("\\{\\{[^}]+\\}\\}") |>
    unlist() |>
    unique()
  
  # Extract variable names by removing the curly braces {{ and }}
  # e.g., "{{CL_median}}" becomes "CL_median"
  keys <- toks |>
    str_remove_all("\\{|\\}")
  
  # Retrieve variable values from the calling environment
  # mget() looks up multiple variable names at once
  # inherits = TRUE searches parent environments if not found locally
  # ifnotfound = list(NULL) returns NULL for missing variables
  env_vals <- mget(keys, envir = parent.frame(), inherits = TRUE, ifnotfound = list(NULL))

  # Fail fast with a clear message when any token has no bound value.
  missing_keys <- names(env_vals)[vapply(env_vals, is.null, logical(1))]
  if (length(missing_keys) > 0) {
    stop(paste0(
      "Missing token values for: ",
      paste(missing_keys, collapse = ", "),
      ". Ensure these variables are defined before calling replace_tokens()."
    ))
  }
  
  # Create a named replacement mapping: tokens -> values
  # purrr::map_chr(as.character) converts each value to a character string
  # map_chr returns a character vector (not a list) 
  # setNames() assigns names using the original token format (with braces)
  repl <- env_vals |>
    purrr::map_chr(as.character) |>
    setNames(toks)
  
  # Perform the replacements and return as a single string
  # Use reduce() to sequentially apply each replacement with fixed = TRUE
  # This treats tokens as literal strings, not regex patterns (avoiding issues with special chars like {})
  # paste(collapse = "\n") combines all lines into one string with newlines
  result <- purrr::reduce2(
    .x = names(repl),      # token patterns like "{{variable}}"
    .y = unname(repl),     # replacement values
    .f = ~str_replace_all(..1, fixed(..2), ..3),  # replace with fixed string matching
    .init = paste(template_lines, collapse = "\n")
  )
  
  result
}