
# 📋 Scenario Simulation and Analysis Project

## Overview

This project runs a series of simulations to analyze [briefly describe the main goal, e.g., customer churn under different market conditions]. The main controller script executes one or more scenarios defined in configuration files and saves the results.

---


## 📂 Project Structure

The project is organized into the following folders:

```
project_name/
├── config/
│   ├── scenarios/
│   │   ├── s01_baseline.yaml
│   │   └── ...
│   └── run_control.yaml
├── src/
│   └── main_controller.R
├── results/
└── README.md
```

---

## ⚙️ Setup

Before running the analysis, you need to set up the environment.


## ▶️ How to Run the Analysis

Follow these steps to execute the simulation:

1.  **Define which scenarios to run**:
    Open the `config/run_control.yaml` file. Edit the `scenarios_to_run` parameter to specify which scenarios you want to execute.
    * To run all scenarios: `scenarios_to_run: 'all'`
    * To run specific scenarios (e.g., the 1st and 3rd): `scenarios_to_run: [1, 3]`

2.  **Execute the main script**:
    Open your terminal or command prompt, navigate to the project's root directory, and run the following command:
    ```bash
    Rscript src/main_controller.R
    ```
    The script will print progress messages to the console as it runs each selected scenario.


Workflow:
- the scenarios script calculates:
1. joint multivariate normal distribution of PK parameters and covariates, based on config file with the user input. This serves as a true model that will be used finally for deriving MAP estimates (FREM).
2. 

 conditional distribution of PK parameters and covariates, conditioned on a covariate the will be missing in the final dataset.


---

## 📜 Key Scripts

This section describes the purpose of the main scripts in the `src/` folder.