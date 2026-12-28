# Checks to run on your computer (version 1.20.0)

These are the parts that were tested only with stand-ins, because Yahoo, Capital.com, BigQuery, Claude, FRED, EIA and the CFTC can't be reached from the build workspace. One session of about 45 minutes covers them all. Use the **DEMO** account only.

For each step, note **OK** or **Not OK**. For a Not OK, copy the last lines of **API Settings > Debug Console** and take a screenshot. Send me those and nothing else (no keys).

## 0. Before you start
- Unzip the new version into its own folder and start the app the usual way.
- Keys: Capital.com DEMO, BigQuery and the Claude API as before (API Settings).
- Optional free keys, needed only for steps 7 and 9:
  - **FRED:** fred.stlouisfed.org > My Account > API Keys.
  - **EIA:** eia.gov/opendata.
  - You can type them into the page when asked; they are used once and not kept. Or set `FRED_API_KEY` / `EIA_API_KEY`.

| # | Where | What to do | What you should see |
|---|---|---|---|
| 1 | On opening | Read the window | "What's new in 1.20.0", with nine items and a closed "Earlier versions" line |
| 2 | Trading Desk > Plan & Order | Open card 3 and the "more" line | Card 3 is the **order ticket**. "More" includes **this week's trend** and **My deals recorded in BigQuery** |
| 3 | Plan & Order (DEMO) | Place the smallest market deal, then close it in Capital.com and press the check in "My deals" | The deal shows as OPEN, then CLOSED with its exit and result. If a half rule is set in Setup, two half deals open with the same total risk |
| 4 | API Settings > Tables Check | After step 6 has saved a run | `cc_quant_runs` is listed with rows |
| 5 | A2. News & Context | Build today's context (web research on) | Tables for markets, asset classes and themes, with sources |
| 6 | A2 diagram panel | Generate a Spider, then open the Atera Hub | It says "Saved to the Atera Hub". The diagram opens in the Hub under Strategic Analysis |
| 7 | Quant Research > FX Factors | Yahoo, all 15 currencies, History All, Load and test. Then Save this test | About 20 years of months, a carry ranking with emerging currencies included, the verdict and table, and "Saved to BigQuery" |
| 7b | FX Factors > Positioning (CFTC) | Read from CFTC (or upload the year files from cftc.gov) | Weekly reports read, and a signal-decay chart |
| 7c | FX Factors diagram panel | Spider, then Weighted Decision Matrix, then Mind map | All three drawn and saved; the mind map is written by Claude |
| 8 | Pairs & Spreads, Factor Lab, Forecasts | Load with Yahoo. Then Score on past dates (Forecasts) | Pair scan, IC table, ridge model, forecast bands and the scorecard; no red error text |
| 9 | Macro & News Lab | Releases from FRED (with key), NFP and CPI, Load and measure. Then News tone > Score the news (after step 5) | Reaction table. A2 then shows "Typical reaction to releases". Tone scores for your A2 headlines |
| 10 | Market Tools | Load. Compare markets > Read hourly bars. Energy > Read from the EIA (with key) | Rolling beta, the sessions heat chart, EIA stocks against the 5-year average, the reaction scatter |
| 11 | Hedge Fund | Load prices > Portfolio construction | Six methods compared out of sample, the frontier, scorecard and weights |
| 12 | Trading Desk E. Statistics | "Your trades" section > Run | Monte Carlo of your own closed trades, attribution, and hours and spreads |
| 13 | Trading Desk H | Validation & monitoring: Yahoo daily, BZ=F, Run the checks | Leakage check (shuffled above purged), importance, retraining and drift |
| 14 | Trading Desk H2 | Yahoo market, Train and test. Then the Bayesian Sharpe and You vs the agents tabs | The probability that each strategy's true Sharpe is above zero; your trades against the agents |
| 15 | F. IG trades | Import IG's own CSV export | Only trades not already recorded are added |
| 16 | Trade Sheets since 13 Nov | Tell me which trades should have sheets | These need your trade records (Capital.com sync or IG screenshots); they can't be made without them |

Not financial advice. Nothing in these checks needs a real-money account.
