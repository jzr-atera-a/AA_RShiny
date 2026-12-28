# Reference replies (bodies, as the app keeps them after the Content-option blocks are cut off) for every
# Strategy and Six Sigma type, in the trading / LAT U2 context of the Unit 2 brief. Used by the gallery and tests.
import os, json
OUT = os.path.join(os.path.dirname(__file__), "fixtures"); os.makedirs(OUT, exist_ok=True)
CAT, DOM = "Finance", "LAT U2"
def meta(t, g, topic, title): return f"[{t}]\n[{g}]\n[{CAT}]\n[{DOM}]\n[{topic}]\n[{title}]\n"
def blk(**f):
    order = ["component_type","layout_role","grid_row","grid_col","quadrant_position","sequence_order","component_ref","parent_ref",
             "label_text","sub_text","items_packed","value_numeric","value_axis","series_name","unit_label","axis_type","axis_min","axis_max",
             "metric_name","severity","occurrence","detection","color_hint","node_id","parent_id","branch_label","probability","cash_flow"]
    return "\n".join(f"[{k}]: {f[k]}" for k in order if k in f) + "\n"
def items(*xs, sep="|||DIAGITEM|||"): return sep.join(xs)
def title(t): return blk(component_type="title", layout_role="title", label_text=t)
fx = {}
D = "|||DIAGITEM|||"; S = "|||SSITEM|||"
# ---------------------------------------------------------------- strategy
def grid(t, g, topic, ttl, cells, axes=None):
    b = [meta(t, g, topic, ttl)]
    for (r, c, lab, its, col) in cells:
        b.append(blk(component_type="shape_rectangle", layout_role="grid_cell", grid_row=r, grid_col=c, sequence_order=(r-1)*10+c,
                     label_text=lab, sub_text="N/A", items_packed=D.join(its), color_hint=col))
    for ax, lab in (axes or []): b.append(blk(component_type="axis_label", layout_role="axis", value_axis=ax, label_text=lab))
    b.append(title(ttl)); return "\n".join(b)
def quad(t, g, topic, ttl, qs, axes):
    b = [meta(t, g, topic, ttl)]
    for i, (pos, lab, its, col) in enumerate(qs):
        b.append(blk(component_type="region_quadrant", layout_role="quadrant", quadrant_position=pos, sequence_order=i+1, label_text=lab,
                     sub_text="N/A", items_packed=D.join(its), color_hint=col))
    for ax, lab in axes: b.append(blk(component_type="axis_label", layout_role="axis", value_axis=ax, label_text=lab))
    b.append(title(ttl)); return "\n".join(b)
def table(t, g, topic, ttl, rows, sep=D, sub=None):
    b = [meta(t, g, topic, ttl)]
    for r, row in enumerate(rows, 1):
        for c, v in enumerate(row, 1):
            extra = {}
            if sub and (r, c) in sub: extra["sub_text"] = sub[(r, c)]
            if r == 1 or c == 1:
                b.append(blk(component_type="table_cell", layout_role="grid_cell", grid_row=r, grid_col=c, label_text=v if v else "N/A", items_packed="N/A", **extra))
            else:
                b.append(blk(component_type="table_cell", layout_role="grid_cell", grid_row=r, grid_col=c, label_text="N/A" if "|" in v or len(v) > 14 else v,
                             items_packed=v if ("|" in v or len(v) > 14) else "N/A", **extra))
    b.append(title(ttl)); return "\n".join(b)
def nodes(t, g, topic, ttl, centre, sats):
    b = [meta(t, g, topic, ttl), blk(component_type="shape_circle", layout_role="node", sequence_order=0, label_text=centre[0], sub_text=centre[1])]
    for i, (lab, sub, its, col) in enumerate(sats, 1):
        b.append(blk(component_type="shape_rectangle", layout_role="node", sequence_order=i, label_text=lab, sub_text=sub, items_packed=D.join(its), color_hint=col))
    b.append(title(ttl)); return "\n".join(b)
def flow(t, g, topic, ttl, steps, sep=D, comp="shape_rectangle"):
    b = [meta(t, g, topic, ttl)]
    for i, st in enumerate(steps, 1):
        lab, sub, its = st[0], st[1], st[2]; ct = st[3] if len(st) > 3 else comp; col = st[4] if len(st) > 4 else "N/A"
        b.append(blk(component_type=ct, layout_role="node", sequence_order=i, label_text=lab, sub_text=sub, items_packed=sep.join(its) if its else "N/A", color_hint=col))
    b.append(title(ttl)); return "\n".join(b)
def ring(t, g, topic, ttl, segs):
    b = [meta(t, g, topic, ttl)]
    for i, (lab, sub, col) in enumerate(segs, 1):
        b.append(blk(component_type="region_quadrant", layout_role="node", sequence_order=i, label_text=lab, sub_text=sub, color_hint=col))
    b.append(title(ttl)); return "\n".join(b)
def series_chart(t, g, topic, ttl, xname, yname, series, ann=None, bands=None, unit="N/A"):
    b = [meta(t, g, topic, ttl), blk(component_type="axis", layout_role="axis", value_axis="x", metric_name=xname, axis_type="linear"),
         blk(component_type="axis", layout_role="axis", value_axis="y", metric_name=yname, axis_type="linear")]
    for sname, pts, col in series:
        for i, p in enumerate(pts, 1):
            x, y = p[0], p[1]; lab = p[2] if len(p) > 2 else "N/A"; sub = p[3] if len(p) > 3 else "N/A"
            b.append(blk(component_type="data_point", layout_role="node", series_name=sname, sequence_order=i, value_axis="x", value_numeric=x, label_text=lab, sub_text=sub, color_hint=col))
            b.append(blk(component_type="data_point", layout_role="node", series_name=sname, sequence_order=i, value_axis="y", value_numeric=y, label_text=lab, sub_text=sub, unit_label=unit, color_hint=col))
    for (lab, x0, x1, col) in (bands or []): b.append(blk(component_type="band", layout_role="band", label_text=lab, axis_min=x0, axis_max=x1, color_hint=col))
    for (sname, seq, lab, sub) in (ann or []): b.append(blk(component_type="annotation", layout_role="annotation", series_name=sname, sequence_order=seq, label_text=lab, sub_text=sub))
    b.append(title(ttl)); return "\n".join(b)
def bars(t, g, topic, ttl, pts, unit, xname="N/A", yname="N/A", sname="Value", col="accent_teal"):
    b = [meta(t, g, topic, ttl)]
    if xname != "N/A": b += [blk(component_type="axis", layout_role="axis", value_axis="x", metric_name=xname, axis_type="categorical"),
                             blk(component_type="axis", layout_role="axis", value_axis="y", metric_name=yname, axis_type="linear")]
    for i, p in enumerate(pts, 1):
        b.append(blk(component_type="data_point", layout_role="node", series_name=sname, sequence_order=i, label_text=p[0], value_numeric=p[1], unit_label=unit,
                     items_packed=D.join(p[2]) if len(p) > 2 else "N/A", color_hint=col))
    b.append(title(ttl)); return "\n".join(b)

T4 = "2.4 Trading strategies"; T1 = "2.1 Psychological bias"; T2 = "2.2 Bull-bear cycle"; T3 = "2.3 Patterns and indicators"
fx["rules_table"] = (lambda: "\n".join([meta("rules_table", "rules_guidelines", T4, "Trading Rules: Pivot Points, Straddles and the Holy Grail")] + [
  blk(component_type="table_cell", layout_role="grid_cell", sequence_order=i, label_text=r, sub_text=s, items_packed=e) for i, (r, s, e) in enumerate([
  ("Pivot: compute P = (H + L + C) / 3 before the open", "Pivot levels are watched by many floor and algorithmic traders, so price often reacts at them (S1). Source: CME Group (2023) Pivot points.", "FTSE 100 yesterday H 7,720, L 7,640, C 7,700: P = 7,686.7, S1 = 7,653.3, R1 = 7,733.3"),
  ("Pivot: buy bounces at S1 only with a rising RSI", "A bounce confirmed by momentum filters false breaks of support.", "Price touches 7,653 and RSI(14) turns up from 38: buy, stop 7,635, target P"),
  ("Pivot: trade breaks of R1 only on above-average volume", "Volume confirms that new buyers are driving the break (S2).", "Break of 7,733 on 1.6x average volume: buy, stop back inside P-R1"),
  ("Straddle: morning straddle on the opening-range break", "The first 30 minutes set the day's balance; a break shows the dominant side.", "Opening range 7,690-7,712: buy stop 7,714, sell stop 7,688"),
  ("Straddle: place news stops 15 points either side of the range", "A large surprise moves price quickly beyond the noise band.", "BoE decision at 12:00: buy stop 7,727, sell stop 7,682; cancel the unfilled side"),
  ("Straddle: buy an options straddle only when implied volatility is cheap", "A long straddle needs a move larger than the combined premium (S1).", "Premium 60 points: needs a move above 60 points to profit at expiry"),
  ("Holy Grail: trade only when ADX(14) is above 30 and rising", "ADX above 30 marks a strong trend in which pullbacks tend to resume (S3).", "ADX 34 and rising on the daily DAX chart"),
  ("Holy Grail: wait for a pullback to the 20-period EMA", "The EMA is where trend followers add, so the pullback offers a low-risk entry.", "Price retraces to EMA 20 at 18,250"),
  ("Holy Grail: enter on a break of the pullback bar's high", "The break shows the trend resuming; the stop goes beyond the pullback low.", "Buy 18,310, stop 18,190, first target the prior swing high 18,560")], 1)] + [title("Trading Rules: Pivot Points, Straddles and the Holy Grail")]))()
fx["swot"] = grid("swot", "situational_analysis", T1, "Retail Trader Psychology: SWOT", [
  (1, 1, "Strengths", ["Written trading plan with fixed risk {{s=8}}", "Journal of every trade since 2024 (S1) {{s=7}}", "Small size limits losses while learning {{s=6}}"], "accent_green"),
  (1, 2, "Weaknesses", ["Moves stop-loss after entry {{s=9}}", "Overtrades after a losing day {{s=8}}", "Anchors on entry price {{s=6}}"], "accent_red"),
  (2, 1, "Opportunities", ["Rule-based checklists reduce bias (S2) {{s=8}}", "Paper-trade new setups for 30 days {{s=6}}", "Weekly review with a peer {{s=5}}"], "accent_blue"),
  (2, 2, "Threats", ["Leverage amplifies loss aversion {{s=9}}", "Social-media herding near tops {{s=7}}", "News-driven gaps through stops {{s=6}}"], "accent_orange")])
fx["pestel"] = grid("pestel", "situational_analysis", T2, "UK Equity Market Cycle: PESTEL", [
  (1, 1, "Political", ["General election timing moves sterling {{s=6}}", "Fiscal rules limit stimulus {{s=5}}"], "accent_purple"),
  (1, 2, "Economic", ["Bank Rate path drives valuations (S1) {{s=9}}", "Recession risk lowers earnings {{s=8}}"], "accent_blue"),
  (1, 3, "Social", ["Retail participation rises in bull phases {{s=6}}", "Pension auto-enrolment flows {{s=4}}"], "accent_teal"),
  (2, 1, "Technological", ["Zero-commission apps raise turnover {{s=7}}", "Algorithmic trading speeds reactions {{s=6}}"], "accent_green"),
  (2, 2, "Environmental", ["Energy transition reprices oil majors {{s=6}}", "Climate disclosure rules {{s=4}}"], "accent_gold"),
  (2, 3, "Legal", ["FCA rules on CFD leverage (S2) {{s=8}}", "Consumer Duty raises broker standards {{s=5}}"], "accent_red")])
fx["five_forces"] = nodes("five_forces", "situational_analysis", T4, "UK Retail CFD Brokerage: Five Forces", ("UK retail CFD brokers", "Competitive, regulated market"), [
  ("Competitive Rivalry", "High: about 30 FCA-authorised brokers compete on spreads and apps.", ["Tight spreads on FTSE 100 {{s=8}}", "Marketing to the same traders {{s=7}}"], "accent_red"),
  ("Threat of New Entrants", "Medium: authorisation and capital rules slow entry (S1).", ["FCA capital requirements {{s=7}}", "White-label platforms lower cost {{s=5}}"], "accent_orange"),
  ("Bargaining Power of Buyers", "High: switching takes minutes.", ["Comparison sites {{s=7}}", "Free demo accounts {{s=6}}"], "accent_blue"),
  ("Bargaining Power of Suppliers", "Low to medium: few liquidity and data providers.", ["Exchange data fees {{s=5}}", "Prime broker terms {{s=4}}"], "accent_purple"),
  ("Threat of Substitutes", "Medium: spread betting, ETFs and options.", ["Spread betting is tax-free (S2) {{s=6}}", "Listed options on Cboe Europe {{s=4}}"], "accent_green")])
fx["vrio"] = table("vrio", "situational_analysis", T4, "Trading Edge: VRIO", [
  ["Resource", "Valuable?", "Rare?", "Costly to Imitate?", "Organized?", "Competitive Implication"],
  ["Written plan and journal", "Yes - cuts impulsive trades", "Partial - few retail traders keep one", "No", "Yes", "Temporary Competitive Advantage"],
  ["Pivot point levels", "Yes", "No - widely published", "No", "Yes", "Competitive Parity"],
  ["Back-tested Holy Grail filter", "Yes - higher win rate (S1)", "Yes", "Partial - needs data and skill", "Yes", "Sustained Competitive Advantage"]])
fx["value_chain"] = "\n".join([meta("value_chain", "situational_analysis", T4, "A Retail Trader's Value Chain")] + [
  blk(component_type="shape_rectangle", layout_role="support_activity", sequence_order=i, label_text=l, items_packed=D.join(its)) for i, (l, its) in enumerate([
   ("Firm Infrastructure", ["Trading plan and risk limits {{s=8}}", "Tax and record keeping {{s=4}}"]), ("Human Resource Management", ["Training on biases {{s=7}}", "Peer review group {{s=5}}"]),
   ("Technology Development", ["Back-testing scripts {{s=7}}", "Alerts at pivot levels {{s=6}}"]), ("Procurement", ["Broker with low spreads {{s=6}}", "Market data feed {{s=5}}"])], 1)] + [
  blk(component_type="shape_rectangle", layout_role="primary_activity", sequence_order=i, label_text=l, items_packed=D.join(its)) for i, (l, its) in enumerate([
   ("Inbound Logistics", ["Pre-market news scan {{s=7}}", "Economic calendar {{s=6}}"]), ("Operations", ["Execute only plan setups {{s=9}}", "Fixed 1% risk per trade {{s=9}}"]),
   ("Outbound Logistics", ["Exit at stop or target {{s=8}}", "Close before major news {{s=5}}"]), ("Marketing & Sales", ["Share journal with mentor {{s=3}}", "Publish monthly results {{s=2}}"]),
   ("Service", ["Weekly review of every loss {{s=8}}", "Update rules quarterly {{s=6}}"])], 1)] + [title("A Retail Trader's Value Chain")])
fx["bcg_matrix"] = quad("bcg_matrix", "competitive_positioning", T4, "Strategy Portfolio: BCG Matrix", [
  ("top_left", "Stars", ["Holy Grail trend trades {{s=9}}", "Pivot breakouts {{s=7}}"], "accent_gold"),
  ("top_right", "Question Marks", ["News straddles {{s=6}}", "Options straddles {{s=5}}"], "accent_purple"),
  ("bottom_left", "Cash Cows", ["Range trades at pivot S1/R1 {{s=7}}"], "accent_green"),
  ("bottom_right", "Dogs", ["Counter-trend scalps {{s=3}}", "Tips from social media {{s=2}}"], "accent_red")],
  [("y", "Market Growth Rate (High to Low)"), ("x", "Relative Market Share (High to Low)")])
fx["ge_mckinsey_matrix"] = grid("ge_mckinsey_matrix", "competitive_positioning", T4, "Strategy Portfolio: GE-McKinsey Nine-Box", [
  (r, c, lab, its, col) for (r, c, lab, its, col) in [
  (1, 1, "Invest/Grow", ["Holy Grail in strong trends {{s=9}}"], "accent_green"), (1, 2, "Invest/Grow", ["Pivot breakouts with volume {{s=7}}"], "accent_green"),
  (1, 3, "Selective Investment", ["Options straddles before BoE {{s=5}}"], "accent_gold"), (2, 1, "Invest/Grow", ["Opening-range straddle {{s=7}}"], "accent_green"),
  (2, 2, "Selective Investment", ["Pivot bounces {{s=6}}"], "accent_gold"), (2, 3, "Harvest/Divest", ["Overnight gap fades {{s=4}}"], "accent_red"),
  (3, 1, "Selective Investment", ["Swing trades on weekly pivots {{s=5}}"], "accent_gold"), (3, 2, "Harvest/Divest", ["Scalping news spikes {{s=3}}"], "accent_red"),
  (3, 3, "Harvest/Divest", ["Social-media tips {{s=1}}"], "accent_red")]],
  [("y", "Industry Attractiveness (High to Low)"), ("x", "Business Unit Strength (High to Low)")])
fx["ansoff_matrix"] = quad("ansoff_matrix", "competitive_positioning", T4, "Growing a Trading Business: Ansoff", [
  ("top_left", "Market Penetration", ["Trade FTSE more often with the same rules {{s=6}}"], "accent_green"), ("top_right", "Product Development", ["Add options straddles {{s=7}}"], "accent_blue"),
  ("bottom_left", "Market Development", ["Apply pivots to DAX and S&P 500 {{s=8}}"], "accent_orange"), ("bottom_right", "Diversification", ["Run a signal service {{s=4}}"], "accent_red")],
  [("y", "Markets (Existing to New)"), ("x", "Products (Existing to New)")])
fx["porters_generic_strategies"] = quad("porters_generic_strategies", "competitive_positioning", T4, "Broker Competition: Generic Strategies", [
  ("top_left", "Cost Leadership", ["Lowest FTSE spread at 0.8 points {{s=8}}"], "accent_blue"), ("top_right", "Differentiation", ["Best charting and education {{s=7}}"], "accent_purple"),
  ("bottom_left", "Cost Focus", ["Cheapest options for active traders {{s=5}}"], "accent_teal"), ("bottom_right", "Differentiation Focus", ["Premium service for professionals {{s=6}}"], "accent_orange")],
  [("y", "Competitive Scope (Broad to Narrow)"), ("x", "Source of Advantage (Cost to Differentiation)")])
fx["tows_matrix"] = table("tows_matrix", "competitive_positioning", T1, "Beating Trading Biases: TOWS", [
  ["", "Strengths", "Weaknesses"],
  ["Opportunities", "Use the journal to build a pre-trade checklist {{s=8}}|||DIAGITEM|||Back-test rules before going live {{s=7}}", "Automate stops so they cannot be moved {{s=9}}|||DIAGITEM|||Peer review of every losing week {{s=6}}"],
  ["Threats", "Cut size by half in volatile weeks {{s=7}}", "Stop trading for the day after two losses {{s=8}}"]])
fx["blue_ocean_errc"] = grid("blue_ocean_errc", "competitive_positioning", T4, "A Calmer Trading Approach: ERRC", [
  (1, 1, "Eliminate", ["Trading on tips {{s=8}}", "Revenge trades {{s=9}}"], "accent_red"), (1, 2, "Reduce", ["Screen time {{s=6}}", "Number of markets {{s=5}}"], "accent_orange"),
  (1, 3, "Raise", ["Risk per trade discipline {{s=9}}", "Review time {{s=7}}"], "accent_green"), (1, 4, "Create", ["Pre-trade checklist {{s=8}}", "Bias diary {{s=6}}"], "accent_blue")])
fx["value_curve"] = series_chart("value_curve", "competitive_positioning", T4, "Broker Choice: Value Curve", "Competitive factor", "Offering level (1 = low, 5 = high)", [
  ("Our approach", [(1, 2, "Spread"), (2, 5, "Education"), (3, 5, "Risk tools"), (4, 2, "Markets offered"), (5, 4, "App quality")], "accent_teal"),
  ("Typical CFD broker", [(1, 4, "Spread"), (2, 2, "Education"), (3, 2, "Risk tools"), (4, 5, "Markets offered"), (5, 4, "App quality")], "accent_orange")],
  ann=[("Our approach", 3, "Divergence", "Guaranteed stops and loss limits are where the curves differ most.")])
fx["business_model_canvas"] = grid("business_model_canvas", "business_model_design", T4, "Trading Education Service: Business Model Canvas", [
  (1, 1, "Key Partners", ["FCA-authorised broker {{s=8}}", "Data vendor {{s=5}}"], "accent_blue"), (1, 2, "Key Activities", ["Weekly live sessions {{s=8}}", "Back-test library {{s=6}}"], "accent_teal"),
  (1, 3, "Value Propositions", ["Rule-based strategies with tested stops {{s=9}}", "Bias coaching {{s=8}}"], "accent_gold"), (1, 4, "Customer Relationships", ["Community forum {{s=6}}", "Monthly review calls {{s=5}}"], "accent_purple"),
  (1, 5, "Customer Segments", ["New retail traders {{s=8}}", "University finance students {{s=6}}"], "accent_orange"), (2, 2, "Key Resources", ["Trading journal data {{s=7}}", "Qualified coach {{s=8}}"], "accent_teal"),
  (2, 4, "Channels", ["YouTube lessons {{s=7}}", "Broker partnership {{s=6}}"], "accent_purple"), (3, 1, "Cost Structure", ["Coach time {{s=7}}", "Platform fees {{s=4}}"], "accent_red"),
  (3, 4, "Revenue Streams", ["Subscriptions at 29 GBP a month {{s=8}}", "Broker referral fees {{s=5}}"], "accent_green")])
fx["lean_canvas"] = grid("lean_canvas", "business_model_design", T4, "Bias-Checker App: Lean Canvas", [
  (1, 1, "Problem", ["Traders move stops {{s=9}}", "No feedback on biases {{s=8}}"], "accent_red"), (1, 2, "Solution", ["Locks the stop after entry {{s=9}}", "Weekly bias score {{s=7}}"], "accent_teal"),
  (1, 3, "Unique Value Proposition", ["Stops you breaking your own rules {{s=9}}"], "accent_gold"), (1, 4, "Unfair Advantage", ["Broker API partnership {{s=7}}"], "accent_purple"),
  (1, 5, "Customer Segments", ["UK retail CFD traders {{s=8}}"], "accent_orange"), (2, 2, "Key Metrics", ["Stops moved per week {{s=8}}", "Monthly drawdown {{s=7}}"], "accent_teal"),
  (2, 4, "Channels", ["Broker app store {{s=6}}"], "accent_purple"), (3, 1, "Cost Structure", ["Developers {{s=7}}", "Cloud {{s=4}}"], "accent_red"),
  (3, 4, "Revenue Streams", ["9 GBP monthly subscription {{s=7}}"], "accent_green")])
fx["frame_diagnose_choose_act"] = flow("frame_diagnose_choose_act", "decision_making_process", T4, "Should I Trade the BoE Announcement?", [
  ("Frame", "Decide whether to trade the 12:00 BoE decision on the FTSE 100, and how.", ["Goal: positive expected value {{s=8}}", "Risk cap: 1% of account {{s=9}}"]),
  ("Diagnose", "Implied volatility is high, so options are expensive; spreads widen at the release.", ["Implied move about 60 points (S1) {{s=7}}", "Slippage up to 10 points {{s=6}}"]),
  ("Choose", "Use a stop-order straddle with the unfilled side cancelled at once.", ["Expected value best of three options {{s=8}}"]),
  ("Act", "Place orders at 11:55, review the result in the journal the same day.", ["Cancel by 12:05 if no fill {{s=7}}"])])
fx["pdca_cycle"] = ring("pdca_cycle", "decision_making_process", T1, "Cutting Bias From My Trading: PDCA", [
  ("Plan", "Set a rule: the stop cannot be moved further from entry.", "accent_blue"), ("Do", "Trade 20 setups with the rule switched on in the platform.", "accent_teal"),
  ("Check", "Compare average loss before and after: 1.6R down to 1.0R.", "accent_orange"), ("Act", "Keep the rule; add a cooling-off rule after two losses.", "accent_green")])
fx["weighted_decision_matrix"] = table("weighted_decision_matrix", "decision_making_process", T4, "Choosing a News Strategy", [
  ["", "Options straddle", "Stop-order straddle", "Stay out"], ["Expected return (40%)", "6", "7", "3"], ["Risk control (30%)", "8", "5", "10"], ["Cost (20%)", "3", "8", "10"], ["Simplicity (10%)", "5", "7", "10"]])
fx["decision_tree"] = "\n".join([meta("decision_tree", "decision_making_process", T4, "Trading the News: Options Straddle, Stop-Order Straddle or Stay Out")] + [
  blk(component_type="decision_node", layout_role="node", node_id="D1", parent_id="N/A", label_text="How to trade the BoE decision?", items_packed="Estimate: figures are illustrative"),
  blk(component_type="chance_node", layout_role="node", node_id="C1", parent_id="D1", branch_label="Options straddle", cash_flow=-300, label_text="Size of the move"),
  blk(component_type="end_node", layout_role="node", node_id="E1", parent_id="C1", branch_label="Big move up", probability=0.2, cash_flow=900, label_text="Profit"),
  blk(component_type="end_node", layout_role="node", node_id="E2", parent_id="C1", branch_label="Big move down", probability=0.2, cash_flow=900, label_text="Profit"),
  blk(component_type="end_node", layout_role="node", node_id="E3", parent_id="C1", branch_label="Small move", probability=0.6, cash_flow=50, label_text="Premium mostly lost"),
  blk(component_type="chance_node", layout_role="node", node_id="C2", parent_id="D1", branch_label="Stop-order straddle", cash_flow=-20, label_text="How price reacts"),
  blk(component_type="end_node", layout_role="node", node_id="E4", parent_id="C2", branch_label="Clean breakout", probability=0.45, cash_flow=250, label_text="Win"),
  blk(component_type="end_node", layout_role="node", node_id="E5", parent_id="C2", branch_label="Whipsaw", probability=0.3, cash_flow=-200, label_text="Both stops hit"),
  blk(component_type="end_node", layout_role="node", node_id="E6", parent_id="C2", branch_label="No breakout", probability=0.25, cash_flow=0, label_text="Not filled"),
  blk(component_type="end_node", layout_role="node", node_id="E7", parent_id="D1", branch_label="Stay out", cash_flow=0, label_text="No trade"),
  title("Trading the News: Options Straddle, Stop-Order Straddle or Stay Out")])
fx["mckinsey_7s"] = nodes("mckinsey_7s", "organizational_alignment", T4, "Prop Trading Desk: McKinsey 7S", ("Shared Values", "Capital preservation first"), [
  ("Strategy", "Trend and news strategies with tested edge.", ["Two core setups {{s=8}}"], "accent_blue"), ("Structure", "Three traders, one risk manager.", ["Risk manager can stop trading {{s=8}}"], "accent_teal"),
  ("Systems", "Automatic stops and daily loss limits.", ["Hard limit 2% a day {{s=9}}"], "accent_green"), ("Skills", "Technical analysis and options pricing.", ["Gap in options greeks {{s=6}}"], "accent_orange"),
  ("Style", "Calm, process-focused leadership.", ["Reviews blame process, not people {{s=6}}"], "accent_purple"), ("Staff", "Junior traders on a 6-month programme.", ["Mentor for each junior {{s=5}}"], "accent_gold")])
fx["raci_matrix"] = table("raci_matrix", "organizational_alignment", T4, "Trading Desk: RACI", [
  ["", "Trader", "Risk manager", "Head of desk", "Compliance"], ["Place trades", "R", "C", "A", "I"], ["Set daily loss limit", "C", "R", "A", "I"],
  ["Review losing trades", "R", "C", "A", "I"], ["Report to FCA", "I", "C", "I", "A"]])
fx["disruptive_innovation"] = series_chart("disruptive_innovation", "timing_lifecycle", T4, "Commission-Free Apps vs Traditional Brokers", "Year", "Performance delivered (index)", [
  ("Incumbent Performance", [(2014, 60), (2016, 66), (2018, 72), (2020, 78), (2022, 84), (2024, 90)], "accent_blue"),
  ("Disruptor Performance", [(2014, 25), (2016, 38), (2018, 52), (2020, 68), (2022, 82), (2024, 94)], "accent_orange"),
  ("Mainstream Customer Needs", [(2014, 55), (2016, 58), (2018, 61), (2020, 64), (2022, 67), (2024, 70)], "neutral_light")],
  ann=[("Disruptor Performance", 4, "Good enough", "App brokers meet mainstream needs by 2020.")])
fx["product_lifecycle"] = series_chart("product_lifecycle", "timing_lifecycle", T2, "The Bull-Bear Market Cycle and the Economy", "Time (months)", "Index level (illustrative, start = 100)", [
  ("Stock market index", [(0, 100, "Accumulation", "Professionals accumulate; retail traders are fearful and absent."), (6, 102), (9, 106), (12, 112, "Mark-up (bull market)", "Professionals hold; retail buys late in the trend."), (16, 125), (20, 140), (24, 155),
                          (27, 160, "Distribution", "Professionals sell into strength; retail buys the top."), (30, 158), (33, 152), (36, 140, "Mark-down (bear market)", "Professionals are short or in cash; retail panic-sells."), (40, 122), (44, 110), (48, 105)], "accent_teal"),
  ("Economy (GDP level, illustrative)", [(0, 100), (6, 99), (12, 100), (18, 104), (24, 110), (30, 116), (33, 118), (36, 118), (42, 114), (48, 108)], "accent_orange")],
  ann=[("Economy (GDP level, illustrative)", 7, "Economy peaks later", "Estimate: about 6 months after the market (S1).")],
  bands=[("Accumulation", 0, 12, "accent_blue"), ("Mark-up (bull market)", 12, 27, "accent_green"), ("Distribution", 27, 36, "accent_gold"), ("Mark-down (bear market)", 36, 48, "accent_red")])
fx["technology_adoption_lifecycle"] = bars("technology_adoption_lifecycle", "timing_lifecycle", T4, "Adoption of Algorithmic Trading Tools by Retail Traders", [
  ("Innovators", 2.5, ["Coders writing their own bots {{s=6}}"]), ("Early Adopters", 13.5, ["Forum power users {{s=7}}"]), ("Early Majority", 34, ["Traders using broker auto-stops {{s=8}}"]),
  ("Late Majority", 34, ["Copy-trading users {{s=6}}"]), ("Laggards", 16, ["Phone-order traders {{s=3}}"])], "%", "Adopter group", "Share of traders (%)")
fx["trend_to_commoditization"] = bars("trend_to_commoditization", "timing_lifecycle", T4, "UK Share-Dealing Commission per Trade", [
  ("2005", 12.5), ("2010", 9.95), ("2015", 7.5), ("2020", 3.0), ("2024", 0.0)], "GBP", "Year", "Commission per trade (GBP)")
fx["active_waiting"] = series_chart("active_waiting", "timing_lifecycle", T2, "Buying Into a Falling Market: Wait or Commit?", "Weeks after the peak", "Score (0-100)", [
  ("Opportunity", [(0, 20), (4, 35), (8, 52), (12, 66), (16, 75), (20, 80)], "accent_green"), ("Threat", [(0, 85), (4, 70), (8, 55), (12, 42), (16, 33), (20, 28)], "accent_red")],
  ann=[("Opportunity", 3, "Decision trigger", "Commit once opportunity exceeds threat (week 8).")])
fx["economic_profit_mobility"] = bars("economic_profit_mobility", "timing_lifecycle", T4, "How Few Traders Stay Profitable", [
  ("All traders analysed", 100), ("Profitable in year 1", 28), ("Profitable 3 years running", 9), ("Profitable 5 years running", 3)], "%", sname="Traders remaining")
fx["kano_model"] = series_chart("kano_model", "timing_lifecycle", T4, "Trading App Features: Kano Model", "Feature implementation (0 = absent, 10 = full)", "Customer satisfaction (-5 to +5)", [
  ("Basic/Must-Be", [(0, -5), (2, -3), (4, -1.5), (6, -0.5), (8, 0), (10, 0.3)], "accent_red"), ("Performance", [(0, -3), (2, -1.8), (4, -0.5), (6, 0.8), (8, 2), (10, 3.2)], "accent_blue"),
  ("Excitement/Delighter", [(0, 0), (2, 0.1), (4, 0.4), (6, 1.2), (8, 2.8), (10, 4.8)], "accent_green")],
  ann=[("Basic/Must-Be", 1, "Reliable order execution", "Missing it angers every trader."), ("Excitement/Delighter", 6, "Bias alerts", "Unexpected and loved.")])
fx["purpose_of_strategy"] = "\n".join([meta("purpose_of_strategy", "foundational", T4, "Why I Trade: Purpose of Strategy")] + [
  blk(component_type="bullet_list_item", layout_role="list_item", sequence_order=i, label_text=l, sub_text=s, color_hint=c) for i, (l, s, c) in enumerate([
  ("Purpose", "Grow savings steadily without risking ruin.", "accent_dark"), ("Vision", "A consistent 8-12% a year with drawdowns under 15%.", "accent_teal"),
  ("Strategic Objectives", "Positive expectancy, 1% risk per trade, written plan.", "accent_blue"), ("Initiatives", "Back-test two setups; journal every trade; monthly review.", "accent_green")], 1)] + [title("Why I Trade: Purpose of Strategy")])
fx["strategic_planning_wheel"] = ring("strategic_planning_wheel", "foundational", T4, "Annual Trading Plan Cycle", [
  ("Situation Analysis", "Review last year's journal and market regime.", "accent_blue"), ("Goal Setting", "Return and drawdown targets.", "accent_teal"),
  ("Strategy Formulation", "Choose setups with tested edge.", "accent_purple"), ("Resource Allocation", "Capital per strategy and time.", "accent_orange"),
  ("Implementation", "Trade the plan with fixed risk.", "accent_green"), ("Monitoring & Review", "Monthly scorecard and quarterly reset.", "accent_red")])
fx["strategy_diamond"] = ring("strategy_diamond", "foundational", T4, "A Swing Trader's Strategy Diamond", [
  ("Arenas", "FTSE 100, DAX and S&P 500 index CFDs.", "accent_blue"), ("Vehicles", "Rule-based swing trades, no discretion on stops.", "accent_teal"),
  ("Differentiators", "Bias checklist and strict journaling.", "accent_purple"), ("Staging", "Paper trade 30 days, then 0.5% risk, then 1%.", "accent_orange"),
  ("Economic Logic", "Win rate 45% with 2:1 reward to risk gives positive expectancy.", "accent_green")])
# ---------------------------------------------------------------- six sigma
SS = "|||SSITEM|||"
def ssflow(t, g, ttl, steps, topic=T4): return flow(t, g, topic, ttl, steps, sep=SS)
fx["dmaic_process"] = ssflow("dmaic_process", "framework_overview", "Reducing Slippage on News Trades: DMAIC", [
  ("Define", "Average slippage on news trades is 9 points; target 4.", ["Charter signed {{s=7}}"]), ("Measure", "Log fill price vs order price for 60 trades.", ["Baseline 9.2 points {{s=8}}"]),
  ("Analyse", "Slippage is worst in the first 5 seconds after the release.", ["Fishbone and Pareto {{s=8}}"]), ("Improve", "Use limit orders 2 points away and wait 10 seconds.", ["Pilot on 20 trades {{s=7}}"]),
  ("Control", "Weekly control chart of slippage.", ["Alert above 6 points {{s=6}}"])])
fx["dmadv_process"] = ssflow("dmadv_process", "framework_overview", "Designing a Bias-Proof Order Ticket: DMADV", [
  ("Define", "Order ticket that stops impulsive changes.", ["Goal: zero moved stops {{s=8}}"]), ("Measure", "Survey 50 traders on what makes them move stops.", ["Top reason: fear of loss {{s=7}}"]),
  ("Analyse", "Compare three designs.", ["Lock, delay or warning {{s=6}}"]), ("Design", "Stop locked for 30 minutes after entry.", ["Prototype in demo {{s=7}}"]), ("Verify", "A/B test for 4 weeks.", ["Moved stops down 80% {{s=8}}"])])
fx["six_sigma_roles_hierarchy"] = ssflow("six_sigma_roles_hierarchy", "framework_overview", "Roles in a Trading-Desk Improvement Programme", [
  ("Champions", "Head of desk sponsors projects and removes barriers.", ["Approves budget {{s=8}}"]), ("Master Black Belts", "Coach the programme and check statistics.", ["Trains black belts {{s=6}}"]),
  ("Black Belts", "Lead the slippage and drawdown projects full time.", ["Owns project results {{s=8}}"]), ("Green Belts", "Traders running small projects part time.", ["Collect fill data {{s=6}}"]),
  ("Yellow Belts", "Support staff who know the basics.", ["Log exceptions {{s=4}}"])])
fx["sipoc"] = "\n".join([meta("sipoc", "define", T4, "Executing a News Straddle: SIPOC")] + [
  blk(component_type="shape_rectangle", layout_role="grid_cell", grid_row=1, grid_col=i, sequence_order=i, label_text=l, items_packed=SS.join(its), color_hint=c) for i, (l, its, c) in enumerate([
  ("Suppliers", ["Broker {{s=8}}", "Economic calendar {{s=6}}"], "accent_blue"), ("Inputs", ["Pre-news range {{s=8}}", "Account balance {{s=6}}"], "accent_teal"),
  ("Process", ["Mark range {{s=7}}", "Place two stops {{s=8}}", "Cancel unfilled side {{s=9}}"], "accent_purple"), ("Outputs", ["Filled position {{s=8}}", "Journal entry {{s=6}}"], "accent_orange"),
  ("Customers", ["The trader's account {{s=8}}", "Mentor review {{s=4}}"], "accent_green")], 1)] + [title("Executing a News Straddle: SIPOC")])
def tree(t, g, ttl, nodes_, topic):
    b = [meta(t, g, topic, ttl)]
    for (lvl, ref, par, lab, sub) in nodes_:
        b.append(blk(component_type="tree_node", layout_role="node", grid_row=lvl, component_ref=ref, parent_ref=par, label_text=lab, sub_text=sub))
    b.append(title(ttl)); return "\n".join(b)
fx["ctq_tree"] = tree("ctq_tree", "define", "Reliable Order Execution: CTQ Tree", [
  (1, "NEED1", "N/A", "My orders fill where I expect", "Trader's own words"), (2, "CTQ1", "NEED1", "Low slippage", "N/A"), (2, "CTQ2", "NEED1", "Fast fills", "N/A"), (2, "CTQ3", "NEED1", "No rejected orders", "N/A"),
  (3, "M1", "CTQ1", "Slippage under 4 points", "Measured per trade"), (3, "M2", "CTQ2", "Fill under 200 ms", "Broker logs"), (3, "M3", "CTQ3", "Rejections under 1%", "Monthly"), (3, "M4", "CTQ1", "No fills outside range", "Per release")], T4)
fx["stakeholder_analysis"] = quad("stakeholder_analysis", "define", T4, "Trading Desk Stakeholders", [
  ("top_left", "Manage Closely", ["Head of desk: sets limits {{s=9}}", "Risk manager {{s=8}}"], "accent_red"), ("top_right", "Keep Satisfied", ["FCA supervisor {{s=7}}"], "accent_orange"),
  ("bottom_left", "Keep Informed", ["Junior traders {{s=6}}"], "accent_blue"), ("bottom_right", "Monitor", ["Data vendor {{s=3}}"], "accent_green")], [("y", "Power"), ("x", "Interest")])
fx["voice_of_customer"] = tree("voice_of_customer", "define", "What Traders Say: Voice of the Customer", [
  (1, "S1", "N/A", "\"I panic and move my stop\"", "N/A"), (1, "S2", "N/A", "\"The app is too slow on news\"", "N/A"), (1, "S3", "N/A", "\"I never know my real risk\"", "N/A"),
  (2, "R1", "S1", "Stop locked for 30 minutes after entry", "N/A"), (2, "R2", "S2", "Order sent in under 200 ms", "N/A"), (2, "R3", "S3", "Risk in GBP shown before every order", "N/A")], T1)
fx["cost_of_quality"] = grid("cost_of_quality", "define", T4, "Cost of Poor Trading Discipline", [
  (1, 1, "Prevention Costs", ["Course on biases: 300 GBP {{s=6}}", "Checklist time {{s=5}}"], "accent_green"), (1, 2, "Appraisal Costs", ["Weekly journal review {{s=6}}"], "accent_blue"),
  (1, 3, "Internal Failure Costs", ["Paper-trade losses {{s=3}}"], "accent_orange"), (1, 4, "External Failure Costs", ["Real losses from moved stops: 2,400 GBP {{s=9}}"], "accent_red")])
fx["process_map"] = "\n".join([meta("process_map", "measure", T4, "Placing a Pivot-Point Trade")] + [
  blk(component_type=ct, layout_role="node", sequence_order=i, label_text=l, sub_text=s) for i, (ct, l, s) in enumerate([
  ("shape_rectangle", "Compute P, S1 and R1 before the open", "Trader"), ("shape_rectangle", "Wait for price to reach a level", "Trader"), ("shape_diamond", "Does RSI confirm?", "Trader"),
  ("shape_rectangle", "Place order with stop and target", "Platform"), ("shape_rectangle", "Log the trade in the journal", "Trader")], 1)] + [title("Placing a Pivot-Point Trade")])
fx["gage_rr"] = bars("gage_rr", "measure", T4, "Measuring Slippage: Gage R&R", [("Repeatability", 6.5), ("Reproducibility", 4.0), ("Part-to-Part Variation", 89.5)], "%")
fx["house_of_quality"] = table("house_of_quality", "measure", T4, "Trading App: House of Quality", [
  ["", "Order latency", "Stop-lock feature", "Risk display", "Spread"], ["Orders fill at my price", "Strong", "Weak", "N/A", "Strong"], ["I do not move my stop", "N/A", "Strong", "Medium", "N/A"],
  ["I know my risk", "N/A", "Medium", "Strong", "Weak"], ["Low cost", "Weak", "N/A", "N/A", "Strong"]])
fx["check_sheet"] = table("check_sheet", "measure", T1, "Bias Incidents by Week", [
  ["", "Week 1", "Week 2", "Week 3", "Week 4"], ["Moved stop", "5", "4", "2", "1"], ["Revenge trade", "3", "3", "1", "0"], ["Chased entry", "4", "2", "2", "1"], ["Ignored plan", "2", "1", "1", "0"]])
fx["histogram"] = bars("histogram", "measure", T4, "Slippage on 60 News Trades", [("0-2", 6), ("2-4", 11), ("4-6", 14), ("6-8", 12), ("8-10", 8), ("10-12", 5), ("12-14", 3), ("14-16", 1)], "count", "Slippage (points)", "Trades")
fx["scatter_plot"] = "\n".join([meta("scatter_plot", "measure", T4, "Breakout Volume vs Follow-Through"),
  blk(component_type="axis", layout_role="axis", value_axis="x", metric_name="Breakout volume (x 50-day average)", axis_type="linear"),
  blk(component_type="axis", layout_role="axis", value_axis="y", metric_name="Follow-through after 5 days (%)", axis_type="linear")] + sum([[
  blk(component_type="data_point", layout_role="node", sequence_order=i, value_axis="x", value_numeric=x), blk(component_type="data_point", layout_role="node", sequence_order=i, value_axis="y", value_numeric=y)]
  for i, (x, y) in enumerate([(0.8, -1.2), (1.0, 0.4), (1.1, -0.3), (1.3, 1.1), (1.5, 1.8), (1.6, 1.2), (1.8, 2.6), (2.0, 2.1), (2.2, 3.4), (2.5, 3.0), (2.7, 4.1), (3.0, 4.6)], 1)], []) + [title("Breakout Volume vs Follow-Through")])
fx["fishbone"] = "\n".join([meta("fishbone", "analyse", T1, "Why Losses Exceed the Plan"),
  blk(component_type="effect_box", layout_role="title", label_text="Losses larger than planned")] + [
  blk(component_type="bone_category", layout_role="node", sequence_order=i, label_text=l, items_packed=SS.join(its), color_hint=c) for i, (l, its, c) in enumerate([
  ("Methods", ["No written exit rule {{s=8}}", "Stops placed at round numbers {{s=6}}"], "accent_blue"), ("People", ["Loss aversion {{s=9}}", "Overconfidence after wins {{s=7}}"], "accent_red"),
  ("Measurement", ["Risk not shown in GBP {{s=7}}", "No journal of moved stops {{s=6}}"], "accent_teal"), ("Machines", ["App allows stop edits {{s=8}}", "Slow fills on news {{s=5}}"], "accent_purple"),
  ("Environment", ["Social-media hype {{s=6}}", "Trading when tired {{s=5}}"], "accent_orange")], 1)] + [title("Why Losses Exceed the Plan")])
fx["five_whys"] = "\n".join([meta("five_whys", "analyse", T1, "Why Did I Blow the Account?")] + [
  blk(component_type="shape_rectangle", layout_role="node", sequence_order=i, label_text=q, sub_text=a, color_hint="accent_red" if i == 5 else "neutral_dark") for i, (q, a) in enumerate([
  ("Why did the account fall 40%?", "Three trades lost far more than planned."), ("Why did they lose more than planned?", "I moved the stop-loss further away."),
  ("Why did I move the stop?", "I could not accept taking the loss."), ("Why could I not accept it?", "Losses feel about twice as painful as gains (loss aversion)."),
  ("Why did nothing stop me?", "Root cause: no rule or platform setting locks the stop.")], 1)] + [title("Why Did I Blow the Account?")])
fx["pareto"] = bars("pareto", "analyse", T1, "Causes of Losing Trades", [("Moved stop", 14), ("Chased entry", 9), ("Revenge trade", 22), ("Ignored plan", 5), ("News spike", 3), ("Wrong size", 7)], "trades", "Cause", "Losing trades")
def fmea(ttl, rows):
    b = [meta("fmea_table", "analyse", T4, ttl)]
    for (fm, eff, causes, s, o, d) in rows:
        b.append(blk(component_type="table_cell", layout_role="grid_cell", label_text=fm, sub_text=eff, items_packed=SS.join(causes), severity=s, occurrence=o, detection=d))
    b.append(title(ttl)); return "\n".join(b)
fx["fmea_table"] = fmea("News Straddle: FMEA", [("Both stops filled (whipsaw)", "Double loss", ["Range too tight", "Spread widens"], 8, 5, 4),
  ("Slippage beyond 10 points", "Loss larger than planned", ["Market order on release"], 7, 6, 3), ("Unfilled side not cancelled", "Unplanned reverse position", ["Manual process"], 9, 3, 6),
  ("Order rejected", "Missed trade", ["Margin too low"], 4, 2, 2)])
fx["current_reality_tree"] = tree("current_reality_tree", "analyse", "Why Traders Lose: From Psychological Bias to Poor Results", [
  (1, "UDE1", "N/A", "Losses larger than planned", "N/A"), (1, "UDE2", "N/A", "Account drawdowns and blown accounts", "N/A"), (1, "UDE3", "N/A", "Selling winners early, holding losers long", "N/A"),
  (2, "B1", "UDE1,UDE2", "Moving or removing the stop-loss", "N/A"), (2, "B2", "UDE2", "Overtrading and oversized positions", "N/A"), (2, "B3", "UDE1", "Chasing moves late in a trend", "N/A"),
  (2, "B4", "UDE3,UDE1", "Ignoring evidence against the trade", "N/A"), (2, "B5", "UDE2", "Revenge trading after a loss", "N/A"),
  (3, "X1", "B1,B5", "Loss aversion", "N/A"), (3, "X2", "B4", "Disposition effect", "N/A"), (3, "X3", "B2", "Overconfidence", "N/A"), (3, "X4", "B3", "Herding", "N/A"), (3, "X5", "B4", "Confirmation bias", "N/A"), (3, "X6", "B1", "Anchoring", "N/A"),
  (4, "R1", "X1,X2", "Losses feel about twice as painful as gains", "Prospect theory (S1)"), (4, "R2", "X3,X5,X6", "Limited attention and mental shortcuts", "Heuristics"), (4, "R3", "X4,X1", "Stress and emotion under uncertainty", "N/A")], T1)
fx["spaghetti_diagram"] = "\n".join([meta("spaghetti_diagram", "analyse", T4, "A Trader's Morning Routine: Spaghetti Diagram")] + [
  blk(component_type="data_point", layout_role="node", sequence_order=i, label_text=l, value_numeric=d, unit_label="m") for i, (l, r, c, d) in enumerate([
  ("Desk", 2, 2, 0), ("News screen", 1, 1, 3), ("Desk", 2, 2, 3), ("Printer", 3, 4, 6), ("Coffee machine", 1, 4, 5), ("Desk", 2, 2, 5)], 1)] + [title("A Trader's Morning Routine: Spaghetti Diagram")])
fx["pugh_matrix"] = "\n".join([meta("pugh_matrix", "improve", T4, "Choosing a Stop Method: Pugh Matrix")] + [
  blk(component_type="table_cell", layout_role="grid_cell", grid_row=1, grid_col=c, label_text=l) for c, l in enumerate(["Baseline", "Locked stop", "Guaranteed stop", "Mental stop"], 1)] + sum([[
  blk(component_type="table_cell", layout_role="grid_cell", grid_row=r, grid_col=c, label_text=crit if c == 1 else "N/A", sub_text=v) for c, v in enumerate(vals, 1)]
  for r, (crit, vals) in enumerate([("Limits loss", ["S", "+", "+", "-"]), ("Cost", ["S", "S", "-", "+"]), ("Prevents bias", ["S", "+", "+", "-"]), ("Slippage", ["S", "S", "+", "-"])], 2)], []) + [title("Choosing a Stop Method: Pugh Matrix")])
fx["doe_table"] = table("doe_table", "improve", T4, "Breakout Filter Experiment: 2x2 Factorial", [
  ["Run", "Volume filter", "ADX filter", "Win rate (%)"], ["1", "Off", "Off", "41"], ["2", "On", "Off", "48"], ["3", "Off", "On", "50"], ["4", "On", "On", "58"]])
fx["five_s"] = ssflow("five_s", "improve", "Organising the Trading Desk: 5S", [
  ("Sort", "Remove unused charts and indicators.", ["From 14 to 4 indicators {{s=7}}"]), ("Set in Order", "One screen per task.", ["Orders left, chart centre {{s=6}}"]),
  ("Shine", "Clean the watchlist weekly.", ["Drop illiquid markets {{s=5}}"]), ("Standardise", "Same layout every day.", ["Saved workspace {{s=6}}"]), ("Sustain", "Monthly audit of the desk.", ["Checklist score {{s=5}}"])])
fx["seven_wastes"] = grid("seven_wastes", "improve", T4, "Waste in a Trading Day", [
  (1, i, l, its, c) for i, (l, its, c) in enumerate([("Transport", ["Copying levels between apps {{s=4}}"], "accent_blue"), ("Inventory", ["Too many open positions {{s=7}}"], "accent_teal"),
  ("Motion", ["Switching screens {{s=4}}"], "accent_purple"), ("Waiting", ["Waiting for news without a plan {{s=6}}"], "accent_orange"), ("Overproduction", ["Analysing markets never traded {{s=5}}"], "accent_gold"),
  ("Over-processing", ["Twenty indicators on one chart {{s=6}}"], "accent_green"), ("Defects", ["Orders with wrong size {{s=8}}"], "accent_red")], 1)])
fx["five_lean_principles"] = ssflow("five_lean_principles", "improve", "A Lean Trading Routine", [
  ("Value", "Profitable, rule-following trades.", ["Only A-grade setups {{s=8}}"]), ("Value Stream", "Map the steps from scan to journal.", ["Seven steps {{s=6}}"]), ("Flow", "Remove waiting and rework.", ["Pre-set order templates {{s=7}}"]),
  ("Pull", "Trade only when a setup appears.", ["Alerts pull attention {{s=7}}"]), ("Perfection", "Monthly review of every step.", ["Fewer errors each month {{s=6}}"])])
fx["poka_yoke_devices"] = table("poka_yoke_devices", "improve", T1, "Error-Proofing Trading Mistakes", [
  ["Prevention Devices", "Detection Devices"], ["Stop locked after entry", "Alert when a stop is edited"], ["Maximum size set in the platform", "Daily loss limit warning"], ["Order ticket shows risk in GBP", "Weekly journal flags rule breaks"]])
fx["smed_analysis"] = table("smed_analysis", "improve", T4, "Switching From FTSE to DAX Setup: SMED", [
  ["Activity", "Classification", "Action"], ["Recompute pivot levels", "Internal", "Convert to External"], ["Load chart template", "Internal", "Convert to External"], ["Check spread", "Internal", "Keep As Internal"], ["Rewrite trade plan", "Internal", "Eliminate"], ["Review economic calendar", "External", "Keep As Internal"]])
fx["chaku_chaku_flow"] = ssflow("chaku_chaku_flow", "improve", "One-Trader Workflow at the Open", [
  ("Scan", "Load watchlist.", ["2 minutes {{s=5}}"]), ("Levels", "Mark pivots.", ["3 minutes {{s=6}}"]), ("Orders", "Stage stop orders.", ["2 minutes {{s=7}}"]), ("Monitor", "Watch first 30 minutes.", ["30 minutes {{s=6}}"]), ("Journal", "Log fills.", ["5 minutes {{s=6}}"])])
fx["control_chart"] = "\n".join([meta("control_chart", "control", T4, "Daily Slippage After the Improvement")] + [
  blk(component_type="data_point", layout_role="node", sequence_order=i, value_numeric=v, metric_name="Average slippage (points)") for i, v in enumerate([4.2, 3.8, 4.5, 4.0, 3.6, 4.4, 4.1, 3.9, 5.2, 4.3, 3.7, 4.0, 4.6, 3.8, 7.9, 4.1, 3.9, 4.2], 1)] + [title("Daily Slippage After the Improvement")])
fx["balanced_scorecard"] = quad("balanced_scorecard", "control", T4, "Trading Business Scorecard", [
  ("top_left", "Financial", ["Return 10% a year {{s=9}}", "Max drawdown 15% {{s=9}}"], "accent_green"), ("top_right", "Customer", ["Investor reports monthly {{s=5}}"], "accent_blue"),
  ("bottom_left", "Internal Process", ["Rule breaks under 2 a month {{s=8}}"], "accent_orange"), ("bottom_right", "Learning & Growth", ["One new tested setup a quarter {{s=6}}"], "accent_purple")], [])
fx["andon_board"] = "\n".join([meta("andon_board", "control", T4, "Trading Desk Status Board")] + [
  blk(component_type="shape_rectangle", layout_role="grid_cell", grid_row=1, grid_col=i, sequence_order=i, label_text=l, sub_text=s, color_hint=c) for i, (l, s, c) in enumerate([
  ("FTSE desk", "Running normally", "accent_green"), ("DAX desk", "Spread wide - reduce size", "accent_orange"), ("US open", "Running normally", "accent_green"), ("Options", "Stopped - daily loss limit hit", "accent_red"), ("Data feed", "Running normally", "accent_green")], 1)] + [title("Trading Desk Status Board")])
fx["normal_distribution"] = "\n".join([meta("normal_distribution", "data_analysis", T4, "Daily FTSE 100 Returns"),
  blk(component_type="data_point", layout_role="node", value_numeric=0.03, axis_min=0.9, metric_name="Daily return (%)"), title("Daily FTSE 100 Returns")])
fx["process_capability"] = "\n".join([meta("process_capability", "data_analysis", T4, "Slippage Capability Against a 0-8 Point Limit"),
  blk(component_type="data_point", layout_role="node", value_numeric=4.1, axis_min=1.1, axis_max=8, unit_label=0, metric_name="Slippage (points)"), title("Slippage Capability Against a 0-8 Point Limit")])
fx["decision_questions_wheel"] = None  # drawn by its own renderer (already 4/4); fixture made in R from its template

for k, v in fx.items():
    if v: open(os.path.join(OUT, k + ".txt"), "w").write(v)
print(len([k for k, v in fx.items() if v]), "fixtures")
