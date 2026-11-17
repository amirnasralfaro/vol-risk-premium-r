# Colors follow the series, never their rank: VIX, GARCH and GJR-GARCH keep
# the same hue in every chart, and realized volatility (the target) is ink.
SERIES_COLORS <- c(
  "VIX" = "#2a78d6",
  "GARCH(1,1)" = "#eb6834",
  "GJR-GARCH(1,1)" = "#1baf7a",
  "Realized vol" = "#2b2b29"
)
STRATEGY_COLORS <- c(
  "Always short" = "#2b2b29",
  "Short only when VRP high" = "#2a78d6",
  "Short only when VRP low" = "#eb6834"
)
INK_MUTED <- "#8a8984"
EPISODE_FILL <- "#eceae4"

#' House ggplot theme: recessive grid, no chart junk
#'
#' @param base_size Base font size.
#' @return A ggplot2 theme.
theme_note <- function(base_size = 11) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title = element_text(face = "bold", size = rel(1.1)),
      plot.title.position = "plot",
      plot.subtitle = element_text(color = "#52514e", margin = margin(b = 8)),
      plot.caption = element_text(color = INK_MUTED, hjust = 0),
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(color = "#ebeae6", linewidth = 0.3),
      axis.title = element_text(color = "#52514e", size = rel(0.9)),
      axis.text = element_text(color = "#52514e"),
      legend.position = "top",
      legend.justification = "left",
      legend.title = element_blank(),
      strip.text = element_text(face = "bold", hjust = 0)
    )
}

#' Shaded rectangles marking the stress episodes
#'
#' @param episodes Tibble from `stress_episodes()`.
#' @return A ggplot layer.
episode_shading <- function(episodes = stress_episodes()) {
  geom_rect(
    data = episodes,
    aes(xmin = start, xmax = end, ymin = -Inf, ymax = Inf),
    inherit.aes = FALSE, fill = EPISODE_FILL
  )
}

#' VIX against the realized volatility that followed
#'
#' @param df Tibble with `date`, `vix` and `rv_forward`.
#' @return A ggplot.
plot_vix_vs_realized <- function(df) {
  df |>
    select(date, VIX = vix, `Realized vol` = rv_forward) |>
    pivot_longer(-date, names_to = "series") |>
    ggplot(aes(date, value, color = series)) +
    episode_shading() +
    geom_line(linewidth = 0.35) +
    scale_color_manual(values = SERIES_COLORS) +
    scale_x_date(date_breaks = "2 years", date_labels = "%Y") +
    labs(
      title = "VIX usually sits above the volatility that follows",
      subtitle = "VIX on day t vs SPY realized volatility over days t+1 to t+21, annualized %",
      x = NULL, y = "Volatility (%)",
      caption = "Shaded: 2008, 2020, 2022."
    ) +
    theme_note()
}

#' Daily volatility risk premium with a one-year rolling mean
#'
#' @param df Tibble from `add_vrp()`.
#' @return A ggplot.
plot_vrp <- function(df) {
  df |>
    mutate(rolling_mean = as.numeric(stats::filter(vrp, rep(1 / 252, 252), sides = 1))) |>
    ggplot(aes(date)) +
    episode_shading() +
    geom_hline(yintercept = 0, color = INK_MUTED, linewidth = 0.3) +
    geom_line(aes(y = vrp), color = SERIES_COLORS[["VIX"]], linewidth = 0.25, alpha = 0.7) +
    geom_line(aes(y = rolling_mean), color = SERIES_COLORS[["Realized vol"]], linewidth = 0.7) +
    scale_x_date(date_breaks = "2 years", date_labels = "%Y") +
    labs(
      title = "The premium is small and steady, with rare, violent reversals",
      subtitle = "VIX minus subsequent 21-day realized vol (blue, daily) and its trailing 1-year mean (black), vol points",
      x = NULL, y = "VRP (vol points)",
      caption = "Shaded: 2008, 2020, 2022."
    ) +
    theme_note()
}

#' Realized vs forecast volatility, one panel per forecaster
#'
#' @param long Long tibble with `forecaster`, `forecast` and `realized`.
#' @return A ggplot with the 45-degree line and the Mincer-Zarnowitz fit.
plot_forecast_scatter <- function(long) {
  ggplot(long, aes(forecast, realized, color = forecaster)) +
    geom_point(size = 0.4, alpha = 0.25) +
    geom_abline(slope = 1, intercept = 0, color = INK_MUTED, linetype = "dashed") +
    geom_smooth(method = "lm", formula = y ~ x, se = FALSE, color = "#2b2b29", linewidth = 0.6) +
    facet_wrap(~forecaster) +
    scale_color_manual(values = SERIES_COLORS, guide = "none") +
    coord_equal(xlim = c(0, 90), ylim = c(0, 90)) +
    labs(
      title = "Mincer-Zarnowitz: realized vol regressed on each forecast",
      subtitle = "Dashed: perfect forecast (slope 1). Solid: fitted regression line.",
      x = "Forecast (%)", y = "Realized (%)"
    ) +
    theme_note()
}

#' One-year rolling forecast bias for each forecaster
#'
#' @param long Long tibble with `date`, `forecaster`, `forecast`, `realized`.
#' @return A ggplot.
plot_rolling_bias <- function(long) {
  long |>
    group_by(forecaster) |>
    arrange(date, .by_group = TRUE) |>
    mutate(bias = as.numeric(stats::filter(forecast - realized, rep(1 / 252, 252), sides = 1))) |>
    ungroup() |>
    filter(!is.na(bias)) |>
    ggplot(aes(date, bias, color = forecaster)) +
    episode_shading() +
    geom_hline(yintercept = 0, color = INK_MUTED, linewidth = 0.3) +
    geom_line(linewidth = 0.6) +
    scale_color_manual(values = SERIES_COLORS) +
    scale_x_date(date_breaks = "2 years", date_labels = "%Y") +
    labs(
      title = "VIX over-predicts in calm years; every forecaster under-predicts crashes",
      subtitle = "Trailing 1-year mean of forecast minus realized volatility, vol points",
      x = NULL, y = "Bias (vol points)"
    ) +
    theme_note()
}

#' Forecasts and realized volatility within each stress episode
#'
#' @param long Long tibble with `date`, `forecaster`, `forecast`, `realized`.
#' @param episodes Tibble from `stress_episodes()`.
#' @return A ggplot with one panel per episode.
plot_episodes <- function(long, episodes = stress_episodes()) {
  realized <- long |>
    distinct(date, value = realized) |>
    mutate(series = "Realized vol")
  forecasts <- long |>
    transmute(date, value = forecast, series = forecaster)

  bind_rows(forecasts, realized) |>
    inner_join(episodes, by = join_by(between(date, start, end))) |>
    mutate(series = factor(series, levels = names(SERIES_COLORS))) |>
    ggplot(aes(date, value, color = series)) +
    geom_line(aes(linewidth = series == "Realized vol")) +
    facet_wrap(~episode, ncol = 1, scales = "free") +
    scale_color_manual(values = SERIES_COLORS) +
    scale_linewidth_manual(values = c(`FALSE` = 0.45, `TRUE` = 0.9), guide = "none") +
    scale_x_date(date_breaks = "1 month", date_labels = "%b") +
    labs(
      title = "Forecasts lag the shock, then over-predict the recovery",
      subtitle = "Forecast made on day t vs realized volatility over days t+1 to t+21, annualized %",
      x = NULL, y = "Volatility (%)"
    ) +
    theme_note()
}

#' Average future outcomes by ex-ante VRP quintile
#'
#' @param quintiles Tibble from `vrp_quintile_table()`.
#' @return A ggplot with one panel per outcome.
plot_quintiles <- function(quintiles) {
  quintiles |>
    select(
      quintile,
      `Change in realized vol (pts)` = mean_rv_change,
      `Short-variance P&L (vol pts)` = mean_short_var_pnl,
      `SPY 21-day return (%)` = mean_spy_fwd_ret
    ) |>
    pivot_longer(-quintile) |>
    ggplot(aes(factor(quintile), value)) +
    geom_hline(yintercept = 0, color = INK_MUTED, linewidth = 0.3) +
    geom_col(fill = SERIES_COLORS[["VIX"]], width = 0.7) +
    geom_text(
      aes(label = sprintf("%.1f", value), vjust = ifelse(value >= 0, -0.4, 1.3)),
      size = 3, color = "#52514e"
    ) +
    facet_wrap(~name, scales = "free_y") +
    scale_y_continuous(expand = expansion(mult = 0.15)) +
    labs(
      title = "What happens next, sorted by today's ex-ante VRP",
      subtitle = "Quintile 1 = VIX lowest relative to trailing realized vol; 5 = highest",
      x = "Ex-ante VRP quintile", y = NULL
    ) +
    theme_note()
}

#' Cumulative P&L of the short-variance strategies
#'
#' @param trades Tibble from `monthly_trades()`.
#' @return A ggplot.
plot_strategy_pnl <- function(trades) {
  trades |>
    transmute(
      date,
      `Always short` = cumsum(short_var_pnl),
      `Short only when VRP high` = cumsum(short_var_pnl * high_vrp),
      `Short only when VRP low` = cumsum(short_var_pnl * !high_vrp)
    ) |>
    pivot_longer(-date, names_to = "strategy") |>
    ggplot(aes(date, value, color = strategy)) +
    episode_shading() +
    geom_hline(yintercept = 0, color = INK_MUTED, linewidth = 0.3) +
    geom_step(linewidth = 0.6) +
    scale_color_manual(values = STRATEGY_COLORS) +
    scale_x_date(date_breaks = "2 years", date_labels = "%Y") +
    labs(
      title = "Selling volatility pays steadily, then gives a lot back at once",
      subtitle = "Cumulative P&L of monthly short 21-day variance swaps struck at VIX, vol points (vega notional)",
      x = NULL, y = "Cumulative P&L (vol points)",
      caption = "Synthetic: no transaction costs, margin or option-pricing frictions. Shaded: 2008, 2020, 2022."
    ) +
    theme_note()
}
