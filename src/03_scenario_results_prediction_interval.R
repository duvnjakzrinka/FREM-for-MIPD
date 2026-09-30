# =============================================================================
# 03_scenario_results_prediction_interval.R
# =============================================================================
# Derives 5th-95th prediction interval coverage for FREM and FEM via simulation.
# This script is called optionally (steered by run_control.yml: prediction_interval: TRUE)
# after 03_scenario_results_fast.R.
#
# It isolates nlmixr2, rxode2, and parallel future dependencies, computes coverage
# percentages for conc_av == 0, reads the short_summary CSV table, and updates it.
# =============================================================================

# Verify required parameters exist in calling environment
if (!exists("params")) {
  stop("This script expects a 'params' list with scenario_source_file, design_source_file, and conc_av.")
}

# Load required packages (nlmixr2 is isolated exclusively to this workflow step)
library(here)
library(dplyr)
library(tidyr)
library(future.apply)
library(nlmixr2)
library(rxode2)

# Source the nlmixr 1-compartment model solver and scenario/design parameters
source(here("config/nlmixr/1-cmt.R"))
source(here(params$design_source_file))
source(here(params$scenario_source_file))

# Initialize interval coverage metrics
FREM_pct_inside_5_95 <- NA_real_
FEM_pct_inside_5_95  <- NA_real_

# Prediction intervals are derived for the a priori case (conc_av == 0)
if (params$conc_av == 0) {

  message("[", Sys.time(), "] Starting prediction interval derivation for Scenario ", scenario_no, " (conc_av = 0)...")

  # Compile the ODE model in the main session before launching parallel workers
  # to prevent workers from contending for file locks on the compiled C++ shared object.
  compiled_mod <- rxode2::rxode2(mod_no_IIV)

  # Detect physical CPU cores and initialize future multisession background workers
  cores_to_use <- parallel::detectCores(logical = FALSE)
  future::plan(future::multisession, workers = cores_to_use)

  # Load the scenario variance-covariance bundle containing empirical priors and conditional coefficients
  varcov_bundle <- readRDS(
    here("artifacts", "varcov", paste0(scenario_no, "_", design_no, "_varcov_bundle.rds"))
  )

  # Select observation time point for evaluation (first observation time)
  obs_time_to_use <- varcov_bundle$obs_times[params$conc_av + 1]

  # Load FREM simulation table to obtain true simulated patient IPRED and COV1
  FREM <- read.table(
    here("artifacts", "NONMEM", paste0(scenario_no, "_", design_no, "_", params$conc_av, "_FREM.tab")),
    sep = "",
    skip = 1,
    header = TRUE
  )

  # Extract true individual values for concentration, ID, and observed covariate
  truth_data <- FREM |>
    filter(TIME == obs_time_to_use, FREMTYPE == 0, EVID == 0) |>
    dplyr::select(ID, TRUEIPRED, TRUECOV1) |>
    distinct() |>
    arrange(ID)

  # Helper function to simulate 1000 profiles per patient and evaluate coverage
  simulate_coverage <- function(model_label, bundle_object) {

    # FREM is centered on the joint means, while FFEM uses the conditional mean from the bundle
    base_mean <- if (model_label == "FREM") {
      varcov_bundle$frem_means[c("CL", "VC")]
    } else {
      bundle_object$conditional_mean[c("CL", "VC")]
    }
    cov1_center <- varcov_bundle$frem_means[["COV1"]]

    # Parameter-covariate slope relationships and conditional covariance
    cov1_slope <- bundle_object$coefficients[c("CL", "VC"), "COV1"]
    conditional_cov <- bundle_object$conditional_cov[c("CL", "VC"), c("CL", "VC")]

    # Split patients into chunks across available worker cores
    chunk_indices <- cut(seq_len(nrow(truth_data)), breaks = cores_to_use, labels = FALSE)
    patient_chunks <- split(truth_data, chunk_indices)

    # Worker processing function for a single patient chunk
    process_chunk <- function(chunk_truth) {

      # Single thread per worker to prevent CPU over-subscription inside OpenMP
      rxode2::setRxThreads(threads = 1)

      n_sim <- 1000L
      n_patients <- nrow(chunk_truth)
      total_rows <- n_patients * n_sim

      # Expand patient rows by simulation count
      sim_input <- chunk_truth[rep(seq_len(n_patients), each = n_sim), ]

      # Vectorized individual conditional mean shifts
      mean_shift <- as.numeric(sim_input$TRUECOV1 - cov1_center)
      cl_mean <- as.numeric(base_mean["CL"]) + as.numeric(cov1_slope["CL"]) * mean_shift
      vc_mean <- as.numeric(base_mean["VC"]) + as.numeric(cov1_slope["VC"]) * mean_shift

      # Sample random inter-individual deviations (ETAs) from conditional covariance matrix
      zero_etas <- MASS::mvrnorm(n = total_rows, mu = c(0, 0), Sigma = conditional_cov)
      cl_eta_final <- cl_mean + zero_etas[, 1]
      vc_eta_final <- vc_mean + zero_etas[, 2]

      # Construct individual parameter data frame (transform if log-normally distributed)
      sim_input_fast <- data.frame(
        id = seq_len(total_rows),
        ICL = if (PK_dist == "lognorm") CL_median * exp(cl_eta_final) else cl_eta_final,
        IV  = if (PK_dist == "lognorm") VC_median * exp(vc_eta_final) else vc_eta_final
      )

      # Build dosing and observation event table
      dose_ev <- data.frame(id = sim_input_fast$id, time = 0, amt = dose_amt, cmt = 1, evid = 1)
      obs_ev  <- data.frame(id = sim_input_fast$id, time = obs_time_to_use, amt = 0, cmt = 1, evid = 0)
      ev_tab  <- rbind(dose_ev, obs_ev)
      ev_tab  <- ev_tab[order(ev_tab$id, ev_tab$time), ]

      # Solve differential equations using pre-compiled model
      sim_output <- rxode2::rxSolve(
        compiled_mod,
        ev_tab,
        iCov = sim_input_fast,
        covsInterpolation = "linear",
        addCov = FALSE,
        returnType = "data.frame"
      )

      # Extract concentrations at target observation time
      c1_obs <- sim_output$c1[sim_output$time == obs_time_to_use]

      # Reshape into matrix: rows = patients, columns = 1000 simulations
      c1_matrix <- matrix(c1_obs, nrow = n_patients, ncol = n_sim, byrow = TRUE)

      # Compute 5th and 95th percentiles across each row
      quantiles <- t(apply(c1_matrix, 1, quantile, probs = c(0.05, 0.95), na.rm = TRUE))

      # Check if true simulated concentration falls within the 5th-95th percentile interval
      inside_5_95 <- chunk_truth$TRUEIPRED >= quantiles[, 1] & chunk_truth$TRUEIPRED <= quantiles[, 2]
      return(inside_5_95)
    }

    message("[", Sys.time(), "] Distributing ", model_label, " to ", cores_to_use, " background workers...")

    # Distribute simulation chunks across workers using future_lapply
    parallel_results <- future.apply::future_lapply(
      X = patient_chunks,
      FUN = process_chunk,
      future.seed = TRUE,
      future.packages = c("rxode2", "MASS"),
      future.globals = c(
        "compiled_mod",
        "PK_dist", "CL_median", "VC_median",
        "dose_amt", "obs_time_to_use", "cov1_center",
        "base_mean", "cov1_slope", "conditional_cov"
      )
    )

    # Flatten results into single vector and return percentage coverage
    all_inside_5_95 <- unlist(parallel_results)
    message("[", Sys.time(), "] Finished ", model_label, " simulations.")
    return(mean(all_inside_5_95, na.rm = TRUE) * 100)
  }

  # 1. Run FREM prediction interval evaluation
  set.seed(123)
  rxSetSeed(123)
  FREM_pct_inside_5_95 <- simulate_coverage("FREM", varcov_bundle$red_FREM)

  # 2. Run FEM prediction interval evaluation
  set.seed(123)
  rxSetSeed(123)
  FEM_pct_inside_5_95 <- simulate_coverage("FEM", varcov_bundle$FFEM)

  # Close background worker sessions
  future::plan(future::sequential)

  message("\n=== FINAL COVERAGE RESULTS ===")
  message("FREM 5th-95th Coverage: ", round(FREM_pct_inside_5_95, 2), "%")
  message("FEM 5th-95th Coverage:  ", round(FEM_pct_inside_5_95, 2), "%")
  message("==============================")
}

# -----------------------------------------------------------------------------
# Read short_summary CSV, update prediction interval columns, and re-export
# -----------------------------------------------------------------------------
summary_csv_path <- here(
  "output", "results",
  paste0("short_summary_", scenario_no, "_", design_no, "_", params$conc_av, ".csv")
)

if (file.exists(summary_csv_path)) {
  # Read existing summary table generated by 03_scenario_results_fast.R
  summary_table <- read.csv(summary_csv_path, stringsAsFactors = FALSE)

  # Update or append the prediction interval columns
  summary_table$FREM_pct_inside_5_95 <- FREM_pct_inside_5_95
  summary_table$FEM_pct_inside_5_95  <- FEM_pct_inside_5_95

  # Save updated CSV table back to disk
  write.csv(summary_table, summary_csv_path, row.names = FALSE, quote = FALSE)
  message("[", Sys.time(), "] Updated prediction interval results in: ", summary_csv_path)
} else {
  warning("Summary table not found at: ", summary_csv_path, ". Prediction interval metrics could not be appended.")
}
