library(ggplot2)
library(tidytable)

# Create a simple multi-dose concentration curve
time <- seq(0, 48, by = 0.5)
dose_times <- c(0, 24)
k <- 0.1 # Elimination rate

# Calculate concentration
conc <- map_dbl(time, function(t) {
  sum(100 * exp(-k * (t - dose_times[dose_times <= t])))
})

pk_data <- data.frame(time = time, conc = conc)

# Plot as a minimalist icon
peak_trough_icon <- ggplot(pk_data, aes(x = time, y = conc)) +
  geom_line(size = 4, color = "black") +
  theme_void()

print(peak_trough_icon)


# Export as a transparent vector graphic
ggsave("output/figures/icons/peak_trough_icon.svg", plot = peak_trough_icon, width = 2, height = 2, bg = "transparent")




# ---------------------------------------------------------
# New Icon: Peak-Trough curve with solid/dashed segments and annotations
# ---------------------------------------------------------

# Define the elimination rate constant (k)
k_rate <- 0.1

# Generate the time sequence for the solid first-dose curve (0 to 24 hours)
time_solid <- seq(0, 24, by = 0.5)

# Calculate the concentration values for the first-dose curve (exponential decay)
conc_solid <- 100 * exp(-k_rate * time_solid)

# Put the first-dose time and concentration into a data frame
df_solid_icon <- data.frame(time = time_solid, conc = conc_solid)

# Generate the time sequence for the dashed second-dose curve (24 to 48 hours)
time_dashed <- seq(24, 48, by = 0.5)

# Calculate the concentration values for the second-dose curve (includes carryover from the first dose plus the new 24h dose)
conc_dashed <- 100 * exp(-k_rate * time_dashed) + 100 * exp(-k_rate * (time_dashed - 24))

# Put the second-dose time and concentration into a data frame
df_dashed_icon <- data.frame(time = time_dashed, conc = conc_dashed)

# Define the pre-dose trough concentration at 24 hours to position the "X" symbol
trough_y_val <- 100 * exp(-k_rate * 24)

# Define the peak concentration at 24 hours to connect the trough and the peak
peak_y_val <- trough_y_val + 100

# Define the final concentration at 48 hours to position the "?" symbol
end_y_val <- 100 * exp(-k_rate * 48) + 100 * exp(-k_rate * (48 - 24))

# Create the plot using ggplot2
peak_trough_dashed_icon <- ggplot() +
  # Draw the solid line for the first dose interval (0 to 24 hours)
  geom_line(
    data = df_solid_icon,
    aes(x = time, y = conc),
    linewidth = 2,
    color = "black",
    lineend = "round"
  ) +
  # Draw a vertical dashed segment at 24h to connect the trough to the new peak
  geom_segment(
    aes(x = 24, y = trough_y_val, xend = 24, yend = peak_y_val),
    linewidth = 2,
    color = "black",
    linetype = "22"
  ) +
  # Draw the dashed line for the second dose interval (24 to 48 hours)
  geom_line(
    data = df_dashed_icon,
    aes(x = time, y = conc),
    linewidth = 2,
    color = "black",
    linetype = "22",
    lineend = "round"
  ) +
  # Add the 'X' text label centered at the trough at 24h
  annotate(
    "text",
    x = 24,
    y = trough_y_val,
    label = "X",
    size = 12,
    fontface = "bold",
    color = "#E57050"
  ) +
  # Add the '?' text label centered at the end of the curve at 48h
  annotate(
    "text",
    x = 48,
    y = end_y_val,
    label = "?",
    size = 12,
    fontface = "bold",
    color = "#E57050"
  ) +
  # Add vertical limits to the y-axis to ensure labels at the bottom do not get cropped
  ylim(-30, 130) +
  # Remove all axes, grids, and background elements for a clean icon style
  theme_void()

# Print the generated plot object to the graphic device (optional)
print(peak_trough_dashed_icon)

# Export the plot to an SVG file in the figures directory with a transparent background
ggsave(
  "output/figures/icons/peak_trough_dashed_icon.svg",
  plot = peak_trough_dashed_icon,
  width = 2,
  height = 2,
  bg = "transparent"
)




# ---------------------------------------------------------
# a) RUV - Simple C-T profile with points around it
# ---------------------------------------------------------
time_ruv <- seq(0, 24, length.out = 100)
conc_ruv <- 100 * exp(-0.15 * time_ruv) # True structural line
df_ruv_line <- data.frame(time = time_ruv, conc = conc_ruv)

# Generate a few noisy observations
set.seed(1234)
time_pts <- seq(4, 22, by = 6)
conc_pts <- 100 * exp(-0.15 * time_pts) * exp(rnorm(length(time_pts), mean = 0, sd = 0.65))
df_ruv_pts <- data.frame(time = time_pts, conc = conc_pts)

ruv_icon <- ggplot() +
  # Draw the dose as a vertical line at t=0 from 0 to Cmax (100)
  geom_segment(aes(x = 0, y = 0, xend = 0, yend = 100), linewidth = 4, color = "black", lineend = "round") +
  geom_line(data = df_ruv_line, aes(x = time, y = conc), linewidth = 4, color = "black", lineend = "round") +
  geom_point(data = df_ruv_pts, aes(x = time, y = conc), size = 6, color = "black") +
  theme_void()

print(ruv_icon)

ggsave("output/figures/icons/ruv_icon.svg", plot = ruv_icon, width = 2, height = 2, bg = "transparent")


# ---------------------------------------------------------
# b) Correlation between covariates - Scatter with axes
# ---------------------------------------------------------
set.seed(12345)
cov1 <- rnorm(20, mean = 50, sd = 10)
cov2 <- 0.7 * cov1 + rnorm(20, mean = 0, sd = 8) # Positive correlation with noise
df_corr <- data.frame(cov1, cov2)

corr_icon <- ggplot(df_corr, aes(x = cov1, y = cov2)) +
  geom_point(size = 6, color = "black", alpha = 1) +
  theme_void() +
  theme(
    axis.line.x = element_line(linewidth = 6),
    axis.line.y = element_line(linewidth = 6)
  )

print(corr_icon)

ggsave("output/figures/icons/corr_icon.svg", plot = corr_icon, width = 2, height = 2, bg = "transparent")


# ---------------------------------------------------------
# c) Covariate effect size - Two PK profiles with different k
# ---------------------------------------------------------
time_eff <- seq(0, 24, length.out = 100)
conc_ref <- 100 * exp(-0.1 * time_eff) # Reference group
conc_cov <- 100 * exp(-0.25 * time_eff) # Group with covariate effect (faster clearance)

df_eff <- data.frame(
  time = rep(time_eff, 2),
  conc = c(conc_ref, conc_cov),
  group = rep(c("Reference", "Covariate"), each = 100)
)

eff_icon <- ggplot(df_eff, aes(x = time, y = conc, linetype = group)) +
  geom_line(linewidth = 4, color = "black") +
  scale_linetype_manual(values = c("Reference" = "solid", "Covariate" = "22")) +
  theme_void() +
  theme(legend.position = "none") # Remove legend for the icon

print(eff_icon)

ggsave("output/figures/icons/effect_size_icon.svg", plot = eff_icon, width = 2, height = 2, bg = "transparent")


# ---------------------------------------------------------
# d) Total IIV in CL - Normal distribution shape
# ---------------------------------------------------------
x_iiv <- seq(-4, 4, length.out = 100)
y_iiv <- dnorm(x_iiv, sd = 1.1) # Generate density values for standard normal curve
df_iiv <- data.frame(x = x_iiv, y = y_iiv)

iiv_icon <- ggplot(df_iiv, aes(x = x, y = y)) +
  geom_line(linewidth = 4, color = "black") +
  theme_void()

print(iiv_icon)

ggsave("output/figures/icons/iiv_icon.svg", plot = iiv_icon, width = 2, height = 2, bg = "transparent")



# ---------------------------------------------------------
# e) Directionality of covariate effects - Reference, higher k, and lower k
# ---------------------------------------------------------
time_dir <- seq(0, 24, length.out = 100)
conc_ref <- 100 * exp(-0.10 * time_dir) # Reference group
conc_high <- 100 * exp(-0.25 * time_dir) # Higher k (faster clearance)
conc_low <- 100 * exp(-0.06 * time_dir) # Lower k (slower clearance)

df_dir <- data.frame(
  time = rep(time_dir, 3),
  conc = c(conc_ref, conc_high, conc_low),
  group = factor(rep(c("Reference", "Higher k", "Lower k"), each = 100),
    levels = c("Reference", "Higher k", "Lower k")
  )
)

dir_icon <- ggplot(df_dir, aes(x = time, y = conc, linetype = group)) +
  geom_line(linewidth = 4, color = "black", lineend = "round") +
  scale_linetype_manual(values = c("Reference" = "solid", "Higher k" = "22", "Lower k" = "11")) +
  theme_void() +
  theme(legend.position = "none")

print(dir_icon)

ggsave("output/figures/icons/covariate_directionality_icon.svg", plot = dir_icon, width = 2, height = 2, bg = "transparent")
