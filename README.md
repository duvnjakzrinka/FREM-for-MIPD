# FREM vs. FFEM for MIPD with Missing Covariates

This repository contains the simulation pipeline, NONMEM templates, and analysis scripts for conducting research described in "Full random-effects models (FREM) for model-informed precision dosing (MIPD): theoretical foundation and benefits when covariate data is missing"

## Study overview

The study starts from a 4-dimensional multivariate normal (MVN) joint distribution of two pharmacokinetic parameters (`CL`, `Vc`) and two correlated covariates (`COV1`, `COV2`). From this joint distribution:

1. A 3D conditional MVN distribution (conditioned on a fixed true value of `COV2`) is used in NONMEM to simulate virtual patients whose `COV2` value is subsequently treated as missing.
2. FREM uses the full 4D joint distribution, so observed covariates and drug concentrations jointly inform the missing covariate and individual PK parameters.
3. FFEM uses the 2D conditional distribution (conditioned on both covariates) and imputes the missing `COV2` with the population center.
4. Predictive performance (trough concentration bias, clearance estimates, estimated `COV2`, and 90% prediction interval coverage) is evaluated with 0, 1, and 2 available trough Therapeutic Drug Monitoring (TDM) samples.

## Precomputed files included

All simulation outputs can be generated from scratch using the pipeline described below. However, so that readers can reproduce the publication figures and inspect the reference models without installing or running NONMEM, the repository already includes:

- The overall results table across all evaluated scenarios: `output/tables/summary_scenario_results.csv` (covering base models `01_short_opposite`, `03_short_same`, and `04_long_opposite`).
- The reference scenario files (`01_00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20`, study design `01`):
  - Scenario parameters: `config/true_mod_params/01_00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20.R`
  - Variance-covariance bundle: `artifacts/varcov/01_00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20_01_varcov_bundle.rds`
  - NONMEM control streams (`.mod`) for data simulation (`all_sim`) and FREM/FFEM runs with 0, 1, and 2 TDM samples in `artifacts/NONMEM/`
  - NONMEM output tables (`.tab`) for FREM and FFEM with 0 and 1 TDM samples in `artifacts/NONMEM/`

## Requirements and setup

- R (developed with R 4.4.3; exact package versions are recorded in `renv.lock`)
- Quarto (for rendering `.qmd` reports to HTML)
- NONMEM and PsN (`execute` on system `PATH`), required only if re-running simulations from scratch. Note that `src/utils_execute_NONMEM.R` invokes PsN via R's `shell()` function (Windows). On Linux or macOS, replace `shell()` with `system()` in that file.

After cloning the repository, open R in the project root directory (where `.Rprofile` activates `renv`) and restore the package library:

```r
renv::restore()
```

## Reproducing the publication figures (without NONMEM)

Run all commands from the repository root directory. Rendered HTML reports (with embedded plots) are saved under `output/src/` (as configured in `_quarto.yml`).

### 1. Global results across scenarios (Figures 3, 4, 5, and S1 to S8)

Render `src/05_results_global.qmd`, which reads `output/tables/summary_scenario_results.csv`:

```bash
quarto render src/05_results_global.qmd -P base_model:01_short_opposite --output 05_results_global_01_short_opposite.html
```

To generate the supplementary sensitivity reports for the other base models without overwriting the first HTML file, pass `03_short_same` or `04_long_opposite` with separate output names:

```bash
quarto render src/05_results_global.qmd -P base_model:03_short_same --output 05_results_global_03_short_same.html
quarto render src/05_results_global.qmd -P base_model:04_long_opposite --output 05_results_global_04_long_opposite.html
```

(Optional standalone `ggsave()` calls for exporting SVG/PNG files to `output/figures/` are included at the end of `src/05_results_global.qmd`.)

### 2. Reference scenario PK profiles and 90% prediction intervals (Figure 6)

Render `src/03_scenario_key_plots_pk_profile.qmd`, which uses the included reference scenario `.tab` files and `_varcov_bundle.rds`:

```bash
quarto render src/03_scenario_key_plots_pk_profile.qmd
```

### 3. Within-scenario 6-panel analysis for the reference scenario (Figure 7)

Run `src/03_scenario_results.R` in R with `conc_av = 0`:

```r
params <- list(
  scenario_source_file = "config/true_mod_params/01_00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20.R",
  design_source_file = "config/study_design/01_q1d.R",
  conc_av = 0
)
source("src/03_scenario_results.R")
```

This writes the 6-panel figure to `output/figures/per_scenario/01_00000___cov2_-2__corr_-0p5__eff_0p7__iiv_80__ruv_20_01_0.png` and the single-scenario summary table to `output/tables/per_scenario/`.

### 4. Step-by-step R reproduction of NONMEM EBE/MAP estimation

Render `src/06_reproduce_EBE_in_R.qmd` to reproduce NONMEM's FREM and FFEM empirical Bayes estimates directly in R for the representative patient of Figure 6 (ID 284):

```bash
quarto render src/06_reproduce_EBE_in_R.qmd
```

By default `run_nonmem` is set to `false`, so the report runs entirely in R and compares the results against the reference NONMEM values. Pass `-P run_nonmem:true` (and set `nm_version` if needed) to re-run NONMEM locally.

## Running the simulation pipeline from scratch (requires NONMEM)

The full pipeline is controlled by `config/run_control.yml` and launched from R in the repository root:

```r
source("src/00_main_controller.R")
```

### Key settings in `config/run_control.yml`

- `parts_to_run`:
  - `"all"`: run every step from model creation to merging and global reporting.
  - `"results_production"`: create models/data, run NONMEM, and evaluate per-scenario results.
  - `"results_analysis"`: run `03_scenario_results.R` (and prediction intervals if enabled) on existing NONMEM `.tab` files.
  - `"across_scenarios"`: merge `output/tables/per_scenario/summary_*.csv` into `output/tables/summary_scenario_results.csv` and render `src/05_results_global.qmd`.
- `conc_av`: list of TDM settings to evaluate (`0`, `1`, `2` available trough concentrations).
- `design_to_run_no`: study design ID matching a file in `config/study_design/` (for example, `"01"` for `01_q1d.R`).
- `prediction_interval`: `TRUE` or `FALSE`. Enables parallel `rxode2` simulations (`future.apply`) for 90% prediction interval coverage (computationally intensive).
- `generate_pk_profile_plots`: `TRUE` or `FALSE`. Controls whether `src/03_scenario_key_plots_pk_profile.qmd` is rendered for each scenario.

### Running a single or custom scenario

1. Create a scenario `.R` file in `config/true_mod_params/` (for example, copy a template from `config/base_models/` or copy the included reference scenario file and edit its parameters).
2. In `config/run_control.yml`, set `generate_scenarios: FALSE` and list the scenario filename (with or without `.R`) under `scenario_to_run_no`. Setting `scenario_to_run_no` to `"all"` runs all scenario files currently in `config/true_mod_params/`.
3. Run `source("src/00_main_controller.R")`.

Scenarios that already have all requested per-scenario summary CSVs in `output/tables/per_scenario/` are skipped automatically when `generate_scenarios: FALSE`.

### Running an automated parameter sweep

1. In `config/run_control.yml`, set `generate_scenarios: TRUE`.
2. Under `scenario_grid`, select `base_file` (from `config/base_models/`), set the range for the primary variable `COV2_missing_val` (`min`, `max`, `by`), and define ranges for each secondary variable under `variables:` (`COV1_COV2_corr`, `COV2_CL_corr`, `CL_spread`, `RUV_PK_cv`).
3. Run `source("src/00_main_controller.R")`.

`src/utils_generate_scenarios.R` crosses each secondary variable one at a time against `COV2_missing_val` while holding the remaining variables at the base model defaults, and writes the resulting `.R` parameter files to `config/true_mod_params/`. Scenarios whose required NONMEM `.tab` files already exist in `artifacts/NONMEM/` are skipped. Once scenario runs finish, the controller merges all per-scenario CSVs into `output/tables/summary_scenario_results.csv` and renders `src/05_results_global.qmd` for each base model present in the table.

## Repository layout

- `config/`: Run control (`run_control.yml`), base model templates (`base_models/`), scenario parameter files (`true_mod_params/`), study designs (`study_design/`), NONMEM control stream templates (`NONMEM_templates/`), `nlmixr2`/`rxode2` model definition (`nlmixr/1-cmt.R`), and shared `ggplot2` theme (`ggplot_theme_FU.R`).
- `src/`: Pipeline scripts, Quarto reports, and utility functions.
- `artifacts/`: Generated datasets (`data/`), variance-covariance bundles (`varcov/`), and NONMEM models/tables (`NONMEM/`). Ignored by Git except for the reference scenario files listed above.
- `output/`: Per-scenario and merged summary tables (`tables/`), figures (`figures/`), rendered Quarto reports (`src/`), and error logs (`logs/`). Ignored by Git except for `output/tables/summary_scenario_results.csv`.
- `LaTeX_reports/`: Mathematical derivations of EBEs and FREM in LaTeX.

### Scripts in `src/`

- `00_main_controller.R`: Main entry point. Reads `config/run_control.yml` and runs scenario generation, NONMEM execution, per-scenario analysis, table merging, and report rendering.
- `01_scenario.R`: Derives conditional MVN parameters, saves the variance-covariance bundle, builds the simulation scaffold dataset, and writes NONMEM `.mod` files from templates.
- `02_scenario_data.R`: Processes the simulated NONMEM table into 0-, 1-, and 2-TDM datasets for FREM and FFEM evaluation.
- `03_scenario_results.R`: Computes prediction bias metrics (FREM vs. FFEM), writes per-scenario summary CSVs, and saves the 6-panel scenario figure.
- `03_scenario_results_prediction_interval.R`: Computes 5th to 95th percentile prediction interval coverage in parallel using `rxode2` and `future.apply`.
- `03_scenario_key_plots_pk_profile.qmd`: Quarto report generating individual PK profiles and 90% prediction intervals for representative patients.
- `04_merge_results_across_scenarios.R`: Combines `output/tables/per_scenario/summary_*.csv` into `output/tables/summary_scenario_results.csv`.
- `05_results_global.qmd`: Quarto report generating the cross-scenario heatmaps and summary plots.
- `06_reproduce_EBE_in_R.qmd`: Standalone Quarto report reproducing NONMEM's FREM and FFEM MAP/EBE calculations in R.
- `utils_conversions.R`: Matrix algebra helpers for converting between parameter scales and deriving conditional MVN distributions.
- `utils_execute_NONMEM.R`: Wrapper calling PsN `execute` inside `artifacts/NONMEM/`.
- `utils_generate_scenarios.R`: Generates scenario parameter files in `config/true_mod_params/` from `scenario_grid`.
- `utils_icons.R`: Standalone helper script for generating schematic SVG icons.
- `utils_logging.R`: Console and file logging helper used by the controller.
- `utils_matrix_check.R`: Diagnostic checks for covariance matrix symmetry, definiteness, and correlation bounds.
- `utils_replace_tokens.R`: Token substitution helper for filling NONMEM `.mod` templates.
- `utils_setup.R`: Creates required subdirectories under `artifacts/` and `output/`.
