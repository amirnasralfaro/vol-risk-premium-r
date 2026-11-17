# Does VIX Overpredict Volatility?

2026-11-17

- [Summary](#summary)
- [Data and method](#data-and-method)
- [Does VIX overpredict realized
  volatility?](#does-vix-overpredict-realized-volatility)
- [Does GARCH forecast better?](#does-garch-forecast-better)
- [The volatility risk premium](#the-volatility-risk-premium)
- [Does a high VRP predict what comes
  next?](#does-a-high-vrp-predict-what-comes-next)
- [Conclusion](#conclusion)
- [Limitations](#limitations)

## Summary

The question is whether implied volatility, as measured by VIX,
systematically overstates the volatility that SPY actually delivers over
the following month, and whether a statistical model (GARCH) forecasts
that volatility better. Using 5,482 trading days from January 2005 to
October 2026:

- **VIX overpredicts.** On average VIX was 3.6 volatility points above
  the realized volatility of the next 21 trading days, and it was above
  on 84% of days.
- **GARCH is less biased but not clearly more accurate.** GJR-GARCH had
  the lowest bias (0.9 points) and lowest RMSE (8.0 vs 8.4 for VIX), but
  the difference is not statistically significant (Diebold-Mariano p =
  0.160), and VIX carries at least as much information: its
  Mincer-Zarnowitz R² is 0.501 vs 0.496. GJR-GARCH does beat plain GARCH
  significantly. All three forecasts fail the joint test of
  unbiasedness.
- **The volatility risk premium is persistent but crash-prone.** VIX
  minus realized volatility averaged 3.6 points and was positive 84% of
  the time. It turned sharply negative when volatility exploded in late
  2008 and February–March 2020; in the slower 2022 bear market it stayed
  mostly positive.
- **A high VRP does not predict calmer markets.** Holding today’s
  realized volatility fixed, a higher VRP predicts *higher* future
  volatility: VIX embeds information about rises that trailing
  volatility misses.
- **Selling volatility earned a premium, but conditioning on the VRP is
  not a reliable edge.** A synthetic monthly short-variance position was
  profitable in 82% of months, with large losses in crashes. Trading
  only when the VRP was high looked better in the baseline backtest, but
  the improvement depends on the arbitrary day the monthly cycle starts
  on, and is significant for only 19% of the 21 possible start days.

## Data and method

**Data.** Daily SPY dividend-adjusted closes and VIX closes from Yahoo
Finance via `quantmod`, 2000 to 16 November 2026, saved as a snapshot in
`data/market_data.csv` so results are reproducible.

**Target: forward realized volatility.** VIX is the market’s expected
volatility of the S&P 500 over the next 30 calendar days, about 21
trading days. The matching target for a forecast made at the close of
day *t* is

$$
RV_{t} = 100 \sqrt{\frac{252}{21} \sum_{i=1}^{21} r_{t+i}^2},
$$

where $r$ is the daily SPY log return. Squared returns are not demeaned,
matching how VIX is constructed.

**GARCH forecasts.** GARCH(1,1) and GJR-GARCH(1,1), each with a constant
mean and Student-t errors, are estimated with `rugarch` on an expanding
window that starts in January 2000. The first forecast is made on 03
January 2005, leaving five years for the first estimate. Parameters are
re-estimated every 21 trading days. Between re-estimations, the latest
parameters filter each new day’s return before forecasting, so every
forecast uses only data up to its own date. The 21-day forecast is the
sum of the model’s daily variance forecasts for days *t*+1 to *t*+21,
annualized on the same scale as VIX. A unit test confirms that altering
future returns leaves past forecasts unchanged.

**Evaluation.** Bias, RMSE, MAE and QLIKE (a loss on variances that is
robust to noise in realized volatility). Mincer-Zarnowitz regressions of
realized on forecast volatility test whether a forecast is unbiased and
efficient (intercept 0, slope 1). Diebold-Mariano tests compare accuracy
between pairs. Daily observations of 21-day windows overlap, so all
regression standard errors are Newey-West with 21 lags.

**Volatility risk premium (VRP).** Two versions are used:

- *Realized VRP* = VIX<sub>t</sub> − RV<sub>t</sub>, the premium
  actually earned. It is only known 21 days later.
- *Ex-ante VRP* = VIX<sub>t</sub> − trailing 21-day realized volatility.
  It is known on day *t*, so it is the only version that can be used to
  predict anything.

**Selling volatility.** No option prices are used. Instead, a short
21-day variance swap struck at VIX stands in for selling volatility. Its
P&L in volatility points of vega notional is
$(\text{VIX}^2 - RV^2) / (2\,\text{VIX})$, about VIX − RV when the two
are close and much worse when realized volatility explodes. The strategy
tests use non-overlapping monthly trades.

## Does VIX overpredict realized volatility?

<div id="fig-vix-rv">

![](figures/fig-vix-rv-1.png)

Figure 1: VIX and the realized volatility that followed.

</div>

VIX sat above subsequent realized volatility on most days. The
exceptions are clustered in sharp volatility spikes (autumn 2008, May
2010, August 2011, August 2015, February 2018, March 2020 and April
2025), when realized volatility jumped past what VIX had priced.

<div id="tbl-accuracy">

Table 1: Forecast accuracy against 21-day forward realized volatility
(volatility points).

<div class="cell-output-display">

| Forecaster | Mean forecast | Mean realized | Bias | RMSE | MAE | QLIKE | % days over-predicted |
|:---|:---|:---|:---|:---|:---|:---|:---|
| VIX | 19.1 | 15.5 | 3.56 | 8.44 | 6.05 | 0.355 | 84 |
| GARCH(1,1) | 17.2 | 15.5 | 1.66 | 8.48 | 5.29 | 0.357 | 69 |
| GJR-GARCH(1,1) | 16.5 | 15.5 | 0.95 | 8.01 | 4.91 | 0.360 | 65 |

</div>

</div>

All three forecasts are biased upward on average, but VIX is by far the
most biased: 3.6 points versus 1.7 for GARCH and 0.9 for GJR-GARCH.
Because VIX is a risk-neutral price rather than a pure forecast, this
gap is expected. It is the premium option buyers pay for insurance
against volatility spikes.

## Does GARCH forecast better?

<div id="tbl-mz">

Table 2: Mincer-Zarnowitz regressions: realized = α + β × forecast.
Newey-West standard errors in parentheses. The Wald test is of α = 0 and
β = 1 jointly.

<div class="cell-output-display">

| Forecaster     | α            | β           | R²    | Wald χ² | p-value |
|:---------------|:-------------|:------------|:------|:--------|:--------|
| VIX            | -1.52 (1.30) | 0.89 (0.08) | 0.501 | 99.3    | \<0.001 |
| GARCH(1,1)     | 2.95 (1.17)  | 0.73 (0.08) | 0.463 | 18.5    | \<0.001 |
| GJR-GARCH(1,1) | 2.84 (1.19)  | 0.77 (0.08) | 0.496 | 9.1     | 0.011   |

</div>

</div>

<div id="fig-mz">

![](figures/fig-mz-1.png)

Figure 2: Realized against forecast volatility. A perfect forecast lies
on the dashed line.

</div>

The regressions separate *level* from *information*:

- **VIX** has the slope closest to one (0.89) and the highest R²
  (0.501). It ranks volatile and calm months well, but its level is too
  high, so the unbiasedness test rejects emphatically (p \<0.001).
  Subtracting its average bias alone would cut its RMSE from 8.44 to
  7.65, below both GARCH models. That correction is estimated in-sample,
  though, so it is an upper bound on what a real-time adjustment would
  achieve.
- **GARCH and GJR-GARCH** have slopes well below one (0.73 and 0.77), so
  their forecasts are too extreme. After a spike they predict more
  volatility than arrives, because realized volatility mean-reverts
  faster than the fitted models assume. GJR-GARCH, which lets falling
  markets raise volatility more than rising ones, comes closest to
  passing (p = 0.011).

<div id="tbl-dm">

Table 3: Diebold-Mariano tests. Mean loss difference is first-named
minus second-named; negative favors the first.

<div class="cell-output-display">

| Comparison | Loss | Mean loss difference | t-stat | p-value |
|:---|:---|:---|:---|:---|
| GARCH(1,1) vs VIX | Squared error | 0.817 | 0.14 | 0.887 |
| GARCH(1,1) vs VIX | QLIKE | 0.002 | 0.13 | 0.899 |
| GJR-GARCH(1,1) vs VIX | Squared error | -6.974 | -1.41 | 0.160 |
| GJR-GARCH(1,1) vs VIX | QLIKE | 0.005 | 0.22 | 0.830 |
| GJR-GARCH(1,1) vs GARCH(1,1) | Squared error | -7.791 | -2.80 | 0.005 |
| GJR-GARCH(1,1) vs GARCH(1,1) | QLIKE | 0.003 | 0.28 | 0.778 |

</div>

</div>

On squared error, GJR-GARCH’s advantage over VIX is not statistically
significant, and on QLIKE the three are indistinguishable. The one clear
ranking, on squared error only, is GJR-GARCH over plain GARCH (p =
0.005): the asymmetric response to negative returns matters for SPY.

<div id="fig-bias">

![](figures/fig-bias-1.png)

Figure 3: Trailing one-year forecast bias.

</div>

The bias is not constant. VIX over-predicts persistently in calm years,
and all three forecasts swing to under-prediction in the year that
contains a crash. GARCH’s bias is noisier but centered nearer zero.

## The volatility risk premium

<div id="fig-vrp">

![](figures/fig-vrp-1.png)

Figure 4: Realized volatility risk premium: VIX minus subsequent 21-day
realized volatility.

</div>

Over the full sample the realized VRP averaged 3.6 points (median 4.4),
was positive on 84% of days, and reached its minimum of -68.9 on 20
February 2020, when VIX was still low just before the COVID crash. The
distribution is skewed: many small positive premiums, and a few very
large losses.

<div id="tbl-episodes">

Table 4: VRP during the three stress years and all other days
(volatility points).

<div class="cell-output-display">

| Period | Days | Mean VIX | Mean realized | Mean VRP | Median VRP | % days positive | Worst VRP | Worst day |
|:---|:---|:---|:---|:---|:---|:---|:---|:---|
| 2008: financial crisis | 253 | 32.7 | 34.7 | -1.97 | 1.98 | 63 | -53.8 | 2008-09-25 |
| 2020: COVID crash | 253 | 29.3 | 26.5 | 2.73 | 8.91 | 77 | -68.9 | 2020-02-20 |
| 2022: inflation bear | 251 | 25.6 | 23.8 | 1.83 | 2.30 | 64 | -14.8 | 2022-04-20 |
| All other days | 4725 | 17.5 | 13.5 | 3.99 | 4.49 | 86 | -34.1 | 2025-03-25 |
| Full sample | 5482 | 19.1 | 15.5 | 3.56 | 4.43 | 84 | -68.9 | 2020-02-20 |

</div>

</div>

<div id="fig-episodes">

![](figures/fig-episodes-1.png)

Figure 5: Forecasts and subsequent realized volatility in each stress
year.

</div>

The three episodes behave differently:

- **2008** is the only stress year with a negative average premium
  (-1.97 points). The losses came from September to November: VIX
  climbed from about 22 to over 60, but realized volatility of 70 to 90
  kept running ahead of it. The worst day was 25 September.
- **2020** had the single worst day in the sample, but the damage was
  concentrated in late February and March. Once the shock passed, VIX
  stayed high while realized volatility collapsed, and the premium for
  the year as a whole was positive (2.73 points).
- **2022** was a long, grinding bear market without a volatility
  explosion. VIX stayed elevated, realized volatility rarely exceeded it
  (worst -14.8 points), and the premium was positive on 64% of days.

The premium is lost when realized volatility *jumps* faster than VIX can
reprice, not simply when markets fall.

## Does a high VRP predict what comes next?

The question is whether a high premium today tells us anything about
future volatility, or about the returns from selling volatility. Only
the ex-ante VRP (VIX minus trailing realized volatility) is known in
advance, so it is the predictor throughout.

<div id="fig-quintiles">

![](figures/fig-quintiles-1.png)

Figure 6: Average outcomes over the next 21 trading days by ex-ante VRP
quintile.

</div>

<div id="tbl-quintiles">

Table 5: Ex-ante VRP quintiles (full-sample breakpoints; descriptive,
not tradable).

<div class="cell-output-display">

| Quintile | Ex-ante VRP | VIX | Trailing RV | Forward RV | Change in RV | Short-var P&L | % P&L \> 0 | SPY return (%) |
|:---|:---|:---|:---|:---|:---|:---|:---|:---|
| 1 | -3.3 | 22.4 | 25.7 | 19.1 | -6.6 | 1.07 | 82 | 1.02 |
| 2 | 2.2 | 16.4 | 14.2 | 13.5 | -0.7 | 1.05 | 85 | 0.59 |
| 3 | 4.0 | 16.2 | 12.3 | 13.5 | 1.3 | 1.33 | 83 | 0.69 |
| 4 | 5.7 | 17.7 | 12.0 | 14.2 | 2.2 | 2.34 | 82 | 0.65 |
| 5 | 9.4 | 22.9 | 13.5 | 17.4 | 3.9 | 3.81 | 87 | 1.92 |

</div>

</div>

<div id="tbl-predictive">

Table 6: Predictive regressions on the ex-ante VRP (daily data,
Newey-West standard errors).

<div class="cell-output-display">

| Outcome                             | VRP slope | Std. error | t-stat | p-value | R²    |
|:------------------------------------|:----------|:-----------|:-------|:--------|:------|
| Future realized vol                 | -0.366    | 0.182      | -2.01  | 0.044   | 0.032 |
| Future realized vol, given trailing | 0.762     | 0.087      | 8.79   | \<0.001 | 0.504 |
| Change in realized vol              | 0.915     | 0.100      | 9.19   | \<0.001 | 0.284 |
| Short-variance P&L                  | 0.117     | 0.108      | 1.09   | 0.275   | 0.002 |
| SPY 21-day return                   | 0.032     | 0.065      | 0.50   | 0.616   | 0.001 |

</div>

</div>

**Future volatility.** Unconditionally, a higher ex-ante VRP goes with
slightly lower future volatility (slope -0.37, p = 0.044). That is
mostly mechanical: the lowest quintile is made of days just after a
spike, when trailing volatility is above VIX and is about to fall. Once
trailing volatility is held fixed, the sign flips. A higher VRP predicts
*higher* future volatility (slope 0.76, t = 8.8). Realized volatility
tends to rise toward VIX, though it rarely gets all the way there. So a
high VRP does not signal calm ahead; it signals that options are pricing
a rise that is usually smaller than priced.

**Short-volatility P&L.** Average short-variance P&L rises from quintile
2 to quintile 5 (1.05 to 3.81 points). A linear regression, however,
finds no significant relationship (p = 0.275), because a few crash
months dominate the variance.

**SPY returns.** SPY’s next-month return is highest in the top VRP
quintile, in line with the finding that the variance premium predicts
equity returns (Bollerslev, Tauchen and Zhou, 2009). The relationship is
not linear, and the regression is insignificant here (p = 0.616).

### A tradable test: sell volatility only when the premium is high

Each month a 21-day short variance swap is opened at the VIX strike. The
filtered strategies trade only when the ex-ante VRP is above (or below)
its median *to date*, which keeps the signal free of look-ahead. In
months they skip they hold cash, which counts toward their Sharpe ratio.

<div id="tbl-strategy">

Table 7: Monthly short-variance strategies, non-overlapping trades (P&L
in vol points of vega notional).

<div class="cell-output-display">

| Strategy | Months traded | Mean P&L per trade | Annualized Sharpe | Hit rate (%) | Worst trade | Total P&L |
|:---|:---|:---|:---|:---|:---|:---|
| Always short | 262 | 1.95 | 0.70 | 82 | -79.6 | 511 |
| Short only when VRP high | 129 | 3.35 | 1.35 | 85 | -37.6 | 432 |
| Short only when VRP low | 133 | 0.59 | 0.12 | 79 | -79.6 | 79 |

</div>

</div>

<div id="fig-strategy">

![](figures/fig-strategy-1.png)

Figure 7: Cumulative P&L of the short-variance strategies.

</div>

In this baseline backtest, trades opened when the VRP was high earned
3.35 points on average versus 0.59 when it was low (Welch t = 2.35, p =
0.020). The high-VRP filter also avoided the worst trade, which was
opened on 10 February 2020 with VIX near 15.

The result turns out to be fragile. Trades are placed every 21 days, and
the day the cycle starts on is arbitrary. Rerunning the backtest for all
21 possible start days gives:

<div id="tbl-offsets">

Table 8: Strategy results across all 21 monthly start days.

<div class="cell-output-display">

| Strategy | Median Sharpe | Sharpe range | Median mean P&L | Worst trade (any start) |
|:---|:---|:---|:---|:---|
| Always short | 0.66 | 0.30 to 0.80 | 1.96 | -233.6 |
| Short only when VRP high | 0.68 | 0.19 to 2.04 | 2.62 | -146.6 |
| Short only when VRP low | 0.23 | -0.06 to 0.83 | 1.21 | -233.6 |

</div>

</div>

The median Sharpe ratio of the high-VRP strategy (0.68) is close to that
of always selling (0.66). The high-versus-low difference is significant
at 5% for only 4 of 21 start days (median p = 0.317). The worst single
trade also depends on the start day: a short entered with VIX in the
mid-teens just before a crash loses far more than the baseline
backtest’s worst month. Which crash months happen to fall in which
bucket drives most of the result, and with about 260 monthly trades
there are too few crashes to tell a real signal from luck.

## Conclusion

VIX overpredicts realized volatility. The average gap is 3.6 volatility
points, and VIX is too high on roughly five days in six. That gap is the
volatility risk premium, the price of insurance against sudden spikes,
and the insurance pays out mainly when realized volatility jumps faster
than VIX can reprice: autumn 2008, March 2020, and briefly in 2010,
2011, 2015, 2018 and 2025. A slow bear market like 2022 does not trigger
it.

GARCH forecasts remove most of the bias, and GJR-GARCH is the best of
the two models, but neither is reliably more accurate than VIX. Ranked
by information content, VIX is at least as good. Its problem is level:
it is too high, while GARCH’s problem is over-reaction to recent shocks.
A bias-corrected VIX, or a combination of VIX and GJR-GARCH, is the
natural next step to test as a forecast.

A high premium today does not predict calmer markets. Holding current
volatility fixed, it predicts volatility *rising* toward VIX. Selling
volatility earned a positive average premium with large, rare losses.
Selling only when the premium is high looks attractive in a single
backtest, but the evidence does not survive a simple robustness check,
so it should not be treated as a reliable edge.

## Limitations

- **No option prices.** The short-volatility strategy is a synthetic
  variance swap struck at VIX. Real implementation through SPX options
  or VIX futures involves bid-ask spreads, margin calls, roll costs and
  the difference between the VIX formula and a true variance-swap
  strike, all of which reduce returns.
- **Index mismatch.** VIX is computed from S&P 500 index options;
  realized volatility uses SPY, which tracks the index closely but not
  exactly.
- **Close-to-close realized volatility** ignores overnight versus
  intraday structure and is a noisy measure of true volatility. Intraday
  (high-frequency) realized measures would be more precise.
- **Volatility versus variance.** VIX is the square root of expected
  variance, so by Jensen’s inequality it slightly exceeds expected
  volatility even without a premium. Part of the measured bias is this
  convexity effect.
- **Few independent crashes.** About 22 years contain only a handful of
  volatility explosions, and they dominate every tail statistic.
  Standard errors that account for overlap cannot fix a small number of
  rare events.
- **Model choices.** GARCH forecasts depend on the estimation window,
  re-estimation frequency and error distribution. Only one configuration
  (expanding window, monthly re-estimation, Student-t) was tested.
- **Data source.** Yahoo Finance data is free and generally accurate but
  is not an audited source, and adjusted prices are revised when
  dividends are reprocessed. The committed snapshot keeps this analysis
  reproducible.
