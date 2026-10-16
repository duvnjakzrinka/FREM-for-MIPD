
setup_project_folders <- function() {
  # List of required directories
  required_dirs <- c(
    "config",
    "src",
    "artifacts/data",
    "artifacts/varcov",
    "artifacts/NONMEM",
    "output/figures",
    "output/figures/per_scenario",
    "output/tables",
    "output/tables/per_scenario",
    "output/logs",
    "output/src"
  )

  for (dir in required_dirs) {
    if (!dir.exists(dir)) {
      dir.create(dir, recursive = TRUE)
      message(paste("Created directory:", dir))
    }
  }
}
