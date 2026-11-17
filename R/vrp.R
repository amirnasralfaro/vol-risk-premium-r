#' Stress episodes examined in the report
#'
#' @return Tibble of named calendar-year windows.
stress_episodes <- function() {
  tibble::tribble(
    ~episode,                 ~start,       ~end,
    "2008: financial crisis", "2008-01-01", "2008-12-31",
    "2020: COVID crash",      "2020-01-01", "2020-12-31",
    "2022: inflation bear",   "2022-01-01", "2022-12-31"
  ) |>
    mutate(across(c(start, end), as.Date))
}

#' P&L of a short 21-day variance swap struck at VIX, in vega notional
#'
#' A stand-in for "selling volatility" when option prices are unavailable. The
#' payoff `(K^2 - RV^2) / (2K)` is the variance-swap payoff scaled so that a
#' one-point move in realized vol near the strike is worth about one unit, which
#' makes P&L readable in volatility points.
#'
#' @param vix Strike: VIX at entry.
#' @param realized Realized volatility over the life of the swap.
#' @return P&L in volatility points per unit of vega notional.
short_variance_pnl <- function(vix, realized) {
  (vix^2 - realized^2) / (2 * vix)
}

#' Add volatility-risk-premium columns
#'
#' `vrp` is the realized premium (VIX minus the volatility that followed) and
#' is only known 21 days later. `vrp_ex_ante` is VIX minus trailing realized
#' volatility, known on the day, so it is the one usable as a predictor.
#'
#' @param df Tibble with `vix`, `rv_forward` and `rv_trailing`.
#' @return `df` with `vrp`, `vrp_ex_ante` and `short_var_pnl`.
add_vrp <- function(df) {
  df |>
    mutate(
      vrp = vix - rv_forward,
      vrp_ex_ante = vix - rv_trailing,
      short_var_pnl = short_variance_pnl(vix, rv_forward)
    )
}

#' Summary statistics of the volatility risk premium
#'
#' @param df Tibble from `add_vrp()`, optionally grouped.
#' @return One row per group with VIX, realized vol and VRP statistics.
summarise_vrp <- function(df) {
  df |>
    summarise(
      days = n(),
      mean_vix = mean(vix),
      mean_rv = mean(rv_forward),
      mean_vrp = mean(vrp),
      median_vrp = stats::median(vrp),
      pct_positive = 100 * mean(vrp > 0),
      worst_vrp = min(vrp),
      worst_date = date[which.min(vrp)],
      .groups = "drop"
    )
}

#' VRP statistics within each stress episode and for all other days
#'
#' @param df Tibble from `add_vrp()`.
#' @param episodes Tibble from `stress_episodes()`.
#' @return `summarise_vrp()` output with one row per episode, plus
#'   "All other days" and "Full sample".
summarise_episodes <- function(df, episodes = stress_episodes()) {
  labelled <- df |>
    left_join(
      episodes,
      by = join_by(between(date, start, end))
    ) |>
    mutate(episode = coalesce(episode, "All other days"))

  bind_rows(
    labelled |> group_by(episode) |> summarise_vrp(),
    df |> summarise_vrp() |> mutate(episode = "Full sample")
  ) |>
    mutate(episode = factor(
      episode,
      levels = c(episodes$episode, "All other days", "Full sample")
    )) |>
    arrange(episode)
}

#' Average outcomes by quintile of the ex-ante VRP
#'
#' @param df Tibble from `add_vrp()` with `spy_fwd_ret`.
#' @return One row per quintile (1 = lowest VRP) with mean VRP, VIX, trailing
#'   and forward realized vol, short-variance P&L and SPY forward return.
vrp_quintile_table <- function(df) {
  df |>
    mutate(quintile = ntile(vrp_ex_ante, 5)) |>
    group_by(quintile) |>
    summarise(
      days = n(),
      vrp_ex_ante = mean(vrp_ex_ante),
      vix = mean(vix),
      rv_trailing = mean(rv_trailing),
      rv_forward = mean(rv_forward),
      rv_change = mean(rv_forward - rv_trailing),
      short_var_pnl = mean(short_var_pnl),
      pct_pnl_positive = 100 * mean(short_var_pnl > 0),
      spy_fwd_ret = mean(spy_fwd_ret),
      .groups = "drop"
    )
}

#' Predictive regressions of future outcomes on the ex-ante VRP
#'
#' @param df Tibble from `add_vrp()` with `spy_fwd_ret`.
#' @param lag Newey-West lag.
#' @return Tibble with one row per regression: the outcome, the controls, the
#'   VRP slope with its HAC t-statistic and p-value, and R-squared.
vrp_predictive_regressions <- function(df, lag = HAC_LAG) {
  models <- tibble::tribble(
    ~outcome,                          ~formula,
    "Future realized vol",                rv_forward ~ vrp_ex_ante,
    "Future realized vol, given trailing", rv_forward ~ vrp_ex_ante + rv_trailing,
    "Change in realized vol",             I(rv_forward - rv_trailing) ~ vrp_ex_ante,
    "Short-variance P&L",                 short_var_pnl ~ vrp_ex_ante,
    "SPY 21-day return",                  spy_fwd_ret ~ vrp_ex_ante
  )

  models |>
    mutate(
      reg = map(formula, \(f) hac_lm(f, df, lag)),
      slope = map(reg, \(r) filter(r$coefs, term == "vrp_ex_ante")),
      r_squared = map_dbl(reg, \(r) summary(r$fit)$r.squared)
    ) |>
    tidyr::unnest(slope) |>
    select(outcome, estimate, std_error, t_stat, p_value, r_squared)
}

#' Non-overlapping monthly short-variance trades
#'
#' Samples every `h`-th day so each trade's 21-day window is distinct, which
#' gives honest statistics without needing HAC corrections.
#'
#' @param df Tibble from `add_vrp()`.
#' @param h Holding period in trading days.
#' @return Every `h`-th row of `df`, with `high_vrp` flagging trades opened
#'   when the ex-ante VRP was above its median *to date*.
monthly_trades <- function(df, h = HORIZON) {
  df |>
    arrange(date) |>
    slice(seq(1, n(), by = h)) |>
    mutate(
      # Expanding median avoids using the full-sample median, which would
      # leak future information into the trading signal.
      vrp_median_to_date = map_dbl(
        row_number(), \(i) stats::median(df$vrp_ex_ante[df$date <= date[i]])
      ),
      high_vrp = vrp_ex_ante > vrp_median_to_date
    )
}

#' Performance of always-short versus VRP-filtered short-variance strategies
#'
#' Filtered strategies sit in cash (zero P&L) in months they skip, so their
#' Sharpe ratios are comparable with the always-short benchmark.
#'
#' @param trades Tibble from `monthly_trades()`.
#' @param h Holding period, used to annualize the Sharpe ratio.
#' @return One row per strategy with months in the market, mean P&L per trade,
#'   annualized Sharpe ratio, hit rate, worst trade and total P&L.
strategy_summary <- function(trades, h = HORIZON) {
  periods_per_year <- TRADING_DAYS / h
  positions <- list(
    "Always short" = rep(TRUE, nrow(trades)),
    "Short only when VRP high" = trades$high_vrp,
    "Short only when VRP low" = !trades$high_vrp
  )

  imap(positions, \(in_market, name) {
    pnl <- ifelse(in_market, trades$short_var_pnl, 0)
    active <- pnl[in_market]
    tibble::tibble(
      strategy = name,
      trades = sum(in_market),
      mean_pnl = mean(active),
      sharpe = mean(pnl) / stats::sd(pnl) * sqrt(periods_per_year),
      hit_rate = 100 * mean(active > 0),
      worst = min(active),
      total = sum(pnl)
    )
  }) |>
    list_rbind()
}
