test_that("Mincer-Zarnowitz recovers alpha 0, beta 1 for an unbiased forecast", {
  set.seed(7)
  forecast <- runif(2000, 10, 40)
  realized <- forecast + rnorm(2000, sd = 3)

  mz <- mincer_zarnowitz(realized, forecast, lag = 5)

  expect_equal(mz$alpha, 0, tolerance = 1)
  expect_equal(mz$beta, 1, tolerance = 0.05)
  expect_gt(mz$p_value, 0.01)
})

test_that("Mincer-Zarnowitz rejects a forecast that is biased upward", {
  set.seed(7)
  realized <- runif(2000, 10, 40)
  forecast <- realized + 4 + rnorm(2000, sd = 3)

  expect_lt(mincer_zarnowitz(realized, forecast, lag = 5)$p_value, 0.001)
})

test_that("forecast_accuracy reports signed bias and RMSE", {
  df <- tibble::tibble(
    forecaster = "a",
    forecast = c(12, 14),
    realized = c(10, 10)
  )
  acc <- forecast_accuracy(df)

  expect_equal(acc$bias, 3)
  expect_equal(acc$rmse, sqrt((4 + 16) / 2))
  expect_equal(acc$pct_over, 100)
})

test_that("QLIKE is zero for a perfect forecast and positive otherwise", {
  expect_equal(qlike_loss(20, 20), 0)
  expect_gt(qlike_loss(20, 25), 0)
  expect_gt(qlike_loss(25, 20), qlike_loss(20, 25))
})

test_that("Diebold-Mariano favours the forecast with smaller losses", {
  set.seed(3)
  dm <- diebold_mariano(rexp(500, 2), rexp(500, 1), lag = 1)

  expect_lt(dm$mean_diff, 0)
  expect_lt(dm$p_value, 0.01)
})
