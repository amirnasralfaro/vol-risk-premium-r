#' OLS regression with Newey-West standard errors
#'
#' Daily observations of 21-day-ahead outcomes overlap, which makes residuals
#' autocorrelated and ordinary standard errors far too small.
#'
#' @param formula,data Passed to `lm()`.
#' @param lag Newey-West lag.
#' @return List with the `lm` fit, its HAC covariance matrix and a coefficient
#'   tibble (`term`, `estimate`, `std_error`, `t_stat`, `p_value`).
hac_lm <- function(formula, data, lag = HAC_LAG) {
  fit <- stats::lm(formula, data = data)
  vcov_hac <- sandwich::NeweyWest(fit, lag = lag, prewhite = FALSE, adjust = TRUE)
  se <- sqrt(diag(vcov_hac))

  coefs <- tibble::tibble(
    term = names(stats::coef(fit)),
    estimate = unname(stats::coef(fit)),
    std_error = unname(se),
    t_stat = estimate / std_error,
    p_value = 2 * stats::pnorm(-abs(t_stat))
  )
  list(fit = fit, vcov = vcov_hac, coefs = coefs)
}

#' QLIKE loss on variances
#'
#' Robust to noise in the realized-volatility proxy (Patton, 2011) and
#' penalizes under-prediction more than over-prediction.
#'
#' @param realized,forecast Volatilities (not variances).
#' @return Per-observation loss; zero when the forecast is exact.
qlike_loss <- function(realized, forecast) {
  ratio <- realized^2 / forecast^2
  ratio - log(ratio) - 1
}

#' Accuracy statistics for each forecaster
#'
#' @param df Long tibble with `forecaster`, `forecast` and `realized`.
#' @return One row per forecaster: mean forecast, mean realized, bias
#'   (forecast minus realized), RMSE, MAE, QLIKE and share of over-predictions.
forecast_accuracy <- function(df) {
  df |>
    group_by(forecaster) |>
    summarise(
      n = n(),
      mean_forecast = mean(forecast),
      mean_realized = mean(realized),
      bias = mean(forecast - realized),
      rmse = sqrt(mean((forecast - realized)^2)),
      mae = mean(abs(forecast - realized)),
      qlike = mean(qlike_loss(realized, forecast)),
      pct_over = 100 * mean(forecast > realized),
      .groups = "drop"
    )
}

#' Mincer-Zarnowitz forecast-efficiency regression
#'
#' Regresses realized on forecast volatility. An unbiased, efficient forecast
#' has intercept 0 and slope 1; the Wald test checks both jointly using the
#' Newey-West covariance.
#'
#' @param realized,forecast Numeric vectors of volatilities.
#' @param lag Newey-West lag.
#' @return One-row tibble with alpha, beta, their standard errors, R-squared,
#'   the Wald statistic and its p-value.
mincer_zarnowitz <- function(realized, forecast, lag = HAC_LAG) {
  reg <- hac_lm(realized ~ forecast, tibble::tibble(realized, forecast), lag)
  gap <- reg$coefs$estimate - c(0, 1)
  wald <- drop(t(gap) %*% solve(reg$vcov, gap))

  tibble::tibble(
    alpha = reg$coefs$estimate[1],
    alpha_se = reg$coefs$std_error[1],
    beta = reg$coefs$estimate[2],
    beta_se = reg$coefs$std_error[2],
    r_squared = summary(reg$fit)$r.squared,
    wald = wald,
    p_value = stats::pchisq(wald, df = 2, lower.tail = FALSE)
  )
}

#' Diebold-Mariano test of equal predictive accuracy
#'
#' @param loss_a,loss_b Per-observation losses of two forecasts.
#' @param lag Newey-West lag.
#' @return One-row tibble with the mean loss difference (a minus b), its
#'   t-statistic and two-sided p-value. Negative means `a` is more accurate.
diebold_mariano <- function(loss_a, loss_b, lag = HAC_LAG) {
  reg <- hac_lm(d ~ 1, tibble::tibble(d = loss_a - loss_b), lag)
  reg$coefs |>
    transmute(mean_diff = estimate, t_stat, p_value)
}
