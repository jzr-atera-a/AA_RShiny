# Unit 2 – Diagram instructions for the Atera Hub app

Eight diagrams, in rank order. For each one: how to get there, the settings to fill in, and the text to paste. Each asks for one verifiable reference in Harvard style.

**Filing (same for all, so the Category → Domain → Topic dropdowns find them later):**

| | Category | Domain | Topic |
|---|---|---|---|
| Task 1 | Finance | LAT U2 | 2.1 Psychological bias |
| Task 2 | Finance | LAT U2 | 2.2 Bull-bear cycle |
| Task 3 | Finance | LAT U2 | 2.3 Patterns and indicators |
| Task 4 | Finance | LAT U2 | 2.4 Trading strategies |

Choose "New" in each dropdown the first time, then pick it from the list after that.

**Before you use them:** only the Market Matrix and the Infographic search the web. In the rest, the URL comes from the model's memory, so open every URL first. All figures marked "Estimate:" are illustrative. In the essay, put each reference in the figure caption ("Figure n: Own work. Source: …") and in your References list.

---

## 1. Market Matrix – Task 3 (patterns and confirming indicators)

**Path:** Technical Designs → Studios → Market Matrix

**Settings**

| Field | Value |
|---|---|
| Category / Domain / Topic | Finance / LAT U2 / 2.3 Patterns and indicators |
| About how many rows | 12 |
| About how many columns | 7 |
| Evidence | Research the web (sourced) |
| Hierarchies | Computed from scores + named |
| Max web searches per column | 3 |
| Fetch cited pages and check the quotes | On |

**What should be contrasted? \***

```
Chart price patterns used in technical analysis (rows) versus the measures that confirm them and set their price targets (columns), scored for how strongly each measure reinforces each pattern.
Rows (price patterns, not candlesticks): head and shoulders; inverse head and shoulders; double top; double bottom; ascending triangle; descending triangle; symmetrical triangle; bull flag; bear flag; rising wedge; falling wedge; cup and handle.
Columns (confirmations and targets): volume on the breakout; RSI (including divergence); MACD crossover or divergence; 50- and 200-day moving averages; ADX trend strength; measured-move price target reliability; failure rate after breakout.
```

**Extra instructions (optional):**

```
Prefer pattern studies (for example Bulkowski's pattern statistics), exchange and broker education pages (CME Group, CMC Markets, IG) and academic papers. For each column give the measurable metric used (for example breakout volume as % of the 50-day average). Include one source in Harvard style per column, accessed 20 December 2026.
```

This takes several minutes (one web call per column). Use the Evidence CSV download to collect the URLs for your References list.

---

## 2. Current Reality Tree – Task 1 (causes and effects of bias)

**Path:** Strategy & Analysis → Six Sigma → Generate
- **Diagram Group (DMAIC phase):** Analyse
- **Diagram Type (specific tool):** Current Reality Tree
- **Category / Domain / Topic:** Finance / LAT U2 / 2.1 Psychological bias
- **Diagram Title:** Why Traders Lose: From Psychological Bias to Poor Results

**Describe the process/problem this diagram should cover: \***

```
Build a cause-and-effect tree for retail traders, read from root causes up to the bad results. This is about trading psychology, not a business process.
Undesirable effects at the top (3): losses larger than planned; account drawdowns and blown accounts; selling winners too early and holding losers too long.
Trading behaviours in the middle (5): moving or removing the stop-loss; overtrading and oversized positions; chasing moves late in a trend; ignoring evidence against the trade; revenge trading after a loss.
Biases below them (6): loss aversion; disposition effect; overconfidence; herding; confirmation bias; anchoring.
Root causes at the bottom (3): losses feel about twice as painful as equal gains (prospect theory, Kahneman and Tversky, 1979); limited attention and reliance on mental shortcuts (heuristics); stress and emotion under uncertainty.
Link each bias to the behaviours it causes, and each behaviour to the effects. Keep every label under 8 words.
Add one last item starting "Source:" with one verifiable reference from a reputable source (preferably Kahneman and Tversky (1979) in Econometrica, or a central bank or regulator paper on behavioural finance) in Harvard style: Author (Year) Title. Available at: URL (Accessed: 20 December 2026).
```

There's no size setting in Six Sigma. The request asks for about 17 nodes, which is about the most a tree stays readable with.

---

## 3. Decision Tree – Task 4 (straddle trading)

**Path:** Strategy & Analysis → Strategic Analysis → Generate
- **Diagram Group (strategic lens):** Decision-Making & Process
- **Framework (specific diagram):** Decision Tree (expected value)
- **Category / Domain / Topic:** Finance / LAT U2 / 2.4 Trading strategies
- **Diagram Title:** Trading the News: Options Straddle, Stop-Order Straddle or Stay Out

**Decision tree settings**

| Field | Value |
|---|---|
| Currency | GBP |
| Objective | Maximise |
| Decision stages | 1 |
| Options at each decision | 3 |
| Outcomes at each chance node | 3 |

**Describe what you want the diagram to cover: \***

```
Model a retail trader deciding how to trade a Bank of England interest rate announcement on the FTSE 100, when the direction is unknown but a big move is possible.
Root decision: three options: Options straddle (buy an at-the-money call and put); Stop-order straddle (a buy-stop above and a sell-stop below the pre-news range, the "news straddle"); Stay out.
Cash flow on each decision branch, the cost (all estimates): options straddle -300 (premium for both options); stop-order straddle -20 (spreads); stay out 0.
Chance node after the options straddle, "Size of the move": big move up (probability 0.20, payoff +900); big move down (0.20, +900); small move, options lose most of their value (0.60, +50).
Chance node after the stop-order straddle, "How price reacts": clean breakout either way (0.45, +250); whipsaw, both stops hit (0.30, -200); no breakout, orders not filled (0.25, 0).
Stay out has a single end node with payoff 0.
In items_packed, note that the probabilities and payoffs are illustrative, that an options straddle profits from a big move in either direction and from rising volatility, and that a stop-order straddle risks whipsaw and slippage at the release. Mark every made-up figure "Estimate:".
In the items_packed of the root decision node, add one verifiable reference from a reputable source (preferably a derivatives exchange such as CME Group or Cboe on straddles, or the FCA on retail derivatives risk) in Harvard style starting "Source:": Organisation (Year) Title of page. Available at: URL (Accessed: 20 December 2026).
```

The app works out the expected values itself. Check them in the workbench below the diagram.

---

## 4. Rules Table – Task 4 (pivot points, straddles, Holy Grail)

**Path:** Strategy & Analysis → Strategic Analysis → Generate
- **Diagram Group (strategic lens):** Rules & Guidelines
- **Framework (specific diagram):** Rules Table
- **Category / Domain / Topic:** Finance / LAT U2 / 2.4 Trading strategies
- **Diagram Title:** Trading Rules: Pivot Points, Straddles and the Holy Grail

**Rules settings**

| Field | Value |
|---|---|
| Number of rules | 9 |
| Critical outcome wanted | Take only rule-based entries with a set stop-loss and target |
| Book or online resource to follow | Raschke, L.B. and Connors, L.A. (1995) Street Smarts: High Probability Short-Term Trading Strategies |

**Describe what you want the diagram to cover: \***

```
Write 9 trading rules, 3 for each strategy, in this order:
Rules 1-3, Pivot point trading: how the pivot is calculated, P = (previous High + Low + Close) / 3, with support S1 = 2P - High and resistance R1 = 2P - Low; trading bounces or breaks at P, S1 and R1; where to put the stop and target.
Rules 4-6, Straddle trading: the morning straddle (opening-range breakout), the news straddle (stop orders either side before a release) and the options straddle (buy a call and a put at the same strike); when each works and its main risk.
Rules 7-9, the Holy Grail trade (Raschke and Connors): ADX(14) above 30 and rising shows a strong trend; wait for a pullback to the 20-period exponential moving average; enter on a break of the pullback bar's high (long) or low (short), with the stop beyond the pullback's extreme.
Begin each rule's label with the strategy name (for example "Pivot:"). Keep each rule under 15 words.
Each rule's sub_text: why it works, in 1-2 sentences, then " Source: " and a real book, exchange or broker education page in Harvard style (Accessed: 20 December 2026).
```

---

## 5. Mind Map – Task 3(i) (patterns and price targets)

**Path:** Knowledge & Library → Mind Maps → Generate

**Settings**

| Field | Value |
|---|---|
| Category / Domain / Topic | Finance / LAT U2 / 2.3 Patterns and indicators |
| Map Title | Chart Patterns and How They Set Price Targets |
| Target Total Nodes | 30 |
| Max Depth | 3 |
| Max Subnodes of Main Topic | 4 |
| Max Children per Lower Node | 5 |
| Include LaTeX | No |
| Max Words per Node | 15 |

**Describe what the mind map should cover: \***

```
Main topic: price patterns used to predict price targets (not candlesticks).
Four main branches:
1. Reversal patterns: head and shoulders, inverse head and shoulders, double top, double bottom, rounding bottom.
2. Continuation patterns: flags, pennants, rectangles, cup and handle.
3. Triangles and wedges: ascending, descending, symmetrical triangles; rising and falling wedges.
4. How the target is set: the measured move (pattern height projected from the breakout point), the neckline or trendline break, the throwback or pullback after the break, and failure (when to treat the pattern as invalid).
Under each pattern, one node with its target rule in a few words (for example "Target = head to neckline, projected down from the break").
Add one node under branch 4 called "Source" with one verifiable reference (preferably Edwards and Magee, Technical Analysis of Stock Trends, or Bulkowski's pattern statistics) in Harvard style (Accessed: 20 December 2026).
```

---

## 6. Infographic – Task 2 (the bull-bear cycle)

**Path:** Technical Designs → Studios → Infographic Studio

**It doesn't show at the moment** (the rendering bug noted in the project). Generate it once that's fixed.

**Settings**

| Field | Value |
|---|---|
| Category / Domain / Topic | Finance / LAT U2 / 2.2 Bull-bear cycle |
| Page format | A4 portrait (print) |
| Number of sections | 6 |
| Colour theme | Let the Editing Tool choose |
| Evidence | Research the web (sourced) |
| Max web searches per section | 3 |
| Visual style / layout | Stacked: one section per slide or band (classic) |
| Text size | Normal (or the middle option) |
| Fetch cited pages and check the quotes | On |

**What is the infographic about? \***

```
The bull-bear stock market cycle: its four phases, what retail and professional traders do in each, and how it relates to the economic cycle
```

**Extra instructions (optional):**

```
Use exactly these six sections, in this order:
1. steps, "The four phases": accumulation, mark-up (bull market), distribution, mark-down (bear market), each with what drives it in one short line (Wyckoff's model).
2. compare_matrix, "Retail vs professional traders": 8 behaviours rated for retail and for professional traders (for example buying at the bottom, selling into strength, chasing the trend, holding losers, using stop-losses, reading volume, contrarian buying, panic selling).
3. timeline, "A real cycle": 6-7 dated points from the 2007 S&P 500 peak to the 2009 low and the recovery to the 2013 new high, with the index level at each.
4. flow, "Market vs economy": the stock market turns first and the economy follows, with the typical lead in months, linking each market phase to the economic phase (recovery, expansion, slowdown, recession).
5. stat_row, "Bulls and bears in numbers": the average length and size of bull and bear markets in the S&P 500, sourced.
6. callout, heading "Source": one verifiable reference from a reputable source in short Harvard style: Organisation (Year) Title. URL.
Use only real dates and sourced figures.
```

**Requirements the infographic must address (one per line):**

```
Show all four phases of the cycle
Contrast retail and professional trader actions in each phase
Show that the stock market leads the economic cycle
```

---

## 7. Product Lifecycle Curve (adapted) – Task 2 (the cycle as a curve)

**Path:** Strategy & Analysis → Strategic Analysis → Generate
- **Diagram Group (strategic lens):** Timing & Lifecycle
- **Framework (specific diagram):** Product Lifecycle Curve
- **Category / Domain / Topic:** Finance / LAT U2 / 2.2 Bull-bear cycle
- **Diagram Title:** The Bull-Bear Market Cycle and the Economy

**Describe what you want the diagram to cover: \***

```
Use this curve for a STOCK MARKET CYCLE, not a product. Replace the four product stages with these four market phases, in this order, and label them exactly: Accumulation; Mark-up (bull market); Distribution; Mark-down (bear market). Do not use the labels Introduction, Growth, Maturity or Decline.
X axis: "Time (months)", 0 to 48. Y axis: "Index level (illustrative, start = 100)".
Series 1, "Stock market index": about 16 points: flat near 100 in accumulation, rising to about 160 in mark-up, flattening near the top in distribution, falling back to about 105 in mark-down.
Series 2, "Economy (GDP level, illustrative)": the same shape but turning about 6 months later than the market, to show that the market leads the economy.
On the point at each phase change, put the phase name in label_text and, in sub_text, what professional traders are doing (accumulating, holding, distributing, short or in cash) and what retail traders are doing.
Mark every figure "Estimate:" and add one reference starting "Source:" (preferably Wyckoff Analytics, or a central bank or the NBER on business cycles) in Harvard style (Accessed: 20 December 2026).
```

The framework template is written for products, so check the stage names came out right. If only one line is drawn, rely on the infographic for the economy link.

---

## 8. Knowledge Graph – Task 1 (biases, theory and behaviour)

**Path:** Knowledge & Library → Knowledge Graphs → Generate

**Settings**

| Field | Value |
|---|---|
| Category / Domain / Topic | Finance / LAT U2 / 2.1 Psychological bias |
| Graph Title | Trading Biases: Theory, Behaviour and Effects |
| Target Total Entities | 16 |
| Target Total Relationships | 24 |
| Max Relationships per Entity | 6 |
| Max Words per Entity Description | 30 |
| Max Words per Relationship Description | 30 |
| Include LaTeX | No |

**Describe what the knowledge graph should cover: \***

```
Build a knowledge graph of how psychological biases shape trading behaviour.
Entities (about 16), with types Theory, Researcher, Bias, Behaviour, Effect, Source:
- Theories: prospect theory; behavioural finance; efficient market hypothesis (as the contrast).
- Researchers: Daniel Kahneman and Amos Tversky; Hersh Shefrin and Meir Statman.
- Biases: loss aversion; disposition effect; overconfidence; herding; confirmation bias; anchoring.
- Behaviours: holding losers and selling winners; overtrading; chasing trends.
- Effects: lower returns; bubbles and crashes.
- Source: one entity whose description is one verifiable reference (preferably Kahneman and Tversky (1979) in Econometrica, or Shefrin and Statman (1985) in the Journal of Finance) in Harvard style (Accessed: 20 December 2026).
Relationships (about 24), with verbs such as "explains", "causes", "leads to", "amplifies", "challenges". Each description says WHY the link holds (the mechanism or the evidence), not just the verb. Link the Source entity to prospect theory with the predicate "documents".
```

The D3 Graph and Cytoscape Graph tabs draw it. Cytoscape is usually easier to read for a figure.
