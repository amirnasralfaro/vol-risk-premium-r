# Does VIX Overpredict Volatility?

A short empirical study, in R, of the S&P 500 volatility risk premium. It asks
whether implied volatility (VIX) overpredicts the realized volatility of SPY,
and whether GARCH-family forecasts do better.

**Full research note:** [report.md](report.md) (renders on GitHub) or
[report.html](report.html) (download for the self-contained version with code).

## Question

1. Does VIX systematically overpredict the volatility SPY realizes over the
   next 30 days?
2. Do out-of-sample GARCH(1,1) and GJR-GARCH(1,1) forecasts beat VIX?
3. How large is the volatility risk premium (VRP = VIX − realized vol), and
   how did it behave in 2008, 2020 and 2022?
4. Does a high VRP predict lower future volatility, or profits from selling
   volatility?

## Method

| Step | Detail |
|---|---|
| Data | Daily SPY adjusted closes and VIX closes from Yahoo Finance (`quantmod`), Jan 2000 – Nov 2026, committed as a snapshot |
| Target | Realized volatility over the next 21 trading days, annualized: `100 · sqrt(252/21 · Σ r²)` |
| GARCH | GARCH(1,1) and GJR-GARCH(1,1), constant mean, Student-t errors (`rugarch`). Expanding window from 2000, re-estimated every 21 days, first forecast Jan 2005. Each forecast filters data only up to its own date, and a unit test confirms there is no look-ahead |
| Evaluation | Bias, RMSE, MAE, QLIKE; Mincer-Zarnowitz regressions with a joint Wald test; Diebold-Mariano tests. Newey-West (21 lag) standard errors throughout, because 21-day windows overlap |
| VRP | Realized VRP = VIX − forward realized vol. Ex-ante VRP = VIX − trailing 21-day realized vol (known on the day, so used as the predictor) |
| Selling vol | Synthetic short 21-day variance swap struck at VIX, P&L `(VIX² − RV²) / (2·VIX)` in vol points; non-overlapping monthly trades; signal threshold is an expanding median, so it has no look-ahead |

## Key results

Evaluation sample: 5,482 trading days, January 2005 – October 2026.

| Forecaster | Bias | RMSE | % days over-predicted | Mincer-Zarnowitz β | R² |
|---|---|---|---|---|---|
| VIX | +3.56 | 8.44 | 84% | 0.89 | 0.501 |
| GARCH(1,1) | +1.66 | 8.48 | 69% | 0.73 | 0.463 |
| GJR-GARCH(1,1) | +0.95 | 8.01 | 65% | 0.77 | 0.496 |

- **VIX overpredicts.** It exceeded subsequent realized vol by 3.6 points on
  average, on 84% of days. That gap is the volatility risk premium.
- **GARCH is less biased but not significantly more accurate.** GJR-GARCH has
  the lowest RMSE, but the gain over VIX is not significant (Diebold-Mariano
  p = 0.16), and VIX has the highest information content (R² 0.50). GARCH
  slopes below 1 mean the models over-react after shocks. GJR-GARCH does
  significantly beat plain GARCH on squared error (p = 0.005).
- **The VRP is steady with rare, violent reversals.**

  | Period | Mean VRP | % days positive | Worst day |
  |---|---|---|---|
  | 2008 | −1.97 | 63% | −53.8 (25 Sep 2008) |
  | 2020 | +2.73 | 77% | −68.9 (20 Feb 2020) |
  | 2022 | +1.83 | 64% | −14.8 (20 Apr 2022) |
  | All other days | +3.99 | 86% | |

  The premium is lost when realized vol *jumps* faster than VIX reprices
  (late 2008, March 2020), not in slow bear markets like 2022.
- **A high VRP does not predict calmer markets.** Controlling for current
  realized vol, a higher VRP predicts *higher* future vol (t = 8.8).
- **Selling vol earns a premium, but the VRP filter is fragile.** Monthly
  short variance won in 82% of months (Sharpe ≈ 0.7) with crash losses. Selling
  only when the VRP is high looked better in the baseline backtest (Sharpe
  1.35, p = 0.02), but across all 21 possible monthly start days the
  improvement is significant in only 4, and the median Sharpe (0.68) roughly
  matches always selling (0.66).

## How to reproduce

Requirements: R 4.6 (built and tested with 4.6.2), [Quarto](https://quarto.org) 1.11+, and a C/Fortran
toolchain if packages build from source. `nloptr` (a `rugarch` dependency)
also needs NLopt; on macOS with Homebrew, run `brew install nlopt`.

```sh
git clone https://github.com/amirnasralfaro/vol-risk-premium-r.git
cd vol-risk-premium-r
Rscript -e 'install.packages("renv"); renv::restore()'   # exact package versions
make all          # tests, GARCH forecasts (about 1 min, parallel), report
```

`make all` uses the committed data snapshot, so it reproduces the published
numbers. `make refresh` re-downloads from Yahoo first. Individual steps:

```sh
Rscript scripts/01_download_data.R    # data/market_data.csv
Rscript scripts/02_garch_forecasts.R  # output/garch_forecasts.csv
make test                             # unit tests (testthat)
quarto render report.qmd              # report.html + report.md
```

## Project layout

```
R/
  config.R          study constants (dates, horizon, refit frequency)
  data.R            Yahoo download and snapshot loading
  volatility.R      returns, forward/trailing realized volatility
  garch.R           GARCH specs and rolling out-of-sample forecasts
  evaluation.R      accuracy metrics, Mincer-Zarnowitz, Diebold-Mariano, HAC OLS
  vrp.R             VRP measures, episodes, predictability, short-vol strategies
  plots.R           ggplot2 charts and theme
scripts/            pipeline steps that write data/ and output/
tests/testthat/     unit tests, including the look-ahead test
report.qmd          the research note
renv.lock           locked package versions
```

## Limitations

- **No option prices.** The short-vol strategy is a synthetic variance swap
  at the VIX strike; real trades face spreads, margin and roll costs.
- **VIX is on the S&P 500 index; realized vol uses SPY**, which tracks it
  closely but not exactly.
- **Close-to-close realized vol** is a noisy proxy; intraday measures would be
  sharper.
- **Convexity:** VIX is the square root of expected variance, so it exceeds
  expected volatility even without a risk premium (Jensen's inequality). Part
  of the measured bias is this effect.
- **Few crashes:** a handful of volatility explosions dominate all tail
  statistics, which is why the strategy results are fragile.
- **One GARCH configuration** (expanding window, monthly refit, Student-t) was
  tested.
- **Yahoo data** is unaudited and adjusted prices can be revised; the snapshot
  pins this analysis.

## References

- Bollerslev, T., Tauchen, G. and Zhou, H. (2009). Expected stock returns and
  variance risk premia. *Review of Financial Studies*, 22(11).
- Carr, P. and Wu, L. (2009). Variance risk premiums. *Review of Financial
  Studies*, 22(3).
- Glosten, L., Jagannathan, R. and Runkle, D. (1993). On the relation between
  the expected value and the volatility of the nominal excess return on stocks.
  *Journal of Finance*, 48(5).
- Patton, A. (2011). Volatility forecast comparison using imperfect volatility
  proxies. *Journal of Econometrics*, 160(1).
