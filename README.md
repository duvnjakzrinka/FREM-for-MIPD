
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
* `run_control.yml`: The primary configuration file determining which scenario to run and which parts of the workflow to run.
* `true_mod_params`: Folder that contains one file per scenario in which PK model parameters are defined. The name of each file starts with a number, followed by _ and a scenario name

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

