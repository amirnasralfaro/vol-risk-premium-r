#' Daily log returns
#'
#' @param price Numeric vector of prices, oldest first.
#' @return Vector the same length as `price`; the first element is `NA`.
log_returns <- function(price) {
  c(NA_real_, diff(log(price)))
}

#' Right-aligned rolling sum
#'
#' @param x Numeric vector.
#' @param n Window length.
#' @return Vector the same length as `x`; element `t` is `sum(x[(t - n + 1):t])`,
#'   `NA` where the window is incomplete or contains `NA`.
rolling_sum <- function(x, n) {
  as.numeric(stats::filter(x, rep(1, n), sides = 1))
}

#' Annualise a sum of squared daily returns into volatility points
#'
#' Uses the zero-mean convention, consistent with how VIX is quoted:
#' 20 means 20% a year.
#'
#' @param sum_sq Sum of squared daily log returns over `h` days.
#' @param h Number of days in the sum.
#' @return Annualised volatility in percentage points.
annualise_vol <- function(sum_sq, h, trading_days = TRADING_DAYS) {
  100 * sqrt(sum_sq * trading_days / h)
}

#' Realised volatility over the next `h` trading days
#'
#' The value at day `t` uses returns on days `t + 1` to `t + h`, so it is the
#' quantity a forecast made at the close of day `t` is trying to predict.
#'
#' @param ret Daily log returns.
#' @param h Horizon in trading days.
#' @return Annualised forward realised volatility; the last `h` values are `NA`.
realized_vol_forward <- function(ret, h = HORIZON) {
  annualise_vol(lead(rolling_sum(ret^2, h), h), h)
}

#' Realised volatility over the last `h` trading days
#'
#' The value at day `t` uses returns on days `t - h + 1` to `t`, so it is
#' known at the close of day `t`.
#'
#' @inheritParams realized_vol_forward
#' @return Annualised trailing realised volatility.
realized_vol_trailing <- function(ret, h = HORIZON) {
  annualise_vol(rolling_sum(ret^2, h), h)
}

#' Simple return over the next `h` trading days
#'
#' @param price Price series, oldest first.
#' @inheritParams realized_vol_forward
#' @return Forward return in percent; the last `h` values are `NA`.
forward_return <- function(price, h = HORIZON) {
  100 * (lead(price, h) / price - 1)
}

#' Add returns and realised-volatility columns to the market data
#'
#' @param market Tibble from `load_market_data()`.
#' @inheritParams realized_vol_forward
#' @return `market` with `ret`, `rv_trailing`, `rv_forward` and `spy_fwd_ret`.
add_realized_vol <- function(market, h = HORIZON) {
  market |>
    arrange(date) |>
    mutate(
      ret = log_returns(spy),
      rv_trailing = realized_vol_trailing(ret, h),
      rv_forward = realized_vol_forward(ret, h),
      spy_fwd_ret = forward_return(spy, h)
    )
}
