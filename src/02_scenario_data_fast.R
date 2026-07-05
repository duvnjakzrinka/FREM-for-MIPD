# Scenario data generation fast path.
# This script keeps the data-export side effects from src/02_scenario_data.qmd,
# but removes all plotting and notebook-only output.

if (!exists("params")) {
  stop("This script expects a params list with scenario_source_file and design_source_file.")
}

library(here)
library(dplyr)
library(tidyr)
library(yaml)

config <- yaml::read_yaml(here("config/run_control.yml"))
conc_av_list <- config$conc_av

source(here(params$design_source_file))
source(here(params$scenario_source_file))

true_raw <- read.table(
  here(paste0("artifacts/NONMEM/", scenario_no, "_", design_no, "_sim.tab")),
  sep = "",
  skip = 1,
  header = TRUE
)

dir.create(here("artifacts", "data"), recursive = TRUE, showWarnings = FALSE)

if (0 %in% conc_av_list) {
  a_priori <- true_raw %>%
    rename(
      TRUEIPRED = IPRED,
      TRUECL = CL,
      TRUEV = V,
      TRUECOV1 = COV1,
      TRUECOV2 = COV2
    ) %>%
    mutate(
      DV = ifelse(FREMTYPE != 1, ".", DV),
      COV1 = TRUECOV1,
      MDV = ifelse(DV == ".", 1, 0)
    )

  write.csv(
    a_priori,
    here(paste0("artifacts/data/data_", scenario_no, "_", design_no, "_0.csv")),
    row.names = FALSE,
    quote = FALSE
  )
}

if (1 %in% conc_av_list) {
  a_posteriori_1 <- true_raw %>%
    rename(
      TRUEIPRED = IPRED,
      TRUECL = CL,
      TRUEV = V,
      TRUECOV1 = COV1,
      TRUECOV2 = COV2
    ) %>%
    mutate(
      DV = ifelse(FREMTYPE != 1 & TIME != obs_times[1], ".", DV),
      COV1 = TRUECOV1,
      MDV = ifelse(DV == ".", 1, 0)
    )

  write.csv(
    a_posteriori_1,
    here(paste0("artifacts/data/data_", scenario_no, "_", design_no, "_1.csv")),
    row.names = FALSE,
    quote = FALSE
  )
}

if (2 %in% conc_av_list) {
  a_posteriori_2 <- true_raw %>%
    rename(
      TRUEIPRED = IPRED,
      TRUECL = CL,
      TRUEV = V,
      TRUECOV1 = COV1,
      TRUECOV2 = COV2
    ) %>%
    mutate(
      DV = ifelse(FREMTYPE != 1 & TIME != obs_times[1] & TIME != obs_times[2], ".", DV),
      COV1 = TRUECOV1,
      MDV = ifelse(DV == ".", 1, 0)
    )

  write.csv(
    a_posteriori_2,
    here(paste0("artifacts/data/data_", scenario_no, "_", design_no, "_2.csv")),
    row.names = FALSE,
    quote = FALSE
  )
}
