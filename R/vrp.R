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
#' Quintile breakpoints use the full sample, so this is a description of the
#' data, not a tradable rule (see `monthly_trades()` for that).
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
      mean_vrp_ex_ante = mean(vrp_ex_ante),
      mean_vix = mean(vix),
      mean_rv_trailing = mean(rv_trailing),
      mean_rv_forward = mean(rv_forward),
      mean_rv_change = mean(rv_forward - rv_trailing),
      mean_short_var_pnl = mean(short_var_pnl),
      pct_pnl_positive = 100 * mean(short_var_pnl > 0),
      mean_spy_fwd_ret = mean(spy_fwd_ret),
      .groups = "drop"
    )
}

#' Predictive regressions of future outcomes on the ex-ante VRP
#'
#' @param df Tibble from `add_vrp()` with `spy_fwd_ret`.
#' @param lag Newey-West lag.
#' @return Tibble with one row per regression: the outcome, the VRP slope with
#'   its HAC standard error, t-statistic and p-value, and R-squared.
vrp_predictive_regressions <- function(df, lag = HAC_LAG) {
  models <- tibble::tribble(
    ~outcome,                             ~formula,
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

#' Median of all values up to and including each position
#'
#' @param x Numeric vector, oldest first.
#' @return Vector the same length as `x`; `NA` until the first non-missing value.
expanding_median <- function(x) {
  vapply(
    seq_along(x),
    \(i) {
      past <- x[seq_len(i)]
      if (all(is.na(past))) NA_real_ else stats::median(past, na.rm = TRUE)
    },
    numeric(1)
  )
}

#' Add the trading signal: ex-ante VRP above its median to date
#'
#' The expanding median means the threshold only uses information available
#' on the day; a full-sample median would leak future data into the signal.
#' Run this on the full history, before trimming to the evaluation sample, so
#' the threshold has the longest possible burn-in.
#'
#' @param df Tibble from `add_vrp()`, sorted by date.
#' @return `df` with `vrp_median_to_date` and logical `high_vrp`.
add_vrp_signal <- function(df) {
  df |>
    arrange(date) |>
    mutate(
      vrp_median_to_date = expanding_median(vrp_ex_ante),
      high_vrp = vrp_ex_ante > vrp_median_to_date
    )
}

#' Non-overlapping monthly short-variance trades
#'
#' Samples every `h`-th day so each trade's 21-day window is distinct, which
#' gives honest statistics without needing HAC corrections.
#'
#' @param df Tibble from `add_vrp_signal()`.
#' @param h Holding period in trading days.
#' @param offset Which day of the first `h`-day cycle to start on. Results
#'   should not hinge on this arbitrary choice; the report checks all offsets.
#' @return Every `h`-th row of `df`, starting at row `offset`.
monthly_trades <- function(df, h = HORIZON, offset = 1) {
  df |>
    arrange(date) |>
    slice(seq(offset, n(), by = h))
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

#' Welch t-test of P&L in high-VRP versus low-VRP months
#'
#' @param trades Tibble from `monthly_trades()`.
#' @return One-row tibble with both means, the difference, t-statistic and
#'   p-value.
vrp_filter_test <- function(trades) {
  high <- trades$short_var_pnl[trades$high_vrp]
  low <- trades$short_var_pnl[!trades$high_vrp]
  test <- stats::t.test(high, low)

  tibble::tibble(
    mean_high = mean(high),
    mean_low = mean(low),
    difference = mean_high - mean_low,
    t_stat = unname(test$statistic),
    p_value = test$p.value
  )
}

#' Strategy results for every possible monthly start offset
#'
#' @param df Tibble from `add_vrp_signal()`.
#' @param h Holding period in trading days.
#' @return Tibble with one row per offset and strategy, from `strategy_summary()`,
#'   joined with the `vrp_filter_test()` p-value for that offset.
strategy_by_offset <- function(df, h = HORIZON) {
  map(seq_len(h), \(offset) {
    trades <- monthly_trades(df, h, offset)
    p_value <- vrp_filter_test(trades)$p_value
    strategy_summary(trades, h) |>
      mutate(offset = offset, filter_p_value = p_value)
  }) |>
    list_rbind()
}
