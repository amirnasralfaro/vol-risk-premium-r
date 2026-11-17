test_that("short variance P&L is about VIX minus realized near the strike", {
  expect_equal(short_variance_pnl(20, 20), 0)
  expect_equal(short_variance_pnl(20, 19), 0.975)
  expect_lt(short_variance_pnl(20, 60), -60)
})

test_that("add_vrp separates realized and ex-ante premia", {
  df <- tibble::tibble(vix = 20, rv_forward = 15, rv_trailing = 12)
  out <- add_vrp(df)

  expect_equal(out$vrp, 5)
  expect_equal(out$vrp_ex_ante, 8)
})

test_that("episode summary covers every day exactly once", {
  dates <- seq(as.Date("2007-06-01"), as.Date("2009-06-01"), by = "day")
  df <- tibble::tibble(date = dates, vix = 20, rv_forward = 15) |>
    mutate(vrp = vix - rv_forward)

  summary <- summarise_episodes(df)
  by_episode <- filter(summary, episode != "Full sample")

  expect_equal(sum(by_episode$days), length(dates))
  expect_equal(summary$days[summary$episode == "2008: financial crisis"], 366)
})

test_that("the VRP signal uses only data up to each day", {
  df <- tibble::tibble(
    date = seq(as.Date("2020-01-01"), by = "day", length.out = 5),
    vrp_ex_ante = c(NA, 1, 3, 2, -50)
  )
  out <- add_vrp_signal(df)

  expect_equal(out$vrp_median_to_date, c(NA, 1, 2, 2, 1.5))
  expect_equal(out$high_vrp, c(NA, FALSE, TRUE, FALSE, FALSE))
})

test_that("monthly trades take every h-th day from the chosen offset", {
  df <- tibble::tibble(date = seq(as.Date("2020-01-01"), by = "day", length.out = 63))

  expect_equal(monthly_trades(df, h = 21)$date, df$date[c(1, 22, 43)])
  expect_equal(monthly_trades(df, h = 21, offset = 5)$date, df$date[c(5, 26, 47)])
})

test_that("filtered strategies count months out of the market as zero", {
  trades <- tibble::tibble(short_var_pnl = c(2, -1, 3, 1), high_vrp = c(TRUE, FALSE, TRUE, FALSE))
  out <- strategy_summary(trades)

  expect_equal(out$trades, c(4, 2, 2))
  expect_equal(out$total, c(5, 5, 0))
  expect_equal(out$mean_pnl[2], 2.5)
})
