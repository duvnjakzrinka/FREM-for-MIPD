# Numerics-only scenario results.
# This script mirrors the concentration-related parts of src/03_scenario_results.qmd,
# but keeps only the values needed for the final scenario summary CSV.
# It does not create plots and it does not export the per-individual table.

# params <- list(
#   scenario_source_file = "config/true_mod_params/10000___cov2_-2p5__corr_-0p5__eff_0p7__iiv_80__ruv_20.R",
#   design_source_file = "config/study_design/01_q1d.R",
#   conc_av = 0
# )


if (!exists("params")) {
    stop("This script expects a params list with scenario_source_file, design_source_file, and conc_av.")
}

#library(MASS)
library(here)
library(dplyr)
library(tidyr)
library(future.apply)

# Load the model solver and the scenario/design definitions.
source(here("config/nlmixr/1-cmt.R"))
source(here(params$design_source_file))
source(here(params$scenario_source_file))

# -----------------------------------------------------------------------------
# Load NONMEM output tables
# -----------------------------------------------------------------------------

FREM <- read.table(
    here("artifacts", "NONMEM", paste0(scenario_no, "_", design_no, "_", params$conc_av, "_FREM.tab")),
    sep = "",
    skip = 1,
    header = TRUE
)

FEM <- read.table(
    here("artifacts", "NONMEM", paste0(scenario_no, "_", design_no, "_", params$conc_av, "_FEM.tab")),
    sep = "",
    skip = 1,
    header = TRUE
)

all_data_raw <- bind_rows(
    FEM = FEM,
    FREM = FREM,
    .id = "model_type" # new column to keep track where the certain data came from
)

# -----------------------------------------------------------------------------
# A) Per-individual analysis
# -----------------------------------------------------------------------------
# 1) Calculate absolute concentration bias for each individual and model type.
# 2) Calculate FEM - FREM improvement in absolute bias.

concentration_data <- all_data_raw %>%
    filter(MDV == 1, # observations at trough (of interest)
        EVID == 0,
        FREMTYPE == 0 # concentration flag
        ) %>%
    group_by(ID, model_type) %>%
    slice(1) %>% # analysis of the next trough only (the first one missing)
    ungroup() %>%
    dplyr::select(model_type, ID, IPRED, TRUEIPRED, TRUECOV1) %>%
    mutate(
        abs_bias = abs(IPRED - TRUEIPRED)
    )

bias_comparison <- concentration_data %>%
    dplyr::select(ID, TRUEIPRED, TRUECOV1, model_type, abs_bias) %>%
    tidyr::pivot_wider(
        id_cols = c(ID, TRUEIPRED, TRUECOV1),
        names_from = model_type,
        values_from = abs_bias,
        names_glue = "{model_type}_abs_bias"
    ) %>%
    mutate(
        improvement_abs_bias = FEM_abs_bias - FREM_abs_bias
    )

# 2) Extract the FREM estimate of COV2.
#    This is kept as a scenario-level value. For conc_av != 0 the field stays empty.
COV2_est_median <- NA_real_
if (params$conc_av == 0) {
    COV2_est_median <- all_data_raw %>%
        filter(model_type == "FREM", MDV == 1, EVID == 0, FREMTYPE == 2) %>%
        summarise(value = median(IPRED, na.rm = TRUE)) %>%
        pull(value)
}



# 3) For conc_av == 0 only, simulate 1000 profiles per individual and evaluate whether
#    TRUEIPRED falls inside the 5th-95th simulated interval, separately for FREM and FEM.
FREM_pct_inside_5_95 <- NA_real_
FEM_pct_inside_5_95 <- NA_real_

if (params$conc_av == 0) {
    
    # --- PRE-COMPILATION FIX ---
    # Compile the model in the main session BEFORE starting parallel workers.
    # This prevents the workers from fighting over the rxode2 lock file.
    compiled_mod <- rxode2::rxode2(mod_no_IIV)
    
    # Setup future multisession
    cores_to_use <- parallel::detectCores(logical = FALSE)
    future::plan(future::multisession, workers = cores_to_use)
    
    varcov_bundle <- readRDS(
        here("artifacts", "varcov", paste0(scenario_no, "_", design_no, "_varcov_bundle.rds"))
    )

    obs_time_to_use <- varcov_bundle$obs_times[params$conc_av + 1]
    
    truth_data <- FREM %>%
        filter(TIME == obs_time_to_use, FREMTYPE == 0, EVID == 0) %>%
        dplyr::select(ID, TRUEIPRED, TRUECOV1) %>%
        distinct() %>%
        arrange(ID)

    simulate_coverage <- function(model_label, bundle_object) {
        
        # FREM is centered on the joint means, while FFEM uses the conditional mean from the bundle.
        base_mean <- if (model_label == "FREM") {
            varcov_bundle$frem_means[c("CL", "VC")]
        } else {
            bundle_object$conditional_mean[c("CL", "VC")]
        }
        cov1_center <- varcov_bundle$frem_means[["COV1"]]

        # differentiation between FREM and FFEM
        cov1_slope <- bundle_object$coefficients[c("CL", "VC"), "COV1"]
        conditional_cov <- bundle_object$conditional_cov[c("CL", "VC"), c("CL", "VC")]

        # split the dataset into chunks for parallel processing (equal to the number of cores)
        # truth data has the length of the number of patients, so the split is on the original patient level
        chunk_indices <- cut(seq_len(nrow(truth_data)), breaks = cores_to_use, labels = FALSE)
        patient_chunks <- split(truth_data, chunk_indices)
        
        process_chunk <- function(chunk_truth) {
            
            # Disable OpenMP inside the worker to prevent nested threading crashes
            rxode2::setRxThreads(threads = 1)
            
            n_sim <- 1000L
            n_patients <- nrow(chunk_truth)
            total_rows <- n_patients * n_sim
            
            # Expand data
            sim_input <- chunk_truth[rep(seq_len(n_patients), each = n_sim), ]
            
            # Vectorized ETA Mean Calculation
            mean_shift <- as.numeric(sim_input$TRUECOV1 - cov1_center)
            cl_mean <- as.numeric(base_mean["CL"]) + as.numeric(cov1_slope["CL"]) * mean_shift
            vc_mean <- as.numeric(base_mean["VC"]) + as.numeric(cov1_slope["VC"]) * mean_shift
            
            # Draw ETAs
            zero_etas <- MASS::mvrnorm(n = total_rows, mu = c(0, 0), Sigma = conditional_cov)
            cl_eta_final <- cl_mean + zero_etas[, 1]
            vc_eta_final <- vc_mean + zero_etas[, 2]
            
            sim_input_fast <- data.frame(
                id = seq_len(total_rows),
                ICL = if (PK_dist == "lognorm") CL_median * exp(cl_eta_final) else cl_eta_final,
                IV  = if (PK_dist == "lognorm") VC_median * exp(vc_eta_final) else vc_eta_final
            )
            
            # Fast Event Table
            dose_ev <- data.frame(id = sim_input_fast$id, time = 0, amt = dose_amt, cmt = 1, evid = 1)
            obs_ev <- data.frame(id = sim_input_fast$id, time = obs_time_to_use, amt = 0, cmt = 1, evid = 0)
            
            ev_tab <- rbind(dose_ev, obs_ev)
            ev_tab <- ev_tab[order(ev_tab$id, ev_tab$time), ]

            # Solve directly using the PRE-COMPILED object
            sim_output <- rxode2::rxSolve(
                compiled_mod, # <--- Uses the inherited, pre-compiled model
                ev_tab,
                iCov = sim_input_fast,
                covsInterpolation = "linear",
                addCov = FALSE,         
                returnType = "data.frame"
            )
            
            # --- MATRIX RESHAPE TRICK ---
            
            # 1. Filter: The solver returns every time point requested. We only care
            # about concentrations at the specific observation time (obs_time_to_use).
            c1_obs <- sim_output$c1[sim_output$time == obs_time_to_use]
            
            # 2. Reshape: Convert the long vector of concentrations into a matrix.
            # We set nrow = n_patients and ncol = n_sim (1000).
            # 'byrow = TRUE' is crucial here; it places all 1000 simulations for
            # Patient 1 into Row 1, Patient 2 into Row 2, etc.
            c1_matrix <- matrix(c1_obs, nrow = n_patients, ncol = n_sim, byrow = TRUE)
            
            # 3. Quantiles: Calculate the 5th and 95th percentiles for each patient.
            # apply(..., 1, ...) runs the quantile function across every row (patient).
            # The t() function transposes the result, giving us a clean table where
            # column 1 is the 5th percentile (q05) and column 2 is the 95th (q95).
            quantiles <- t(apply(c1_matrix, 1, quantile, probs = c(0.05, 0.95), na.rm = TRUE))
            
            # 4. Coverage Check: Vectorized evaluation.
            # We compare the 'truth' concentration against the simulated bounds for
            # all patients in this chunk simultaneously. This results in a simple
            # vector of TRUE/FALSE values (one per patient).
            inside_5_95 <- chunk_truth$TRUEIPRED >= quantiles[, 1] & chunk_truth$TRUEIPRED <= quantiles[, 2]
            
            # Return the boolean vector to the master process for final averaging.
            return(inside_5_95)
        }
        
        message("[", Sys.time(), "] Distributing ", model_label, " to ", cores_to_use, " background workers...")
        
        # Execute chunks with EXPLICIT global variable exports
        # 'future_lapply' behaves exactly like 'lapply', but it distributes
        # the iterations across your multiple CPU cores.
        parallel_results <- future.apply::future_lapply(
            X = patient_chunks,  # The list of data chunks we prepared for the workers
            FUN = process_chunk, # The actual calculation function each worker will run
            
            # 1. Reproducibility: 'future.seed = TRUE' ensures that even though
            # tasks run in parallel, random numbers (for mvrnorm) are reproducible
            # across workers, preventing "random" discrepancies between runs.
            future.seed = TRUE,
            
            # 2. Package Loading: Background workers are "clean" R sessions.
            # They do not inherit your main session's loaded libraries,
            # so we must explicitly tell them to load these packages.
            future.packages = c("rxode2", "MASS"),
            
            # 3. Data Export: Workers cannot see variables in your main
            # environment by default. We list them here to 'copy' them.
            future.globals = c(
                "compiled_mod", # <--- Safe export of the pre-compiled C++ model
                "PK_dist", "CL_median", "VC_median",
                "dose_amt", "obs_time_to_use", "cov1_center",
                "base_mean", "cov1_slope", "conditional_cov"
            )
        )
        
        # 4. Aggregation: Each worker returns a smaller vector of TRUE/FALSE
        # results for their assigned chunk. 'unlist' takes those separate
        # pieces and merges them back into one flat vector for the final result.
        all_inside_5_95 <- unlist(parallel_results)
        
        message("[", Sys.time(), "] Finished ", model_label, " simulations.")
        return(mean(all_inside_5_95, na.rm = TRUE) * 100)
    }

    # 1. Run FREM
    set.seed(123)
    rxSetSeed(123)
    FREM_pct_inside_5_95 <- simulate_coverage("FREM", varcov_bundle$red_FREM)

    # 2. Run FEM
    set.seed(123)
    rxSetSeed(123)
    FEM_pct_inside_5_95 <- simulate_coverage("FEM", varcov_bundle$FFEM)

    # Close background sessions
    future::plan(future::sequential)
    
    # PRINT THE FINAL RESULTS TO CONSOLE
    message("\n=== FINAL COVERAGE RESULTS ===")
    message("FREM 5th-95th Coverage: ", round(FREM_pct_inside_5_95, 2), "%")
    message("FEM 5th-95th Coverage:  ", round(FEM_pct_inside_5_95, 2), "%")
    message("==============================")
}

# -----------------------------------------------------------------------------
# B) Per-scenario analysis
# -----------------------------------------------------------------------------
# Summarise the individual-level bias comparison into a single row for the scenario.

scenario_summary <- bias_comparison %>%
    summarise(
        scenario_code = paste(scenario_no, design_no, params$conc_av, sep = "_"),
        scenario = scenario_description,
        design = design_description,
        available_conc = params$conc_av,
        task_code = substr(scenario_no, 1, 5),
        scenario_no = scenario_no,
        design_no = design_no,

        median_improvement_abs_bias = median(improvement_abs_bias, na.rm = TRUE),
        prop_pos_abs_bias = mean(improvement_abs_bias > 0, na.rm = TRUE) * 100,
        min_improvement_abs_bias = min(improvement_abs_bias, na.rm = TRUE),
        q1_improvement_abs_bias = as.numeric(quantile(improvement_abs_bias, probs = 0.25, na.rm = TRUE, names = FALSE)),
        q3_improvement_abs_bias = as.numeric(quantile(improvement_abs_bias, probs = 0.75, na.rm = TRUE, names = FALSE)),
        max_improvement_abs_bias = max(improvement_abs_bias, na.rm = TRUE),

        COV2_est_median = COV2_est_median,
        FREM_pct_inside_5_95 = FREM_pct_inside_5_95,
        FEM_pct_inside_5_95 = FEM_pct_inside_5_95,

        # Scenario parameters are carried through so the CSV remains self-contained.
        CL_median = CL_median,
        VC_median = VC_median,
        PK_dist = PK_dist,
        CL_spread = CL_spread,
        VC_spread = VC_spread,
        CL_VC_corr = CL_VC_corr,
        COV2_dist = COV2_dist,
        COV2_center = COV2_center,
        COV2_spread = COV2_spread,
        COV2_missing_val = COV2_missing_val,
        COV1_dist = COV1_dist,
        COV1_center = COV1_center,
        COV1_spread = COV1_spread,
        COV1_COV2_corr = COV1_COV2_corr,
        COV2_CL_corr = COV2_CL_corr,
        COV2_VC_corr = COV2_VC_corr,
        COV1_VC_corr = COV1_VC_corr,
        COV1_CL_corr = COV1_CL_corr,
        RUV_PK_cv = RUV_PK_cv,
        RUV_COV2_sigma = RUV_COV2_sigma,
        scenario_description = scenario_description,
        design_description = design_description,
        base_model_file = if (exists("base_model_file")) base_model_file else NA,
        .groups = "drop"
    )

# Make sure the export folder exists when this script is run directly.
dir.create(here("output", "results"), recursive = TRUE, showWarnings = FALSE)

# Write one scenario-level CSV only.
write.csv(
    scenario_summary,
    here("output", "results", paste0("short_summary_", scenario_no, "_", design_no, "_", params$conc_av, ".csv")),
    row.names = FALSE,
    quote = FALSE
)


