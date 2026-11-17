# Download SPY and VIX from Yahoo Finance and save a dated snapshot, so every
# later step (and anyone reproducing the study) works from identical data.

source("R/source_project.R")
source_project()

market <- fetch_market_data()

stopifnot(
  nrow(market) > 10 * TRADING_DAYS,
  !anyDuplicated(market$date),
  all(market$spy > 0),
  all(market$vix > 0)
)

dir.create(dirname(MARKET_DATA_PATH), showWarnings = FALSE)
readr::write_csv(market, MARKET_DATA_PATH)

message(sprintf(
  "Saved %d trading days (%s to %s) to %s",
  nrow(market), min(market$date), max(market$date), MARKET_DATA_PATH
))
