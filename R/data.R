#' Convert a single-column xts series to a tibble
#'
#' @param x An xts object with one column.
#' @param name Name for the value column.
#' @return Tibble with `date` and a value column called `name`.
xts_to_tibble <- function(x, name) {
  tibble::tibble(date = zoo::index(x), !!name := as.numeric(x))
}

#' Download daily SPY and VIX closes from Yahoo Finance
#'
#' SPY uses the dividend-adjusted close so returns are total returns. VIX has
#' no adjustments, so the raw close is used.
#'
#' @param from,to Date range (inclusive).
#' @return Tibble with `date`, `spy` and `vix`, one row per day both trade.
fetch_market_data <- function(from = DATA_START, to = DATA_END) {
  get <- function(symbol) {
    quantmod::getSymbols(
      symbol,
      src = "yahoo", from = from, to = to + 1, auto.assign = FALSE
    )
  }

  spy <- xts_to_tibble(quantmod::Ad(get("SPY")), "spy")
  vix <- xts_to_tibble(quantmod::Cl(get("^VIX")), "vix")

  inner_join(spy, vix, by = "date") |>
    filter(date >= from, date <= to) |>
    drop_na() |>
    mutate(spy = round(spy, 4), vix = round(vix, 2)) |>
    arrange(date)
}

#' Read the cached market data snapshot
#'
#' @param path CSV written by `scripts/01_download_data.R`.
#' @return Tibble with `date`, `spy` and `vix`.
load_market_data <- function(path = MARKET_DATA_PATH) {
  readr::read_csv(
    path,
    col_types = readr::cols(date = "D", spy = "d", vix = "d")
  )
}
