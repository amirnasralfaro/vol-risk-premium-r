# Study-wide constants. Changing any of these changes the results, so they live
# in one place and are quoted in the report.

DATA_START <- as.Date("2000-01-01")
DATA_END <- as.Date("2026-11-16")

# First GARCH forecast origin. 2000-2004 is the initial estimation window.
EVAL_START <- as.Date("2005-01-01")

# VIX measures expected volatility over 30 calendar days, which is about
# 21 trading days.
HORIZON <- 21L
TRADING_DAYS <- 252L

# GARCH parameters are re-estimated every REFIT_EVERY trading days on an
# expanding window; in between, the latest parameters filter new data.
REFIT_EVERY <- 21L

# Newey-West lag for regressions on overlapping 21-day windows.
HAC_LAG <- HORIZON

MARKET_DATA_PATH <- "data/market_data.csv"
FORECASTS_PATH <- "output/garch_forecasts.csv"
