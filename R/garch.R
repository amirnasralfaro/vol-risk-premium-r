#' GARCH(1,1)-type specification with Student-t errors
#'
#' @param model `"sGARCH"` for standard GARCH or `"gjrGARCH"` for GJR-GARCH,
#'   which lets negative returns raise volatility more than positive ones.
#' @return A `uGARCHspec` with a constant mean.
garch_spec <- function(model = c("sGARCH", "gjrGARCH")) {
  model <- match.arg(model)
  rugarch::ugarchspec(
    variance.model = list(model = model, garchOrder = c(1, 1)),
    mean.model = list(armaOrder = c(0, 0), include.mean = TRUE),
    distribution.model = "std"
  )
}

#' Forecast h-day volatility for a block of consecutive origins
#'
#' Parameters are estimated once, on `returns[1:first_origin]`. Each origin in
#' the block then gets its forecast by filtering the data up to that origin
#' with those fixed parameters (rugarch's `out.sample` / `n.roll` mechanism).
#' No forecast therefore uses a return dated after its own origin.
#'
#' @param returns Daily returns in percent, no `NA`s.
#' @param first_origin Index of the first forecast origin in the block.
#' @param n_origins Number of consecutive origins sharing one parameter fit.
#' @param spec A `uGARCHspec` from `garch_spec()`.
#' @param h Forecast horizon in trading days.
#' @return Numeric vector of length `n_origins`: annualised forecast volatility
#'   over days `origin + 1` to `origin + h`, `NA` if estimation failed.
forecast_block <- function(returns, first_origin, n_origins, spec, h = HORIZON) {
  n_hold <- n_origins - 1
  data <- returns[seq_len(first_origin + n_hold)]

  fit <- tryCatch(
    rugarch::ugarchfit(spec, data, out.sample = n_hold, solver = "hybrid"),
    error = function(e) NULL
  )
  if (is.null(fit) || fit@fit$convergence != 0) {
    return(rep(NA_real_, n_origins))
  }

  fc <- rugarch::ugarchforecast(fit, n.ahead = h, n.roll = n_hold)

  # E[r^2] = sigma^2 + mu^2, matching the zero-mean realised-vol definition.
  expected_sq <- rugarch::sigma(fc)^2 + rugarch::fitted(fc)^2
  annualise_vol(colSums(expected_sq) / 100^2, h)
}

#' Rolling out-of-sample GARCH volatility forecasts
#'
#' Expanding estimation window, re-estimated every `refit_every` days.
#'
#' @param dates Dates aligned with `returns`.
#' @param returns Daily log returns (decimal), no `NA`s.
#' @param model Passed to `garch_spec()`.
#' @param start First forecast origin date.
#' @param refit_every Days between parameter re-estimations.
#' @inheritParams forecast_block
#' @return Tibble with `date`, `model` and `forecast`, one row per origin.
rolling_garch_forecasts <- function(dates, returns, model, start = EVAL_START,
                                    refit_every = REFIT_EVERY, h = HORIZON) {
  stopifnot(length(dates) == length(returns), !anyNA(returns))

  spec <- garch_spec(model)
  pct_returns <- 100 * returns

  origins <- which(dates >= start)
  block_starts <- origins[seq(1, length(origins), by = refit_every)]
  block_sizes <- pmin(refit_every, max(origins) - block_starts + 1)

  forecasts <- furrr::future_map2(
    block_starts, block_sizes,
    \(first, n) forecast_block(pct_returns, first, n, spec, h),
    .options = furrr::furrr_options(seed = TRUE)
  )

  tibble::tibble(
    date = dates[origins],
    model = model,
    forecast = unlist(forecasts)
  )
}
