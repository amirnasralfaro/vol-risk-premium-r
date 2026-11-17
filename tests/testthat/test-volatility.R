test_that("constant 1% daily moves annualise to 100 * sqrt(252) / 100", {
  ret <- c(NA, rep(0.01, 60))
  rv <- realized_vol_trailing(ret, h = 21)

  expect_equal(rv[30], 100 * sqrt(252) * 0.01)
})

test_that("forward realised vol at t uses only returns t+1 to t+h", {
  h <- 5
  ret <- rep(0, 30)
  ret[11] <- 0.05

  rv <- realized_vol_forward(ret, h)
  spike_seen <- which(rv > 0)

  # Day 11's return is inside the forward window of days 6 to 10 only.
  expect_equal(spike_seen, 6:10)
  expect_true(all(is.na(tail(rv, h))))
})

test_that("trailing and forward windows are the same data shifted by h", {
  set.seed(1)
  h <- 21
  ret <- c(NA, rnorm(300, sd = 0.01))

  fwd <- realized_vol_forward(ret, h)
  trail <- realized_vol_trailing(ret, h)

  expect_equal(fwd[50], trail[50 + h])
})

test_that("forward return compounds the price ratio h days ahead", {
  price <- c(100, 101, 102, 110)

  expect_equal(forward_return(price, h = 3)[1], 10)
  expect_true(is.na(forward_return(price, h = 3)[2]))
})
