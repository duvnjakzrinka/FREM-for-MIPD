
# Simulation Study: FSHOULD MODELS FOR MODEL-INFORMED PRECISION DOSING (MIPD) PURPOSES BE FULL RANDOM-EFFECTS MODELS (FREM) WHEN A COVARIATE IS MISSING?

## 📖 Project Overview

### Background
In clinical practice, missing covariate data (e.g., genetic tests, stool biomarkers) often limits the use of Model-Informed Precision Dosing (MIPD). Traditionally, when a covariate in a fixed-effects model is missing, its typical value is assumed. This assumption can lead to biased *a priori* predictions (since other covariate effect coefficients are conditioned on the missing covariate) and biased *a posteriori* predictions (due to underrepresented inter-individual variability). 

Full Random-Effects Models (FREM) model covariates as random effects alongside pharmacokinetic (PK) parameters, treating them as observations. This implicit handling of missing data, along with the ability to include highly correlated covariates, makes FREM a promising alternative for MIPD.

### Objectives
This simulation study aims to determine whether, and under which conditions, utilizing FREM offers predictive advantages over Full Fixed-Effects Models (FFEM) within an MIPD framework when a covariate is missing.

---

## 🔬 Methodology Pipeline

The project evaluates predictive performance by mathematically manipulating multivariate normal (MVN) distributions of PK parameters and covariates:

1. **Base Distribution:** A 4-dimensional joint MVN distribution of covariates (COV1, COV2) and PK parameters (CL, Vc) describing the typical population (**FREM**).
2. **Data Simulation:** The 4D MVN is mathematically converted into a 3D conditional MVN distribution (conditioned on one covariate, COV2). This is used to simulate a test dataset of 1000 IDs where the conditioned covariate is set to "missing".
3. **Model Derivation:** The 4D MVN is also converted into a 2D conditional MVN distribution (conditioned on *all* covariates) to represent the **FFEM**.
4. **Predictive Evaluation:** - **FFEM Evaluation:** Missing covariates are not allowed, so the median value is assumed.
   - **FREM Evaluation:** Missing covariates are implicitly handled with no assumptions needed.
5. **Metrics:** The study calculates the difference in *a priori* and *a posteriori* prediction bias (individual, median, % positive) and evaluates the estimated missing covariate. Positive bias differences indicate an improvement with FREM over FFEM.

---

## 📂 Project Structure & Architecture

The project is strictly organized into four main directories representing the workflow: `config`, `src`, `artifacts`, and `output`.

### 1. `config/`
Contains configuration files that define the global parameters for the simulation.
* `run_control.yml`: The primary central configuration file determining execution behavior:
  * **`parts_to_run`**: Defines the workflow steps to execute (`results_production`, `results_analysis`, `results_summary` or `all`).
  * **`execution`**: Configures multi-threading parameters (`parallel: TRUE` and `threads: "auto"`).
  * **Scenario Generator**: The `generate_scenarios` and `scenario_grid` sections allow dynamically expanding a single base scenario into comprehensive combinations to run.
* `true_mod_params`: Folder containing PK model parameter configurations. When dynamically generated, files employ a 5-digit binary prefix naming convention (e.g. `11000___cov2_-2p0...R`) indicating combinations of specific continuous variable modifications (e.g. `COV2_missing_val`, `COV1_COV2_corr`, `COV2_CL_corr`, `CL_spread`, `RUV_PK_cv`).

---

## ⚙️ Running and Generating Scenarios

The workflow integrates a batch generator and parallel sequence runner configured directly via `config/run_control.yml`:

1. **Grid Generation**: To explore multiple iterations automatically, set `generate_scenarios: TRUE` and define `scenario_grid` boundaries. The system will load the mapped `base_file`, interpolate variable sequences (`min`, `max`, `length_out`), flag subsets iteratively, and populate `config/true_mod_params/` with expanded combinations tagged via 5-digit binary prefixes assigning mapping rules for plotting arrays.
2. **Execution Steps** (`parts_to_run`):
   - `results_production`: Generates specific scaffold templates, simulates True Datasets in NONMEM, runs FFEM/FREM models, and records single-scenario evaluation metrics (up to `03_scenario_results.qmd`). Skips final global compilations.
   - `results_summary`: Skips individual scenario derivations entirely and quickly extracts finished metadata combinations to stitch aggregated files into cross-surface topographies and overall metrics (`04_results_all.qmd` & `05_results_all_plots.qmd`).
   - `results_analysis`: Generates single-scenario individual evaluations (`03...`) alongside full-group scenario overviews (`04...` and `05...`).
   - `all`: Executes the complete pipeline sequentially and/or parallelized.
3. **Multithread Parallelization**: You can run heavily loaded scenario generations simultaneously mapping in parallel by modifying the `execution` block. Set `parallel: TRUE` and `threads: "auto"` (which spares 1 core from total available cores to maintain system stability). This deploys background processing sessions, queuing up results until all scenario generations and model estimations clear safely.

---

### 2. `src/`
Contains all the R scripts and Quarto markdown (`.qmd`) files that drive the analysis.
* `00_main_controller.R`: The central execution script. It sources base scripts and orchestrates the execution of `.qmd` files and NONMEM runs.
* `X_base.R` / `X_daily_4sc.R`: Base R scripts containing foundational functions and scenario-specific setups.
* `01_scenario.qmd`: Generates NONMEM code templates (FFEM, FREM joint MVN, FREM conditional MVN) and creates the "Scaffold data".
* `02_data.qmd`: Formats the true simulated dataset into the scenario data required for FREM.
* `03_results.qmd`: Processes the predictions and generates individual scenario evaluation logs.
* `04_all_results.qmd`: Aggregates the results across all scenarios for a high-level overview.

### 3. `artifacts/`
The staging area for intermediate generated files, scripts, datasets, and NONMEM outputs.
* **NONMEM Code:** Generated NONMEM codes for FFEM and FREM that are executed.
* **Datasets:** `Scaffold data`, `True dataset` (simulated test data), and `Scenario data (FREM format)`.
* **NONMEM Runs:** Execution folders containing the raw model runs and generating `FFEM predictions` and `FREM predictions`.

### 4. `output/`
Contains the final, human-readable outputs. All `.qmd` scenario-level scripts from the `src` folder compile their logs, reports, and summary outputs into this directory. In `tables` folder one can find the csv file with all the results

---

