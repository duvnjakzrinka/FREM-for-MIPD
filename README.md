# Simulation Study: Full Random-Effects Models (FREM) vs Full Fixed-Effects Models (FFEM) for Model-Informed Precision Dosing (MIPD) with Missing Covariates

## 📖 Project Overview

### Background
In clinical practice, missing covariate data (e.g., genetic tests, biomarkers) often limits the application of Model-Informed Precision Dosing (MIPD). Traditionally, when a covariate in a fixed-effects model is missing, its typical (population median) value is assumed. This assumption can lead to biased *a priori* predictions (since other covariate effects are conditioned on the missing covariate) and biased *a posteriori* predictions (due to unaccounted inter-individual variability). 

**Full Random-Effects Models (FREM)** model covariates as random effects alongside pharmacokinetic (PK) parameters, treating them as observations. This implicit handling of missing data, along with the ability to handle correlated covariates, makes FREM a promising approach for MIPD.

### Objectives
This simulation study investigates whether, and under what conditions, utilizing FREM provides predictive advantages over Full Fixed-Effects Models (FFEM) within an MIPD workflow when a covariate is missing for an individual.

---

## 🔬 Methodology Pipeline

The project evaluates predictive performance by manipulating multivariate normal (MVN) distributions of PK parameters and covariates:

1. **Base Joint Distribution:** A 4-dimensional joint MVN distribution of covariates (COV1, COV2) and PK parameters (CL, Vc) describing the typical population (**FREM**).
2. **Data Simulation:** The 4D MVN is mathematically converted into a 3D conditional MVN distribution conditioned on one covariate (COV2). This is used to simulate a test population of patients in NONMEM where the conditioned covariate is set to "missing".
3. **Model Derivation:** The 4D MVN is also converted into a 2D conditional MVN distribution (conditioned on *all* covariates) to represent the **FFEM**.
4. **Predictive Evaluation:**
   - **FFEM Evaluation:** Missing covariates are imputed with the typical population center (median).
   - **FREM Evaluation:** Missing covariates are implicitly estimated from other observed covariates and PK data.
5. **Evaluation Metrics:** Absolute and relative prediction errors for drug concentrations (at trough), individual clearance (CL) estimates, and covariate estimations across 0, 1, and 2 available Therapeutic Drug Monitoring (TDM) samples.

---

## 📂 Project Architecture

The project is organized into four main directories:

- `config/`: Contains run control settings, study designs, model templates, and scenario parameter files.
- `src/`: Contains all R scripts and Quarto documents orchestrating the simulation, NONMEM executions, analysis, and reporting.
- `artifacts/`: Intermediate storage for generated NONMEM model files (`.mod`), simulation/prediction tables (`.tab`), dataset CSVs, and variance-covariance bundles (`.rds`).
- `output/`: Final user-facing results, including per-scenario summary CSVs (`output/tables/per_scenario/`), merged cross-scenario tables (`output/tables/`), figures (`output/figures/per_scenario/`), reports (`output/src/`), and execution logs (`output/logs/`).

---

## 🛠️ How to Execute Scenarios

There are two primary ways to run simulations in this repository:
1. **Running a Custom Scenario on Your Own (Single or Manual Selection)**
2. **Generating and Running Scenarios in Batches (Grid Search)**

---

### Workflow 1: Creating and Running a Custom Scenario on Your Own

If you want to test a specific parameter combination (e.g., custom clearance, correlation, or covariate missingness level):

#### Step 1: Create your scenario file
All custom scenario parameter files must be placed in the `config/true_mod_params/` folder with a `.R` extension.

The easiest way is to copy an existing scenario file or base template (e.g., from `config/base_models/`):

```bash
# Example: copy a base model to create a new custom scenario
cp config/base_models/01_short_opposite.R config/true_mod_params/my_custom_scenario.R
```

#### Step 2: Edit parameters inside your scenario file
Open your newly created file (`config/true_mod_params/my_custom_scenario.R`) and set your parameters:

```R
# Identifier and description
scenario_no <- 'my_custom_scenario'
scenario_description <- 'Custom Scenario: High IIV and Strong Correlation'

# True PK parameters (1-compartment IV model)
CL_median <- 4    # Median clearance (L/h)
VC_median <- 40   # Median volume of distribution (L)
PK_dist <- "lognorm" # "lognorm" or "norm"

# Inter-individual variability (IIV) in PK parameters
CL_spread <- 80   # CV% for lognorm (or SD for norm)
VC_spread <- 20   # CV% for lognorm (or SD for norm)
CL_VC_corr <- 0.4 # Correlation between CL and Vc

# Missing Covariate (COV2)
COV2_dist <- "norm"
COV2_center <- 70   # Population mean/center
COV2_spread <- 25   # Standard deviation
COV2_missing_val <- -2 # Missing value expressed as number of SDs from mean (e.g. -2, 0, 1.5)

# Observed Covariate (COV1)
COV1_dist <- "norm"
COV1_center <- 50
COV1_spread <- 10

# Correlation structure
COV1_COV2_corr <- -0.5 # Correlation between COV1 and COV2
COV2_CL_corr   <- 0.7  # Correlation between missing COV2 and CL
COV2_VC_corr   <- 0.4  # Correlation between missing COV2 and Vc
COV1_CL_corr   <- -0.3 # Correlation between observed COV1 and CL
COV1_VC_corr   <- -0.4 # Correlation between observed COV1 and Vc

# Residual unexplained variability (RUV)
RUV_PK_cv <- 20 # Proportional residual error (%)
RUV_COV2_sigma <- "0.0000001 FIX" # Additive residual variance for missing covariate
```

#### Step 3: Configure `config/run_control.yml`
Open `config/run_control.yml` and adjust the settings:

1. **Turn off grid generation**: Set `generate_scenarios: FALSE`.
2. **Specify your scenario**: Add your scenario name (with or without `.R`) under `scenario_to_run_no`:
   ```yaml
   generate_scenarios: FALSE
   
   scenario_to_run_no:
     - "my_custom_scenario"
   ```
   *(Note: You can list multiple scenario names to run them sequentially, or specify `"all"` to run all scenario files found in `config/true_mod_params/`).*

3. **Select workflow parts to run**:
   ```yaml
   parts_to_run:
     - "all" # Options: "all", "results_production", "results_analysis", "across_scenarios"
   ```
4. **Choose concentration availability (TDM samples)**:
   ```yaml
   conc_av:
     - 0 # A priori (0 samples)
     - 1 # 1 sample available at 24h
     - 2 # 2 samples available at 24h & 48h
   ```
5. **Choose study design**:
   ```yaml
   design_to_run_no:
     - "01" # References config/study_design/01_q1d.R
   ```
6. **Set prediction interval coverage calculation**:
   ```yaml
   prediction_interval: TRUE # Set TRUE to derive 5th-95th percentile coverage via rxode2
   ```

#### Step 4: Run the main controller
In R or RStudio, run:
```R
source("src/00_main_controller.R")
```

---

### Workflow 2: Generating and Running Scenarios in Batches

When evaluating trends across a grid of parameter values, scenarios can be automatically generated and executed in batches.

#### Method A: Automated Single Grid Search via `config/run_control.yml`

1. Open `config/run_control.yml`.
2. Enable scenario generation:
   ```yaml
   generate_scenarios: TRUE
   ```
3. Configure the `scenario_grid` block:
   - `base_file`: The template scenario file located in `config/base_models/`.
   - `variables`: Define the parameter range using `min`, `max`, and `length_out` for each variable:
   ```yaml
   scenario_grid:
     base_file: "01_short_opposite.R"
     variables:
       COV2_missing_val: { min: -2.5, max: 2.5, length_out: 11 } # Varies from -2.5 to +2.5 SD
       COV1_COV2_corr:   { min: -0.5, max: -0.5, length_out: 1 }  # Kept constant
       COV2_CL_corr:     { min: 0.1,  max: 0.9, length_out: 9 }  # Varies from 0.1 to 0.9
       CL_spread:        { min: 80,   max: 80,  length_out: 1 }  # Kept constant
       RUV_PK_cv:        { min: 20,   max: 20,  length_out: 1 }  # Kept constant
   ```
4. Run the main controller:
   ```R
   source("src/00_main_controller.R")
   ```
   **What happens automatically**:
   - `src/utils_generate_scenarios.R` interpolates the grid and creates corresponding `.R` files in `config/true_mod_params/`.
   - Files are named using the base model ID and a 5-digit binary code prefix (e.g. `01_10100___...`) indicating which of the 5 parameters deviate from the base template.
   - The controller executes all generated scenarios sequentially, creates summary files in `output/tables/per_scenario/`, merges them into `output/tables/summary_scenario_results.csv`, and renders the global report `05_results_global.html`.
   - **Smart Caching**: Scenarios that already have completed output tables are automatically skipped.

---

#### Method B: Automated Scenario Sweep via `config/run_control.yml`

To evaluate parameter variations across multiple dimensions (e.g. correlation, IIV, and RUV vs. missing covariate value):

1. Configure `scenario_grid` in `config/run_control.yml` with `COV2_missing_val` as the primary sweep variable and each secondary variable under `variables:` with step size (`by:`).
2. Run the pipeline directly:
   ```R
   source("src/00_main_controller.R")
   ```
   **What happens**:
   - `src/utils_generate_scenarios.R` crosses each secondary variable with `COV2_missing_val` (while holding other variables at template defaults), avoiding a 5D Cartesian explosion.
   - The controller executes any new or updated scenarios, merges results, and renders the synthesis reports.

---

## 📜 Description of Core Scripts in `src/`

- **[00_main_controller.R](file:///c:/Users/duvnj/repos/KP-FREM02/src/00_main_controller.R)**: Master pipeline orchestrator. Reads `config/run_control.yml`, manages logging, calls NONMEM, runs data processing, and compiles final outputs.
- **[01_scenario.R](file:///c:/Users/duvnj/repos/KP-FREM02/src/01_scenario.R)**: Computes multivariate normal parameters, sets up conditional covariance matrices, generates scaffold datasets, and produces NONMEM model files (`.mod`).
- **[02_scenario_data.R](file:///c:/Users/duvnj/repos/KP-FREM02/src/02_scenario_data.R)**: Post-processes simulated NONMEM tables into scenario datasets corresponding to 0, 1, or 2 available concentration measurements.
- **[03_scenario_results.R](file:///c:/Users/duvnj/repos/KP-FREM02/src/03_scenario_results.R)**: Evaluates prediction bias (FEM vs FREM), exports single-scenario CSV summaries to `output/tables/per_scenario/`, and creates 6-panel diagnostic figures (`output/figures/per_scenario/`).
- **[03_scenario_results_prediction_interval.R](file:///c:/Users/duvnj/repos/KP-FREM02/src/03_scenario_results_prediction_interval.R)**: Calculates 5th–95th percentile prediction interval coverage for FREM and FEM via parallelized ODE simulations (`rxode2` / `nlmixr2`).
- **[03_scenario_key_plots_pk_profile.qmd](file:///c:/Users/duvnj/repos/KP-FREM02/src/03_scenario_key_plots_pk_profile.qmd)**: Diagnostic report illustrating individual PK curves and prediction intervals for 5 representative patients.
- **[04_merge_results_across_scenarios.R](file:///c:/Users/duvnj/repos/KP-FREM02/src/04_merge_results_across_scenarios.R)**: Consolidates all individual `summary_*.csv` files from `output/tables/per_scenario/` into a single master table: `output/tables/summary_scenario_results.csv`.
- **[05_results_global.qmd](file:///c:/Users/duvnj/repos/KP-FREM02/src/05_results_global.qmd)**: Comprehensive synthesis report producing publication heatmaps (difference in absolute bias, FREM-estimated vs true missing covariate, interval coverages, and sensitivity slopes).
- **[run_batch_scenarios.R](file:///c:/Users/duvnj/repos/KP-FREM02/src/run_batch_scenarios.R)**: Convenience wrapper to trigger `src/00_main_controller.R`.
- **Utility scripts (`utils_*.R`)**:
  - `utils_execute_NONMEM.R`: Executes NONMEM runs via PsN's `execute`.
  - `utils_generate_scenarios.R`: Grid expansion logic for automated batch generation.
  - `utils_conversions.R`: Matrix math for conditional multivariate normal distributions.
  - `utils_logging.R`: Timestamped console and lazy file logger.
  - `utils_replace_tokens.R`: Template engine for parameterizing NONMEM `.mod` files.
  - `utils_setup.R`: Validates and creates required workspace directories.
