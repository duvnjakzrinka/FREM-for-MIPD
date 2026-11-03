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
label_improvement_abs_bias <- "Difference in absolute prediction error \n(FFEM - FREM) [mg/L]"
label_improvement_rel_bias <- "Difference in relative prediction error \n(FFEM - FREM) [% points]"
label_true_value           <- "True minimum concentration [mg/L]"
label_TRUECL               <- "True clearance [L/h]"
label_CONDETA1             <- "True random deviation in CL [mg/L]"
label_TRUECOV1             <- "Observed covariate 1 value"
label_COV2_est             <- "FREM estimated missing covariate"
label_FEM_rel_bias         <- "FEM relative bias [%]"
label_FREM_rel_bias        <- "FREM relative bias [%]"
label_FEM_abs_rel_bias     <- "FEM absolute relative prediction error [%]"
label_FREM_abs_rel_bias    <- "FREM absolute relative prediction error [%]"
label_CL_individual        <- "Individual clearance [L/h]"
label_V_individual         <- "Individual volume of distribution [L]"
label_median_improvement_abs_bias <- "Median difference in absolute prediction error \n(FFEM - FREM) [mg/L]"
label_DV_TRUEIPRED         <- "True residual [mg/L]"
label_median_abs_pred_error <- "Median absolute prediction error [mg/L]"

col_FREM <- "#E97132"
col_FFEM <- "#029FCE"

# 05_results_all_plots labels (cross-scenario comparison)
label_median_improvement_rel_bias <- "Median difference in relative prediction error\n(FFEM - FREM) [% points]"
label_prop_pos_rel_bias           <- "Proportion with positive difference, %"
label_prop_pos_abs_bias           <- "Proportion with positive difference, %"
label_CL_spread                   <- "Total IIV in CL [%CV]"
label_COV2_CL_corr                <- "Correlation COV2-CL"
label_COV1_COV2_corr              <- "Correlation COV1-COV2"
label_RUV_PK_cv                   <- "RUV [%CV]"
label_COV2_missing_val            <- "True missing covariate value [SD from mean]"

# --- Colors for improvement background regions ---
impr_pos_fill  <- "lightgreen"   # fill for positive improvement region
impr_pos_alpha <- 0.1
impr_neg_fill  <- "red"          # fill for negative improvement region
impr_neg_alpha <- 0.1

# --- Alpha for points in improvement scatter plots ---
impr_point_alpha <- 0.2

# --- Color configurations for global results heatmap plots ---
# Figure 3 (Difference in absolute bias / prediction error)
fig3_fill_low  <- fu_col$red
fig3_fill_mid  <- "white"
fig3_fill_high <- fu_col$dark_green
fig3_midpoint  <- 0

# Figure 4 (True vs FREM estimated missing covariate)
fig4_fill_low  <- "#FEEDDE"
fig4_fill_mid  <- fu_col$orange
fig4_fill_high <- "#7F2704"
fig4_midpoint  <- 70

# Figure 4c (Recovery fraction of the missing covariate: 0 = population mean, 1 = true value)
fig4c_fill_low  <- "white"
fig4c_fill_mid  <- "#9FD8EA"
fig4c_fill_high <- fu_col$blue
fig4c_midpoint  <- 0.5

# Figure 5 (Prediction interval coverage)
fig5_fill_low  <- "white"
fig5_fill_mid  <- "#C8DBC5"
fig5_fill_high <- fu_col$dark_green
fig5_midpoint  <- 50

# Legacy aliases
fig6_fill_low  <- fig5_fill_low
fig6_fill_mid  <- fig5_fill_mid
fig6_fill_high <- fig5_fill_high
fig6_midpoint  <- fig5_midpoint

fig7_fill_low  <- fig3_fill_low
fig7_fill_mid  <- fig3_fill_mid
fig7_fill_high <- fig3_fill_high
fig7_midpoint  <- fig3_midpoint

fig9_fill_low  <- fig4_fill_low
fig9_fill_mid  <- fig4_fill_mid
fig9_fill_high <- fig4_fill_high
fig9_midpoint  <- fig4_midpoint
