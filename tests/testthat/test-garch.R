simulate_returns <- function(n, seed = 42) {
  spec <- rugarch::ugarchspec(
    variance.model = list(model = "sGARCH", garchOrder = c(1, 1)),
    mean.model = list(armaOrder = c(0, 0), include.mean = TRUE),
    distribution.model = "std",
    fixed.pars = list(
      mu = 0.04, omega = 0.02, alpha1 = 0.09, beta1 = 0.89, shape = 6
    )
  )
  path <- rugarch::ugarchpath(spec, n.sim = n, rseed = seed)
  as.numeric(rugarch::fitted(path))
}

test_that("forecasts do not change when future returns change", {
  returns <- simulate_returns(1200)
  spec <- garch_spec("sGARCH")
  first <- 1000

  baseline <- forecast_block(returns, first, n_origins = 6, spec = spec)

  tampered <- returns
  tampered[(first + 3):length(tampered)] <- 25
  altered <- forecast_block(tampered, first, n_origins = 6, spec = spec)

  # Origins first..first+2 use data only up to first+2.
  expect_equal(altered[1:3], baseline[1:3])
  expect_false(isTRUE(all.equal(altered[4:6], baseline[4:6])))
})

test_that("forecast volatility is close to the simulated process's level", {
  returns <- simulate_returns(3000)
  fc <- forecast_block(returns, 2500, n_origins = 1, spec = garch_spec("gjrGARCH"))

  long_run_daily_var <- 0.02 / (1 - 0.09 - 0.89)
  long_run_vol <- annualize_vol(long_run_daily_var / 100^2 * 21, 21)

  expect_length(fc, 1)
  expect_gt(fc, 0.3 * long_run_vol)
  expect_lt(fc, 3 * long_run_vol)
})

test_that("rolling forecasts produce one row per origin from the start date", {
  returns <- simulate_returns(1100) / 100
  dates <- seq(as.Date("2010-01-01"), by = "day", length.out = 1100)

  out <- rolling_garch_forecasts(
    dates, returns, "sGARCH",
    start = dates[1050], refit_every = 21
  )

  expect_equal(nrow(out), 51)
  expect_equal(out$date[1], dates[1050])
  expect_false(anyNA(out$forecast))
})
