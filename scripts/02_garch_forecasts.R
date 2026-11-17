# Produce out-of-sample 21-day volatility forecasts from GARCH(1,1) and
# GJR-GARCH(1,1). This is the slow step (several hundred model fits), so its
# output is saved and the report reads the file.

source("R/source_project.R")
source_project()

workers <- max(1, parallel::detectCores() - 2)
future::plan(future::multisession, workers = workers)

returns <- load_market_data() |>
  mutate(ret = log_returns(spy)) |>
  filter(!is.na(ret))

started <- Sys.time()
forecasts <- map(
  c("sGARCH", "gjrGARCH"),
  \(model) rolling_garch_forecasts(returns$date, returns$ret, model)
) |>
  list_rbind()
future::plan(future::sequential)

failed <- sum(is.na(forecasts$forecast))
message(sprintf(
  "%d forecasts in %.1f minutes, %d failed fits",
  nrow(forecasts), as.numeric(Sys.time() - started, units = "mins"), failed
))
stopifnot(failed / nrow(forecasts) < 0.01)

dir.create(dirname(FORECASTS_PATH), showWarnings = FALSE)
readr::write_csv(forecasts, FORECASTS_PATH)
