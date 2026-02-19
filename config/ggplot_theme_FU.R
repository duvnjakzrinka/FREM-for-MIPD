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

fu_alpha <- 0.5

# FU theme to be used with every ggplot2 (to be extended once I figure out how I like it)
theme_FU <- function() {
  theme_bw() +
    theme(
      #ink = fu_col$dark_blue,
      #accent = fu_col$orange
    )
}