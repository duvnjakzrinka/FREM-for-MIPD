# FU color palette
fu_col <- list(
  dark_blue = "#004659",
  blue = "#00A4D1",
  dark_green = "#58756A",
  green = "#86B0A0",
  light_green = "#CCFF00",
  orange = "#E57050",
  red = "#813353"
)

ak_col <- list(
  dark_blue = "#005CF2",
  blue = "#E7F0FF",
  orange = "#EB8C2E"
)

fu_alpha <- 0.5

# FU theme to be used with every ggplot2 (to be extended once I figure out how I like it)
theme_FU <- function() {
  theme_bw() +
    theme(
      #ink = fu_col$dark_blue,
      #accent = fu_col$orange
    )
}

# --- Labels for axis titles (change here to update all plots) ---

# 03_scenario_results labels (per-scenario analysis)
label_improvement_abs_bias <- "Difference in absolute bias \n(FFEM - FREM) [mg/L]"
label_improvement_rel_bias <- "Difference in relative bias \n(FFEM - FREM) [% points]"
label_true_value           <- "True minimum concentration [mg/L]"
label_TRUECL               <- "True clearance [L/h]"
label_CONDETA1             <- "True random deviation in CL [mg/L]"
label_TRUECOV1             <- "Observed covariate 1 value"
label_COV2_est             <- "FREM estimated missing covariate"
label_FEM_rel_bias         <- "FEM relative bias [%]"
label_FREM_rel_bias        <- "FREM relative bias [%]"
label_FEM_abs_rel_bias     <- "FEM absolute relative bias [%]"
label_FREM_abs_rel_bias    <- "FREM absolute relative bias [%]"
label_CL_individual        <- "Individual clearance [L/h]"
label_V_individual         <- "Individual volume of distribution [L]"
label_median_improvement_abs_bias <- "Median difference in absolute bias \n(FFEM - FREM) [mg/L]"
label_DV_TRUEIPRED         <- "True residual [mg/L]"

# 05_results_all_plots labels (cross-scenario comparison)
label_median_improvement_rel_bias <- "Median difference in relative bias\n(FFEM - FREM) [% points]"
label_median_improvement_abs_bias <- "Median difference in absolute bias \n(FFEM - FREM) [mg/L]"
label_prop_pos_rel_bias           <- "Proportion with positive difference, %"
label_prop_pos_abs_bias           <- "Proportion with positive difference, %"
label_CL_spread                   <- "Total IIV in CL expressed as CV, %"
label_COV2_CL_corr                <- "Correlation COV2-CL\n(missing covariate effect size)"
label_COV1_COV2_corr              <- "Correlation COV1-COV2"
label_RUV_PK_cv                   <- "Residual variability expressed as CV, %"
label_COV2_missing_val            <- "Missing covariate value [SD from mean]"

# --- Colors for improvement background regions ---
impr_pos_fill  <- "lightgreen"   # fill for positive improvement region
impr_pos_alpha <- 0.1
impr_neg_fill  <- "red"          # fill for negative improvement region
impr_neg_alpha <- 0.1

# --- Alpha for points in improvement scatter plots ---
impr_point_alpha <- 0.2

# --- Color configurations for global results heatmap plots (Figures 5, 6, 7) ---
# New Figure 5 (formerly Figure 6: % of patients with FREM better)
fig5_fill_low  <- fu_col$red
fig5_fill_mid  <- "white"
fig5_fill_high <- fu_col$dark_green
fig5_midpoint  <- 50

# New Figure 6 (formerly Figure 7: Prediction interval coverage)
fig6_fill_low  <- "white"
fig6_fill_mid  <- "#C8DBC5"
fig6_fill_high <- fu_col$dark_green
fig6_midpoint  <- 50

# New Figure 7 (formerly Figure 5: Difference in absolute bias)
fig7_fill_low  <- fu_col$red
fig7_fill_mid  <- "white"
fig7_fill_high <- fu_col$dark_green
fig7_midpoint  <- 0



