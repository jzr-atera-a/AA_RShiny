# modules/cc_trading_records.R
# Trade Journal > "T Records C.C": the Trading Records workflow rebuilt on the Capital.com DEMO API.
# The original "Trading Records (BigQuery)" tab (modules/trading_records.R) is not changed in any way.
# What this tab does differently (the improvements listed in claude/U3_Trades_Tab_Review_2026-11-01.md):
#   * prices, fills, times, positions and P/L come from the Capital.com API, not from screenshots or Yahoo;
#   * every pattern of the matrix is found by R rules (utils_cc_patterns.R) with its measured record on this market;
#     Claude's reading is optional, shown apart and never counted;
#   * scenarios give BUY / SELL as market, limit or stop orders with the budget for the size YOU choose, and no
#     probability; choosing one copies levels only: no text is ever written into your own-words boxes;
#   * one pre-trade flow; the trade record is created from the broker's confirmation (entry = the fill);
#   * the account currency, the instrument currency and the conversion between them are shown everywhere money is.

cc_rec_lab <- function(x) tags$span(style = "color:#2c3e50; font-weight:600; font-size:12.5px;", x)
cc_rec_note <- function(...) tags$div(style = "font-size:12px; color:#64748b; margin:4px 0 10px 0; line-height:1.5;", ...)
cc_rec_box <- function(n, title, ..., tint = "#f8fafc") tags$div(style = sprintf("background:%s; border:1px solid #dbe3ea; border-left:5px solid #0f766e; border-radius:8px; padding:10px 14px; margin:10px 0 14px 0; color:#2c3e50;", tint),
  tags$div(style = "display:flex; align-items:center; gap:9px; margin-bottom:6px;",
    tags$span(style = "display:inline-flex; align-items:center; justify-content:center; width:25px; height:25px; border-radius:50%; background:#0f766e; color:#fff; font-weight:800; font-size:13px; flex:0 0 25px;", n),
    tags$h4(style = "color:#002C3C; font-weight:800; margin:0; font-size:15.5px;", title)), ...)
cc_rec_tile <- function(label, value, sub = NULL, colour = "#002C3C") tags$div(style = "flex:1 1 150px; background:#fff; border:1px solid #e2e8f0; border-top:4px solid #0f766e; border-radius:8px; padding:10px 12px; margin:0 8px 8px 0; min-width:140px;",
  tags$div(style = "font-size:11px; color:#64748b; text-transform:uppercase; letter-spacing:.4px;", label), tags$div(style = paste0("font-size:20px; font-weight:800; color:", colour, ";"), value),
  if (!is.null(sub)) tags$div(style = "font-size:11px; color:#64748b;", sub))
cc_fmt <- function(x, d = 2) ifelse(is.finite(x), formatC(x, format = "f", digits = d, big.mark = ","), "-")
cc_money <- function(x, ccy, d = 2) ifelse(is.finite(x), paste(ccy %||% "", formatC(x, format = "f", digits = d, big.mark = ",")), "-")
cc_windows <- c("6 h" = 6, "12 h" = 12, "24 h" = 24, "48 h" = 48, "72 h" = 72, "5 days" = 120, "7 days" = 168)
cc_candles <- c("5 min" = "MINUTE_5", "15 min" = "MINUTE_15", "30 min" = "MINUTE_30", "1 hour" = "HOUR", "4 hours" = "HOUR_4")

cc_trading_records_ui <- function(id, parts = FALSE) {
  ns <- NS(id); ta <- function(i, l, r = 2) textAreaInput(ns(i), cc_rec_lab(l), rows = r, width = "100%")
  num <- function(i, l, v = NA, ...) numericInput(ns(i), cc_rec_lab(l), v, ...)
  tagList(
    tags$div(style = "background: linear-gradient(135deg, #0b3b3a 0%, #0f766e 100%); border-radius: 12px; padding: 16px 22px; margin-bottom: 14px; color:#fff;",
      tags$h3(style = "margin:0 0 6px 0; font-size:19px; font-weight:800; color:#fff;", "T Records C.C: trading records on the Capital.com demo account"),
      tags$div(style = "font-size:13px; color:#d1fae5; line-height:1.6;",
        "Prices, orders, fills and P/L come straight from the Capital.com API; records go to the cc_ tables in BigQuery. ",
        "Patterns are found by fixed rules with their measured record on this market. Your set-up, trigger, execution, reasons, exit explanation and lessons stay yours: the app never writes them. ",
        "The original Trading Records tab is unchanged.")),
    uiOutput(ns("status_bar")),
    desk_tabbox(parts, width = 12, id = ns("tabs"),
      # ------------------------------------------------------------------------------------------- 1 SETUP
      tabPanel("1. Connection & Setup",
        cc_rec_note("Capital.com is connected in API Configuration > Capital.com (credentials file). BigQuery as for the other tabs. Without BigQuery, records stay in this session and are queued: press Sync pending once it is connected."),
        actionButton(ns("ensure"), "Create / verify the cc_ tables", icon = icon("database"), class = "btn-primary", style = "color:#fff; font-weight:700;"),
        actionButton(ns("sync_pending"), "Sync pending records", icon = icon("cloud-arrow-up")),
        actionButton(ns("reload"), "Reload from BigQuery", icon = icon("rotate")), uiOutput(ns("setup_msg")),
        uiOutput(ns("strict_box")),
        fluidRow(column(3, num("s_risk", "Risk per trade (% of balance)", 0.25, min = 0.05, max = 2, step = 0.05)), column(3, num("s_cap", "Combined open-risk cap (%)", 1, step = 0.25)),
                 column(6, tags$div(style = "font-size:12px; color:#475569; margin-top:22px;", "These two decide the size of every trade: size = balance x risk % / (stop distance in money). Every tab uses them."))),
        tags$div(class = "cc-dup", tags$h4("Period and plan (from your own Task 1 plan)"),
        fluidRow(column(3, textInput(ns("s_name"), cc_rec_lab("Your name"), "Jose F Zubizarreta")), column(3, textInput(ns("s_id"), cc_rec_lab("LAT student ID"), "D1005749")),
                 column(3, dateInput(ns("s_start"), cc_rec_lab("Period start"), as.Date("2026-10-12"))), column(3, dateInput(ns("s_end"), cc_rec_lab("Period end"), as.Date("2026-11-06")))),
        fluidRow(column(3, num("s_minrrr", "Minimum reward : risk", 1.5, step = 0.25))),
        fluidRow(column(3, num("s_adx_t", "ADX at or above = trend", 25)), column(3, num("s_adx_r", "ADX at or below = range", 20)))),
        tags$h4("Capital.com analysis"),
        fluidRow(column(3, num("s_balance", "Opening balance (account currency; empty = from the account)", NA, min = 0)),
                 column(3, num("s_hold", "Expected holding time (hours): measures each pattern's record", 10, min = 0.5, step = 0.5)),
                 column(3, num("s_hist_days", "History used to measure the patterns (days)", 20, min = 3, max = 60))),
        fluidRow(column(3, textInput(ns("s_on_from"), cc_rec_lab("Overnight range from (UK)"), "22:00")), column(3, textInput(ns("s_on_to"), cc_rec_lab("Overnight range to (UK)"), "06:00")),
                 column(3, textInput(ns("s_or_start"), cc_rec_lab("Opening range starts (UK)"), "08:00")), column(3, num("s_or_min", "Opening range length (minutes)", 60, min = 5))),
        tags$div(style = "background:#fefce8; border:1px solid #fde047; border-radius:8px; padding:8px 12px; margin:10px 0;",
          tags$h4(style = "margin:0 0 4px 0; color:#111827; font-weight:800;", "Trading plan rules, checked on every deal *"),
          cc_rec_note("From your structured trading plan (course Week 4 and Weeks 7-8). Each rule set here is checked on the deal ticket in B. Analyse & Place; empty = not checked. ",
                      "A deal that breaks a rule can only be sent with a written reason, which is saved with the trade."),
          fluidRow(column(4, textInput(ns("s_pl_markets"), cc_rec_lab("Markets allowed (Capital.com epics, comma separated)"), "OIL_BRENT"),
                          actionButton(ns("s_pl_use_watch"), "Use my markets (B. Analyse & Place, box 1)", class = "btn-xs", icon = icon("list"))),
                   column(2, textInput(ns("s_pl_from"), cc_rec_lab("Session from (UK)"), "07:00")), column(2, textInput(ns("s_pl_to"), cc_rec_lab("Session to (UK)"), "20:00")), column(2, checkboxInput(ns("s_pl_anyhours"), "Allow deals outside these hours (any hour, e.g. Asia / US sessions) *****", FALSE)),
                   column(2, num("s_pl_maxday", "Maximum deals per day", 3, min = 1)), column(2, num("s_pl_maxloss", "Daily loss limit (% of balance)", 0.75, min = 0, step = 0.25))),
          fluidRow(column(3, num("s_pl_maxweek", "Weekly loss limit (% of balance)", 1.5, min = 0, step = 0.25)), column(3, num("s_pl_maxtot", "Total loss limit of the test (% of balance)", 5, min = 0, step = 0.5)),
                   column(3, num("s_pl_spread", "Spread at most (% of the stop distance)", 10, min = 0, step = 1)), column(3, num("s_pl_shock", "Shock day: today's range above (x the usual day)", 1.6, min = 1, step = 0.1))),
          fluidRow(column(6, selectInput(ns("s_mgr"), cc_rec_lab("Trade manager: at +1 R in your favour"), setNames(names(cc_manage_label), paste0(toupper(substr(cc_manage_label, 1, 1)), substring(cc_manage_label, 2))), "be", width = "100%")),
                   column(6, tags$div(style = "font-size:12px; color:#475569; margin-top:22px;", "The manager watches open trades every minute and offers the move as one button; nothing is sent until you press it. I. Edge Lab shows which of the three did best on past prices."))),
          fluidRow(column(3, num("s_pl_ctr", "Counter-trend: extra R:R needed (or half size)", 0.5, min = 0, step = 0.25)),
                   column(3, num("s_pl_news", "News window: minutes before / after a high-impact release", 30, min = 0, step = 5)),
                   column(6, selectizeInput(ns("s_pl_setups"), cc_rec_lab("Set-ups allowed by the plan * (empty = any)"), cc_setup_choices, multiple = TRUE))),
          fluidRow(column(3, num("s_pl_lossrow", "Stop for the day after this many losses in a row **", 2, min = 1)),
                   column(3, num("s_pl_filt_atr", "Break filter: close beyond the level by (x ATR) **", 0.1, min = 0, step = 0.05)),
                   column(3, num("s_pl_filt_n", "Break filter: candles held beyond it **", 1, min = 1)),
                   column(3, textInput(ns("s_rel_epics"), cc_rec_lab("Related markets (epics) **"), "OIL_CRUDE, DXY"))),
          tags$div(style = "font-weight:700; margin-top:6px;", "How each plan rule acts on the order ******* (Block = the order is refused; Warn = shown in amber, the order is allowed and the trade is marked as a deviation; Off = not checked). Daily loss, deals per day, size and the open-risk cap always block."),
          fluidRow(lapply(names(cc_plan_mode_rules), function(k) column(4, selectInput(ns(paste0("s_pm_", k)), cc_rec_lab(cc_plan_mode_rules[[k]]), cc_plan_mode_choices, if (k %in% cc_warn_default) "warn" else "block")))),
          tags$div(style = "font-weight:700; margin-top:6px;", "Minimum Reward:Risk per set-up ******** (empty = the general minimum of box 2 / Setup). Scenarios move their target out to it; the ticket refuses less."),
          fluidRow(lapply(seq_along(cc_setup_choices), function(i) column(2, num(paste0("s_rr_", tolower(cc_setup_choices[[i]])), names(cc_setup_choices)[i], NA, min = 1, step = 0.25)))),
          fluidRow(column(4, num("s_pl_stopatr_max", "Entry close to the set-up: stop at most this far (x ATR) ********", 2.5, min = 0, step = 0.25)),
                   column(8, tags$div(style = "font-size:12px; color:#475569; margin-top:22px;", "Your plan enters ON the set-up (e.g. the reversal candle at the pivot). If the stop beyond the cancel level is further than this, price has already run: the 9 Nov pivot short was sold 2.8 points from its cancel level. 0 = not checked ********."))),
          fluidRow(column(4, num("s_pl_stopatr", "Stop at least this far from the entry (x ATR of the chart) ******", 1, min = 0, step = 0.25)),
                   column(8, tags$div(style = "font-size:12px; color:#475569; margin-top:22px;", "Your last 4 losses were stopped by normal noise (stops 0.2 to 0.7 points on 15/30-minute Brent). A stop under 1 ATR is blocked by the plan check ******."))),
          tags$div(style = "font-weight:700; margin-top:4px;", "Your plan points (five checks from your own plan; each becomes a tick box on the ticket). The course Rule of Five is about time-frames and is checked on its own ****"),
          fluidRow(lapply(1:5, function(i) column(ifelse(i <= 3, 4, 6), textInput(ns(paste0("s_pl_r", i)), cc_rec_lab(paste("Point", i)), "")))),
          downloadButton(ns("pl_doc"), "Download my Trading Plan (Word) *")),
        actionButton(ns("save_settings"), "Save settings", icon = icon("floppy-disk"), class = "btn-success", style = "color:#fff; font-weight:700;"), uiOutput(ns("settings_msg"))),

      # ------------------------------------------------------------------------------------------- 2 MARKET & PATTERNS
      tabPanel("2. Market & Patterns",
        cc_rec_box(1, "Market: any Capital.com asset class (forex, commodities, indices, shares, crypto, ETFs)",
          fluidRow(column(4, selectInput(ns("m_quick"), cc_rec_lab("My markets: choose one to analyse"), choices = c("(choose)" = "", cc_watch_default), width = "100%")),
                   column(8, selectizeInput(ns("m_watch"), cc_rec_lab("My markets (watchlist): used by the Morning Sheet rows and news, the one-click trade, the related markets and ML"),
                                            choices = cc_watch_default, selected = cc_watch_default, multiple = TRUE, width = "100%", options = list(create = TRUE, plugins = list("remove_button"), placeholder = "type an epic or add the market chosen below")))),
          fluidRow(column(4, actionButton(ns("m_watch_add"), "Add the market below to my markets", icon = icon("plus"))),
                   column(3, actionButton(ns("m_watch_save"), "Save my markets", icon = icon("floppy-disk"), class = "btn-success", style = "color:#fff;")),
                   column(5, uiOutput(ns("m_watch_msg")))),
          tags$details(style = "border:1px solid #bae6fd; background:#f0f9ff; border-radius:8px; padding:6px 10px; margin:8px 0;",
            tags$summary(style = "cursor:pointer; font-weight:800; color:#075985;", icon("sitemap"), " Browse every Capital.com market by asset class"),
            fluidRow(column(3, tags$div(style = "margin-top:25px;", actionButton(ns("m_nav_load"), "Load the asset classes", icon = icon("download")))),
                     column(4, selectInput(ns("m_cls"), cc_rec_lab("Asset class"), c("(load first)" = ""), width = "100%")),
                     column(5, selectInput(ns("m_node"), cc_rec_lab("Group"), c("(choose the asset class)" = ""), width = "100%"))),
            uiOutput(ns("m_nav_note"))),
          fluidRow(column(4, textInput(ns("m_search"), cc_rec_lab("Or search Capital.com markets (name or epic)"), "Brent")),
                   column(2, tags$div(style = "margin-top:25px;", actionButton(ns("m_find"), "Search", icon = icon("magnifying-glass")))),
                   column(6, selectInput(ns("m_epic"), cc_rec_lab("Market (epic)"), choices = c("(search, browse or choose one of my markets)" = ""), width = "100%"))),
          uiOutput(ns("m_facts")), uiOutput(ns("m_profile"))),
        cc_rec_box(2, "Chart & every pattern of the matrix", tint = "#f5f3ff",
          fluidRow(column(6, checkboxInput(ns("c_auto"), tags$b("One step ********: the load button also works out the scenarios and asks the Claude API for its analysis and trades (today's Morning Sheet included when there is one)"), TRUE)),
                   column(6, checkboxInput(ns("c_auto_read"), cc_rec_lab("Also the Claude API's chart reading (pattern by pattern, about 1 more minute)"), FALSE))),
          tags$div(style = "background:#fff7ed; border:2px solid #ea580c; border-radius:10px; padding:10px 14px; margin:4px 0 10px;",   # ********************
            tags$div(style = "font-weight:800; font-size:15px; color:#9a3412;", "One click: find the best trade ********************"),
            tags$div(style = "font-size:12.5px; color:#334155; margin:2px 0 6px;", "For every market listed: reads Capital.com prices, loads the chart and its patterns, works out the scenarios, asks the Claude API for its trades with today's Morning Sheet, ",
              "saves all of it to BigQuery, then picks the best scenario that passes every rule and fills the ticket, or says NO TRADE. You read the 5 reasons and approve: nothing is sent before that."),
            fluidRow(column(6, textInput(ns("one_epics"), cc_rec_lab("Markets (Capital.com epics)"), "OIL_BRENT, OIL_CRUDE, NATURALGAS, EURUSD")),
                     column(2, numericInput(ns("one_size"), cc_rec_lab("Size (empty = from my risk)"), NA, min = 0)),
                     column(4, tags$div(style = "margin-top:25px;", actionButton(ns("one_go"), "Find the best trade", icon = icon("bolt"), style = "background:#ea580c; color:#fff; font-weight:800; white-space:normal; width:100%;")))),
            checkboxInput(ns("one_claude"), cc_rec_lab("Ask the Claude API about every market, also when nothing passes the rules (slower, about a minute a market)"), FALSE),
            uiOutput(ns("one_out"))),
          tags$details(style = "border:1px solid #c4b5fd; border-radius:8px; padding:6px 10px; margin:4px 0 8px; background:#fff;",
            tags$summary(style = "cursor:pointer; font-weight:800; color:#4c1d95;", "Course tools in the analysis *************: choose the pattern groups (each shows its course step)"),
            cc_rec_note("Tick the groups of course tools to use. Only their patterns are drawn, used for the scenarios and the score, and given to the Claude API. Each pattern's record still comes from the whole history. Press Analyse after changing the choice."),
            tags$div(style = "margin:4px 0;", actionButton(ns("c_groups_all"), "All", class = "btn-xs"), actionButton(ns("c_groups_none"), "None", class = "btn-xs"),
              lapply(c(1, 2, 3, 5, 6), function(st) actionButton(ns(paste0("c_groups_s", st)), sprintf("Step %d: %s", st, cc_course_step_names[[as.character(st)]]), class = "btn-xs", title = "Tick or untick every group of this step"))),
            { t <- cc_group_tbl(); col <- c("1" = "#0369a1", "2" = "#7c3aed", "3" = "#b45309", "5" = "#0f766e", "6" = "#be123c")
              tags$div(class = "cc-groups", checkboxGroupInput(ns("c_groups"), NULL, selected = t$group, inline = TRUE,
                choiceValues = t$group, choiceNames = lapply(seq_len(nrow(t)), function(i) tags$span(tags$b(t$group[i]), sprintf(" (%d) ", t$n[i]),
                  tags$span(style = sprintf("background:%s; color:#fff; border-radius:10px; padding:1px 8px; font-size:11px; font-weight:700;", col[[as.character(t$first_step[i])]]), if (grepl("\\+", t$steps[i])) t$detail[i] else t$steps[i]))))) },
            cc_rec_note("Step 4 (options, market cycle) has no chart patterns: the Dow phase is always shown with the scenarios. Step 5 uses time-at-price profiles of each UK day, because Capital.com gives no traded volume. OBV (Week 3) needs traded volume, so it cannot be used on Capital.com prices."),
            uiOutput(ns("c_groups_note"))),
          fluidRow(column(3, selectInput(ns("c_window"), cc_rec_lab("Chart window"), cc_windows, selected = 48)), column(3, selectInput(ns("c_res"), cc_rec_lab("Candle size"), cc_candles, selected = "MINUTE_15")),
                   column(3, radioButtons(ns("c_src"), cc_rec_lab("Candles from"), c("Capital.com" = "CC", "Yahoo" = "YAHOO"), selected = "CC", inline = TRUE),
                          conditionalPanel(sprintf("input['%s'] == 'YAHOO'", ns("c_src")), textInput(ns("c_ysym"), cc_rec_lab("Yahoo symbol (empty = matched to the market)"), "", placeholder = "e.g. BZ=F"))),
                   column(3, tags$div(style = "margin-top:25px;", actionButton(ns("c_load"), "Analyse: chart, patterns, scenarios & Claude", icon = icon("chart-line"), class = "btn-primary", style = "color:#fff; font-weight:700; white-space:normal; width:100%;")))),
          cc_rec_note("Candles are Capital.com mid prices (between bid and offer). Indicators use the window plus 250 earlier candles, so EMA200 is real. Each pattern is also found throughout the history set in Setup, ",
                      "so its record shows how often price reached its target before its stop within your holding time on THIS market and candle size. Records with fewer than 8 cases are shown but not trusted."),
          uiOutput(ns("c_info")),
          fluidRow(column(8, tags$div(style = "background:#fff; border:1px solid #e2e8f0; border-radius:8px; padding:6px 10px;",
                     tags$div(style = "display:flex; align-items:center; gap:8px; margin-bottom:4px;", tags$b("Patterns drawn on the chart"),
                              actionButton(ns("c_all"), "All", class = "btn-xs"), actionButton(ns("c_none"), "None", class = "btn-xs")),
                     uiOutput(ns("c_boxes")))),
                   column(2, selectInput(ns("c_panel"), cc_rec_lab("Lower panel"), c("Auto (from the patterns)" = "auto", "RSI" = "RSI", "MACD" = "MACD", "ADX / DI" = "ADX", "Stochastic" = "Stochastic", "None" = "none"))),
                   column(2, checkboxInput(ns("c_levels"), cc_rec_lab("Cancel / target lines"), TRUE))),
          uiOutput(ns("c_pick_note")),
          plotly::plotlyOutput(ns("c_chart"), height = "640px"),
          cc_rec_note("Each pattern: its candles shaded, its shape, markers on its first and last candle, a numbered label, and its cancel / target lines named at the right. The camera icon on the chart saves it as a picture."),
          tags$div(style = "background:#f0fdf4; border:1px solid #bbf7d0; border-radius:8px; padding:8px 12px; margin:8px 0;",
            tags$div(style = "font-weight:800; color:#14532d; margin-bottom:4px;", "Save this scan"),
            cc_rec_note("Saves to BigQuery (cc_scans): every candle used, the settings, the regime, every pattern alive with its shape, cancel and target, the indicators of the shown window and the measured records of all 141 patterns. A saved scan can be reopened and redrawn exactly as it was."),
            fluidRow(column(6, textInput(ns("c_save_note"), cc_rec_lab("Note (optional, your words)"), "", width = "100%")),
                     column(3, tags$div(style = "margin-top:25px;", actionButton(ns("c_save"), "Save scan \u2192 BigQuery", icon = icon("floppy-disk"), class = "btn-success", style = "color:#fff; font-weight:700;")))),
            uiOutput(ns("c_save_out")),
            tags$div(style = "margin-top:4px;", downloadButton(ns("c_dl_pat"), "Patterns (CSV)"), downloadButton(ns("c_dl_bars"), "Candles + indicators (CSV)"),
                     downloadButton(ns("c_dl_json"), "Whole scan (JSON)"), downloadButton(ns("c_dl_html"), "Interactive chart (HTML)")),
            fluidRow(column(8, selectInput(ns("c_saved"), cc_rec_lab("Saved scans"), c("(none yet)" = ""), width = "100%")),
                     column(4, tags$div(style = "margin-top:25px;", actionButton(ns("c_open"), "Open saved scan", icon = icon("folder-open")))))),
          tags$h4("Patterns alive at the last candle"), save_DTOutput(ns("c_active")),
          tags$h4("Set-up success forecast (chance of target before stop)"),
          cc_rec_note("Built on this chart's own past cases of each set-up. The model is tested only on later data than it learned from (5 time blocks) and compared with the set-up's simple past rate; it is trusted only as far as it beat that rate on unseen cases. Break-even counts the spread. It is one input, not a signal: use it to skip weak set-ups, not to predict winners."),
          save_DTOutput(ns("c_score")),
          tags$div(style = "background:#fff; border:1px solid #ddd6fe; border-radius:8px; padding:8px 12px; margin:10px 0;",
            cc_rec_note("Optional: Claude reads the same candles and the R indicators, says whether it agrees with each finding and names anything it thinks the rules missed. Its additions are listed apart, ",
                        "checked (they must reach the last 10 candles with the stop and target on the right sides) and never counted in the facts tally or the records. It is never asked for a side or a probability."),
            tags$div(style = "border:1px solid #e5e7eb; border-radius:8px; padding:6px 10px; margin:6px 0; background:#fafafa;",
              tags$div(style = "font-weight:800; color:#002C3C;", "Claude analysis: course checks to include ***"),
              cc_rec_note("Pattern identification is always on. Tick what Claude should add; each check shows the LAT week and topic it comes from. R computes the numbers, Claude says what they mean."),
              cc_course_check_ui(ns("c_course")),
              actionButton(ns("c_course_all"), "Tick all"), actionButton(ns("c_course_none"), "Clear")),
            actionButton(ns("c_claude"), "Ask Claude for a second reading", icon = icon("robot")), uiOutput(ns("c_claude_out"))),
          tags$details(tags$summary(style = "cursor:pointer; font-weight:800; color:#002C3C;", "All 141 patterns of the matrix: rule, found now?, record on this market"),
                       downloadButton(ns("c_cov_dl"), "Download (CSV)"), save_DTOutput(ns("c_cov")))),
        cc_rec_box(3, "Profile levels: POC, value area and initial balance **", tint = "#f0f9ff",
          cc_rec_note("Course Week 5. From the previous UK session of the loaded candles (volume when Capital.com gives it, otherwise time at each price = market profile) and today's initial balance (the opening range set in Setup). ",
                      "Drawn on the chart as dotted lines; used in Plan & Order to show whether a stop or target sits at one of them."), uiOutput(ns("c_profile"))),
        cc_rec_box(4, "Related markets **", tint = "#f8fafc",
          cc_rec_note("Course Week 2 (relative value, types of risk). The markets in Setup, on the same candles: move over the loaded window and correlation with this market (last 100 candles). ",
                      "Open positions in strongly correlated markets are counted together against your open-risk cap in the Plan check. Relative value ****: the ratio of this market to the first related one against its own average."), uiOutput(ns("c_related"))),
        cc_rec_box(5, "Rule of Five: minor, base and major time-frames ****", tint = "#fefce8",
          cc_rec_note("Course Week 7 (The Rule of Five). The loaded candle is the base time-frame; the minor and major are the nearest Capital.com candles to the course table. Position with the major trend, time entries on the base and minor; when all three agree, avoid counter-trend deals. Checked on the deal ticket."),
          uiOutput(ns("c_r5"))),
        cc_rec_box(6, "Support, resistance, pivots and Fibonacci ****", tint = "#f0fdf4",
          cc_rec_note("Course Week 1 (support and resistance on higher time-frames), Week 6 (7 pivot levels of the short-term traders' pivot point system, from the previous day) and Week 2 (Fibonacci retracements of the last swing)."),
          uiOutput(ns("c_sr"))),
        cc_rec_box(7, "Oscillators: stochastics and RSI divergence ****", tint = "#faf5ff",
          cc_rec_note("Course Week 3. Slow stochastics (14, 3, 3) and a divergence test between price and RSI over the last 30 candles."), uiOutput(ns("c_osc")))),

      # ------------------------------------------------------------------------------------------- 3 PLAN & ORDER
      tabPanel("3. Plan & Order",
        cc_rec_box(1, "Your money: account, currency and open risk", tint = "#ecfeff", uiOutput(ns("p_money"))),
        cc_rec_box("1b", "This week's trend: the higher time-frame bias (Claude + web search)", tint = "#f5f3ff",
          cc_rec_note("Last week's and this week's trend per asset class, and a bias (UP / DOWN / NEUTRAL) for each of your markets, with its drivers, the week's key events and what would cancel it. ",
                      "Scenarios are marked with or against it, Claude's suggestions are given it, and a deal against it is a plan rule (Setup: Warn by default) that asks for the counter-trend extra R:R or half size. Write it once a week (Monday); it is saved to BigQuery."),
          fluidRow(column(8, textInput(ns("wb_markets"), "Markets to cover (comma separated)", "Brent crude oil, WTI crude oil, Gold, EUR/USD, GBP/USD, USD/JPY, FTSE 100, S&P 500")),
                   column(4, tags$div(style = "margin-top:25px;", actionButton(ns("wb_go"), "Write this week's summary", icon = icon("globe"), class = "btn-primary", style = "color:#fff; font-weight:700;")))),
          uiOutput(ns("wb_out"))),
        cc_rec_box(2, "Scenarios: BUY or SELL at the market (a deal, active at once)", tint = "#eef6f5",
          fluidRow(column(3, num("p_size", "Size you want (empty = from my risk %)", NA, min = 0)),   # 22 Dec 2026: empty by default, the size comes from the risk
                   column(3, num("p_rrr", "Minimum Reward:Risk for these trades", 1.5, min = 0.5, step = 0.1)),
                   column(3, uiOutput(ns("p_size_help"))),
                   column(3, tags$div(style = "margin-top:25px;", actionButton(ns("p_build"), "Work out the scenarios", icon = icon("calculator"), class = "btn-primary", style = "color:#fff; font-weight:700;")))),
          checkboxInput(ns("p_size_plan"), cc_rec_lab("Only when 'Size you want' is EMPTY: use the size for my plan risk (Setup risk %). A size you type is never changed (only halved when against the trend) *********"), TRUE),
          tags$div(style = "background:#fff; border:1px solid #cbd5e1; border-radius:8px; padding:6px 10px; margin:4px 0; font-size:12.5px;",
            tags$b("How to read the first two columns *************. "),
            tags$span(style = "background:#16a34a; color:#fff; border-radius:6px; padding:0 6px; font-weight:800;", "65-100 strong"), " ",
            tags$span(style = "background:#d97706; color:#fff; border-radius:6px; padding:0 6px; font-weight:800;", "50-64 fair"), " ",
            tags$span(style = "background:#dc2626; color:#fff; border-radius:6px; padding:0 6px; font-weight:800;", "0-49 weak"),
            tags$b(" Score 0-100: "), "50 means break-even. It starts from the chance against the break-even of the R:R, then adds or takes points for the evidence, the daily / 4-hour trend, the ADX regime, high-impact news in the holding time, confluence, the stop width in ATR, the spread, the Morning Sheet and the other plan rules. A blocked scenario is capped at 25. 'Why this score' lists every point. ",
            tags$b("Chance of target first: "), "measured, not a forecast: the set-up's own record on this market, pulled towards the market's baseline when it has few cases. A chance below 50% can still be a good trade when the R:R is high: compare it with 'Break-even needed'."),
          tags$details(tags$summary(style = "cursor:pointer; color:#475569; font-size:12.5px;", "How the levels, the evidence and the baseline are worked out"),
          cc_rec_note("Levels come from the patterns alive now (stop beyond the level that cancels the strongest in-regime pattern on that side, target at its measured target), else from the ATR template, which is labelled. ",
                      "Stop and target are shown as prices and as their distance from the price now. Evidence **********: each scenario's own set-up record (cases in this market's history, with its likely range) against the break-even rate for its R:R; PROVEN only when the whole range is above break-even. Baseline: how often, from ANY candle whatever the set-up, price moved the target distance before the stop distance within your holding time (n = cases). Money is in your account currency at today's Capital.com exchange rate.")),
          uiOutput(ns("p_scen_msg")), checkboxInput(ns("p_show_bad"), "Also show the scenarios that break my plan (red, cannot be used) *****", FALSE), save_DTOutput(ns("p_scen")),
          fluidRow(column(8, uiOutput(ns("p_pick_ui"))), column(4, tags$div(style = "margin-top:25px;", actionButton(ns("p_use"), "Copy these levels into the order ticket", icon = icon("arrow-down"), class = "btn-success", style = "color:#fff; font-weight:700;")))),
          tags$div(style = "margin-top:8px; background:#faf5ff; border:1px solid #e9d5ff; border-radius:8px; padding:8px 12px;",
            tags$div(style = "font-weight:800; color:#5b21b6;", "Claude's suggested trades"),
            cc_rec_note("Claude reads the price now, the last 40 candles, the patterns with their records, your plan and, by default, today's Morning Sheet from BigQuery. Its trades are added to the table above (From = Claude) with the same checks, both chances and the money."),
            fluidRow(column(8, uiOutput(ns("p_ms_ui"))), column(4, tags$div(style = "margin-top:22px;", actionButton(ns("p_ms_reload"), "Look again for today's sheet", icon = icon("rotate"))))),
            fluidRow(column(8, checkboxInput(ns("p_hist_use"), "Also send my trades of the previous 4 working days (and today) from BigQuery, so the review of what went wrong shapes the suggestions ******", TRUE)),
                     column(4, uiOutput(ns("p_hist_info")))),
            actionButton(ns("p_claude"), "Ask Claude for suggested trades", icon = icon("robot"), class = "btn-primary", style = "color:#fff; font-weight:700; background:#6d28d9; border-color:#6d28d9;"),
            uiOutput(ns("p_claude_out")))),
        cc_rec_box(3, "Today's releases and the news window *", tint = "#fefce8",
          cc_rec_note("From today's Morning Sheet (BigQuery), with a short meaning of each release. High-impact releases inside your holding time (plus the news window set in Setup) are flagged and checked on the deal ticket. ",
                      "Meanings are short general notes written by the app, not the course's US Macro Crib Sheet text."),
          uiOutput(ns("p_news"))),
        cc_rec_box(5, "Investment risks of this deal ****", tint = "#fef2f2",
          cc_rec_note("Course Week 2 (types of investment risk). Worked out from the ticket below as you change it: market, liquidity, gap / weekend, overnight financing, leverage, event and correlation risk."),
          uiOutput(ns("p_risk"))),
        cc_rec_box(4, "Order ticket (DEMO)", tint = "#fff7ed",
          cc_rec_note("Every trade is a DEAL at the market: it opens at once at the price of the moment you send it and shows in Capital.com's Trades (never a waiting order). ",
                      "If the price has moved since the ticket was filled, the stop and the target move with it, keeping their distances, so your Reward:Risk stays the same."),
          fluidRow(column(3, radioButtons(ns("o_dir"), cc_rec_lab("Direction"), c("Buy" = "BUY", "Sell" = "SELL"), inline = TRUE)),
                   column(3, num("o_size", "Size", NA, min = 0)), column(3, num("o_stop", "Stop loss level")), column(3, num("o_target", "Target (limit) level"))),
          fluidRow(column(3, selectInput(ns("o_purpose"), cc_rec_lab("Assessed or practice?"), c("Assessed trade" = "ASSESSED", "Practice trade" = "PRACTICE")))),
          fluidRow(column(3, selectInput(ns("o_strategy"), cc_rec_lab("Strategy / set-up"), cc_setup_choices)),
                   column(3, textInput(ns("o_chart"), cc_rec_lab("Chart period"), "15 Min")), column(3, num("o_hours", "Expected duration (hours)", NA, min = 0)),
                   column(3, sliderInput(ns("o_mood"), cc_rec_lab("Mood (1-5)"), 1, 5, 3, step = 1))),
          fluidRow(column(3, sliderInput(ns("o_conf"), cc_rec_lab("Confidence in this trade (1-5) **"), 1, 5, 3, step = 1))),
          tags$div(style = "background:#fff; border:1px dashed #f59e0b; border-radius:8px; padding:8px 12px; margin:6px 0;",
            tags$div(style = "font-weight:800; color:#92400e; margin-bottom:4px;", "Your own words: boxes you leave empty are filled from the trade's saved facts; edit them freely ******************"),
            ta("o_fund", "Set-up (fundamental)"), ta("o_tech", "Set-up (technical)", 3),
            fluidRow(column(6, ta("o_trigger", "Trigger")), column(6, ta("o_exec", "Execution"))),
            fluidRow(column(6, ta("o_stopwhy", "Reason for stop-loss placement")), column(6, ta("o_tgtwhy", "Reason for target placement")))),
          uiOutput(ns("o_checks")),
          tags$div(style = "background:#fefce8; border:1px solid #fde047; border-radius:8px; padding:8px 12px; margin:6px 0;",
            tags$div(style = "font-weight:800; color:#111827;", "Plan check *"), uiOutput(ns("o_plan")),
            textAreaInput(ns("o_break"), cc_rec_lab("Reason for breaking a rule (needed only if a rule above fails; saved with the trade)"), "", rows = 2, width = "100%")),
          checkboxInput(ns("o_c_incl"), cc_rec_lab("Include the C analysis in this trade's Individual Trade Sheet (you can change it later in the Journal)"), TRUE),
          checkboxInput(ns("o_ok"), cc_rec_lab("I have checked the direction, size, levels and the money at risk"), FALSE),
          actionButton(ns("o_send"), "Open the deal on the DEMO account", icon = icon("paper-plane"), class = "btn-danger", style = "color:#fff; font-weight:800;"),
          uiOutput(ns("o_result"))),
        cc_rec_box(6, "My deals recorded in BigQuery: open now, and closed today *****", tint = "#ecfdf5",
          cc_rec_note("Every deal sent with the button above is written to BigQuery (cc_trades) as OPEN. Press the button to ask Capital.com about them: a deal that has closed (stop, target or by hand) is updated in BigQuery as CLOSED with its exit, result and code, and shows in the Positions and Statistics tabs. The same check runs from the Positions tab."),
          actionButton(ns("o_check"), "Check my recorded deals on Capital.com and update BigQuery", icon = icon("rotate")), uiOutput(ns("o_check_out")), save_DTOutput(ns("o_open_tbl")))),

      # ------------------------------------------------------------------------------------------- 4 POSITIONS & ORDERS
      tabPanel("4. Positions & Orders",
        fluidRow(column(4, actionButton(ns("sync"), "Sync with Capital.com now", icon = icon("arrows-rotate"), class = "btn-primary", style = "color:#fff; font-weight:700;")),
                 column(8, checkboxInput(ns("auto_sync"), cc_rec_lab("Re-read positions and orders every 60 seconds while the desk is open (needed by the trade manager)"), TRUE))),
        cc_rec_note("Sync reads positions, working orders, the activity history (one day per request, as the API requires) and the transactions (the money Capital.com booked, in your account currency), ",
                    "saves new rows to cc_activity / cc_transactions, and updates your trades: orders that filled, positions that closed (exit level, exit code, P/L), stops moved on the platform, and positions opened on the platform."),
        uiOutput(ns("sync_out")),
        tags$h4("Open positions"), save_DTOutput(ns("pos_tbl")),
        tags$div(style = "background:#f0fdf4; border:1px solid #bbf7d0; border-radius:8px; padding:8px 12px; margin:8px 0;",
          tags$div(style = "font-weight:800; color:#111827;", "Trailing stop suggestion: Wilder's Parabolic SAR **"),
          cc_rec_note("Course Week 6. For each open trade, the Parabolic SAR on 15-minute candles; suggested only when it is a better stop than the current one. Copy it into 'New stop' below to apply it."),
          uiOutput(ns("pos_sar"))),
        fluidRow(column(4, selectInput(ns("pos_pick"), cc_rec_lab("Position"), c("(none)" = ""))), column(2, num("pos_stop", "New stop")), column(2, num("pos_tgt", "New target")),
                 column(4, tags$div(style = "margin-top:25px;", actionButton(ns("pos_be"), "Stop to break-even ******", icon = icon("shield")), actionButton(ns("pos_update"), "Change stop / target", icon = icon("pen")), actionButton(ns("pos_close"), "Close position", icon = icon("xmark"), class = "btn-warning")))),
        textInput(ns("pos_why"), cc_rec_lab("Why (your words, saved with the change)"), "", width = "100%"),
        tags$h4("Closed trades (last 14 days): open the trade in C. Review for its sheet"), save_DTOutput(ns("closed_tbl")),
        tags$div(style = "background:#fffbeb; border:1px solid #fde68a; border-radius:8px; padding:8px 12px; margin:8px 0;",
          tags$div(style = "font-weight:800; color:#111827;", "Post-trade reflection ****"),
          cc_rec_note("Course Week 4 (trading psychology). Your own words after a trade closes, saved with the trade (event REFLECTION). Statistics shows results by whether the plan was followed."),
          fluidRow(column(4, selectInput(ns("rf_pick"), cc_rec_lab("Closed trade"), c("(none)" = ""))), column(3, selectInput(ns("rf_plan"), cc_rec_lab("Did I follow my plan?"), c("Yes", "Partly", "No"))),
                   column(5, selectInput(ns("rf_feel"), cc_rec_lab("How I felt after"), c("Calm", "Satisfied", "Frustrated", "Anxious", "Want to win it back", "Overconfident")))),
          textAreaInput(ns("rf_lesson"), cc_rec_lab("What I learned / will do differently"), "", width = "100%", rows = 2),
          actionButton(ns("rf_save"), "Save reflection", icon = icon("floppy-disk")), uiOutput(ns("rf_out"))),
        tags$h4("Working orders"), save_DTOutput(ns("ord_tbl")),
        fluidRow(column(4, selectInput(ns("ord_pick"), cc_rec_lab("Order"), c("(none)" = ""))), column(4, tags$div(style = "margin-top:25px;", actionButton(ns("ord_cancel"), "Cancel order", icon = icon("ban"))))),
        uiOutput(ns("act_out"))),

      # ------------------------------------------------------------------------------------------- 5 JOURNAL
      tabPanel("5. Journal",
        selectInput(ns("j_trade"), cc_rec_lab("Trade"), c("(no trades yet)" = ""), width = "100%"),
        uiOutput(ns("j_facts")),
        uiOutput(ns("j_summary")),
        fluidRow(column(3, selectInput(ns("j_purpose"), cc_rec_lab("Assessed or practice?"), c("Assessed trade" = "ASSESSED", "Practice trade" = "PRACTICE"))),
                 column(3, textInput(ns("j_chart"), cc_rec_lab("Chart period"), "")), column(3, num("j_hours", "Expected duration (hours)", NA)),
                 column(3, selectInput(ns("j_code"), cc_rec_lab("Exit code"), cc_exit_codes))),
        ta("j_fund", "Set-up (fundamental)"), ta("j_tech", "Set-up (technical)", 3),
        fluidRow(column(6, ta("j_trigger", "Trigger")), column(6, ta("j_exec", "Execution"))),
        fluidRow(column(6, ta("j_stopwhy", "Reason for stop-loss placement")), column(6, ta("j_tgtwhy", "Reason for target placement"))),
        tags$div(style = "background:#f5f3ff; border:1px solid #c4b5fd; border-radius:8px; padding:8px 12px; margin:6px 0 10px;",   # *******************
          tags$div(style = "font-weight:800; color:#4c1d95;", "Suggestions for the six boxes above (Claude API) *******************"),
          cc_rec_note("For each box: a suggested wording, the context behind it and a question to check before you write. You decide what goes in your box: press 'Copy into my box' only for what you agree with, then edit it. ",
                      "Suggestions are saved to BigQuery with the trade but are never printed on the sheet; only your boxes are."),
          fluidRow(column(4, actionButton(ns("j_sug_go"), "Ask for suggestions for the six boxes", icon = icon("lightbulb"), style = "background:#7c3aed; color:#fff; font-weight:700; white-space:normal;")),
                   column(8, uiOutput(ns("j_sug_msg")))),
          uiOutput(ns("j_sug_out"))),
        fluidRow(column(6, ta("j_why", "Reason for exit (after the exit code)", 3)), column(6, ta("j_lessons", "Lessons learned", 3))),
        ta("j_analysis", "Overall analysis", 4),
        fluidRow(column(3, radioButtons(ns("j_followed"), cc_rec_lab("Did you follow your plan?"), c("Yes" = "Y", "No" = "N"), inline = TRUE)),
                 column(3, selectInput(ns("j_devtype"), cc_rec_lab("Deviation type"), c("", "Moved stop", "Exited early", "Held past target/stop plan", "Entered without full trigger", "Ignored a signal", "Oversized / over risk cap", "Traded during stand-aside", "Other"))),
                 column(6, ta("j_devnote", "What happened and why"))),
        fluidRow(column(3, sliderInput(ns("j_mood"), cc_rec_lab("Mood at exit (1-5)"), 1, 5, 3, step = 1))),
        tags$div(style = "background:#f5f3ff; border:1px solid #ddd6fe; border-radius:8px; padding:8px 12px; margin:10px 0;",
          tags$div(style = "font-weight:800; color:#4c1d95;", "C analysis (C = Claude)"),
          cc_rec_note("C compares the trade it recommended (the scenario chosen when the order was placed, with the chart and patterns saved then) with what actually happened. ",
                      "It goes at the bottom of the Individual Trade Sheet as context, only if the box is ticked. You can edit it; it is saved with 'Save my entries to BigQuery'."),
          uiOutput(ns("j_rec")),
          fluidRow(column(8, ta("j_c", "C analysis", 6)),
                   column(4, checkboxInput(ns("j_c_incl"), cc_rec_lab("Include the C analysis in the sheet"), TRUE),
                          uiOutput(ns("j_c_ms_ui")),
                          actionButton(ns("j_c_write"), "Write the C analysis", icon = icon("wand-magic-sparkles"), style = "background:#7c3aed; color:#fff; font-weight:700;"),
                          uiOutput(ns("j_c_msg"))))),
        tags$div(style = "background:#eef6f5; border:1px solid #b2e0db; border-radius:8px; padding:8px 12px; margin:10px 0;",
          tags$div(style = "font-weight:800; color:#0b3b3a;", "Save and Individual Trade Sheet (LAT template)"),
          uiOutput(ns("j_where_sheet")),
          tags$div(style = "display:flex; flex-wrap:wrap; gap:6px; align-items:center;",
            actionButton(ns("j_save"), "Save my entries to BigQuery", icon = icon("database"), class = "btn-success", style = "color:#fff; font-weight:700;"),
            actionButton(ns("j_drop"), "Save the sheet to Dropbox (Word + PDF)", icon = icon("dropbox"), class = "btn-primary", style = "color:#fff; font-weight:700;"),
            uiOutput(ns("j_dl_ui"), inline = TRUE)),
          uiOutput(ns("j_msg")), uiOutput(ns("j_sheet_out"))),
        tags$hr(), tags$h4("All trades"), cc_rec_note("The CSV goes to your browser's Downloads folder; it is a copy of cc_trades (latest version of each trade)."), downloadButton(ns("j_dl"), "Download trades (CSV)"), save_DTOutput(ns("j_tbl"))),

      # ------------------------------------------------------------------------------------------- 6 STATISTICS
      tabPanel("6. Statistics",
        fluidRow(column(3, selectInput(ns("st_scope"), cc_rec_lab("Trades"), c("All" = "ALL", "Assessed only" = "ASSESSED", "Practice only" = "PRACTICE"))),
                 column(3, selectInput(ns("st_src"), cc_rec_lab("Trades from"), c("Capital.com and IG" = "BOTH", "Capital.com only" = "CC", "IG only" = "IG"), "BOTH")),
                 column(6, uiOutput(ns("st_src_note")))),
        tags$details(class = "gd-more", style = "margin:4px 0 10px;", tags$summary("Import IG trades from IG's CSV export (adds the trades the app never recorded)"), tags$div(style = "padding:6px 2px;",
          cc_rec_note("On IG: My IG > History > Transaction history (or Profit/loss breakdown) > choose the dates > Download as CSV. The file is read here and shown first; only trades that are not already recorded are added, to trading_trades, when you press Save. IG's export has no stop or target: type the opening stop in the trade's record afterwards to get its result in R."),
          fileInput(ns("ig_csv"), NULL, accept = c(".csv", "text/csv"), buttonLabel = "Choose IG's CSV...", width = "420px"), uiOutput(ns("ig_prev_msg")), save_DTOutput(ns("ig_prev")),
          actionButton(ns("ig_save"), "Save the new IG trades", icon = icon("floppy-disk"), class = "btn-primary", style = "color:#fff; font-weight:700;"))),
        uiOutput(ns("st_tiles")), plotly::plotlyOutput(ns("st_equity"), height = "300px"),
        fluidRow(column(4, tags$h4("By direction"), save_tableOutput(ns("st_dir"))), column(4, tags$h4("By exit code"), save_tableOutput(ns("st_code"))), column(4, tags$h4("By strategy"), save_tableOutput(ns("st_strat")))),
        tags$div(style = "background:#fdf4ff; border:1px solid #f5d0fe; border-radius:8px; padding:8px 12px; margin:8px 0;",
          tags$div(style = "font-weight:800; color:#111827;", "Psychology: results by mood and after a loss **"),
          cc_rec_note("Course Week 4 (trading psychology) and the attitude survey. Mood and confidence are recorded on the ticket; the post-trade reflection **** is saved from the Positions tab (the Journal's lessons box stays yours). The Plan check stops the day after the losses in a row set in Setup."),
          fluidRow(column(6, tags$b("By mood at entry"), save_tableOutput(ns("ps_mood"))), column(6, tags$b("After a win / after a loss"), save_tableOutput(ns("ps_after")))),
          fluidRow(column(6, tags$b("By plan followed (post-trade reflection) ****"), save_tableOutput(ns("ps_plan"))), column(6, tags$b("Trading biases in your trades ****"), save_tableOutput(ns("ps_bias"))))),
        tags$div(style = "background:#f0f9ff; border:1px solid #bae6fd; border-radius:8px; padding:8px 12px; margin:8px 0;",
          tags$div(style = "font-weight:800; color:#111827;", "Attitude survey ****"),
          cc_rec_note("Course Introduction (attitude survey) and Week 4. A self-assessment on the course's psychology themes: 1 = never, 5 = always. The statements are written by the app, not copied from the LAT form. Each save is kept so you can see the change over the period."),
          fluidRow(lapply(seq_along(cc_attitude_items), function(i) column(6, sliderInput(ns(paste0("at_", i)), cc_rec_lab(cc_attitude_items[i]), 1, 5, 3, step = 1, width = "100%")))),
          actionButton(ns("at_save"), "Save my answers", icon = icon("floppy-disk")), uiOutput(ns("at_out"))),
        tags$h4("Pattern records on the market last loaded (target before stop within your holding time)"),
        cc_rec_note("From tab 3 (Market & Patterns)'s history. Expectancy in R = average result per case where a target is worth its reward:risk and a stop is -1. Small samples mislead: n is shown."),
        save_DTOutput(ns("st_pat")),
        tags$h4("Forecast check: were the set-up forecasts right?"),
        cc_rec_note("Each deal saves the forecast of its set-up (event ML_SCORE). Once trades close they are compared: a forecast is useful only if its Brier score is lower than the simple win rate's, and its percentages come true."),
        uiOutput(ns("st_fc"))),

      # ------------------------------------------------------------------------------------------- 7 CURRENCY
      tabPanel("7. Currency & Budget",
        uiOutput(ns("fx_explain")),
        tags$h4("Closed trades: P/L the app estimated vs the amount Capital.com booked"), save_DTOutput(ns("fx_cmp")),
        tags$h4("Transactions as booked by Capital.com"), save_DTOutput(ns("fx_tx")),
        tags$h4("Balance snapshots"), plotly::plotlyOutput(ns("fx_bal"), height = "260px")),

      # ------------------------------------------------------------------------------------------- 8 SCHEMA
      tabPanel("8. Schema & SQL",
        cc_rec_note("Seven append-only tables in the BigQuery dataset of API Configuration > BigQuery, each with a _current view (latest row per key). The IG tables are not touched."),
        downloadButton(ns("ddl_dl"), "Download SQL (.sql)"), verbatimTextOutput(ns("ddl"))),
      tabPanel("10. Trade Log ********",
        cc_rec_box(1, "Trade Log: every deal and order saved in BigQuery ********", tint = "#fefce8",
          cc_rec_note("One row per deal or order from cc_trades, laid out like the tracking sheet: the overnight range of the day (from Capital.com candles, kept in cc_ranges), buy or sell details, ",
                      "risk and size, the exit by stop or target with its time and duration, slippage in points (positive = against you: fill vs the price at send, exit vs the stop or target level), the result and R. ",
                      "Green = target hit, red = stop hit, grey = an order. Totals cover the closed deals."),
          fluidRow(column(2, selectInput(ns("tl_kind"), cc_rec_lab("Show"), c("Deals and orders" = "ALL", "Deals only" = "DEAL", "Orders only" = "ORDER"))),
                   column(2, selectInput(ns("tl_purpose"), cc_rec_lab("Assessed or practice"), c("All" = "ALL", "Assessed" = "ASSESSED", "Practice" = "PRACTICE"))),
                   column(2, dateInput(ns("tl_from"), cc_rec_lab("From"), Sys.Date() - 30)), column(2, dateInput(ns("tl_to"), cc_rec_lab("To"), Sys.Date())),
                   column(2, num("tl_rh_from", "Range from (UK hour, day before)", 22, min = 0, max = 23)), column(2, num("tl_rh_to", "Range to (UK hour)", 6, min = 0, max = 23))),
          fluidRow(column(4, actionButton(ns("tl_ranges"), "Fill the missing overnight ranges (Capital.com)", icon = icon("arrows-up-down"), class = "btn-primary", style = "color:#fff; font-weight:700;")),
                   column(4, actionButton(ns("tl_refresh"), "Re-read from BigQuery", icon = icon("rotate"))), column(4, downloadButton(ns("tl_csv"), "Download the log (CSV)"))),
          uiOutput(ns("tl_msg")), uiOutput(ns("tl_table")))),
      tabPanel("9. Backtest & Blotter *",
        cc_rec_box(1, "Backtest of every pattern on the loaded chart *", tint = "#f5f3ff",
          cc_rec_note("Course: LAT backtesting workbook. Uses the market, candles and history loaded in B. Analyse & Place: every past case of each pattern, entered at its signal, ",
                      "with its own stop and target, counted as target first (+R:R) or stop first (-1R) within your holding time. Trade only what has a positive expectancy over 20 cases or more."),
          uiOutput(ns("bt_sum")),
          tags$div(style = "font-weight:800; margin-top:6px;", "By strategy *"), cc_rec_note("Course strategies (Pivot Point System, Holy Grail, Straddle / opening range) and each family of patterns, all cases together."),
          save_DTOutput(ns("bt_fam")), tags$div(style = "font-weight:800; margin-top:6px;", "By pattern"), save_DTOutput(ns("bt_tbl"))),
        cc_rec_box(2, "Trade blotter (from your synced trades) *", tint = "#ecfeff",
          cc_rec_note("Course: Trade Blotter (Weeks 9-12). Built automatically from cc_trades; R = result divided by the money at risk at the stop."),
          uiOutput(ns("bl_sum")), downloadButton(ns("bl_xlsx"), "Download the LAT Trade Blotter (Excel, course layout) *"), downloadButton(ns("bl_csv"), "Download the blotter (CSV)"), save_DTOutput(ns("bl_tbl"))))
    )
  )
}

cc_trading_records_server <- function(id, client, api_manager = NULL, store = NULL, vision_fn = NULL, fetch_bars = NULL, now_fn = Sys.time, morning_fn = NULL, yahoo_fn = NULL, records_store = NULL) {
  moduleServer(id, function(input, output, session) {
    `%||%` <- function(x, y) if (is.null(x) || !length(x) || (length(x) == 1 && is.na(x))) y else x   # NA counts as missing here
    if (is.null(store)) store <- cc_make_store(cc_bq_backend(api_manager))
    missing_vision <- is.null(vision_fn)
    if (is.null(vision_fn)) vision_fn <- function(prompt) api_manager$call_claude_vision(list(), prompt, system = "You check chart analysis. Reply with JSON only.")
    # the C analysis is prose, not JSON: same Claude connection, its own instruction (tests pass their own vision_fn)
    c_fn <- if (!is.null(api_manager) && missing_vision) function(prompt) api_manager$call_claude_vision(list(), prompt, system = "You are C, a trading coach in a trading-education app. Reply in plain English prose only, no JSON, no headings.") else vision_fn
    own_bars <- !is.null(fetch_bars)   # tests give their own candles
    if (is.null(fetch_bars)) fetch_bars <- function(epic, res, from, to) cc_fetch_bars(client, epic, res, from, to)
    if (is.null(yahoo_fn)) yahoo_fn <- function(symbol, range, interval) tr_yahoo_fetch(symbol, range, interval)
    bump <- reactiveVal(0); touch <- function() bump(isolate(bump()) + 1)
    note <- function(txt, type = "message") showNotification(txt, type = type, duration = 6)
    ready <- function() { if (!client$connected()) { note("Connect Capital.com first (API Configuration > Capital.com).", "warning"); FALSE } else TRUE }
    tbl <- function(name) { bump(); tryCatch(store$current(name), error = function(e) cc_coerce(name, NULL)) }
    trades <- reactive(tbl("trades"))

    # ---- settings ----------------------------------------------------------------------------------------------
    settings_df <- reactive(tbl("settings"))
    pl_txt <- c("s_pl_markets", "s_pl_from", "s_pl_to", paste0("s_pl_r", 1:5), "s_rel_epics", "s_pl_anyhours"); pl_num <- c("s_pl_maxday", "s_pl_maxloss", "s_pl_maxweek", "s_pl_maxtot", "s_pl_spread", "s_pl_shock", "s_pl_ctr", "s_pl_news", "s_pl_lossrow", "s_pl_filt_atr", "s_pl_filt_n", "s_pl_stopatr", "s_pl_stopatr_max", paste0("s_rr_", tolower(cc_setup_choices)))
    pm_ids <- paste0("s_pm_", names(cc_plan_mode_rules))
    pm_modes <- function() setNames(lapply(pm_ids, function(k) input[[k]] %||% (if (sub("^s_pm_", "", k) %in% cc_warn_default) "warn" else "block")), names(cc_plan_mode_rules))
    sv0 <- function(k, d = NA) { s <- settings_df(); v <- s$setting_value[s$setting_key == k]; if (length(v) && !is.na(v[1])) v[1] else d }
    # 22 Dec 2026: the rules of the performance review are in force until you save your own choice (Setup). Your saved values are kept in BigQuery.
    strict_on <- reactive(is.na(sv0("rec_rules_profile")))
    sv <- function(k, d = NA) if (k %in% names(cc_strict_rules) && isTRUE(strict_on())) cc_strict_rules[[k]] else sv0(k, d)
    observe({ s <- settings_df(); if (!nrow(s)) return()
      v <- sv("rec_s_mgr"); if (!is.na(v) && v %in% names(cc_manage_label)) updateSelectInput(session, "s_mgr", selected = v)
      v <- sv("rec_s_pl_anyhours"); if (!is.na(v)) updateCheckboxInput(session, "s_pl_anyhours", value = toupper(v) %in% c("TRUE", "1"))
      for (k in c("s_name", "s_id", "s_on_from", "s_on_to", "s_or_start", setdiff(pl_txt, "s_pl_anyhours"))) { v <- sv(paste0("rec_", k)); if (!is.na(v)) updateTextInput(session, k, value = v) }
      for (k in c("s_balance", "s_risk", "s_cap", "s_minrrr", "s_adx_t", "s_adx_r", "s_hold", "s_hist_days", "s_or_min", pl_num)) { v <- suppressWarnings(as.numeric(sv(paste0("rec_", k)))); if (is.finite(v)) updateNumericInput(session, k, value = v) }
      for (k in c("s_start", "s_end")) { v <- sv(paste0("rec_", k)); if (!is.na(v)) updateDateInput(session, k, value = as.Date(v)) }
      v <- sv("cc_default_search"); if (!is.na(v)) updateTextInput(session, "m_search", value = v)
      for (k in pm_ids) { v <- sv(paste0("rec_", k)); if (!is.na(v) && v %in% cc_plan_mode_choices) updateSelectInput(session, k, selected = v) }
      v <- sv("rec_s_pl_setups"); if (!is.na(v)) updateSelectizeInput(session, "s_pl_setups", selected = strsplit(v, ",", fixed = TRUE)[[1]])
      v <- sv("rec_c_groups"); if (!is.na(v)) updateCheckboxGroupInput(session, "c_groups", selected = strsplit(v, "|", fixed = TRUE)[[1]])
      v <- sv("rec_c_course"); if (!is.na(v)) updateCheckboxGroupInput(session, "c_course", selected = strsplit(v, ",", fixed = TRUE)[[1]]); course_loaded(TRUE) })
    course_loaded <- reactiveVal(FALSE)
    # ************* course tools (pattern groups) used in the analysis: NULL = all of them
    groups_all <- cc_group_tbl()$group
    groups_sel <- function() { g <- intersect(input$c_groups %||% character(0), groups_all); if (!length(g) || length(g) == length(groups_all)) NULL else g }
    observeEvent(input$c_groups_all, updateCheckboxGroupInput(session, "c_groups", selected = groups_all))
    observeEvent(input$c_groups_none, updateCheckboxGroupInput(session, "c_groups", selected = character(0)))
    lapply(c(1, 2, 3, 5, 6), function(st) observeEvent(input[[paste0("c_groups_s", st)]], { t <- cc_group_tbl(); g <- t$group[grepl(paste0("Step ", st), t$steps)]; cur <- input$c_groups %||% character(0)
      updateCheckboxGroupInput(session, "c_groups", selected = if (all(g %in% cur)) setdiff(cur, g) else union(cur, g)) }))
    observeEvent(input$c_groups, { if (!course_loaded()) return(); store$write("settings", data.frame(setting_key = "rec_c_groups", setting_value = paste(input$c_groups %||% character(0), collapse = "|"), stringsAsFactors = FALSE)) }, ignoreInit = TRUE, ignoreNULL = FALSE)
    output$c_groups_note <- renderUI({ g <- input$c_groups %||% character(0); t <- cc_group_tbl(); s <- scan(); n <- sum(t$n[t$group %in% g])
      used <- if (is.null(s)) NULL else if (is.null(s$groups)) groups_all else s$groups; stale <- !is.null(s) && !setequal(used, if (length(g)) g else groups_all)
      tags$div(style = sprintf("font-weight:700; margin:4px 0; color:%s;", if (!length(g) || stale) "#b45309" else "#166534"),
        if (!length(g)) "Nothing ticked: the analysis will use ALL course tools." else sprintf("%d of %d groups ticked (%d of %d patterns). The chart, the scenarios, the score and the Claude API use only these.", length(g), nrow(t), n, nrow(cc_catalog)),
        if (stale) " The chart on screen was analysed with a different choice: press Analyse again." else "") })
    observeEvent(input$save_settings, withProgress(message = "Saving your settings to BigQuery...", value = 0.3, {
      ks <- c("s_name", "s_id", "s_start", "s_end", "s_balance", "s_risk", "s_cap", "s_minrrr", "s_adx_t", "s_adx_r", "s_hold", "s_hist_days", "s_on_from", "s_on_to", "s_or_start", "s_or_min", pl_txt, pl_num, pm_ids)
      df <- data.frame(setting_key = paste0("rec_", ks), setting_value = vapply(ks, function(k) { v <- input[[k]]; if (is.null(v) || !length(v)) NA_character_ else as.character(v) }, ""), stringsAsFactors = FALSE)
      df <- rbind(df, data.frame(setting_key = c("rec_rules_profile", "rec_s_mgr"), setting_value = c("1.11", input$s_mgr %||% "be"), stringsAsFactors = FALSE), data.frame(setting_key = "rec_s_pl_setups", setting_value = paste(input$s_pl_setups %||% character(0), collapse = ","), stringsAsFactors = FALSE))
      w <- store$write("settings", df); touch(); output$settings_msg <- renderUI(tags$div(style = "color:#16a34a; margin-top:6px;", icon("check"), " Settings saved (", w, ")."))
    }))
    plan <- reactive(list(risk = input$s_risk, cap = input$s_cap, min_rrr = input$s_minrrr, adx_t = input$s_adx_t, adx_r = input$s_adx_r, hold = input$s_hold))
    observeEvent(input$ensure, withProgress(message = "Creating the BigQuery tables...", value = 0.3, { r <- tryCatch({ store$ensure(); "The cc_ tables and their _current views are ready." }, error = function(e) paste("Failed:", conditionMessage(e)))
      output$setup_msg <- renderUI(tags$div(style = "margin-top:6px;", r)) }))
    observeEvent(input$sync_pending, withProgress(message = "Writing the waiting rows to BigQuery...", value = 0.3, { r <- tryCatch(sprintf("%d row(s) written to BigQuery.", store$sync()), error = function(e) conditionMessage(e)); touch(); output$setup_msg <- renderUI(tags$div(style = "margin-top:6px;", r)) }))
    observeEvent(input$reload, withProgress(message = "Reloading from BigQuery...", value = 0.3, { store$invalidate(); touch(); note("Reloaded from BigQuery.") }))
    output$status_bar <- renderUI({ invalidateLater(5000); bump(); s <- client$status()
      chip <- function(ok, txt) tags$span(style = sprintf("display:inline-block; padding:3px 10px; border-radius:999px; margin-right:6px; font-size:12px; font-weight:700; background:%s; color:%s;",
                                                           if (ok) "#dcfce7" else "#fee2e2", if (ok) "#166534" else "#991b1b"), txt)
      tags$div(style = "margin-bottom:8px;", chip(s$connected, if (s$connected) sprintf("Capital.com %s connected, account %s (%s)", toupper(s$environment), s$account_id, s$currency) else "Capital.com not connected"),
               chip(store$connected(), if (store$connected()) "BigQuery connected" else "BigQuery not connected: records kept in this session"),
               if (store$pending_count()) chip(FALSE, sprintf("%d record(s) waiting for BigQuery", store$pending_count()))) })

    # ---- account & currency ------------------------------------------------------------------------------------
    acct <- reactiveVal(NULL)
    read_account <- function() { if (!client$connected()) return(NULL)
      a <- tryCatch(cc_accounts_df(client$accounts()), error = function(e) { note(conditionMessage(e), "error"); NULL }); if (is.null(a) || !nrow(a)) return(NULL)
      r <- a[a$account_id %in% (client$account_id() %||% a$account_id[1]), , drop = FALSE]; if (!nrow(r)) r <- a[1, , drop = FALSE]
      r <- r[1, ]; r$read_at <- now_fn(); acct(r)   # read_at changes every time, so the tiles always redraw
      cat(sprintf("[C.C] balance read: %s %s, available %s\n", r$currency, format(r$balance, nsmall = 2), format(r$available, nsmall = 2))); r }
    fx_cache <- new.env(parent = emptyenv())
    fx_info <- function(from, to) { if (is.na(from) || is.na(to)) return(list(rate = NA_real_, how = "currency unknown"))
      k <- paste(from, to); hit <- if (exists(k, envir = fx_cache)) get(k, envir = fx_cache) else NULL
      if (!is.null(hit) && as.numeric(difftime(now_fn(), hit$time, units = "mins")) < 10) return(hit)
      v <- cc_fx_rate(client, from, to); assign(k, v, envir = fx_cache); v }

    # ---- market search & facts ---------------------------------------------------------------------------------
    mkt <- reactiveVal(NULL)
    observeEvent(input$m_find, withProgress(message = "Searching Capital.com markets...", value = 0.3, { if (!ready()) return()
      m <- tryCatch(client$search_markets(input$m_search), error = function(e) { note(conditionMessage(e), "error"); list() })
      if (!length(m)) { updateSelectInput(session, "m_epic", choices = c("(nothing found)" = "")); return() }
      ch <- setNames(vapply(m, function(z) cc_chr(z$epic), ""), vapply(m, function(z) sprintf("%s  [%s, %s]", cc_chr(z$instrumentName), cc_chr(z$epic), cc_chr(z$instrumentType)), ""))
      pref <- sv("cc_default_epic"); updateSelectInput(session, "m_epic", choices = ch, selected = if (!is.na(pref) && pref %in% ch) pref else ch[1]) }))
    observeEvent(input$m_epic, { ep <- input$m_epic; if (!nzchar(ep %||% "") || !client$connected()) return()
      f <- tryCatch(cc_market_facts(client$market(ep)), error = function(e) { note(conditionMessage(e), "error"); NULL }); mkt(f)
      if (!is.null(f)) cc_watch$info[[toupper(f$epic)]] <- list(epic = f$epic, name = f$name, type = f$type, currency = f$currency)
      read_account() }, ignoreInit = TRUE)
    # ---- every asset class: Capital.com's market tree, the watchlist ("my markets") and the market's profile ------------
    nav <- reactiveValues(top = NULL, path = character(0))
    set_epics <- function(df, sel = NULL) { ch <- cc_market_choices(df); updateSelectInput(session, "m_epic", choices = ch, selected = sel %||% ch[1]) }
    observeEvent(input$m_nav_load, withProgress(message = "Reading Capital.com's asset classes...", value = 0.4, { if (!ready()) return()
      x <- tryCatch(client$navigation(), error = function(e) { note(conditionMessage(e), "error"); NULL }); if (is.null(x)) return()
      d <- cc_nav_nodes(x); nav$top <- d; updateSelectInput(session, "m_cls", choices = c("(choose)" = "", setNames(d$id, d$name)))
      output$m_nav_note <- renderUI(cc_rec_note(sprintf("%d asset classes on Capital.com: %s. Choose one, then a group; its markets fill the Market list.", nrow(d), paste(d$name, collapse = ", ")))) }))
    nav_open <- function(id, into_group = TRUE) withProgress(message = "Reading the markets of this group from Capital.com...", value = 0.4, {
      x <- tryCatch(client$navigation_node(id), error = function(e) { note(conditionMessage(e), "error"); NULL }); if (is.null(x)) return()
      nd <- cc_nav_nodes(x); mk <- cc_nav_markets(x)
      if (nrow(nd) && into_group) updateSelectInput(session, "m_node", choices = c("(choose a group)" = "", setNames(nd$id, nd$name)))
      if (nrow(mk)) set_epics(mk)
      output$m_nav_note <- renderUI(cc_rec_note(sprintf("%s%s", if (nrow(nd)) sprintf("%d groups. ", nrow(nd)) else "", if (nrow(mk)) sprintf("%d markets are in the Market list below (%d open now).", nrow(mk), sum(mk$status %in% "TRADEABLE")) else "Choose a group."))) })
    observeEvent(input$m_cls, { id <- input$m_cls %||% ""; if (!nzchar(id) || !client$connected()) return(); nav_open(id) }, ignoreInit = TRUE)
    observeEvent(input$m_node, { id <- input$m_node %||% ""; if (!nzchar(id) || !client$connected()) return(); nav_open(id, into_group = FALSE)
      # a group of groups: show its sub-groups in the same list
      x <- tryCatch(client$navigation_node(id), error = function(e) NULL); nd <- if (is.null(x)) NULL else cc_nav_nodes(x); mk <- if (is.null(x)) NULL else cc_nav_markets(x)
      if (!is.null(nd) && nrow(nd) && (is.null(mk) || !nrow(mk))) updateSelectInput(session, "m_node", choices = c("(choose a group)" = "", setNames(nd$id, nd$name))) }, ignoreInit = TRUE)
    watch_ui <- function(sel = cc_watch_get()) { ch <- setNames(sel, vapply(sel, function(e) { i <- cc_watch_info(e); if (!is.na(i$name %||% NA) && i$name != e) sprintf("%s (%s)", i$name, e) else e }, ""))
      updateSelectizeInput(session, "m_watch", choices = ch, selected = sel); updateSelectInput(session, "m_quick", choices = c("(choose)" = "", ch))
      updateTextInput(session, "one_epics", value = paste(sel, collapse = ", ")) }
    watch_loaded <- reactiveVal(FALSE)
    observe({ s <- settings_df(); if (isTRUE(isolate(watch_loaded()))) return(); v <- sv("cc_watchlist"); if (is.na(v) || !nzchar(v)) return()
      inf <- tryCatch(jsonlite::fromJSON(sv("cc_watchlist_info", "{}"), simplifyVector = FALSE), error = function(e) list())
      cc_watch_set(v, inf); cc_register_watch(); isolate(watch_ui()); watch_loaded(TRUE) })
    observeEvent(input$s_pl_use_watch, { updateTextInput(session, "s_pl_markets", value = paste(cc_watch_get(), collapse = ", ")); note("Markets allowed = my markets. Press Save settings to keep it.", "message") })
    observeEvent(input$m_quick, { ep <- input$m_quick %||% ""; if (!nzchar(ep)) return()
      i <- cc_watch_info(ep); updateSelectInput(session, "m_epic", choices = setNames(ep, sprintf("%s  [%s]", i$name %||% ep, ep)), selected = ep) }, ignoreInit = TRUE)
    observeEvent(input$m_watch_add, { ep <- input$m_epic %||% ""; if (!nzchar(ep)) return(note("Choose a market first (search, browse or my markets).", "warning"))
      sel <- unique(c(input$m_watch %||% character(0), ep)); watch_ui(sel); output$m_watch_msg <- renderUI(cc_rec_note(sprintf("%s added: press Save my markets to keep it.", ep))) })
    observeEvent(input$m_watch_save, withProgress(message = "Saving my markets to BigQuery (and reading their details from Capital.com)...", value = 0.3, {
      sel <- cc_watch_parse(input$m_watch %||% character(0)); if (!length(sel)) return(note("Add at least one market.", "warning"))
      if (client$connected()) for (e in sel) if (is.null(cc_watch$info[[e]]) || is.na(cc_watch$info[[e]]$type %||% NA)) {
        f <- tryCatch(cc_market_facts(client$market(e)), error = function(err) NULL); if (!is.null(f)) cc_watch$info[[e]] <- list(epic = f$epic, name = f$name, type = f$type, currency = f$currency) }
      cc_watch_set(sel); cc_register_watch()
      inf <- cc_watch$info[intersect(names(cc_watch$info), sel)]
      w <- tryCatch(store$write("settings", data.frame(setting_key = c("cc_watchlist", "cc_watchlist_info"), setting_value = c(paste(sel, collapse = ","), cc_json(inf)), stringsAsFactors = FALSE)), error = function(e) paste("not saved:", conditionMessage(e)))
      watch_ui(sel); touch(); pr <- cc_watch_profiles(sel)
      output$m_watch_msg <- renderUI(tags$div(style = "font-size:12px; color:#166534;", icon("check"), sprintf(" %d markets saved (%s): %s.", length(sel), w, paste(sprintf("%s = %s", sel, vapply(pr, `[[`, "", "class_label")), collapse = "; ")))) }))
    output$m_profile <- renderUI({ f <- mkt(); if (is.null(f)) return(NULL)
      p <- cc_market_profile(f$epic, f$name, f$type, f$currency); h <- cc_hours_text(f$hours, now_fn())
      st <- if (isTRUE(h$open) || identical(f$status, "TRADEABLE")) "#166534" else "#b91c1c"
      li <- function(x) tags$ul(style = "margin:2px 0 0 0; padding-left:16px;", lapply(x, tags$li))
      tags$div(style = "display:flex; flex-wrap:wrap; gap:8px; margin-top:6px;",
        tags$div(style = "flex:1 1 220px; background:#fff; border:1px solid #e2e8f0; border-radius:8px; padding:6px 10px; font-size:12px;",
          tags$b(p$class_label), ": ", p$sub, tags$br(), tags$span(style = sprintf("color:%s; font-weight:700;", st), if (identical(f$status, "TRADEABLE")) "Tradeable now (Capital.com)" else if (!is.na(f$status %||% NA)) paste("Not tradeable now: Capital.com status", f$status) else sub(";.*", "", h$text)),
          tags$br(), "Capital.com hours: ", sub("^(OPEN|CLOSED) now; ", "", h$text), tags$br(), "Sessions (UK): ", p$hours),
        tags$div(style = "flex:2 1 320px; background:#fff; border:1px solid #e2e8f0; border-radius:8px; padding:6px 10px; font-size:12px;", tags$b("What moves it"), li(p$drivers)),
        tags$div(style = "flex:1 1 240px; background:#fff; border:1px solid #e2e8f0; border-radius:8px; padding:6px 10px; font-size:12px;",
          tags$b("Releases that matter"), tags$div(gsub("\\|", ", ", p$reports %||% "-")), tags$b("Related markets"), tags$div(if (length(p$related)) paste(p$related, collapse = ", ") else "-"),
          tags$b("Yahoo symbol"), tags$div(if (is.na(p$yahoo)) "none (Capital.com candles only)" else p$yahoo),
          tags$b("Deal sizes"), tags$div(sprintf("min %s, step %s, max %s", cc_fmt(f$min_size, 2), cc_fmt(f$size_step %||% NA, 3), cc_fmt(f$max_size, 0))))) })
    output$m_facts <- renderUI({ f <- mkt(); if (is.null(f)) return(cc_rec_note("Search, then choose the market. Its contract details come from Capital.com."))
      a <- acct(); acc_ccy <- if (is.null(a)) NA else a$currency; fx <- fx_info(f$currency, acc_ccy)
      spr <- f$offer - f$bid
      tags$div(style = "display:flex; flex-wrap:wrap;",
        cc_rec_tile("Market", f$name %||% f$epic, sprintf("%s | %s | %s", f$epic, f$type %||% "-", f$status %||% "-")),
        cc_rec_tile("Bid / Offer", sprintf("%s / %s", cc_fmt(f$bid, 3), cc_fmt(f$offer, 3)), sprintf("Spread %s", cc_fmt(spr, 3))),
        cc_rec_tile("Quoted in", f$currency %||% "?", sprintf("Your account is in %s", acc_ccy %||% "?")),
        cc_rec_tile("Exchange rate", if (is.finite(fx$rate)) sprintf("1 %s = %s %s", f$currency, cc_fmt(fx$rate, 5), acc_ccy) else "—", fx$how),
        cc_rec_tile("Contract", sprintf("lot %s", cc_fmt(f$lot_size, 2)), sprintf("unit %s | min size %s | min stop distance %s", f$unit %||% "-", cc_fmt(f$min_size, 2), cc_fmt(f$min_stop_distance, 3))),
        cc_rec_tile("Margin", if (is.finite(f$margin_factor)) paste(cc_fmt(f$margin_factor, 2), f$margin_unit %||% "") else "not given", "from Capital.com's market details")) })

    # ---- chart & patterns --------------------------------------------------------------------------------------
    scan <- reactiveVal(NULL); scan_meta <- reactiveVal(NULL)
    do_load <- function() { if (!ready()) return(); f <- mkt(); if (is.null(f)) { note("Choose the market first.", "warning"); return() }
      res <- input$c_res; mins <- cc_res_minutes[[res]]; win_h <- as.numeric(input$c_window); hist_d <- max(3, tr_num0(input$s_hist_days, 20))
      to <- now_fn(); from <- to - max(hist_d * 86400, (win_h * 60 / mins + 260) * mins * 60)
      out <- withProgress(message = "Reading Capital.com prices and finding patterns...", value = 0.1, tryCatch({
        yahoo <- identical(input$c_src, "YAHOO"); ysym <- NA_character_; yshift <- 0
        if (yahoo) { ysym <- trimws(input$c_ysym %||% ""); if (!nzchar(ysym)) ysym <- cc_yahoo_symbol(f$epic, f$name)
          if (is.na(ysym)) stop("No Yahoo symbol is known for ", f$epic, ": type one (e.g. BZ=F for Brent).")
          yb <- cc_yahoo_bars(yahoo_fn, ysym, res, hist_d); mid <- mean(c(f$bid, f$offer)); yshift <- if (is.finite(mid)) mid - utils::tail(yb$close, 1) else 0
          b <- yb; b[c("open", "high", "low", "close")] <- b[c("open", "high", "low", "close")] + yshift
          note(sprintf("Yahoo %s candles, shifted by %+.3f so the last close matches Capital.com's price now: patterns are found on Yahoo's shape, orders use Capital.com's prices.", ysym, yshift), "message") }
        else b <- fetch_bars(f$epic, res, from, to)
        if (length(attr(b, "refused"))) note(sprintf("Capital.com did not accept part of the date range; %d candles were read (from %s UK).", nrow(b), format(min(b$time), "%d/%m %H:%M", tz = "Europe/London")), "warning")
        if (nrow(b) < 60) stop("Capital.com returned only ", nrow(b), " candles for this market and candle size.")
        dly <- tryCatch(cc_prices_to_bars(client$prices(f$epic, "DAY", max = 15)), error = function(e) NULL); daily_last(dly)
        if (nrow(b) < 60) stop("Only ", nrow(b), " candles were read.")
        setProgress(0.3); sf <- max(1L, nrow(b) - as.integer(round(win_h * 60 / mins)) + 1L)
        sc <- cc_scan(b, mins, list(adx_trend = input$s_adx_t, adx_range = input$s_adx_r, horizon = max(4L, as.integer(round(tr_num0(input$s_hold, 10) * 60 / mins))),
                                    on_from = input$s_on_from, on_to = input$s_on_to, or_start = input$s_or_start, or_minutes = tr_num0(input$s_or_min, 60), groups = groups_sel()),
                      daily = dly, show_from = sf, progress = function(v) setProgress(0.3 + 0.6 * v))
        list(scan = sc, meta = list(epic = f$epic, name = f$name, res = res, mins = mins, window = win_h, bars = nrow(b), source = if (yahoo) sprintf("Yahoo %s (shifted %+.3f)", ysym, yshift) else "Capital.com", from = min(b$time), to = max(b$time), loaded_at = format(now_fn(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"))) },
        error = function(e) { note(conditionMessage(e), "error"); NULL }))
      if (is.null(out)) return(); scan(out$scan); scan_meta(out$meta)
      refresh_pick(out$scan); c_saved_msg(NULL)   # every pattern alive is ticked (drawn); untick any you do not want
      cat(sprintf("[C.C] %s %s (%s): %d candles, %d patterns alive, regime %s\n", f$epic, res, out$meta$source, out$meta$bars, nrow(out$scan$current_df), out$scan$regime)) }
    # ---- Trade Log ******** ------------------------------------------------------------------------------------
    tl_msg <- reactiveVal(NULL)
    tl_data <- reactive({ input$tl_refresh; trades(); bump(); tbl_r <- tryCatch(store$current("ranges"), error = function(e) NULL)
      lg <- cc_trade_log(trades(), tbl_r); if (is.null(lg)) return(NULL)
      if (!identical(input$tl_kind %||% "ALL", "ALL")) lg <- lg[lg$kind == input$tl_kind, , drop = FALSE]
      if (!identical(input$tl_purpose %||% "ALL", "ALL")) lg <- lg[lg$purpose == input$tl_purpose, , drop = FALSE]
      dd <- function(x) tryCatch(as.Date(x)[1], error = function(e) NA); a <- dd(input$tl_from); b <- dd(input$tl_to)
      if (isTRUE(!is.na(a))) lg <- lg[lg$date >= a, , drop = FALSE]; if (isTRUE(!is.na(b))) lg <- lg[lg$date <= b, , drop = FALSE]; lg })
    output$tl_table <- renderUI({ lg <- tl_data(); cy <- acct()$currency %||% "GBP"; tagList(cc_trade_log_report_html(cc_trade_log_report(lg), cy), cc_trade_log_html(lg, cc_trade_log_totals(lg), d = 3, ccy = cy)) })
    output$tl_msg <- renderUI({ x <- tl_msg(); if (is.null(x)) return(NULL); tags$div(style = sprintf("font-weight:700; margin:6px 0; color:%s;", if (isTRUE(x[[1]])) "#166534" else "#b45309"), x[[2]]) })
    output$tl_csv <- downloadHandler(filename = function() sprintf("trade_log_%s.csv", format(Sys.Date(), "%Y%m%d")), content = function(f) utils::write.csv(tl_data() %||% data.frame(), f, row.names = FALSE))
    observeEvent(input$tl_ranges, { lg <- cc_trade_log(trades(), NULL); if (is.null(lg)) { tl_msg(list(FALSE, "No deals saved yet.")); return() }
      have <- tryCatch(store$current("ranges"), error = function(e) NULL); t <- trades(); ep <- t$epic[match(lg$trade_id, t$trade_id)]
      need <- unique(data.frame(epic = ep, day = lg$date, stringsAsFactors = FALSE)); need <- need[!is.na(need$epic) & nzchar(need$epic), , drop = FALSE]
      if (!is.null(have) && NROW(have)) need <- need[!paste(need$epic, need$day) %in% paste(have$epic, as.Date(have$range_date)), , drop = FALSE]
      if (!nrow(need)) { tl_msg(list(TRUE, "Every day in the log already has its overnight range.")); return() }
      if (is.null(client)) { tl_msg(list(FALSE, "Connect Capital.com first.")); return() }
      fh <- tr_num0(input$tl_rh_from, 22); th <- tr_num0(input$tl_rh_to, 6); done <- 0L; miss <- character(0)
      withProgress(message = "Reading the overnight ranges from Capital.com...", value = 0, for (i in seq_len(nrow(need))) { e <- need$epic[i]; dy <- as.Date(need$day[i]); incProgress(1 / nrow(need))
        r <- tryCatch({ b <- cc_fetch_bars(client, e, "MINUTE_15", as.POSIXct(sprintf("%s %02d:00:00", format(dy - 1), fh), tz = "Europe/London") - 900, as.POSIXct(sprintf("%s %02d:00:00", format(dy), th), tz = "Europe/London") + 900)
                       cc_overnight_range(b, dy, fh, th) }, error = function(err) { cat("[C.C] range", e, format(dy), "failed:", conditionMessage(err), "\n"); NULL })
        if (is.null(r)) { miss <- c(miss, paste(e, format(dy))); next }
        store$write("ranges", data.frame(range_id = paste(e, format(dy), fh, th, sep = "_"), epic = e, range_date = dy, from_uk = sprintf("%02d:00", fh), to_uk = sprintf("%02d:00", th),
                                         low = r$low, high = r$high, range_pts = r$range_pts, n_candles = as.integer(r$n_candles), source = "Capital.com MINUTE_15", stringsAsFactors = FALSE)); done <- done + 1L })
      touch(); tl_msg(list(length(miss) == 0, sprintf("%d overnight range(s) saved to BigQuery (cc_ranges).%s", done, if (length(miss)) paste(" Not found on Capital.com:", paste(miss, collapse = ", ")) else ""))) })

    # ******** one step: chart & patterns -> scenarios (price now, your plan) -> the Claude API's analysis with today's Morning Sheet (and past trades if ticked)
    step <- function(v, m) tryCatch(setProgress(v, message = m), error = function(e) NULL)
    analyse_all <- function() { s0 <- scan(); step(0.1, "Step 1 of 4: reading Capital.com prices and finding patterns..."); do_load(); s1 <- scan(); if (is.null(s1) || identical(s1, s0)) return()
      if (!isTRUE(input$c_auto)) return()
      step(0.4, "Step 2 of 4: working out the scenarios (prices, records, evidence)..."); do_build(); if (is.null(scen())) return()
      step(0.6, "Step 3 of 4: the Claude API is choosing the recommended trade..."); do_suggest()
      if (isTRUE(input$c_auto_read)) { step(0.85, "Step 4 of 4: the Claude API is reading the chart..."); do_reading() }
      step(1, "Analysis done.")
      note("Analysis done: chart, scenarios and the Claude API's recommendation (with today's Morning Sheet when there is one). Choose a scenario in B. Analyse & Place: the ticket fills itself.") }
    observeEvent(input$c_load, withProgress(message = "Analysing: chart, patterns, scenarios and the Claude API...", value = 0.2, analyse_all()))
    # one checkbox per pattern alive, numbered as on the chart, with its bias colour, status and record; all ticked on load
    chosen <- reactiveVal(character(0))
    refresh_pick <- function(sc, first = FALSE, all = TRUE) chosen(if (nrow(sc$current_df)) sc$current_df$key else character(0))
    output$c_boxes <- renderUI({ s <- scan(); if (is.null(s)) return(tags$div(style = "font-size:12px; color:#64748b;", "Load the chart first."))
      cd <- s$current_df; if (!nrow(cd)) return(tags$div(style = "font-size:12px; color:#64748b;", "No pattern alive at the last candle."))
      lab <- lapply(seq_len(nrow(cd)), function(k) { col <- cc_bias_col(cd$bias[k])
        tags$span(tags$span(style = sprintf("display:inline-block; min-width:74px; font-weight:800; color:#fff; background:%s; border-radius:4px; padding:0 5px; margin-right:6px; text-align:center;",
                                     if (cd$strength[k] >= 60) "#15803d" else if (cd$strength[k] >= 45) "#ca8a04" else "#94a3b8"), sprintf("Strength %d", cd$strength[k])),
                  tags$b(style = sprintf("color:%s;", col), sprintf("%d. %s", k, cd$label[k])),
                  tags$span(style = "color:#475569;", sprintf(" | %s | %s | Step %d%s%s", cd$bias[k], cd$status[k], cd$step[k], if (cd$in_regime[k]) "" else " | outside regime",
                    if (cd$hist_n[k] >= 1) sprintf(" | target first %s%%, n=%d", ifelse(is.finite(cd$hist_win[k]), round(cd$hist_win[k]), "-"), cd$hist_n[k]) else ""))) })
      tagList(tags$div(style = "font-size:11.5px; color:#64748b; margin-bottom:3px;", "Strongest first. Strength 0-100 = measured record on this market (small samples pulled towards 50%), expectancy in R, in regime or not, status. Context rows with no side stay at 50 or below."),
      checkboxGroupInput(session$ns("c_pick"), NULL, choiceNames = lab, choiceValues = cd$key, selected = isolate(chosen()), width = "100%")) })
    observeEvent(input$c_pick, chosen(input$c_pick %||% character(0)), ignoreNULL = FALSE, ignoreInit = TRUE)
    observeEvent(input$c_all, { s <- scan(); if (is.null(s)) return(); chosen(s$current_df$key); updateCheckboxGroupInput(session, "c_pick", selected = s$current_df$key) })
    observeEvent(input$c_none, { chosen(character(0)); updateCheckboxGroupInput(session, "c_pick", selected = character(0)) })
    picks <- reactive({ s <- scan(); if (is.null(s)) return(list()); ks <- chosen()
      Filter(Negate(is.null), lapply(which(s$current_df$key %in% ks), function(i) { k <- s$current_df$key[i]; o <- Filter(function(z) z$key == k, s$current)
        if (length(o)) { o <- o[[1]]; o$num <- i; o } else NULL })) })   # num = its number in the list, the same on the chart
    pick <- reactive({ p <- picks(); if (length(p)) p[[1]] else NULL })
    fmt_t <- function(x) if (length(x) && !all(is.na(x))) format(as.POSIXct(x[1], tz = "UTC"), "%d/%m %H:%M", tz = "Europe/London") else "?"   # *********
    output$c_info <- renderUI({ s <- scan(); m <- scan_meta(); if (is.null(s)) return(cc_rec_note("Press 'Analyse: chart, patterns, scenarios & Claude'."))
      col <- switch(s$regime, TREND = "#1d4ed8", RANGE = "#a16207", "#475569")
      tagList(cc_rec_note(sprintf("%s: %d candles of %s from %s to %s UK (the last %s shown; the rest is warm-up and history for the records).", m$name %||% m$epic %||% "", as.integer(m$bars %||% NROW(s$bars)), paste(names(cc_candles)[cc_candles %in% m$res], collapse = ""),
                                  fmt_t(m$from), fmt_t(m$to), paste(names(cc_windows)[cc_windows %in% m$window], collapse = "") %||% "")),
        tags$div(style = sprintf("border-left:4px solid %s; background:#fff; padding:6px 10px; margin-bottom:6px; font-size:13px;", col),
          tags$b(sprintf("Regime: %s", s$regime)), sprintf(" (ADX(14) %s; trend at or above %s, range at or below %s). ", cc_fmt(s$adx, 1), input$s_adx_t, input$s_adx_r),
          if (s$regime == "MIXED") "Between your thresholds: by your plan, no trend and no range trade. " else "", s$tally$text)) })
    output$c_pick_note <- renderUI({ ps <- picks(); if (!length(ps)) return(NULL)
      tags$div(style = "font-size:12.5px; margin:4px 0 6px 0; display:flex; flex-wrap:wrap; gap:8px;", lapply(seq_along(ps), function(k) { p <- ps[[k]]; r <- cc_cat_row(p$key); col <- cc_bias_col(r$bias)
        tags$div(style = sprintf("flex:1 1 300px; border-left:4px solid %s; background:#fff; padding:4px 8px;", col),
          tags$b(style = sprintf("color:%s;", col), sprintf("%d. %s", k, r$label)), sprintf(" [Step %d, %s, %s]. ", r$step, r$bias, p$status), p$note, ".",
          tags$div(sprintf("Cancels beyond %s%s | target %s", cc_fmt(p$invalid, 3), if (isTRUE(p$atr_default)) " (ATR template)" else "", cc_fmt(p$target, 3))),
          tags$div(style = "color:#64748b;", tags$b("Rule: "), r$rule)) })) })
    output$c_chart <- plotly::renderPlotly({ s <- scan(); if (is.null(s)) return(plotly::plotly_empty(type = "scatter", mode = "markers"))
      m <- scan_meta(); g <- cc_chart(s, picks(), title = chart_title(), panel = input$c_panel %||% "auto", show_levels = isTRUE(input$c_levels %||% TRUE))
      pf <- prof(); if (is.null(pf)) return(g)   # ** profile levels as dotted lines
      lv <- c(POC = pf$poc, VAH = pf$vah, VAL = pf$val, `IB high` = pf$ib_hi, `IB low` = pf$ib_lo); lv <- lv[is.finite(lv)]
      x0 <- min(s$ctx$b$time[s$show_from:s$n]); x1 <- max(s$ctx$b$time)
      new <- lapply(names(lv), function(k) list(type = "line", xref = "x", yref = "y", x0 = x0, x1 = x1, y0 = lv[[k]], y1 = lv[[k]], line = list(dash = "dot", width = 1, color = if (startsWith(k, "IB")) "#0369a1" else "#7c3aed")))
      lab <- lapply(names(lv), function(k) list(x = x1, y = lv[[k]], xref = "x", yref = "y", text = k, showarrow = FALSE, xanchor = "left", font = list(size = 10, color = "#7c3aed")))
      g$x$layout$shapes <- c(g$x$layout$shapes, new); g$x$layout$annotations <- c(g$x$layout$annotations, lab)
      g })
    chart_title <- function() { m <- scan_meta(); sprintf("%s, %s candles (Capital.com mid prices)%s", m$name %||% m$epic, names(cc_candles)[cc_candles == m$res],
                                                          if (isTRUE(m$restored)) sprintf(" | saved scan of %s UK", format(m$to, "%d/%m %H:%M", tz = "Europe/London")) else "") }
    # ---- save / reopen / download the scan
    c_saved_msg <- reactiveVal(NULL); daily_last <- reactiveVal(NULL)
    scan_settings <- function() list(adx_trend = input$s_adx_t, adx_range = input$s_adx_r, horizon = max(4L, as.integer(round(tr_num0(input$s_hold, 10) * 60 / (scan_meta()$mins %||% 15)))),
                                     on_from = input$s_on_from, on_to = input$s_on_to, or_start = input$s_or_start, or_minutes = tr_num0(input$s_or_min, 60), groups = groups_sel())
    payload <- function() { s <- scan(); m <- scan_meta(); cc_scan_payload(s, m[setdiff(names(m), "restored")], if (isTRUE(m$restored)) m$settings else scan_settings(), daily_last()) }
    save_scan <- function(trade_id = NA_character_, note = "") { s <- scan(); m <- scan_meta(); if (is.null(s)) return(NA_character_); id <- cc_id("SC"); pl <- payload(); pl$note <- note
      cr <- claude_read(); if (!is.null(cr) && identical(cr$epic %||% m$epic, m$epic) && !is.na(cr$saved$id %||% NA)) pl$reading_id <- cr$saved$id   # ******** the Claude reading of this chart travels with the scan
      cur <- s$current_df[, intersect(names(s$current_df), c("key", "label", "step", "bias", "status", "dir", "entry", "invalid", "target", "in_regime", "candles_ago", "hist_n", "hist_win", "hist_exp_r", "note"))]
      w <- store$write("scans", data.frame(scan_id = id, trade_id = trade_id, epic = m$epic, resolution = m$res, n_candles = s$n, last_candle_utc = max(s$ctx$b$time), regime = s$regime, adx = s$adx,
                                          current_json = cc_json(cur), bars_json = cc_json(pl)))
      cat(sprintf("[C.C] scan %s saved (%s): %d candles, %d patterns\n", id, w, s$n, nrow(s$current_df))); touch(); attr(id, "where") <- w; id }
    observeEvent(input$c_save, withProgress(message = "Saving the scan to BigQuery...", value = 0.3, { if (is.null(scan())) { note("Load a chart first.", "warning"); return() }
      id <- tryCatch(save_scan(note = input$c_save_note %||% ""), error = function(e) { c_saved_msg(list(FALSE, conditionMessage(e))); NULL })
      if (!is.null(id)) c_saved_msg(list(TRUE, sprintf("Saved as %s (%s) at %s UK.", id, attr(id, "where"), format(now_fn(), "%H:%M:%S", tz = "Europe/London")))) }))
    output$c_save_out <- renderUI({ m <- c_saved_msg(); if (is.null(m)) return(NULL); tags$div(style = sprintf("font-weight:700; color:%s;", if (m[[1]]) "#166534" else "#b91c1c"), m[[2]]) })
    observe({ x <- tbl("scans"); if (!nrow(x)) { updateSelectInput(session, "c_saved", choices = c("(none yet)" = "")); return() }
      x <- x[order(x$saved_at, decreasing = TRUE), , drop = FALSE]
      updateSelectInput(session, "c_saved", choices = setNames(x$scan_id, sprintf("%s | %s %s | last candle %s UK | %s, %d patterns%s", format(x$saved_at, "%d/%m %H:%M", tz = "Europe/London"), x$epic, x$resolution,
        format(x$last_candle_utc, "%d/%m %H:%M", tz = "Europe/London"), x$regime, vapply(x$current_json, function(j) tryCatch(NROW(jsonlite::fromJSON(j)), error = function(e) 0L), 0L),
        ifelse(is.na(x$trade_id), "", paste(" | trade", x$trade_id))))) })
    observeEvent(input$c_open, withProgress(message = "Reading the saved scan from BigQuery...", value = 0.3, { r <- store$full_row("scans", input$c_saved %||% ""); if (!nrow(r)) return()
      if (is.na(r$bars_json[1]) || !nzchar(r$bars_json[1])) { note("The candles of this saved scan could not be read from BigQuery (see the log).", "error"); return() }
      out <- withProgress(message = "Redrawing the saved scan...", value = 0.5, tryCatch(cc_scan_restore(r$bars_json[1]), error = function(e) { note(conditionMessage(e), "error"); NULL }))
      if (is.null(out)) return(); m <- out$meta; m$restored <- TRUE; m$settings <- out$saved$settings; m$to <- max(out$scan$ctx$b$time)
      scan(out$scan); scan_meta(m); refresh_pick(out$scan, all = TRUE)
      rid <- tryCatch(jsonlite::fromJSON(r$bars_json[1])$reading_id, error = function(e) NULL)   # ******** bring back its Claude reading too
      claude_read(if (length(rid) && !is.na(rid)) tryCatch({ cr <- tbl("claude_readings"); cr <- cr[cr$reading_id == rid, , drop = FALSE]
        if (!nrow(cr)) NULL else { o <- cc_claude_parse(cr$reply_text[1], out$scan); o$course <- cc_course_parse(cr$reply_text[1]); o$course_facts <- tryCatch(jsonlite::fromJSON(cr$facts_json[1], simplifyVector = FALSE), error = function(e) list())
          o$saved <- list(id = rid, where = "bigquery (reopened)"); o$epic <- m$epic; o } }, error = function(e) NULL) else NULL)
      c_saved_msg(list(TRUE, sprintf("Showing saved scan %s exactly as saved%s (view only: 'Analyse' brings back live prices).", r$scan_id[1], if (!is.null(claude_read())) ", with its Claude reading" else ""))) }))
    dl_name <- function(what, ext) { m <- scan_meta(); sprintf("cc_scan_%s_%s_%s_%s.%s", m$epic %||% "market", m$res %||% "", format(m$to %||% Sys.time(), "%Y%m%d_%H%M", tz = "Europe/London"), what, ext) }
    output$c_dl_pat <- downloadHandler(filename = function() dl_name("patterns", "csv"), content = function(f) { s <- scan(); req(s)
      d <- s$current_df; d$label <- d$label; utils::write.csv(d, f, row.names = FALSE) })
    output$c_dl_bars <- downloadHandler(filename = function() dl_name("candles_indicators", "csv"), content = function(f) { s <- scan(); req(s); ix <- s$show_from:s$n
      utils::write.csv(cbind(time_utc = format(s$ctx$b$time[ix], "%Y-%m-%d %H:%M"), time_uk = format(s$ctx$b$time[ix], "%Y-%m-%d %H:%M", tz = "Europe/London"),
                             s$ctx$b[ix, c("open", "high", "low", "close")], s$ctx$ind[ix, ]), f, row.names = FALSE) })
    output$c_dl_json <- downloadHandler(filename = function() dl_name("scan", "json"), content = function(f) { req(scan()); writeLines(cc_json(payload()), f) })
    output$c_dl_html <- downloadHandler(filename = function() dl_name("chart", "html"), content = function(f) { s <- scan(); req(s)
      w <- cc_chart(s, picks(), title = chart_title(), panel = input$c_panel %||% "auto", show_levels = isTRUE(input$c_levels %||% TRUE))
      ok <- tryCatch({ htmlwidgets::saveWidget(w, f, selfcontained = TRUE); TRUE }, error = function(e) FALSE)
      if (!ok) { d <- tempfile(); dir.create(d); htmlwidgets::saveWidget(w, file.path(d, "chart.html"), selfcontained = FALSE); file.copy(file.path(d, "chart.html"), f, overwrite = TRUE) } })
    score_df <- reactive({ s <- scan(); if (is.null(s)) return(NULL); f <- tryCatch(mkt(), error = function(e) NULL)
      sp <- if (is.null(f)) 0 else { v <- suppressWarnings(as.numeric(f$offer - f$bid)); if (isTRUE(is.finite(v) && v > 0)) v else 0 }
      tryCatch(cc_score_setups(s, sp), error = function(e) { cat("[C.C] set-up forecast:", conditionMessage(e), "\n"); NULL }) })
    output$c_score <- save_renderDT({ d <- score_df(); if (is.null(d) || !nrow(d)) return(DT::datatable(data.frame(Note = "No live set-up with entry, stop and target to score."), rownames = FALSE, options = list(dom = "t")))
      pc <- function(x) ifelse(is.finite(x), sprintf("%.0f%%", 100 * x), "-")
      DT::datatable(data.frame(`Set-up` = d$label, Side = ifelse(d$dir > 0, "BUY", "SELL"), Forecast = pc(d$p), Range = ifelse(is.finite(d$p), sprintf("%s-%s", pc(d$lo), pc(d$hi)), "-"),
        `Past rate` = pc(d$base), `Break-even (with spread)` = pc(d$be), Verdict = d$verdict, `Model trusted` = pc(d$trust),
        `Skill on unseen cases` = ifelse(is.finite(d$skill), sprintf("%+.2f (n=%d)", d$skill, d$n_oos), "-"), `Cases used` = sprintf("%d of %s", d$n, d$pool), `Calibration (unseen)` = d$calib, check.names = FALSE),
        rownames = FALSE, options = list(dom = "t", scrollX = TRUE, pageLength = 50)) })
    output$c_active <- save_renderDT({ s <- scan(); if (is.null(s) || !nrow(s$current_df)) return(DT::datatable(data.frame(Note = "No pattern alive at the last candle."), rownames = FALSE, options = list(dom = "t")))
      d <- s$current_df
      x <- data.frame(Step = d$step, Pattern = d$label, Bias = d$bias, Status = d$status, `Candles ago` = d$candles_ago, `In regime` = ifelse(d$in_regime, "yes", "no"),
                      `Cancels beyond` = round(d$invalid, 4), Target = round(d$target, 4), `ATR template` = ifelse(d$atr_default, "yes", ""),
                      `Record n` = d$hist_n, `Target first %` = round(d$hist_win), `Expectancy R` = round(d$hist_exp_r, 2), Note = d$note, check.names = FALSE)
      DT::datatable(x, rownames = FALSE, options = list(pageLength = 25, scrollX = TRUE, dom = "tp")) })
    cov <- reactive({ s <- scan(); if (is.null(s)) NULL else cc_coverage(s) })
    output$c_cov <- save_renderDT({ x <- cov(); if (is.null(x)) return(NULL); DT::datatable(x, rownames = FALSE, options = list(pageLength = 20, scrollX = TRUE)) })
    output$c_cov_dl <- downloadHandler(filename = function() sprintf("cc_pattern_coverage_%s.csv", format(Sys.Date())), content = function(f) utils::write.csv(cov(), f, row.names = FALSE))
    claude_read <- reactiveVal(NULL)
    # ***** save everything Claude generates to BigQuery (or queue it until BigQuery is connected)
    save_reading <- function(r, s, m, tx) tryCatch({ rid <- cc_id("CR"); ck <- r$checks; ad <- r$additions; cs <- r$course %||% data.frame(id = character()); cf <- r$course_facts %||% list()
      vc <- tolower(ck$verdict %||% character(0))
      store$write("claude_readings", data.frame(reading_id = rid, source = "app", trade_id = NA_character_, epic = m$epic, market_name = m$name %||% m$epic, resolution = m$res,
        last_candle_utc = max(s$ctx$b$time), last_close = s$ctx$c[s$ctx$n], checks_ticked = paste(names(cf), collapse = ","), n_agree = sum(vc == "agree"), n_doubt = sum(vc == "doubt"),
        n_disagree = sum(vc == "disagree"), n_added = nrow(ad), n_refused = as.integer(r$refused %||% 0L), n_course = nrow(cs), reply_text = tx %||% "", facts_json = cc_json(cf), note = "", stringsAsFactors = FALSE))
      L <- list(); add <- function(...) L[[length(L) + 1]] <<- data.frame(..., stringsAsFactors = FALSE)
      for (k in seq_len(nrow(ck))) add(section = "FINDING", item_key = ck$key[k], item_label = cc_catalog$label[match(ck$key[k], cc_catalog$key)] %||% ck$key[k], week = NA, topic = NA, r_values = NA,
                                       verdict = ck$verdict[k], note = ck$reason[k], bias = NA, cancel_level = NA_real_, target_level = NA_real_)
      for (k in seq_len(nrow(ad))) add(section = "CLAUDE_ONLY", item_key = ad$key[k], item_label = ad$label[k], week = NA, topic = NA, r_values = NA, verdict = "not counted", note = ad$note[k],
                                       bias = ad$bias[k], cancel_level = as.numeric(ad$invalid[k]), target_level = as.numeric(ad$target[k]))
      for (id in names(cf)) { i <- match(id, cc_course_checks$id); j <- match(id, cs$id)
        add(section = "COURSE_CHECK", item_key = id, item_label = cc_course_checks$label[i], week = cc_course_checks$week[i], topic = cc_course_checks$topic[i],
            r_values = if (nzchar(cf[[id]])) cf[[id]] else "not available", verdict = if (is.na(j)) "no answer" else cs$verdict[j], note = if (is.na(j)) "" else cs$note[j], bias = NA, cancel_level = NA_real_, target_level = NA_real_) }
      if (length(L)) { x <- do.call(rbind, L); x$line_id <- paste0(rid, "_", sprintf("%03d", seq_len(nrow(x)))); x$reading_id <- rid; x$line_no <- seq_len(nrow(x)); w <- store$write("claude_reading_lines", x) } else w <- "none"
      cat(sprintf("[C.C] Claude reading %s saved (%d lines, %s)\n", rid, length(L), w)); list(id = rid, where = w) }, error = function(e) { cat("[C.C] Claude reading NOT saved:", conditionMessage(e), "\n"); list(id = NA, where = paste("not saved:", conditionMessage(e))) })
    save_scenarios <- function(sc, type) tryCatch({ if (is.null(sc) || !nrow(sc)) return(invisible()); bid <- cc_id("SB"); f <- mkt()
      g <- function(k) if (k %in% names(sc)) sc[[k]] else rep(NA, nrow(sc))
      store$write("scenarios", data.frame(row_id = paste0(bid, "_", seq_len(nrow(sc))), build_id = bid, build_type = type, epic = f$epic %||% NA_character_, source = g("source"), scenario_id = g("id"),
        side = g("side"), entry = g("entry"), stop = g("stop"), target = g("target"), rrr = g("rrr"), size = suppressWarnings(as.numeric(g("size"))), risk_account = g("risk_acc"), reward_account = g("reward_acc"),
        blocked = g("blocked"), plan = g("plan"), checks = g("checks"), trend = paste(g("htf_d"), g("htf_h4"), g("htf_phase"), sep = " / "), confluence = g("confl"), news = g("news"),
        claude_p = g("claude_p"), meas_p = g("meas_p"), note = g("note"), be_pct = g("be_pct"), setup_p = g("setup_p"), setup_n = g("setup_n"), evidence = g("evidence"), score = g("score"), chance = g("chance"), score_why = g("score_why"), stringsAsFactors = FALSE)) }, error = function(e) cat("[C.C] scenarios NOT saved:", conditionMessage(e), "\n"))
    observeEvent(input$c_course_all, updateCheckboxGroupInput(session, "c_course", selected = cc_course_checks$id))
    observeEvent(input$c_course_none, updateCheckboxGroupInput(session, "c_course", selected = character()))
    observeEvent(input$c_course, { if (!course_loaded()) return(); store$write("settings", data.frame(setting_key = "rec_c_course", setting_value = paste(input$c_course %||% character(0), collapse = ","), stringsAsFactors = FALSE)) }, ignoreInit = TRUE, ignoreNULL = FALSE)
    # *** facts for each ticked course check, all computed in R
    course_facts <- function(s, m) { ids <- input$c_course; if (!length(ids)) return(list()); ctx <- s$ctx; n <- ctx$n; d <- ctx$ind; f4 <- function(x) if (length(x) && is.finite(x)) format(round(x, 4)) else "NA"
      cur <- s$current_df; dirs <- if (!is.null(cur) && nrow(cur)) unique(na.omit(cc_dir_of(cc_catalog$bias[match(cur$key, cc_catalog$key)]))) else integer()
      one <- function(id) tryCatch(switch(id,
        htf = { t <- htf(m$epic); sprintf("daily trend %s, 4-hour trend %s, Dow phase / market cycle %s", t$d, t$h4, t$phase) },
        ind = { osc <- paste0(cc_stoch_text(ctx), "; ", cc_divergence(ctx)); ob <- if (!is.null(ctx$b$volume) && any(is.finite(ctx$b$volume))) { o <- TTR::OBV(ctx$c, ctx$b$volume); sprintf("OBV change over 20 candles %+.0f", o[n] - o[max(1, n - 20)]) } else "OBV: no volume"
          sprintf("close %s; EMA20 %s, EMA50 %s, EMA200 %s; RSI14 %s; MACD hist %s; Bollinger %s / %s / %s (width %s); %s", f4(ctx$c[n]), f4(d$ema20[n]), f4(d$ema50[n]), f4(d$ema200[n]), f4(d$rsi[n]), f4(d$macd_hist[n]), f4(d$bb_dn[n]), f4(d$bb_mid[n]), f4(d$bb_up[n]), f4(d$bb_width[n]), ob) |> paste0("; ", osc) },
        adx = { sar <- tryCatch(as.numeric(TTR::SAR(cbind(ctx$h, ctx$l)))[n], error = function(e) NA)
          sprintf("ADX14 %s (3 candles ago %s), DI+ %s, DI- %s; Parabolic SAR %s (%s the price)", f4(d$adx[n]), f4(d$adx[max(1, n - 3)]), f4(d$di_p[n]), f4(d$di_n[n]), f4(sar), if (is.finite(sar) && sar < ctx$c[n]) "below" else "above") },
        prof = { p <- prof(); if (is.null(p)) "" else sprintf("previous session POC %s, value area %s to %s (%s); initial balance today %s to %s", f4(p$poc), f4(p$val), f4(p$vah), p$source, f4(p$ib_lo), f4(p$ib_hi)) },
        filt = { fr <- tr_num0(input$s_pl_filt_atr, 0.1); k <- tr_num0(input$s_pl_filt_n, 1)
          if (is.null(cur) || !nrow(cur) || !"level" %in% names(cur)) "no breakout level among the patterns" else {
            x <- cur[is.finite(cur$level), , drop = FALSE]; if (!nrow(x)) "no breakout level among the patterns" else
            paste(sprintf("%s level %s: %s (filter %s ATR, %s candle(s))", x$key, f4(x$level), vapply(seq_len(nrow(x)), function(i) { v <- cc_break_filter(ctx, x$level[i], cc_dir_of(cc_catalog$bias[match(x$key[i], cc_catalog$key)]), fr, k); if (is.na(v)) "n/a" else if (v) "passes" else "fails" }, ""), fr, k), collapse = "; ") } },
        strat = { k <- if (is.null(cur)) character() else intersect(cur$key, cc_course_keys); if (length(k)) paste("course set-ups alive now:", paste(k, collapse = ", ")) else "no course set-up (Pivot Point Bounce, Holy Grail, Straddle, opening range) alive now" },
        news = cc_news_line(news()),
        rel = { r <- related(); v <- relv(); if (is.null(r) || !nrow(r)) "" else paste0(paste(sprintf("%s move %s%%, correlation %s", r$epic, ifelse(is.finite(r$move), sprintf("%+.2f", r$move), "NA"), ifelse(is.finite(r$corr), sprintf("%.2f", r$corr), "NA")), collapse = "; "),
          if (is.null(v)) "" else paste0("; relative value vs ", v$epic, ": ", v$text)) },
        plan = { st <- if (length(input$s_pl_setups)) paste(names(cc_setup_choices)[match(input$s_pl_setups, cc_setup_choices)], collapse = ", ") else "any"
          rl <- plan_rules(); sprintf("set-ups allowed: %s; minimum R:R %s; session %s-%s UK; plan points: %s", st, input$s_minrrr, input$s_pl_from %||% "-", input$s_pl_to %||% "-", if (any(nzchar(rl))) paste(rl[nzchar(rl)], collapse = " / ") else "not set") },
        r5 = { r <- r5(); if (is.null(r)) "" else paste0(r$text, sprintf(" (minor %s, base %s, major %s candles)", r$minor, r$base, r$major)) },
        sr = { px <- ctx$c[n]; d <- tryCatch(srl(), error = function(e) NULL); fb <- tryCatch(cc_fib_text(fibl(), px), error = function(e) paste("not worked out:", conditionMessage(e)))
          paste0(if (is.null(d)) "daily candles not available for support / resistance and pivots" else paste0(cc_sr_near(d, px), "; ", paste(sprintf("%s %s", d$level, f4(d$price)), collapse = ", ")), "; Fibonacci: ", fb) },
        cand = cc_pattern_topics(cur),
        risk = { r <- risk_tbl(); if (is.null(r)) "ticket not filled (needs the stop and the size)" else cc_risk_text(r) },
        trader = { tr <- trades(); a <- attitude(); b <- cc_bias_checks(tr); sc <- if (is.null(a)) NULL else tryCatch(cc_attitude_score(jsonlite::fromJSON(utils::tail(a$response_json, 1))$answers), error = function(e) NULL)
          sprintf("mood now %s/5 (1 very poor, 3 neutral, 5 very good), confidence %s/5; losses in a row today %d; biases flagged: %s; attitude survey %s", input$o_mood %||% "-", input$o_conf %||% "-", cc_losses_in_row(tr, now_fn()),
                  if (is.null(b)) "not enough trades" else { y <- b$bias[b$flag == "yes"]; if (length(y)) paste(y, collapse = ", ") else "none" }, if (is.null(sc)) "not answered" else sprintf("%d%% (%s)", sc$pct, sc$band)) },
        record = { b <- bt(); if (is.null(b) || is.null(cur) || !nrow(cur)) "" else { x <- b[b$key %in% cur$key, , drop = FALSE]; if (!nrow(x)) "no measured case of these patterns on this market"
          else paste(sprintf("%s: %d cases, win %.0f%%, expectancy %+.2fR", x$key, x$n, as.numeric(x$win_pct), x$exp_r), collapse = "; ") } },
        ""), error = function(e) "")
      out <- lapply(ids, one); names(out) <- ids; out }
    do_reading <- function() { s <- scan(); m <- scan_meta(); if (is.null(s)) { note("Load the chart first.", "warning"); return() }
      cat("[C.C] Claude second reading with", length(input$c_course), "course check(s)\n")
      r <- withProgress(message = "Claude is reading the same candles...", value = 0.5, tryCatch({
        cf <- course_facts(s, m); res <- vision_fn(paste0(cc_claude_prompt(s, m$name %||% m$epic, names(cc_candles)[cc_candles == m$res]), cc_course_prompt(cf), { f0 <- mkt() %||% list(); tryCatch(paste0("\n", cc_profile_prompt(cc_market_profile(m$epic, m$name, f0$type, f0$currency), cc_hours_text(f0$hours, now_fn()))), error = function(e) "") })); tx <- if (is.list(res)) res$text else res
        out <- cc_claude_parse(tx, s); out$course <- cc_course_parse(tx); out$course_facts <- cf; out$saved <- save_reading(out, s, m, tx); out$epic <- m$epic; out },
        error = function(e) { cat("[C.C] Claude reading failed:", conditionMessage(e), "\n"); note(conditionMessage(e), "error"); NULL })); claude_read(r) }
    observeEvent(input$c_claude, withProgress(message = "The Claude API is reading the chart...", value = 0.2, do_reading()))
    output$c_claude_out <- renderUI({ r <- claude_read(); if (is.null(r)) return(NULL)
      tagList(
        if (nrow(r$checks)) tags$div(tags$b("On the rule findings:"), tags$ul(lapply(seq_len(nrow(r$checks)), function(k) tags$li(sprintf("%s: %s. %s", r$checks$key[k], r$checks$verdict[k], r$checks$reason[k]))))),
        tags$div(style = "margin-top:4px;", tags$b("Claude only (not confirmed by the rules, not counted):"),
          if (nrow(r$additions)) tags$ul(lapply(seq_len(nrow(r$additions)), function(k) tags$li(sprintf("%s (%s): %s. Cancels beyond %s, target %s.", r$additions$label[k], r$additions$bias[k], r$additions$note[k],
                                                                                                           cc_fmt(r$additions$invalid[k], 3), cc_fmt(r$additions$target[k], 3))))) else " none."),
        tags$div(style = sprintf("font-weight:700; color:%s;", if (isTRUE(r$saved$where %in% c("bigquery"))) "#166534" else "#b45309"),
          if (identical(r$saved$where, "bigquery")) sprintf("Saved to BigQuery (cc_claude_readings / cc_claude_reading_lines, reading %s). *****", r$saved$id)
          else if (identical(r$saved$where, "pending")) sprintf("Kept as reading %s; it is uploaded to BigQuery when BigQuery is connected. *****", r$saved$id) else paste("Reading", r$saved$where %||% "not saved")),
        if (r$refused) tags$div(style = "color:#b45309;", sprintf("%d addition(s) refused: not in the last 10 candles, not in the catalogue, or a stop / target on the wrong side.", r$refused)),
        if (length(r$course_facts)) { cs <- r$course %||% data.frame(id = character()); ids <- names(r$course_facts)
          tags$div(style = "margin-top:6px;", tags$b("Course checks ***"), tags$table(class = "table table-condensed", style = "font-size:13px;",
            tags$tr(tags$th("Check"), tags$th("Week and topic"), tags$th("R values"), tags$th("Claude")),
            lapply(ids, function(id) { k <- match(id, cc_course_checks$id); j <- match(id, cs$id); v <- if (is.na(j)) "" else cs$verdict[j]
              tags$tr(tags$td(cc_course_checks$label[k]), tags$td(paste(cc_course_checks$week[k], "\u00b7", cc_course_checks$topic[k])), tags$td(style = "font-size:12px;", if (nzchar(r$course_facts[[id]])) r$course_facts[[id]] else "not available"),
                      tags$td(style = switch(v, supports = "color:#166534;", against = "color:#b91c1c;", ""), if (is.na(j)) "no answer" else paste0(v, ": ", cs$note[j]))) }))) }) })

    # ---- plan: money, scenarios, ticket ------------------------------------------------------------------------
    open_risk <- reactive({ t <- trades(); if (is.null(t) || !nrow(t)) return(0); o <- t[t$status %in% c("OPEN", "ORDER_WORKING"), , drop = FALSE]
      sum(o$risk_account, na.rm = TRUE) })
    output$p_money <- renderUI({ bump(); a <- acct(); f <- mkt()
      if (is.null(a)) return(tagList(cc_rec_note("Connect Capital.com and choose a market in B. Analyse & Place."), actionButton(session$ns("p_refresh"), "Read the account", icon = icon("rotate"))))
      fx <- if (is.null(f)) list(rate = NA, how = "choose a market") else fx_info(f$currency, a$currency); sz <- tr_num0(input$p_size, NA)
      vpp <- if (!is.null(f) && is.finite(sz)) cc_value_per_point(sz, f$lot_size) else NA
      tagList(tags$div(style = "display:flex; flex-wrap:wrap;",
        cc_rec_tile("Balance", cc_money(a$balance, a$currency), sprintf("account %s", a$account_id)), cc_rec_tile("Available", cc_money(a$available, a$currency), "for new margin"),
        cc_rec_tile("Open P/L", cc_money(a$profit_loss, a$currency), "as Capital.com shows it"), cc_rec_tile("Open risk (to stops)", cc_money(open_risk(), a$currency), "from your records"),
        cc_rec_tile("Market currency", if (is.null(f)) "—" else f$currency, if (is.null(f)) "" else fx$how),
        cc_rec_tile("1 point at your size", if (is.finite(vpp)) sprintf("%s = %s", cc_money(vpp, f$currency, 3), cc_money(vpp * fx$rate, a$currency, 3)) else "—", "size x lot size, then converted")),
        tags$div(actionButton(session$ns("p_refresh"), "Refresh balance", icon = icon("rotate")),
                 tags$span(style = "font-size:12px; color:#166534; margin-left:8px; font-weight:700;", sprintf("Read from Capital.com at %s UK", format(a$read_at, "%H:%M:%S", tz = "Europe/London"))))) })
    observeEvent(input$p_refresh, withProgress(message = "Reading the balance from Capital.com...", value = 0.3, { if (is.null(read_account())) note("The balance could not be read: is Capital.com connected?", "error") else note("Balance refreshed from Capital.com."); touch() }))
    edge_desk <- cc_edge_desk; environment(edge_desk) <- environment(); edge_desk()   # 22 Dec 2026: verdict bar, trade manager, I. Edge Lab, frozen rules (modules/edge_lab.R)
    if (is.null(session$userData$ml_ticket)) session$userData$ml_ticket <- reactiveVal(NULL)   # filled by H. Machine Learning ("Send this size to the ticket")
    output$p_size_help <- renderUI({ f <- mkt(); ml <- session$userData$ml_ticket()
      tagList(
        if (!is.null(f)) tags$div(style = "font-size:12px; color:#475569; margin-top:20px;", sprintf("Minimum %s. Units as Capital.com counts them for %s (lot size %s).", cc_fmt(f$min_size, 2), f$name %||% f$epic, cc_fmt(f$lot_size, 2))),
        if (!is.null(ml)) tags$div(style = "font-size:12px; margin-top:6px; padding:6px 8px; border:1px solid #16a34a; border-radius:8px; background:#f0fdf4;",
          tags$b(sprintf("Machine-learning size (%s, %s): risk %.2f%% of equity.", ml$side, format(ml$at, "%H:%M"), ml$risk)), " ", ml$why,
          tags$div(style = "margin-top:4px;", actionButton(session$ns("p_use_ml"), "Use the machine-learning size", icon = icon("robot"), class = "btn-xs btn-success")))) })
    # the scenarios' risk % was worked out for the size in box 2, and risk grows with size: size = box-2 size x ML risk / scenario risk
    observeEvent(input$p_use_ml, { ml <- session$userData$ml_ticket(); sc <- scen(); req(ml)
      k <- if (is.null(sc) || !length(input$p_pick)) NA_integer_ else match(input$p_pick[1], sc$id)
      if (is.na(k)) return(note("Work out the scenarios and choose one first; then use the machine-learning size.", "warning"))
      if (!identical(toupper(sc$side[k]), toupper(ml$side))) return(note(sprintf("The machine-learning size is for a %s; the scenario chosen is a %s.", ml$side, sc$side[k]), "warning"))
      base <- tr_num0(input$p_size, NA); rk <- suppressWarnings(as.numeric(sc$risk_pct[k]))
      if (!is.finite(base) || base <= 0 || !is.finite(rk) || rk <= 0) return(note("The scenario has no risk % to scale from: type a size in box 2 and work the scenarios out again.", "warning"))
      sz <- max(1, floor(base * ml$risk / rk))
      updateNumericInput(session, "p_size", value = sz)
      note(sprintf("Size set to %d (risk %.2f%% instead of %.2f%% at size %s). Press 'Work out the scenarios' again so the checks use it; nothing is sent until you send the deal.", sz, ml$risk, rk, format(base)), "message") })
    scen <- reactiveVal(NULL); scen_msg <- reactiveVal(NULL)
    # the minimum Reward:Risk for the scenarios and the ticket: box 2's value, which starts at your strategy's (Setup) and can be changed
    last_plan_rrr <- reactiveVal(NA_real_)
    observeEvent(input$s_minrrr, { v <- tr_num0(input$s_minrrr, NA); cur <- tr_num0(input$p_rrr, NA)
      if (is.finite(v) && (!is.finite(cur) || isTRUE(all.equal(cur, last_plan_rrr())) || isTRUE(all.equal(cur, 1.5)))) updateNumericInput(session, "p_rrr", value = v)
      last_plan_rrr(v) }, ignoreNULL = TRUE)
    rrr_min <- function() { v <- tr_num0(input$p_rrr, NA); if (is.finite(v) && v > 0) v else tr_num0(input$s_minrrr, NA) }
    # ******** minimum Reward:Risk per set-up (Setup); empty = the general minimum above
    setup_min <- function(code) vapply(code, function(k) { v <- tr_num0(input[[paste0("s_rr_", tolower(k %||% ""))]], NA); if (is.finite(v) && v > 0) v else rrr_min() }, 0, USE.NAMES = FALSE)
    hold_h <- function() { s <- scan(); m <- scan_meta()$mins %||% 15; if (is.null(s)) NA_real_ else s$ctx$horizon * m / 60 }
    # money, checks and the measured chance for a set of scenario rows (rule-based or Claude's)
    add_facts <- function(sc, f2, a, sz) { s <- scan(); d <- cc_px_decimals(f2); fx <- fx_info(f2$currency, a$currency)
      mrs <- setup_min(cc_scen_setup(sc))   # ******** target moved out to the set-up's own minimum R:R when needed (the stop is kept)
      for (k in seq_len(nrow(sc))) { dir <- if (sc$side[k] == "BUY") 1 else -1; rk <- abs(sc$entry[k] - sc$stop[k])
        if (is.finite(mrs[k]) && is.finite(rk) && rk > 0 && dir * (sc$target[k] - sc$entry[k]) < mrs[k] * rk - 1e-9) {
          sc$target[k] <- sc$entry[k] + dir * (mrs[k] * rk + 10^-d); sc$note[k] <- paste0(sc$note[k] %||% "", sprintf("; target moved to the %s minimum R:R %.2f ********", names(cc_setup_choices)[match(cc_scen_setup(sc[k, ]), cc_setup_choices)], mrs[k])) } }
      sc$entry <- cc_round_px(sc$entry, d); sc$stop <- cc_round_px(sc$stop, d); sc$target <- cc_round_px(sc$target, d)
      sc$now_px <- ifelse(sc$side == "BUY", f2$offer, f2$bid)
      szv <- if (isTRUE(is.finite(sz) && sz > 0)) rep(sz, nrow(sc)) else vapply(seq_len(nrow(sc)), function(k) cc_size_step(a$balance * tr_num0(input$s_risk, 0.25) / 100 / (abs(sc$entry[k] - sc$stop[k]) * (if (isTRUE(f2$lot_size > 0)) f2$lot_size else 1) * fx$rate), f2$size_step %||% NA, f2$min_size), 0)   # rounded down: never more than the plan's risk
      sc$size <- szv
      bud <- lapply(seq_len(nrow(sc)), function(k) cc_budget(sc$side[k], sc$entry[k], sc$stop[k], sc$target[k], szv[k], f2$lot_size, fx$rate, a$balance, a$available,
                                                            f2$margin_factor, f2$margin_unit, f2$offer - f2$bid, open_risk(), input$s_risk, input$s_cap, rrr_min(), f2$min_size, f2$min_stop_distance))
      g <- function(k) vapply(bud, function(b) as.numeric(b[[k]] %||% NA), 0)
      sc$risk_acc <- g("risk_account"); sc$reward_acc <- g("reward_account"); sc$risk_pct <- g("risk_pct"); sc$rrr <- g("rrr")
      sc$bal_stop <- g("balance_if_stop"); sc$bal_target <- g("balance_if_target"); sc$margin <- g("margin_account"); sc$size_plan <- g("size_for_plan")
      errs <- lapply(seq_len(nrow(sc)), function(k) { mr <- mrs[k]; e <- c(if (is.na(szv[k])) sprintf("The smallest deal here (%s) already risks more than your %s%% a trade.", cc_fmt(f2$min_size, 2), format(tr_num0(input$s_risk, 0.25))) else bud[[k]]$errors, cc_order_problems(sc$side[k], "MARKET", NA, sc$stop[k], sc$target[k], f2$bid, f2$offer, f2$min_stop_distance))
        if (is.finite(mr) && is.finite(sc$rrr[k]) && sc$rrr[k] < mr - 1e-6) e <- c(e, sprintf("R:R %.2f is below the minimum %.2f for this set-up.", sc$rrr[k], mr)); unique(e) })
      sc$checks <- vapply(seq_len(nrow(sc)), function(k) paste(c(errs[[k]], bud[[k]]$warnings), collapse = " "), ""); sc$blocked <- vapply(errs, function(e) length(e) > 0, TRUE)
      H <- if (!is.null(s)) s$ctx$horizon else 40L
      sprd <- { v <- suppressWarnings(as.numeric(f2$offer - f2$bid)); if (isTRUE(is.finite(v) && v > 0)) v else 0 }
      pr <- lapply(seq_len(nrow(sc)), function(k) if (is.null(s)) list(p = NA, n = 0L, undecided = NA) else
        cc_touch_prob(s$ctx$h, s$ctx$l, s$ctx$c, if (sc$side[k] == "BUY") 1 else -1, abs(sc$entry[k] - sc$stop[k]) - sprd, abs(sc$target[k] - sc$entry[k]) + sprd, H))   # ********** candles are mid prices: after the spread the stop is nearer and the target further
      sc$meas_p <- vapply(pr, function(x) as.numeric(x$p), 0); sc$meas_n <- vapply(pr, function(x) as.integer(x$n), 0L); sc$meas_und <- vapply(pr, function(x) as.numeric(x$undecided), 0)
      # ********** the set-up's own record (first pattern behind the scenario) and what it proves against break-even
      cd <- if (!is.null(s)) s$current_df else NULL; k1 <- vapply(strsplit(ifelse(is.na(sc$keys %||% ""), "", as.character(sc$keys %||% "")), ","), function(x) if (length(x)) x[1] else "", "")
      j <- if (is.null(cd) || !NROW(cd)) rep(NA_integer_, nrow(sc)) else match(k1, cd$key)
      sc$setup_p <- if (is.null(cd)) NA_real_ else suppressWarnings(as.numeric(cd$hist_win[j])); sc$setup_n <- if (is.null(cd)) NA_integer_ else suppressWarnings(as.integer(cd$hist_n[j]))
      sc$in_regime <- if (is.null(cd) || !NROW(cd)) NA else as.logical(cd$in_regime[j])
      # 22 Dec 2026: the record is now measured by replaying every past case with THIS scenario's stop, target and spread (R/utils_cc_edge.R); the pattern's record at its own target is no longer compared with another target's break-even
      sc <- cc_edge_scenarios(sc, s, sprd, m = max(4L, nrow(sc)), tested = tested_here(f2$epic), manage = input$s_mgr %||% "none")
      sc$setup_p <- sc$sim_tgt; sc$setup_n <- ifelse(sc$sim_n > 0, sc$sim_n, NA_integer_); risk_pts <- abs(sc$entry - sc$stop)
      sc$be_pct <- cc_breakeven(sc$rrr); sc$ev_exp_r <- sc$sim_exp_r; sc$ev_proven <- sc$edge_ok
      sc$ev_record <- ifelse(sc$sim_n > 0, sprintf("%d separate cases replayed with this stop, target and spread (%s): %s", sc$sim_n, sc$edge_from, ifelse(is.finite(sc$sim_exp_r), sprintf("%+.2f R a trade", sc$sim_exp_r), "-")), "none")
      sc$spread_pct <- 100 * sprd / risk_pts
      fc <- if (is.null(s)) NULL else tryCatch(cc_score_setups(s, sprd), error = function(e) { cat("[C.C] set-up forecast:", conditionMessage(e), "\n"); NULL })
      jf <- if (is.null(fc) || !nrow(fc)) rep(NA_integer_, nrow(sc)) else match(k1, fc$key)
      sc$ml_p <- if (is.null(fc)) NA_real_ else fc$p[jf]; sc$ml_be <- if (is.null(fc)) NA_real_ else fc$be[jf]; sc$ml_trust <- if (is.null(fc)) NA_real_ else fc$trust[jf]
      sc$ml_line <- vapply(seq_len(nrow(sc)), function(k) if (is.na(jf[k])) "Set-up forecast: no scored set-up behind this scenario." else cc_score_line(fc[jf[k], , drop = FALSE]), "")
      attr(sc, "ccy") <- a$currency; attr(sc, "d") <- d; attr(sc, "at") <- now_fn(); sc }
    # ---- course improvements: higher time-frame trend, today's news, plan check (R/utils_cc_plan.R) --------------
    htf_cache <- new.env(parent = emptyenv())
    htf <- function(epic) { k <- epic; x <- htf_cache[[k]]; if (!is.null(x) && difftime(now_fn(), x$at, units = "mins") < 30) return(x)
      g <- function(res, days) tryCatch(cc_dow_trend(fetch_bars(epic, res, now_fn() - days * 86400, now_fn())), error = function(e) { cat("[C.C] trend", res, ":", conditionMessage(e), "\n"); "unknown" })
      bd <- tryCatch(fetch_bars(epic, "DAY", now_fn() - 200 * 86400, now_fn()), error = function(e) NULL)
      x <- list(d = if (is.null(bd)) "unknown" else cc_dow_trend(bd), h4 = g("HOUR_4", 45), phase = if (is.null(bd)) "unknown" else cc_dow_phase(bd), at = now_fn()); assign(k, x, envir = htf_cache)
      cat(sprintf("[C.C] higher time-frame trend %s: daily %s, 4-hour %s\n", epic, x$d, x$h4)); x }
    add_htf <- function(sc, epic) { if (is.null(sc) || !nrow(sc)) return(sc); t <- htf(epic); a <- attributes(sc)[c("ccy", "d", "at")]
      sc$htf_d <- t$d; sc$htf_h4 <- t$h4; sc$htf_phase <- t$phase %||% "unknown"; sc$fit <- vapply(sc$side, cc_trend_fit, "", d = t$d, h4 = t$h4)
      f0 <- mkt(); sc$wk_fit <- if (is.null(f0)) "no summary" else vapply(sc$side, function(sd) wk_for(f0, sd)$fit, "")
      s <- scan(); pf <- tryCatch(prof(), error = function(e) NULL); a1 <- if (is.null(s)) NA else s$ctx$a[s$ctx$n]
      sc$confl <- if (is.null(s)) "-" else vapply(sc$side, function(sd) cc_confluence(s$ctx, if (sd == "BUY") 1 else -1)$text, "")
      sc$prof <- vapply(seq_len(nrow(sc)), function(k) cc_profile_near(pf, sc$stop[k], sc$target[k], a1), "")
      sc$news <- cc_news_line(tryCatch(news(), error = function(e) NULL))
      sc <- scen_plan(sc)
      sc$setup4 <- tryCatch(cc_scen_setup4(sc), error = function(e) rep(NA_character_, nrow(sc)))   # ********************* course set-up type
      f <- mkt(); sc <- cc_success(sc, if (is.null(s)) NA_character_ else s$regime, a1, if (is.null(f)) 0 else suppressWarnings(as.numeric(f$offer - f$bid)))   # ************* score and chance
      for (k in names(a)) attr(sc, k) <- a[[k]]; sc }
    # ***** every scenario is checked against the trading plan, exactly as the ticket will be: a scenario that breaks a rule is blocked
    #       (the counter-trend rule is the exception: Use scenario halves the size, which is what the plan allows)
    scen_strategy <- function(sc) cc_scen_setup(sc)   # ******** the set-up of each scenario from its pattern keys and name (was: every rule scenario = PATTERN)
    scen_plan <- function(sc) { f <- mkt(); a <- acct(); if (is.null(f) || is.null(a) || !nrow(sc)) return(sc); st <- scen_strategy(sc); szs <- suppressWarnings(as.numeric(sc$size %||% rep(NA, nrow(sc))))
      res <- lapply(seq_len(nrow(sc)), function(k) tryCatch({ cr <- corr_risk(list(risk_pct = sc$risk_pct[k] %||% NA), f, a)
        pc <- cc_plan_check(plan_args(sc$side[k], sc$rrr[k], szs[k], sc$size_plan[k] %||% NA, st[k], f, a, cr, edge = list(ok = isTRUE(sc$edge_ok[k]), text = sc$evidence[k] %||% ""), breakout = isTRUE(cc_is_breakout(sc[k, , drop = FALSE])), stop_dist = abs(sc$entry[k] - sc$stop[k]), risk_money = sc$risk_acc[k] %||% NA)); bad <- pc[cc_plan_hard(pc), , drop = FALSE]
        hard <- bad[!grepl("^(Higher time-frame trend|This week's bias)", bad$rule), , drop = FALSE]; list(bad = bad$rule, hard = hard$rule, warn = pc$rule[cc_plan_warn(pc)]) }, error = function(e) list(bad = character(0), hard = character(0), warn = character(0))))
      sc$plan <- vapply(res, function(x) paste0(if (!length(x$bad)) "OK" else paste0(if (length(x$hard)) "BREAKS: " else "half size: ", paste(x$bad, collapse = "; ")),
                                                if (length(x$warn)) paste0(" | WARN (allowed, Setup): ", paste(x$warn, collapse = "; ")) else ""), "")
      hb <- vapply(res, function(x) length(x$hard) > 0, TRUE)
      sc$checks <- ifelse(hb, trimws(paste(sc$checks %||% "", "Breaks your plan:", vapply(res, function(x) paste(x$hard, collapse = "; "), ""))), sc$checks %||% "")
      sc$blocked <- (sc$blocked %||% rep(FALSE, nrow(sc))) | hb; sc }
    news_ms <- reactive({ invalidateLater(15 * 60 * 1000); day <- as.Date(format(now_fn(), "%Y-%m-%d", tz = "Europe/London")); tryCatch(morning_fn(day), error = function(e) list(ok = FALSE, why = conditionMessage(e))) })
    news <- reactive({ invalidateLater(60 * 1000); m <- news_ms(); if (!isTRUE(m$ok)) return(NULL)
      n <- cc_news(m$releases %||% "", now_fn(), if (is.finite(hold_h())) hold_h() else tr_num0(input$s_hold, 10), tr_num0(input$s_pl_news, 30))
      f <- mkt(); n$for_market <- if (is.null(f) || !nrow(n)) rep(TRUE, nrow(n)) else cc_news_relevant(n$country, n$event, cc_market_profile(f$epic, f$name, f$type, f$currency))   # ******** only releases that move THIS market block it
      n$in_window <- n$in_window & n$for_market; n })
    output$p_news <- renderUI({ m <- news_ms(); n <- news()
      if (!isTRUE(m$ok)) return(tags$div(style = "color:#92400e; font-weight:700;", icon("circle-xmark"), " Today's Morning Sheet is NOT loaded: ", m$why %||% "not available", " (no release check)."))
      if (is.null(n) || !nrow(n)) return(tags$div(style = "color:#166534;", icon("check"), " Today's Morning Sheet is loaded; it lists no releases for today."))
      tagList(tags$div(style = if (any(n$in_window)) "color:#b91c1c; font-weight:800;" else "color:#166534; font-weight:700;",
                       if (any(n$in_window)) paste0("High-impact release in your holding time: ", paste(sprintf("%s %s", n$time[n$in_window], n$event[n$in_window]), collapse = "; "), ". The ticket will flag it.")
                       else "No high-impact release in your holding time."),
              tags$table(class = "table table-condensed", style = "font-size:12.5px; margin-top:4px;",
                tags$tr(tags$th("UK time"), tags$th("Country"), tags$th("Impact"), tags$th("Release"), tags$th("What it means"), tags$th("Moves this market?"), tags$th("In your window?")),
                lapply(seq_len(nrow(n)), function(i) tags$tr(style = if (n$in_window[i]) "background:#fee2e2;" else if (!isTRUE(n$for_market[i])) "color:#94a3b8;" else "", tags$td(n$time[i]), tags$td(n$country[i]), tags$td(n$importance[i]),
                                                             tags$td(n$event[i]), tags$td(n$meaning[i]), tags$td(if (isTRUE(n$for_market[i])) "yes" else "no"), tags$td(if (n$in_window[i]) "YES" else "")))))
    })
    deals_today <- reactive({ t <- trades(); d0 <- format(now_fn(), "%Y-%m-%d", tz = "Europe/London")
      td <- t[!is.na(t$placed_ts) & format(t$placed_ts, "%Y-%m-%d", tz = "Europe/London") == d0 & !(t$status %in% c("REJECTED", "DUPLICATE")), , drop = FALSE]
      cl <- t[t$status %in% "CLOSED" & !is.na(t$exit_ts) & format(t$exit_ts, "%Y-%m-%d", tz = "Europe/London") == d0, , drop = FALSE]
      pl <- ifelse(is.finite(cl$pnl_account_booked), cl$pnl_account_booked, cl$pnl_account_est)
      list(n = nrow(td), pnl = sum(pl, na.rm = TRUE)) })
    plan_rules <- reactive(vapply(1:5, function(i) trimws(input[[paste0("s_pl_r", i)]] %||% ""), ""))
    # #10 correlated open risk: open trades in related markets whose correlation with this one is 0.7 or more, same effective side
    corr_risk <- function(t, f, a) { rl <- related(); tr <- trades(); op <- tr[tr$status %in% "OPEN" & is.finite(tr$risk_account), , drop = FALSE]
      me <- if (is.finite(t$risk_pct %||% NA)) t$risk_pct else NA
      if (is.null(rl) || !nrow(rl) || !nrow(op) || !is.finite(a$balance %||% NA)) return(list(pct = me, note = ""))
      hit <- merge(op, rl[abs(rl$corr) >= 0.7, , drop = FALSE], by = "epic"); if (!nrow(hit)) return(list(pct = me, note = ""))
      same <- (hit$direction == (input$o_dir %||% "BUY")) == (hit$corr > 0); hit <- hit[same, , drop = FALSE]; if (!nrow(hit)) return(list(pct = me, note = ""))
      list(pct = sum(c(me, 100 * hit$risk_account / a$balance), na.rm = TRUE), note = paste(sprintf("%s %s (corr %.2f)", hit$epic, hit$direction, hit$corr), collapse = ", ")) }
    # one builder for the plan check: the ticket and every scenario (*****) are judged by the same rules
    atr_now <- function() tryCatch({ cx <- scan()$ctx; as.numeric(cx$a[cx$n]) }, error = function(e) NA_real_)
    # Improvements #4 / #8: volatility regime of the chart and volume behind a move
    vol_now <- function() tryCatch({ cx <- scan()$ctx; cc_vol_regime(data.frame(high = cx$h[seq_len(cx$n)], low = cx$l[seq_len(cx$n)], close = cx$c[seq_len(cx$n)]), as.numeric(cx$a[seq_len(cx$n)])) }, error = function(e) NULL)
    vol_conf <- function(side) tryCatch({ cx <- scan()$ctx; k <- seq_len(cx$n); cc_vol_confirm(data.frame(close = cx$c[k], volume = if (is.null(cx$b$volume)) rep(NA_real_, length(k)) else cx$b$volume[k]), if (identical(side, "SELL")) -1 else 1) }, error = function(e) NULL)
    usual_risk <- function() tryCatch({ t <- trades(); t <- t[!(t$status %in% c("DUPLICATE", "EXPIRED", "CANCELLED", "REJECTED")) & is.finite(suppressWarnings(as.numeric(t$risk_account))), , drop = FALSE]
      if (NROW(t) < 3) NA_real_ else { t <- t[order(t$saved_at, decreasing = TRUE), , drop = FALSE]; stats::median(utils::head(as.numeric(t$risk_account), 10)) } }, error = function(e) NA_real_)   # **********
    plan_args <- function(side, rrr, size, plan_size, strategy, f, a, cr, rl = character(0), ticks = logical(0), stop_dist = NA_real_, risk_money = NA_real_, breakout = FALSE, edge = NULL) { tr <- htf(f$epic); dt <- deals_today(); ms_reg <- function() tryCatch({ r <- ms_today(); cc_ms_regime(r$text %||% (r$ms %||% list())$text %||% "", f$name %||% f$epic) }, error = function(e) "")
      c(plan_extra(f, a, edge), list(ms_regime = ms_reg(), usual_risk = usual_risk(), risk_money = risk_money,
           modes = pm_modes(), max_size = tr_num0(input$p_size, NA), stop_dist = stop_dist, atr = atr_now(), min_stop_atr = tr_num0(input$s_pl_stopatr, 1), max_stop_atr = tr_num0(input$s_pl_stopatr_max, 2.5), epic = f$epic, markets = input$s_pl_markets, from = input$s_pl_from, to = input$s_pl_to, any_hours = isTRUE(input$s_pl_anyhours), now = now_fn(), max_day = input$s_pl_maxday, n_today = dt$n,
        max_loss_pct = input$s_pl_maxloss, balance = a$balance %||% NA, pnl_today = dt$pnl, side = side, d = tr$d, h4 = tr$h4, fit = cc_trend_fit(side, tr$d, tr$h4), wk_fit = wk_for(f, side)$fit, wk_text = wk_for(f, side)$text, vol = vol_now(), breakout = isTRUE(breakout), volc = vol_conf(side),
        min_rrr = rrr_min(), ctr_extra = tr_num0(input$s_pl_ctr, 0.5), rrr = rrr, size = size, plan_size = plan_size, news = news(), rules = rl, ticks = ticks,
        setups = input$s_pl_setups, strategy = strategy, strategy_label = names(cc_setup_choices)[match(strategy, cc_setup_choices)],
        setup_labels = names(cc_setup_choices)[match(input$s_pl_setups, cc_setup_choices)], max_loss_row = input$s_pl_lossrow, loss_row = cc_losses_in_row(trades(), now_fn()),
        corr_risk_pct = cr$pct, cap_pct = input$s_cap, corr_note = cr$note, regime = tryCatch(scan()$regime %||% "", error = function(e) ""),
        r5 = tryCatch({ r <- r5(); if (is.null(r)) NULL else list(ok = if (is.na(r$major) || r$major == 0) NA else (if (identical(side, "BUY")) 1 else -1) == r$major, text = r$text) }, error = function(e) NULL))) }
    # 22 Dec 2026: the review's rules, the same for the scenarios and the ticket
    plan_extra <- function(f, a, edge = NULL) { t <- tryCatch(trades(), error = function(e) NULL); ts <- test_state()
      list(energy = tryCatch(hf_energy_near(f$epic, now_fn(), tr_num0(input$s_pl_news, 30)), error = function(e) NULL), edge = edge, spread = suppressWarnings(as.numeric(f$offer - f$bid)), max_spread_pct = tr_num0(input$s_pl_spread, 10), plan_risk_money = suppressWarnings(as.numeric(a$balance)) * tr_num0(input$s_risk, 0.25) / 100,
           shock = tryCatch({ s <- scan(); if (is.null(s)) NULL else cc_day_shock(s$ctx, tr_num0(input$s_pl_shock, 1.6)) }, error = function(e) NULL), max_week_pct = input$s_pl_maxweek, max_tot_pct = if (is.null(ts)) NA else input$s_pl_maxtot,
           period_pnl = tryCatch(cc_period_pnl(t, now_fn(), if (is.null(ts)) NULL else ts$at), error = function(e) NULL), frozen = frozen_check()) }
    plan_chk <- reactive({ t <- ticket(); f <- mkt(); a <- acct(); if (is.null(f)) return(NULL); cr <- corr_risk(t, f, a)
      tr <- htf(f$epic); dt <- deals_today(); rl <- plan_rules()
      cc_plan_check(c(plan_extra(f, a, ticket_edge(t, f)), list(ms_regime = tryCatch({ r <- ms_today(); cc_ms_regime(r$text %||% (r$ms %||% list())$text %||% "", f$name %||% f$epic) }, error = function(e) ""), usual_risk = usual_risk(), risk_money = tryCatch(as.numeric(t$budget$risk_account %||% t$risk_account %||% NA)[1], error = function(e) NA_real_),
        modes = pm_modes(), max_size = tr_num0(input$p_size, NA), atr = atr_now(), min_stop_atr = tr_num0(input$s_pl_stopatr, 1), max_stop_atr = tr_num0(input$s_pl_stopatr_max, 2.5),
        stop_dist = if (is.finite(t$entry %||% NA)) abs(t$entry - (t$stop %||% tr_num0(input$o_stop, NA))) else { e0 <- if (identical(input$o_dir, "SELL")) f$bid else f$offer; abs(e0 - tr_num0(input$o_stop, NA)) },
        epic = f$epic, markets = input$s_pl_markets, from = input$s_pl_from, to = input$s_pl_to, any_hours = isTRUE(input$s_pl_anyhours), now = now_fn(), max_day = input$s_pl_maxday, n_today = dt$n,
        max_loss_pct = input$s_pl_maxloss, balance = a$balance %||% NA, pnl_today = dt$pnl, side = input$o_dir, d = tr$d, h4 = tr$h4, fit = cc_trend_fit(input$o_dir, tr$d, tr$h4), wk_fit = wk_for(f, input$o_dir)$fit, wk_text = wk_for(f, input$o_dir)$text, vol = vol_now(), breakout = isTRUE(cc_is_breakout(list(strategy = input$o_strategy, id = t$id %||% "", basis = t$basis %||% ""))), volc = vol_conf(input$o_dir),
        min_rrr = rrr_min(), ctr_extra = tr_num0(input$s_pl_ctr, 0.5), rrr = t$rrr %||% NA, size = tr_num0(input$o_size, NA), plan_size = t$size_for_plan %||% NA,
        news = news(), rules = rl, ticks = vapply(seq_along(rl), function(i) isTRUE(input[[paste0("o_r", i)]]), TRUE),
        setups = input$s_pl_setups, strategy = input$o_strategy, strategy_label = names(cc_setup_choices)[match(input$o_strategy, cc_setup_choices)],
        setup_labels = names(cc_setup_choices)[match(input$s_pl_setups, cc_setup_choices)],
        max_loss_row = input$s_pl_lossrow, loss_row = cc_losses_in_row(trades(), now_fn()),
        corr_risk_pct = cr$pct, cap_pct = input$s_cap, corr_note = cr$note, regime = tryCatch(scan()$regime %||% "", error = function(e) ""),
        r5 = tryCatch({ r <- r5(); if (is.null(r)) NULL else list(ok = if (is.na(r$major) || r$major == 0) NA else (if (identical(input$o_dir %||% "BUY", "BUY")) 1 else -1) == r$major, text = r$text) }, error = function(e) NULL)))) })
    # the ticket's own stop and target replayed on the past cases of the chosen scenario's set-up
    ticket_edge <- function(t, f) { s <- scan(); sc <- scen(); k <- if (is.null(sc) || !length(input$p_pick)) NA_integer_ else match(input$p_pick[1], sc$id)
      if (is.na(k) || !identical(sc$side[k], input$o_dir)) return(list(ok = FALSE, text = "this deal does not come from a scenario, so nothing has been measured for it: choose a scenario"))
      e <- t$entry %||% NA; st <- t$stop %||% NA; tg <- t$target %||% NA; if (!isTRUE(is.finite(e) && is.finite(st) && is.finite(tg))) return(NULL)
      x <- data.frame(id = "ticket", side = input$o_dir, entry = e, stop = st, target = tg, keys = sc$keys[k] %||% "", stringsAsFactors = FALSE)
      same <- abs(abs(e - st) / abs(sc$entry[k] - sc$stop[k]) - 1) < 0.02 && abs(abs(tg - e) / abs(sc$target[k] - sc$entry[k]) - 1) < 0.02
      if (isTRUE(same)) return(list(ok = isTRUE(sc$edge_ok[k]), text = sc$evidence[k])); y <- cc_edge_scenarios(x, s, f$offer - f$bid, m = max(4L, nrow(sc)), tested = tested_here(f$epic), manage = input$s_mgr %||% "none"); list(ok = isTRUE(y$edge_ok), text = y$evidence) }
    output$o_plan <- renderUI({ rl <- plan_rules(); pc <- plan_chk()
      ticks <- lapply(which(nzchar(rl)), function(i) checkboxInput(session$ns(paste0("o_r", i)), cc_rec_lab(paste0("Plan point ", i, ": ", rl[i])), isolate(input[[paste0("o_r", i)]]) %||% FALSE))
      tagList(if (!any(nzchar(rl))) tags$div(style = "font-size:12px; color:#64748b;", "Type your plan points in 1. Setup to get its tick boxes here."), ticks,
        if (is.null(pc)) tags$div(style = "font-size:12px; color:#64748b;", "Load the market first.") else
        tags$ul(style = "margin:4px 0; font-size:12.5px;", lapply(seq_len(nrow(pc)), function(i) { w <- isFALSE(pc$ok[i]) && identical(pc$mode[i], "warn"); tags$li(style = sprintf("color:%s;", if (isTRUE(pc$ok[i])) "#166534" else if (w) "#b45309" else if (isFALSE(pc$ok[i])) "#b91c1c" else "#64748b"),
          if (isTRUE(pc$ok[i])) icon("check") else if (w) icon("triangle-exclamation") else if (isFALSE(pc$ok[i])) icon("xmark") else icon("minus"), " ", tags$b(pc$rule[i]), ": ", pc$detail[i],
          if (w) tags$i(" (Warn in Setup: the order is allowed and marked as a deviation)") else if (identical(pc$mode[i], "off")) tags$i(" (Off in Setup)")) }))) })
    # ---- 9. Backtest & Blotter ------------------------------------------------------------------------------------
    bt <- reactive({ s <- scan(); f <- mkt(); if (is.null(s)) NULL else cc_backtest(s, if (is.null(f)) 0 else suppressWarnings(as.numeric(f$offer - f$bid))) })
    output$bt_sum <- renderUI({ s <- scan(); b <- bt(); m <- scan_meta()
      if (is.null(s)) return(cc_rec_note("Load a chart in B. Analyse & Place first: the backtest uses its market, candles and history."))
      if (is.null(b)) return(cc_rec_note("No past case with a target and a stop was found on this chart."))
      al <- attr(b, "all"); ok <- b[b$verdict == "positive: tradeable", , drop = FALSE]
      tags$div(style = "font-size:13px; margin:4px 0;", tags$b(sprintf("%s, %s candles, %d candles of history: ", m$epic %||% "", m$res %||% "", s$n)),
        sprintf("%d past cases, %d targets first (%.0f%%), expectancy %+.2f R per trade, worst run %.1f R. ", al$n, al$wins, al$win_pct, al$exp_r, al$max_dd_r),
        tags$span(style = sprintf("font-weight:800; color:%s;", if (nrow(ok)) "#166534" else "#b91c1c"),
                  if (nrow(ok)) paste0("Positive after the spread over 100+ cases, beyond chance: ", paste(ok$pattern, collapse = ", "), ".") else "No pattern makes money here beyond what chance gives (100 cases needed). See I. Edge Lab for the long test.")) })
    output$bt_tbl <- save_renderDT({ b <- bt(); if (is.null(b)) return(NULL)
      x <- data.frame(Pattern = b$pattern, Bias = b$bias, Cases = b$n, `Target first` = b$wins, `Win %` = round(b$win_pct), `Expectancy (R per trade)` = round(b$exp_r, 2),
                      `Total R` = round(b$total_r, 1), `Worst run (R)` = round(b$max_dd_r, 1), Verdict = b$verdict, check.names = FALSE)
      DT::formatStyle(DT::datatable(x, rownames = FALSE, options = list(pageLength = 15, scrollX = TRUE)), "Verdict",
                      color = DT::styleEqual(c("positive: tradeable", "negative: avoid"), c("#166534", "#b91c1c")), fontWeight = "bold") })
    blot <- reactive(cc_blotter(trades()))
    output$bl_sum <- renderUI({ b <- blot(); sm <- cc_blotter_summary(b); if (is.null(sm)) return(cc_rec_note("No closed trade yet."))
      cy <- acct()$currency %||% "GBP"
      tags$div(style = "font-size:13px; margin:4px 0;", sprintf("%d closed trades: %d wins (%.0f%%), net %s, average win %s, average loss %s, expectancy %s R, largest drawdown %s.",
        sm$n, sm$wins, sm$win_pct, cc_money(sm$net, cy), cc_money(sm$avg_win, cy), cc_money(sm$avg_loss, cy), if (is.finite(sm$exp_r)) sprintf("%+.2f", sm$exp_r) else "-", cc_money(sm$max_dd, cy))) })
    output$bl_tbl <- save_renderDT({ b <- blot(); if (is.null(b)) return(NULL); DT::datatable(b, rownames = FALSE, options = list(pageLength = 20, scrollX = TRUE, order = list(list(0, "desc")))) })
    output$bl_csv <- downloadHandler(filename = function() paste0("LAT_trade_blotter_", format(Sys.Date(), "%Y%m%d"), ".csv"),
      content = function(f) { b <- blot(); utils::write.csv(if (is.null(b)) data.frame(Note = "No trades yet") else b, f, row.names = FALSE) }, contentType = "text/csv")
    # ---- #7 profile levels (previous session POC / value area, today's initial balance) ------------------------------
    prof <- reactive({ s <- scan(); if (is.null(s)) return(NULL); tryCatch(cc_profile(s$ctx$b, input$s_or_start %||% "08:00", tr_num0(input$s_or_min, 60), now_fn()), error = function(e) NULL) })
    output$c_profile <- renderUI({ p <- prof(); if (is.null(scan())) return(cc_rec_note("Load the chart first."))
      if (is.null(p)) return(cc_rec_note("Not enough candles of a previous session in the loaded history."))
      f <- function(x) if (is.finite(x)) format(round(x, 4)) else "-"
      tags$table(class = "table table-condensed", style = "font-size:13px; max-width:720px;",
        tags$tr(tags$th("Level"), tags$th("Price"), tags$th("What it is")),
        tags$tr(tags$td("POC"), tags$td(f(p$poc)), tags$td(sprintf("Point of control of %s: the price with the most %s", format(p$day, "%d/%m"), p$source))),
        tags$tr(tags$td("Value area high"), tags$td(f(p$vah)), tags$td("Top of the 70% value area")), tags$tr(tags$td("Value area low"), tags$td(f(p$val)), tags$td("Bottom of the 70% value area")),
        tags$tr(tags$td("Initial balance high / low"), tags$td(paste(f(p$ib_hi), "/", f(p$ib_lo))), tags$td(if (is.finite(p$ib_hi)) "Today's opening range (Setup)" else "Not formed yet today"))) })
    # ---- #10 related markets ---------------------------------------------------------------------------------------
    related <- reactive({ s <- scan(); m <- scan_meta(); if (is.null(s) || is.null(m)) return(NULL)
      f <- mkt(); pr <- if (is.null(f)) NULL else cc_market_profile(f$epic, f$name, f$type, f$currency)   # the market's own related markets (any asset class) are added to Setup's list
      own <- if (is.null(pr)) character(0) else utils::head(setdiff(pr$related, c("DXY", "VIX")), 3)
      eps <- setdiff(unique(toupper(c(trimws(unlist(strsplit(input$s_rel_epics %||% "", "[,;]"))), own))), c("", toupper(m$epic))); if (!length(eps)) return(NULL)
      do.call(rbind, lapply(eps, function(e) { b <- tryCatch(fetch_bars(e, m$res, min(s$ctx$b$time), max(s$ctx$b$time)), error = function(x) NULL)
        if (is.null(b) || nrow(b) < 2) return(data.frame(epic = e, move = NA_real_, corr = NA_real_, note = "no candles (check the epic)", stringsAsFactors = FALSE))
        data.frame(epic = e, move = 100 * (utils::tail(b$close, 1) / b$close[1] - 1), corr = cc_corr(s$ctx$b, b), note = "", stringsAsFactors = FALSE) })) })
    output$c_related <- renderUI({ r <- related(); if (is.null(scan())) return(cc_rec_note("Load the chart first.")); if (is.null(r)) return(cc_rec_note("No related market set in Setup."))
      m <- scan_meta(); me <- 100 * (utils::tail(scan()$ctx$c, 1) / scan()$ctx$c[1] - 1)
      tags$table(class = "table table-condensed", style = "font-size:13px; max-width:720px;", tags$tr(tags$th("Market"), tags$th("Move over the loaded window"), tags$th("Correlation with this market"), tags$th("")),
        tags$tr(tags$td(tags$b(m$epic)), tags$td(sprintf("%+.2f%%", me)), tags$td("-"), tags$td("this market")),
        lapply(seq_len(nrow(r)), function(i) tags$tr(tags$td(r$epic[i]), tags$td(if (is.finite(r$move[i])) sprintf("%+.2f%%", r$move[i]) else "-"),
          tags$td(if (is.finite(r$corr[i])) sprintf("%.2f%s", r$corr[i], if (abs(r$corr[i]) >= 0.7) " (strong: risk counted together)" else "") else "-"), tags$td(r$note[i]))),
        if (!is.null(v <- relv())) tags$tr(tags$td(colspan = 4, tags$b(sprintf("Relative value **** %s / %s: ", m$epic, v$epic)), v$text))) })
    # ---- #8 Parabolic SAR trailing stops for open trades -----------------------------------------------------------------
    output$pos_sar <- renderUI({ tr <- trades(); op <- tr[tr$status %in% "OPEN", , drop = FALSE]; if (!nrow(op)) return(cc_rec_note("No open trade."))
      rows <- lapply(seq_len(nrow(op)), function(i) { r <- op[i, ]; b <- tryCatch(fetch_bars(r$epic, "MINUTE_15", now_fn() - 3 * 86400, now_fn()), error = function(e) NULL)
        dir <- if (r$direction == "BUY") 1 else -1; px <- if (is.null(b)) NA else utils::tail(b$close, 1); sar <- cc_sar_trail(b, dir, r$stop_level, px)
        tags$tr(tags$td(r$trade_id), tags$td(r$direction), tags$td(format(r$stop_level)), tags$td(if (is.finite(px)) format(round(px, 4)) else "-"),
                tags$td(style = if (is.finite(sar)) "color:#166534; font-weight:700;" else "", if (is.finite(sar)) sprintf("move the stop to %s", format(round(sar, 4))) else "keep the current stop")) })
      tags$table(class = "table table-condensed", style = "font-size:13px;", tags$tr(tags$th("Trade"), tags$th("Side"), tags$th("Stop now"), tags$th("Price"), tags$th("SAR suggestion")), rows) })
    # ---- #9 psychology tables -------------------------------------------------------------------------------------------
    psy <- reactive(cc_psych(trades()))
    output$ps_mood <- save_renderTable({ p <- psy(); if (is.null(p)) data.frame(Note = "No closed trade yet.") else p$mood })
    output$ps_after <- save_renderTable({ p <- psy(); if (is.null(p)) data.frame(Note = "No closed trade yet.") else p$after })
    # ---- * backtest by strategy / family, LAT blotter (Excel), Trading Plan (Word) ------------------------------------------
    output$bt_fam <- save_renderDT({ s <- scan(); if (is.null(s) || is.null(s$hist)) return(NULL); h <- s$hist[s$hist$outcome %in% c("target", "stop"), , drop = FALSE]; if (!nrow(h)) return(NULL)
      h$family <- cc_catalog$family[match(h$key, cc_catalog$key)]; h$group <- ifelse(h$key %in% cc_course_keys, paste0("COURSE: ", c(pivot = "Pivot Point System", holy_grail = "Holy Grail", straddle = "Straddle (overnight range)", orb = "Opening-range breakout")[h$family]), h$family)
      h$r <- ifelse(h$outcome == "target", h$rr, -1); h <- h[order(h$i1), , drop = FALSE]
      x <- do.call(rbind, lapply(split(h, h$group), function(d) { eq <- cumsum(d$r); data.frame(Strategy = d$group[1], Cases = nrow(d), `Win %` = round(100 * mean(d$outcome == "target")),
        `Expectancy (R)` = round(mean(d$r), 2), `Worst run (R)` = round(max(cummax(c(0, eq))[-1] - eq, 0), 1),
        Verdict = if (nrow(d) < 20) "too few cases (under 20)" else if (mean(d$r) > 0.05) "positive: tradeable" else if (mean(d$r) < -0.05) "negative: avoid" else "break-even", check.names = FALSE) }))
      x <- x[order(!startsWith(x$Strategy, "COURSE"), -x$`Expectancy (R)`), ]; DT::datatable(x, rownames = FALSE, options = list(pageLength = 12, dom = "tp")) })
    output$bl_xlsx <- downloadHandler(filename = function() paste0("LAT_Trade_Blotter_CapitalCom_", format(Sys.Date(), "%Y%m%d"), ".xlsx"),
      content = function(f) tr_write_blotter(cc_lat_blotter_trades(trades()), f, input$s_name %||% ""),
      contentType = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")
    output$pl_doc <- downloadHandler(filename = function() paste0("My_Trading_Plan_", format(Sys.Date(), "%Y%m%d"), ".docx"),
      content = function(f) { d <- officer::read_docx(); add <- function(x, st = "Normal") d <<- officer::body_add_par(d, x, style = st)
        add("My Structured Trading Plan", "heading 1"); add(sprintf("%s (%s), period %s to %s", input$s_name %||% "", input$s_id %||% "", format(input$s_start), format(input$s_end)))
        add("Markets and sessions", "heading 2"); add(paste("Markets:", input$s_pl_markets %||% "any")); add(sprintf("Session (UK): %s to %s", input$s_pl_from %||% "-", input$s_pl_to %||% "-"))
        add("Set-ups", "heading 2"); add(paste("Allowed:", if (length(input$s_pl_setups)) paste(names(cc_setup_choices)[match(input$s_pl_setups, cc_setup_choices)], collapse = ", ") else "any"))
        add(sprintf("Break filter: close %s ATR beyond the level, held %s candle(s).", input$s_pl_filt_atr %||% "-", input$s_pl_filt_n %||% "-"))
        add("Risk", "heading 2"); add(sprintf("Risk per trade %s%% of balance; open-risk cap %s%%; minimum Reward:Risk %s.", input$s_risk, input$s_cap, input$s_minrrr))
        add(sprintf("Maximum %s deals per day; daily loss limit %s%%; stop for the day after %s losses in a row.", input$s_pl_maxday %||% "-", input$s_pl_maxloss %||% "-", input$s_pl_lossrow %||% "-"))
        add(sprintf("Against the daily / 4-hour trend: R:R %s more, or half size.", input$s_pl_ctr %||% "-")); add(sprintf("No new deal %s minutes around a high-impact release in the holding time.", input$s_pl_news %||% "-"))
        add("Rule of Five (time-frames)", "heading 2"); r <- tryCatch(r5(), error = function(e) NULL)
        add(if (is.null(r)) "Base = the chart candle; minor and major from the course table." else sprintf("Base %s, minor %s, major %s. %s", r$base, r$minor, r$major, r$text))
        add("My plan points", "heading 2"); rl <- plan_rules(); for (i in which(nzchar(rl))) add(sprintf("%d. %s", i, rl[i])); if (!any(nzchar(rl))) add("(not typed yet in Setup)")
        add("Every deal is checked against these rules on the deal ticket; breaking one needs a written reason, saved with the trade.")
        print(d, target = f) }, contentType = "application/vnd.openxmlformats-officedocument.wordprocessingml.document")
    # ==== **** full course coverage ===================================================================================
    bars_cache <- new.env()
    cbars <- function(epic, res, days) { k <- paste(epic, res); x <- bars_cache[[k]]; if (!is.null(x) && difftime(now_fn(), x$at, units = "mins") < 30) return(x$b)
      b <- tryCatch(fetch_bars(epic, res, now_fn() - days * 86400, now_fn()), error = function(e) { cat("[C.C] candles", epic, res, ":", conditionMessage(e), "\n"); NULL })
      assign(k, list(b = b, at = now_fn()), envir = bars_cache); b }
    # Rule of Five (Week 7)
    r5 <- reactive({ s <- scan(); m <- scan_meta(); if (is.null(s) || is.null(m)) return(NULL); fr <- cc_r5_frames(m$res); if (is.null(fr)) return(NULL)
      tr <- function(res) { b <- cbars(m$epic, res, cc_r5_days[[res]]); if (is.null(b) || nrow(b) < 30) "unknown" else cc_dow_trend(b) }
      t <- c(minor = tr(fr$minor), base = cc_dow_trend(s$ctx$b), major = tr(fr$major)); c(fr, list(trends = t), cc_r5_verdict(t)) })
    output$c_r5 <- renderUI({ if (is.null(scan())) return(cc_rec_note("Load the chart first.")); r <- r5(); if (is.null(r)) return(cc_rec_note("No Rule of Five frames for this candle."))
      lab <- function(x) names(cc_candles)[match(x, cc_candles)] %||% x
      tagList(tags$table(class = "table table-condensed", style = "font-size:13px; max-width:620px;", tags$tr(tags$th("Time-frame"), tags$th("Capital.com candle"), tags$th("Trend (Dow highs / lows)")),
          tags$tr(tags$td("Minor (timing)"), tags$td(r$minor), tags$td(r$trends[["minor"]])), tags$tr(tags$td(tags$b("Base (your chart)")), tags$td(r$base), tags$td(r$trends[["base"]])),
          tags$tr(tags$td("Major (bigger trend)"), tags$td(r$major), tags$td(r$trends[["major"]]))),
        tags$div(style = paste0("font-weight:700; color:", if (isTRUE(r$agree)) "#166534" else "#334155", ";"), r$text), cc_rec_note(paste("Course table for this base:", r$course))) })
    # Support / resistance, pivots, Fibonacci (Weeks 1, 2, 6)
    srl <- reactive({ s <- scan(); m <- scan_meta(); if (is.null(s) || is.null(m)) return(NULL); cc_sr_levels(cbars(m$epic, "DAY", 60), s$ctx$c[s$ctx$n]) })
    fibl <- reactive({ s <- scan(); if (is.null(s)) NULL else cc_fib_levels(s$ctx) })
    output$c_sr <- renderUI({ s <- scan(); if (is.null(s)) return(cc_rec_note("Load the chart first.")); d <- srl(); f <- fibl(); px <- s$ctx$c[s$ctx$n]
      tagList(if (is.null(d)) cc_rec_note("Daily candles not available for this market.") else tagList(tags$div(style = "font-weight:700;", cc_sr_near(d, px)),
          tags$table(class = "table table-condensed", style = "font-size:12px; max-width:620px;", tags$tr(tags$th("Level"), tags$th("Price"), tags$th("Side"), tags$th("Distance")),
            lapply(seq_len(nrow(d)), function(i) tags$tr(tags$td(d$level[i]), tags$td(format(round(d$price[i], 4))), tags$td(d$side[i]), tags$td(sprintf("%+.4g", d$dist[i])))))),
        tags$div(style = "margin-top:4px;", tags$b("Fibonacci: "), cc_fib_text(f, px))) })
    output$c_osc <- renderUI({ s <- scan(); if (is.null(s)) return(cc_rec_note("Load the chart first.")); tags$ul(tags$li(cc_stoch_text(s$ctx)), tags$li(cc_divergence(s$ctx))) })
    # relative value spread with the first related market
    relv <- reactive({ s <- scan(); m <- scan_meta(); r <- related(); if (is.null(s) || is.null(r) || !nrow(r)) return(NULL); e <- r$epic[is.finite(r$corr)][1]; if (is.na(e)) return(NULL)
      b <- cbars(e, m$res, max(1, as.numeric(difftime(max(s$ctx$b$time), min(s$ctx$b$time), units = "days")))); z <- cc_spread_z(s$ctx$b, b); if (is.null(z)) NULL else c(z, list(epic = e)) })
    # Investment risks (Week 2)
    risk_tbl <- reactive({ t <- ticket(); f <- mkt(); a <- acct(); s <- scan(); if (is.null(f) || is.null(a) || is.null(t$risk_account)) return(NULL)
      cr <- tryCatch(corr_risk(t, f, a), error = function(e) list(note = "")); mf <- f$margin_factor %||% NA
      expo <- if (is.finite(t$margin_account %||% NA) && is.finite(mf) && mf > 0 && identical(f$margin_unit, "PERCENTAGE")) t$margin_account * 100 / mf else NA
      cc_risk_types(list(entry = if (identical(input$o_dir %||% "BUY", "BUY")) f$offer else f$bid, stop = tr_num0(input$o_stop, NA), risk_amt = t$risk_account, spread = f$offer - f$bid,
                         atr = if (is.null(s)) NA else s$ctx$a[s$ctx$n], hold_h = hold_h(), balance = a$balance, exposure = expo, news_hits = cc_news_line(news()), corr_note = cr$note, now = now_fn())) })
    output$p_risk <- renderUI({ r <- risk_tbl(); if (is.null(r)) return(cc_rec_note("Choose the market, read the account and fill the ticket (stop and size)."))
      col <- function(l) switch(l, high = "#b91c1c", medium = "#b45309", cost = "#b45309", "#166534")
      tags$table(class = "table table-condensed", style = "font-size:13px;", tags$tr(tags$th("Risk"), tags$th("Level"), tags$th("Why")),
        lapply(seq_len(nrow(r)), function(i) tags$tr(tags$td(r$risk[i]), tags$td(style = paste0("font-weight:700; color:", col(r$level[i]), ";"), r$level[i]), tags$td(r$detail[i])))) })
    # Post-trade reflection, biases, attitude survey (Week 4, Introduction)
    events_t <- reactive(tbl("events"))
    output$st_fc <- renderUI({ x <- tryCatch(cc_score_check(trades(), events_t()), error = function(e) NULL)
      if (is.null(x)) return(cc_rec_note("No closed trade with a saved forecast yet."))
      tags$p(sprintf("%d closed trade(s): forecast said %.0f%% on average, %.0f%% won. Brier %.3f against %.3f for the simple win rate (%s). %s", x$n, 100 * x$said, 100 * x$happened, x$brier, x$brier_base,
                     if (x$brier < x$brier_base) "the forecast helped" else "the forecast did not help yet", x$calib)) })
    observe({ t <- trades(); c0 <- t[t$status %in% "CLOSED", , drop = FALSE]; c0 <- c0[order(c0$exit_ts, decreasing = TRUE), , drop = FALSE]
      updateSelectInput(session, "rf_pick", choices = if (nrow(c0)) setNames(c0$trade_id, sprintf("%s %s %s, closed %s", c0$trade_id, c0$direction, c0$epic, format(c0$exit_ts, "%d/%m %H:%M", tz = "Europe/London"))) else c("(none)" = "")) })
    observeEvent(input$rf_save, withProgress(message = "Saving your reflection to BigQuery...", value = 0.3, { id <- input$rf_pick; if (!nzchar(id %||% "")) { note("Choose a closed trade.", "warning"); return() }
      store$write("events", data.frame(event_id = cc_id("EV"), trade_id = id, event_type = "REFLECTION", note = sprintf("Plan followed: %s; felt: %s; lesson: %s", input$rf_plan, input$rf_feel, input$rf_lesson),
                                       response_json = cc_json(list(plan = input$rf_plan, feel = input$rf_feel, lesson = input$rf_lesson)), stringsAsFactors = FALSE)); touch()
      output$rf_out <- renderUI(tags$div(style = "color:#16a34a;", icon("check"), " Reflection saved with ", id, "."))
      updateTextAreaInput(session, "rf_lesson", value = "") }))
    refl <- reactive({ e <- events_t(); e <- e[e$event_type %in% "REFLECTION", , drop = FALSE]; if (!nrow(e)) return(NULL)
      e <- e[order(e$saved_at), , drop = FALSE]; e <- e[!duplicated(e$trade_id, fromLast = TRUE), , drop = FALSE]
      e$plan <- vapply(e$response_json, function(j) tryCatch(jsonlite::fromJSON(j)$plan %||% NA_character_, error = function(x) NA_character_), ""); e })
    output$ps_plan <- save_renderTable({ r <- refl(); t <- trades(); if (is.null(r)) return(data.frame(Note = "No reflection saved yet (Positions tab)."))
      t <- t[t$status %in% "CLOSED", , drop = FALSE]; t$plan <- r$plan[match(t$trade_id, r$trade_id)]; t <- t[!is.na(t$plan), , drop = FALSE]; if (!nrow(t)) return(data.frame(Note = "No reflection on a closed trade."))
      pl <- ifelse(is.finite(t$pnl_account_booked), t$pnl_account_booked, t$pnl_account_est)
      do.call(rbind, lapply(split(seq_len(nrow(t)), t$plan), function(i) data.frame(`Plan followed` = t$plan[i[1]], Trades = length(i), `Win %` = round(100 * mean(pl[i] > 0)), `Net P/L` = round(sum(pl[i], na.rm = TRUE), 2), check.names = FALSE))) })
    output$ps_bias <- save_renderTable({ b <- cc_bias_checks(trades()); if (is.null(b)) data.frame(Note = "Needs at least 2 closed trades.") else setNames(b, c("Bias", "In your trades?", "Detail")) })
    attitude <- reactive({ e <- events_t(); e <- e[e$event_type %in% "ATTITUDE", , drop = FALSE]; if (!nrow(e)) return(NULL); e[order(e$saved_at), , drop = FALSE] })
    observeEvent(input$at_save, withProgress(message = "Saving the attitude survey to BigQuery...", value = 0.3, { x <- vapply(seq_along(cc_attitude_items), function(i) as.numeric(input[[paste0("at_", i)]] %||% NA), 0); sc <- cc_attitude_score(x)
      store$write("events", data.frame(event_id = cc_id("EV"), trade_id = NA_character_, event_type = "ATTITUDE", note = sprintf("Attitude survey %d / %d (%d%%): %s", sc$score, sc$max, sc$pct, sc$band),
                                       response_json = cc_json(list(answers = x, score = sc$score, pct = sc$pct)), stringsAsFactors = FALSE)); touch() }))
    output$at_out <- renderUI({ a <- attitude(); if (is.null(a)) return(cc_rec_note("Not answered yet."))
      last <- tryCatch(jsonlite::fromJSON(utils::tail(a$response_json, 1)), error = function(e) NULL); sc <- if (is.null(last)) NULL else cc_attitude_score(last$answers)
      tagList(if (!is.null(sc)) tags$div(style = "font-weight:700;", sprintf("Latest: %d / %d (%d%%), %s.", sc$score, sc$max, sc$pct, sc$band), tags$br(), tags$span(style = "font-weight:400;", "Weakest: ", paste(sc$weakest, collapse = "; "))),
        if (nrow(a) > 1) tags$div(style = "font-size:12px; color:#475569;", "History: ", paste(sprintf("%s %s", format(a$saved_at, "%d/%m", tz = "Europe/London"), sub("Attitude survey ([0-9]+ / [0-9]+).*", "\\1", a$note)), collapse = " | "))) })
    do_build <- function(size = NULL) { s <- scan(); f <- mkt(); a <- acct() %||% read_account(); rec_pending(NULL)
      fail <- function(t) { scen_msg(list(FALSE, t)); note(t, "warning") }
      if (is.null(s) || is.null(f)) { fail("Load the market and its chart in B. Analyse & Place first."); return() }
      if (isTRUE(scan_meta()$restored)) { fail("B shows a saved scan: press 'Analyse' for live prices first."); return() }
      if (is.null(a)) { fail("The account could not be read from Capital.com (see the log)."); return() }
      sz <- if (!is.null(size) && isTRUE(is.finite(size)) && size > 0) size else tr_num0(input$p_size, NA); if ((!is.finite(sz) || sz <= 0) && !isTRUE(input$p_size_plan)) { fail("Type the size you want, or tick the box to use the size from your risk."); return() }
      res <- tryCatch({
        f2 <- tryCatch(cc_market_facts(client$market(f$epic)), error = function(e) f); mkt(f2)   # fresh bid / offer
        flt <- list(frac = tr_num0(input$s_pl_filt_atr, 0.1), n = tr_num0(input$s_pl_filt_n, 1))
        sc <- cc_scenarios(s, f2$bid, f2$offer, f2$min_stop_distance, rrr_min(), cc_px_decimals(f2), filt = flt); sc$source <- "Rules"
        cs <- cc_course_scenarios(s, f2$bid, f2$offer, f2$min_stop_distance, rrr_min(), cc_px_decimals(f2))   # #5 course strategies found live
        if (!is.null(cs)) { cs$source <- "Course **"; sc <- rbind(sc[, names(cs)], cs) }
        ct <- cc_tested_scenarios(s, tested_here(f2$epic), f2$bid, f2$offer, cc_px_decimals(f2), min_stop_distance = f2$min_stop_distance %||% NA)   # rules that passed the long test, with their exact stop and target
        if (!is.null(ct)) { ct$source <- "Tested rule"; cm <- intersect(names(sc), names(ct)); sc <- rbind(sc[, cm, drop = FALSE], ct[, cm, drop = FALSE]) }
        sc$note <- paste0(sc$note, sprintf("; break filter **: close %.2f ATR beyond the level for %d candle(s)", flt$frac, as.integer(flt$n)))
        sc$claude_p <- NA_real_; sc$horizon_h <- NA_real_
        add_facts(sc, f2, a, sz) }, error = function(e) { cat("[C.C] scenarios failed:", conditionMessage(e), "\n"); fail(paste("The scenarios could not be worked out:", conditionMessage(e))); NULL })
      if (is.null(res)) return(); res <- add_htf(res, f$epic); scen(res); claude_info(NULL); save_scenarios(res, "BUILD")
      d <- attr(res, "d")
      scen_msg(list(TRUE, sprintf("%d market scenarios (deals) worked out at %s UK for size %s and a minimum Reward:Risk of %s, from the price then (bid %s / offer %s). Each is sent at the price of the moment you press Send; its stop and target keep their distances, so its R:R stays. %d blocked by a check.",
                                  nrow(res), format(now_fn(), "%H:%M:%S", tz = "Europe/London"), if (isTRUE(is.finite(sz))) format(sz) else sprintf("from your risk (%s%% of the balance each)", format(tr_num0(input$s_risk, 0.25))), cc_fmt(rrr_min(), 2), cc_fmt_px(mkt()$bid, d), cc_fmt_px(mkt()$offer, d), sum(res$blocked))))
      cat(sprintf("[C.C] scenarios: size %s, %d of %d blocked\n", format(sz), sum(res$blocked), nrow(res))) }
    observeEvent(input$p_build, withProgress(message = "Working out the scenarios: prices, records and evidence...", value = 0.3, do_build()))
    scen_view <- reactive({ sc <- scen(); if (is.null(sc) || isTRUE(input$p_show_bad)) return(sc); a <- attributes(sc)[c("ccy", "d", "at")]; x <- sc[!sc$blocked, , drop = FALSE]; for (k in names(a)) attr(x, k) <- a[[k]]; x })
    output$p_scen <- save_renderDT({ sc <- scen_view(); if (!is.null(sc) && !nrow(sc)) return(DT::datatable(data.frame(Note = "No scenario fits your trading plan right now (see the red line above). Tick 'Also show the scenarios that break my plan' to see them and why."), rownames = FALSE, options = list(dom = "t")))
      if (is.null(sc)) return(DT::datatable(data.frame(Note = "Type a size and press 'Work out the scenarios'."), rownames = FALSE, options = list(dom = "t")))
      cy <- attr(sc, "ccy"); d <- attr(sc, "d") %||% 4; hh <- hold_h()
      x <- data.frame(`Score 0-100` = if (is.null(sc$score)) NA_integer_ else sc$score, `Chance of target first` = if (is.null(sc$chance)) "-" else sprintf("%.0f%%", sc$chance),
                      From = sc$source, Scenario = sc$id, `Course set-up (Week 6)` = sc$setup4 %||% "-", `Why this score` = sc$score_why %||% "-", `Chance from` = sc$chance_why %||% "-", `Price now` = cc_fmt_px(sc$now_px, d),
                      Entry = cc_fmt_px(sc$entry, d), `Entry vs now` = "at the price (deal)",
                      Stop = cc_fmt_px(sc$stop, d), `Stop vs now` = cc_vs_now(sc$stop, sc$now_px, d), Target = cc_fmt_px(sc$target, d), `Target vs now` = cc_vs_now(sc$target, sc$now_px, d),
                      `R:R` = round(sc$rrr, 2), `Plan *****` = sc$plan %||% "-", `Trend daily / 4h *` = if (is.null(sc$htf_d)) "-" else paste0(sc$htf_d, " / ", sc$htf_h4, "; phase: ", sc$htf_phase %||% "-"),
                      `With the trend? *` = if (is.null(sc$fit)) "-" else ifelse(sc$fit == "against", sprintf("AGAINST: needs R:R %.2f+ or half size", rrr_min() + tr_num0(input$s_pl_ctr, 0.5)), sc$fit),
                      `Volatility` = { v <- vol_now(); if (is.null(v)) "-" else paste0(v$regime, if (isTRUE(v$spike)) " + SPIKE: wait" else "", if (v$regime == "HIGH") sprintf(" (size x %.2f)", v$factor) else "") }, `Volume (breakouts)` = vapply(seq_len(nrow(sc)), function(k) if (!isTRUE(cc_is_breakout(sc[k, , drop = FALSE]))) "not a breakout" else { vc <- vol_conf(sc$side[k]); if (is.null(vc) || is.na(vc$ok)) "no volume data" else if (vc$ok) "confirmed" else "NOT confirmed" }, ""), `This week's bias` = if (is.null(sc$wk_fit)) "-" else ifelse(sc$wk_fit == "against", sprintf("AGAINST: needs R:R %.2f+ or half size", rrr_min() + tr_num0(input$s_pl_ctr, 0.5)), sc$wk_fit), `Confluence **` = sc$confl %||% "-", `Profile levels **` = sc$prof %||% "-", `News in holding time *` = sc$news %||% "-",
                      `Set-up forecast (walk-forward tested)` = sc$ml_line %||% "-",
                      `Evidence **********` = sc$evidence %||% "-", `This set-up's own record` = sc$ev_record %||% "-", `Break-even needed` = ifelse(is.finite(sc$be_pct %||% NA), sprintf("%.0f%%", sc$be_pct), "-"),
                      `Expected per trade if the record holds` = ifelse(is.finite(sc$ev_exp_r %||% NA), sprintf("%+.2f R", sc$ev_exp_r), "-"),
                      `Baseline: any moment, after spread (not a forecast)` = cc_prob_text(sc$meas_p, sc$meas_n, sc$meas_und, round(hh, 1)),
                      `Chance: Claude's estimate` = ifelse(is.finite(sc$claude_p), sprintf("%.0f%% (estimate, not measured)", sc$claude_p), "-"),
                      Size = if (is.null(sc$size)) NA else sc$size, `Spread, % of the stop` = if (is.null(sc$spread_pct)) NA else round(sc$spread_pct), `Risk` = cc_money(sc$risk_acc, cy), `% of balance` = round(sc$risk_pct, 2), Reward = cc_money(sc$reward_acc, cy),
                      `Balance if stop` = cc_money(sc$bal_stop, cy), `Balance if target` = cc_money(sc$bal_target, cy), Margin = cc_money(sc$margin, cy),
                      `Size for your plan risk` = round(sc$size_plan, 2), Checks = sc$checks, How = sc$note, `Patterns / reasons` = sc$basis, check.names = FALSE)
      first <- c("Score 0-100", "Chance of target first", "From", "Scenario", "Course set-up (Week 6)", "R:R", "Evidence **********", "This set-up's own record", "Break-even needed", "Plan *****", "With the trend? *", "Entry", "Stop", "Target", "Size", "Risk", "Reward", "Why this score", "Chance from")   # *********** what decides the trade first
      x <- x[, c(intersect(first, names(x)), setdiff(names(x), first)), drop = FALSE]
      dt <- DT::datatable(x, rownames = FALSE, options = list(dom = "t", scrollX = TRUE, pageLength = 12, order = list(list(0, "desc"))))
      dt <- DT::formatStyle(dt, "Score 0-100", fontWeight = "800", fontSize = "17px", textAlign = "center", color = "#fff",
                            backgroundColor = DT::styleInterval(c(49.5, 64.5), c("#dc2626", "#d97706", "#16a34a")))
      dt <- DT::formatStyle(dt, "Chance of target first", fontWeight = "700", textAlign = "center")
      wide <- intersect(c("Why this score", "Plan *****", "Patterns / reasons", "How", "News in holding time *", "Checks", "Chance from", "Evidence **********"), names(x)); dt <- DT::formatStyle(dt, wide, `min-width` = "260px")
      # colour blocked rows only when there are some: an empty styleEqual() writes broken JavaScript and the table never draws
      if (any(sc$blocked)) dt <- DT::formatStyle(dt, "Scenario", target = "row", backgroundColor = DT::styleEqual(sc$id[sc$blocked], rep("#fee2e2", sum(sc$blocked))))
      if (any(sc$source == "Claude")) dt <- DT::formatStyle(dt, "From", backgroundColor = DT::styleEqual("Claude", "#ede9fe"))
      dt })
    output$p_scen_msg <- renderUI({ m <- scen_msg(); sc <- scen(); if (is.null(m)) return(NULL)
      common <- if (is.null(sc) || !nrow(sc) || is.null(sc$plan)) character(0) else Reduce(intersect, lapply(sc$plan, function(x) if (startsWith(x, "BREAKS: ")) strsplit(sub("^BREAKS: ", "", x), "; ", fixed = TRUE)[[1]] else character(0)))
      common <- common[!grepl("^Higher time-frame", common)]
      tagList(tags$div(style = sprintf("margin:6px 0; font-weight:700; color:%s;", if (m[[1]]) "#166534" else "#b91c1c"), m[[2]]),
        if (!is.null(sc) && nrow(sc) && !is.null(sc$evidence)) { u <- sc[!sc$blocked, , drop = FALSE]; pv <- sum(u$ev_proven %in% TRUE)   # **********
          tags$div(style = sprintf("margin:6px 0; padding:8px 12px; border-radius:8px; font-weight:700; background:%s; color:%s;", if (pv) "#dcfce7" else "#fef3c7", if (pv) "#14532d" else "#78350f"),
            if (pv) sprintf("%d scenario(s) have a PROVEN record above break-even (see Evidence). The others are not proven.", pv)
            else "No scenario has a proven edge right now. The baseline is what ANY trade with these distances does here, about break-even before you add anything; a set-up record with few cases proves nothing. Standing aside is a valid decision; if you trade, it is your judgement: keep your usual size, write your reason.") },
        if (!is.null(sc) && nrow(sc)) { ok <- sum(!sc$blocked)
          tags$div(style = sprintf("margin:6px 0; padding:6px 10px; border-radius:8px; font-weight:700; background:%s; color:%s;", if (ok) "#dcfce7" else "#fee2e2", if (ok) "#166534" else "#991b1b"),
            if (ok) sprintf("%d of %d scenario(s) fit your trading plan (Plan ***** = OK or half size). Only these can be sent.", ok, nrow(sc))
            else paste0("No scenario fits your trading plan right now, so none can be sent", if (length(common)) paste0(": every one breaks ", paste(common, collapse = "; ")) else "", ". Wait until the rule is met (for example the session opens or the news window passes) and work them out again.")) }) })
    output$p_pick_ui <- renderUI({ sc <- scen(); if (is.null(sc)) return(NULL); sc <- sc[!sc$blocked, , drop = FALSE]; if (!nrow(sc)) return(cc_rec_note("No scenario that fits your plan to choose.")); rp <- isolate(rec_pending()); radioButtons(session$ns("p_pick"), cc_rec_lab("Your choice (only scenarios that fit your plan)"), setNames(sc$id, ifelse(sc$id %in% rp, paste(sc$id, "(recommended)"), sc$id)), selected = if (length(rp) && rp %in% sc$id) rp else character(0), inline = TRUE) })
    do_use <- function(quiet = FALSE, pick = NULL, size = NULL) { sc <- scen(); pk <- pick %||% input$p_pick; k <- if (is.null(sc) || !length(pk)) NA_integer_ else match(pk[1], sc$id); if (is.null(sc) || isTRUE(is.na(k))) { if (!quiet) note("Choose a scenario first.", "warning"); return() }
      if (isTRUE(sc$blocked[k])) { note(paste("This scenario breaks your plan or a check:", sc$checks[k]), "error"); return() }
      r <- sc[k, ]; d <- attr(sc, "d") %||% 5; updateRadioButtons(session, "o_dir", selected = r$side); updateNumericInput(session, "o_stop", value = round(r$stop, d))
      updateNumericInput(session, "o_target", value = round(r$target, d))
      tk_anchor(list(side = r$side, entry = r$entry, stop = round(r$stop, d), target = round(r$target, d)))
      need <- rrr_min() + tr_num0(input$s_pl_ctr, 0.5); half <- isTRUE(identical(r$fit, "against") && is.finite(r$rrr) && is.finite(need) && r$rrr < need - 1e-9)
      # ********* the size YOU typed is used, never replaced. Only when 'Size you want' is empty is your plan-risk size used (box ticked).
      typed <- if (!is.null(size) && is.finite(size)) size else tr_num0(input$p_size, NA); plan_sz <- suppressWarnings(as.numeric(r$size_plan %||% NA))
      base <- if (is.finite(typed) && typed > 0) typed else if (isTRUE(input$p_size_plan) && isTRUE(is.finite(suppressWarnings(as.numeric(r$size %||% NA))))) as.numeric(r$size) else NA
      if (!is.finite(base)) { note("Type the size you want in box 2 first.", "warning"); return() }
      sz <- if (half) (cc_size_step(base * 0.5, mkt()$size_step %||% NA, mkt()$min_size %||% NA)) else base; if (is.na(sz)) { note("Half of this size is below the smallest deal: skip this trade.", "warning"); return() }
      updateNumericInput(session, "o_size", value = sz)
      updateSelectInput(session, "o_strategy", selected = cc_scen_setup(r))                                         # ******** set-up of the chosen scenario
      m <- scan_meta(); if (!is.null(m$res)) updateTextInput(session, "o_chart", value = cc_chart_label(m$res))
      hh <- suppressWarnings(as.numeric(r$horizon_h %||% NA))[1]; if (!isTRUE(is.finite(hh))) hh <- tr_num0(input$s_hold, NA); if (isTRUE(is.finite(hh))) updateNumericInput(session, "o_hours", value = round(hh, 1))
      updateSelectInput(session, "o_purpose", selected = "ASSESSED")
      note(sprintf("%s copied into the order ticket: %s, size %s%s, %s, chart %s, %s h. Your reasoning boxes are left for you.", r$id, r$side, format(sz), if (half) sprintf(" (HALF of your %s: against the higher time-frame trend with R:R below the extra needed)", format(base)) else if (!(is.finite(typed) && typed > 0)) " (your plan risk, as 'Size you want' was empty)" else " (the size you typed)",
                   names(cc_setup_choices)[match(cc_scen_setup(r), cc_setup_choices)], cc_chart_label(m$res %||% ""), format(hh)), if (half) "warning" else "message") }
    observeEvent(input$p_pick, do_use(quiet = TRUE))   # ******** choosing the radio button fills the whole ticket
    observeEvent(input$p_use, withProgress(message = "Filling the ticket...", value = 0.2, do_use()))

    # ---- Claude's suggested trades: Capital.com data + patterns + (by default) today's Morning Sheet from BigQuery
    if (is.null(morning_fn)) morning_fn <- function(day) {
      if (is.null(api_manager) || !isTRUE(api_manager$bq_authenticated)) return(list(ok = FALSE, why = "BigQuery is not connected."))
      st <- records_store %||% tr_make_store(tr_bq_backend(api_manager)); sh <- tr_read_current(st, "morning_sheets")   # *********** the Trading Desk's own store: its rows are already in memory, so no new BigQuery read each time
      has <- !is.null(sh) && nrow(sh) && any(!is.na(sh$sheet_date) & as.Date(sh$sheet_date) == day)
      if (!has) return(list(ok = FALSE, why = sprintf("No Morning Sheet for %s in BigQuery.", format(day, "%d/%m/%Y")), missing = TRUE))
      ms <- tryCatch(cc_morning_sheet(sh, tryCatch(tr_read_current(st, "morning_levels"), error = function(e) NULL), day),
                     error = function(e) { cat("[C.C] Morning Sheet found but not read:", conditionMessage(e), "\n"); list(error = conditionMessage(e)) })
      if (!is.null(ms$error)) list(ok = FALSE, why = sprintf("Today's Morning Sheet IS in BigQuery but the app could not read it (%s). Please report this.", ms$error), missing = FALSE)
      else c(list(ok = TRUE), ms) }
    # ---- Improvement #3: this week's trend summary (Claude + web search), saved as a WEEK_BIAS event -----------------------
    wk <- reactiveVal(NULL); wk_loaded <- reactiveVal(FALSE)
    observe({ if (isTRUE(wk_loaded())) return(); ev <- tryCatch(events_t(), error = function(e) NULL); if (is.null(ev)) return(); wk_loaded(TRUE); w <- tryCatch(wb_from_events(ev, now_fn()), error = function(e) NULL); if (!is.null(w)) wk(w) })
    wk_for <- function(f, side) { w <- wk(); if (is.null(w)) return(list(fit = "no summary", text = "")); r <- wb_market_row(w, f$epic %||% "", f$name %||% ""); list(fit = wb_fit(side, r), text = wb_line(r), row = r) }
    observeEvent(input$wb_go, { mk <- trimws(strsplit(input$wb_markets %||% "", ",")[[1]]); f <- mkt(); if (!is.null(f)) mk <- unique(c(mk, f$name %||% f$epic))
      if (!length(mk[nzchar(mk)])) { note("Type at least one market.", "warning"); return() }
      res <- withProgress(message = "Claude is searching the web for last week's and this week's trend (1-3 minutes)...", value = 0.4, tryCatch({
        x <- api_manager$call_claude_web(wb_prompt(mk, now_fn()), max_tokens = 6000, max_searches = 8); w <- wb_parse(x$text, x$sources); if (is.null(w) || !nrow(w$markets)) stop("the reply had no market biases")
        store$write("events", wb_event_row(w, cc_id("EV"))); w$saved_at <- Sys.time(); w }, error = function(e) { note(paste("The weekly summary could not be written:", conditionMessage(e)), "error"); cat("[C.C] weekly summary failed:", conditionMessage(e), "\n"); NULL }))
      if (!is.null(res)) { wk(res); cat(sprintf("[C.C] weekly summary saved: %s\n", paste(sprintf("%s %s", res$markets$market, res$markets$bias), collapse = ", "))); note("This week's summary is saved to BigQuery and used by the scenarios and the plan check.", "message") } })
    output$wb_out <- renderUI({ w <- wk(); if (is.null(w)) return(cc_rec_note("No summary for this week yet."))
      f <- mkt(); r <- if (is.null(f)) NULL else wb_market_row(w, f$epic %||% "", f$name %||% "")
      col <- function(b) switch(b, UP = "#15803d", DOWN = "#b91c1c", "#475569")
      tagList(tags$div(style = "font-size:12.5px; margin:6px 0;", tags$b(sprintf("Week of %s", w$week_of)), if (!is.null(w$saved_at)) sprintf(" (written %s UK)", format(as.POSIXct(w$saved_at, tz = "UTC"), "%a %d/%m %H:%M", tz = "Europe/London"))),
        tags$p(style = "font-size:12.5px;", tags$b("Last week: "), w$last_week), tags$p(style = "font-size:12.5px;", tags$b("This week: "), w$this_week),
        if (!is.null(r)) tags$div(style = sprintf("border-left:4px solid %s; background:#fff; padding:6px 10px; margin:6px 0; font-size:13px;", col(r$bias[1])), tags$b("This market: "), wb_line(r)),
        tags$table(class = "table table-condensed", style = "font-size:12px; background:#fff;", tags$tr(tags$th("Market"), tags$th("Bias"), tags$th("Conf."), tags$th("Drivers"), tags$th("Key events"), tags$th("Cancels if")),
          lapply(seq_len(nrow(w$markets)), function(i) { m <- w$markets[i, ]; tags$tr(tags$td(m$market), tags$td(style = sprintf("color:%s; font-weight:800;", col(m$bias)), m$bias), tags$td(m$confidence), tags$td(m$drivers), tags$td(m$key_events), tags$td(m$cancel_if)) })),
        if (NROW(w$sources)) tags$details(tags$summary(style = "cursor:pointer; font-size:12px;", sprintf("Sources (%d)", nrow(w$sources))), tags$ul(style = "font-size:11.5px;", lapply(seq_len(nrow(w$sources)), function(i) tags$li(tags$a(href = w$sources$url[i], target = "_blank", w$sources$title[i] %||% w$sources$url[i])))))) })
    ms_today <- reactiveVal(NULL)
    load_ms <- function() { day <- as.Date(format(now_fn(), "%Y-%m-%d", tz = "Europe/London"))
      r <- tryCatch(morning_fn(day), error = function(e) list(ok = FALSE, why = paste("Could not read it:", conditionMessage(e)), missing = FALSE))
      cat("[C.C] Morning Sheet of", format(day), ":", if (isTRUE(r$ok)) "found" else r$why, "\n"); ms_today(r); r }
    observeEvent(input$p_ms_reload, withProgress(message = "Reading today's Morning Sheet from BigQuery...", value = 0.3, load_ms()))
    output$p_ms_ui <- renderUI({ r <- ms_today(); if (is.null(r)) r <- isolate(load_ms())
      if (isTRUE(r$ok)) tagList(radioButtons(session$ns("p_ms_use"), cc_rec_lab("Include today's Morning Sheet"), c("Yes" = "yes", "No" = "no"), selected = isolate(input$p_ms_use) %||% "yes", inline = TRUE),
                                tags$div(style = "font-size:12px; color:#166534;", icon("check"), sprintf(" Today's Morning Sheet found in BigQuery (saved %s UK).", format(r$saved_at, "%H:%M", tz = "Europe/London"))))
      else tagList(radioButtons(session$ns("p_ms_use"), cc_rec_lab("Include today's Morning Sheet"), c("Not available" = "no"), selected = "no", inline = TRUE),
                   tags$div(style = "font-size:12px; color:#b45309; font-weight:700;", icon("triangle-exclamation"), " ", r$why,
                            if (isTRUE(r$missing)) " This option is not available until you make today's sheet (2. Morning Sheet), then press 'Look again'. Your plan expects one before any trade." else "")) })
    output$p_hist_info <- renderUI({ trades(); claude_info(); input$p_hist_use; ht <- tryCatch(cc_recent_trades(tryCatch(store$current("trades"), error = function(e) trades()), now_fn(), 4), error = function(e) NULL); n <- if (is.null(ht)) 0L else nrow(ht)
      days <- format(rev(cc_prev_workdays(now_fn(), 4)), "%a %d/%m")
      tags$div(style = "font-size:12px; color:#475569; margin-top:8px;", sprintf("%d trade(s) found: %s and today.", n, paste(days, collapse = ", "))) })
    claude_info <- reactiveVal(NULL); rec_pending <- reactiveVal(NULL)
    do_suggest <- function() { sc <- scen(); s <- scan(); f <- mkt(); a <- acct()
      if (is.null(sc) || is.null(s) || is.null(f) || is.null(a)) { note("Work out the scenarios first (it reads the price now).", "warning"); return() }
      asked <- !identical(input$p_ms_use, "no");   # ******** default: include the Morning Sheet whenever there is one
      r <- if (asked) tryCatch(ms_today() %||% load_ms(), error = function(e) list(ok = FALSE, why = conditionMessage(e))) else NULL
      use <- asked && isTRUE(r$ok); t0 <- Sys.time(); p <- ""; tx <- ""
      h_asked <- isTRUE(input$p_hist_use); ht <- if (h_asked) tryCatch(cc_recent_trades(tryCatch(store$current("trades"), error = function(e) trades()), now_fn(), 4), error = function(e) NULL) else NULL
      h_txt <- if (!is.null(ht) && nrow(ht)) cc_recent_trades_text(ht, atr_now()) else NULL; h_n <- if (is.null(ht)) 0L else nrow(ht)
      res <- tryCatch({
        f2 <- tryCatch(cc_market_facts(client$market(f$epic)), error = function(e) f); mkt(f2)
        pcs <- lapply(c("BUY", "SELL"), function(sd) tryCatch(cbind(side = sd, cc_plan_check(plan_args(sd, NA, tr_num0(input$p_size, NA), NA, "OTHER", f2, a, list(pct = NA, note = ""))), stringsAsFactors = FALSE), error = function(e) NULL))
        pc <- do.call(rbind, pcs); pc <- if (is.null(pc)) NULL else pc[!grepl("^(Deals per day|Daily loss|Correlated|Plan point)", pc$rule) | pc$side == "BUY", , drop = FALSE]
        rules_text <- if (is.null(pc)) "" else paste(sprintf("- [%s] %s: %s (%s)", pc$side, pc$rule, ifelse(is.na(pc$ok), ifelse(pc$mode %in% "off", "switched off by the trader", "not set / no limit"), ifelse(pc$ok, "OK now", ifelse(pc$mode %in% "warn", "FAILS now (warning only: allowed by the trader)", "FAILS now"))), pc$detail), collapse = "\n")
        plan <- list(min_rrr = rrr_min(), risk_pct = input$s_risk, hold_h = round(hold_h(), 1), rules_text = rules_text)
        rules <- sc[sc$source != "Claude", , drop = FALSE]
        p <- cc_suggest_prompt(s, f2, rules, plan, if (use) r$text else NULL, now_fn(), history = h_txt, week = tryCatch(wb_prompt_text(wk(), f2$epic %||% "", f2$name %||% ""), error = function(e) NULL))
        cat(sprintf("[C.C] asking Claude for suggested trades %s (prompt %d characters)\n", if (use) "WITH the Morning Sheet" else "without the Morning Sheet", nchar(p)))
        x <- withProgress(message = sprintf("Claude is working out suggested trades%s...", if (use) " with the Morning Sheet" else ""), value = 0.5, vision_fn(p))
        tx <- if (is.list(x)) x$text else x; out <- cc_suggest_parse(tx, f2, rrr_min())
        if (!isTRUE(out$ok)) stop(out$error)
        if (!is.null(out$estimates)) rules$claude_p <- out$estimates$claude_p[match(rules$id, out$estimates$id)]
        sz <- tr_num0(input$p_size, NA); cl <- if (!is.null(out$rows) && nrow(out$rows)) add_facts(out$rows, f2, a, sz) else NULL
        rules <- add_facts(rules, f2, a, sz)
        keep <- intersect(names(rules), if (is.null(cl)) names(rules) else names(cl)); all <- rbind(rules[, keep, drop = FALSE], if (!is.null(cl)) cl[, keep, drop = FALSE])
        for (k in c("ccy", "d", "at")) attr(all, k) <- attr(rules, k); all <- add_htf(all, f2$epic); scen(all); save_scenarios(all, if (use) "CLAUDE_WITH_MS" else "CLAUDE")
        cl2 <- all[all$source == "Claude", , drop = FALSE]
        rec <- cc_pick_recommended(all, if (nrow(cl2)) cl2$id[1] else NA_character_)   # *********** always one recommended trade
        if (!is.null(rec) && isTRUE(rec$fits)) { updateRadioButtons(session, "p_pick", selected = rec$id); rec_pending(rec$id) }
        list(ok = TRUE, text = out$summary, stand = out$stand_aside %||% "", n = nrow(cl2), fit = sum(!cl2$blocked), used = use, rows = cl2, review = out$past_review %||% "",
             rec = if (is.null(rec)) NULL else c(rec, list(row = all[rec$k, , drop = FALSE])))
      }, error = function(e) list(ok = FALSE, text = conditionMessage(e), used = use, n = 0L, fit = 0L))
      res$h_asked <- h_asked; res$h_n <- h_n; res$asked <- asked; res$ms_why <- if (asked && !use) (r$why %||% "not found for today") else ""; res$secs <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
      claude_info(res)
      w <- tryCatch(store$write("claude_suggestions", data.frame(call_id = cc_id("CS"), epic = f$epic, morning_sheet_asked = asked, morning_sheet_used = isTRUE(res$used),
        morning_sheet_note = res$ms_why, ok = isTRUE(res$ok), seconds = res$secs, n_suggested = as.integer(res$n %||% 0L), n_fit_plan = as.integer(res$fit %||% 0L), summary = if (isTRUE(res$ok)) res$text else "",
        stand_aside_reason = res$stand %||% "", error = if (isTRUE(res$ok)) "" else res$text, prompt_chars = nchar(p), rows_json = if (is.null(res$rows)) "[]" else cc_json(res$rows[, intersect(c("id", "side", "entry", "stop", "target", "rrr", "claude_p", "blocked", "plan", "note"), names(res$rows))]),
        reply_text = tx, history_asked = h_asked, history_n = as.integer(h_n), past_trades_review = res$review %||% "", stringsAsFactors = FALSE)), error = function(e) paste("not saved:", conditionMessage(e)))
      cat(sprintf("[C.C] Claude suggestions: ok=%s, %s trade(s), %s fit the plan, %.1fs, Morning Sheet %s; saved: %s\n", isTRUE(res$ok), res$n %||% 0, res$fit %||% 0, res$secs,
                  if (isTRUE(res$used)) "used" else if (asked) paste("NOT loaded:", res$ms_why) else "not asked", w)) }
    observeEvent(input$p_claude, withProgress(message = "Asking the Claude API for the recommended trade...", value = 0.2, do_suggest()))
    # ********* no button can stop the app: an unexpected error is shown as a message and logged, the session goes on
    safely <- function(f, what) { force(f); function(...) tryCatch(f(...), error = function(e) { cat("[C.C]", what, "failed:", conditionMessage(e), "\n")
      note(sprintf("%s did not complete: %s. Nothing was sent. Try again; if it repeats, send the R console lines.", what, conditionMessage(e)), "error"); invisible(NULL) }) }
    do_use <- safely(do_use, "Filling the ticket"); do_build <- safely(do_build, "Working out the scenarios"); do_suggest <- safely(do_suggest, "The Claude API recommendation")
    do_reading <- safely(do_reading, "The Claude API chart reading"); do_load <- safely(do_load, "Loading the chart")

    rec_box <- function(rc) { if (is.null(rc) || is.null(rc$row) || !NROW(rc$row)) return(NULL); x <- rc$row; f <- mkt(); d <- attr(scen(), "d") %||% cc_px_decimals(f)
      now <- if (is.null(f)) NA else if (x$side == "BUY") f$offer else f$bid
      lv <- function(v) if (is.finite(now) && is.finite(v)) sprintf("%s (%+.*f from now)", cc_fmt_px(v, d), d, v - now) else cc_fmt_px(v, d)
      tags$div(style = sprintf("border:2px solid %s; background:#fff; border-radius:8px; padding:6px 10px; margin:4px 0 6px;", if (isTRUE(rc$fits)) "#16a34a" else "#dc2626"),
        tags$div(style = "font-size:14px; font-weight:800;", if (isTRUE(rc$fits)) sprintf("Recommended trade: %s", if (startsWith(x$id, x$side)) x$id else paste(x$side, x$id)) else sprintf("NO TRADE now. Closest scenario, for information: %s", if (startsWith(x$id, x$side)) x$id else paste(x$side, x$id))),
        tags$div(sprintf("Entry %s | Stop %s | Target %s | R:R %.2f", lv(x$entry), lv(x$stop), lv(x$target), as.numeric(x$rrr %||% NA))),
        if (!is.null(x$score) && is.finite(x$score)) tags$div(tags$span(style = sprintf("background:%s; color:#fff; border-radius:6px; padding:1px 8px; font-weight:800;", if (x$score >= 65) "#16a34a" else if (x$score >= 50) "#d97706" else "#dc2626"), sprintf("Score %d / 100 (%s)", as.integer(x$score), cc_score_band(x$score))),
          sprintf(" Chance of target first %.0f%% against a break-even of %.0f%%. %s", x$chance, as.numeric(x$be_pct %||% NA), x$score_why %||% "")),
        tags$div(sprintf("Evidence: %s | break-even %s", x$evidence %||% "-", if (is.finite(as.numeric(x$be_pct %||% NA))) sprintf("%.0f%%", as.numeric(x$be_pct)) else "-")),
        tags$div(style = sprintf("font-weight:700; color:%s;", if (isTRUE(rc$fits)) "#166534" else "#b91c1c"), rc$why,
          if (isTRUE(rc$fits)) " It is selected in Your choice and the ticket is filled: check it and press Send." else " Wait and analyse again when that changes.")) }
    output$p_claude_out <- renderUI({ r <- claude_info(); if (is.null(r)) return(NULL)
      ms <- if (isTRUE(r$asked) && !isTRUE(r$used)) tags$div(style = "color:#b45309; font-weight:700;", "Morning Sheet asked for but NOT loaded (", r$ms_why, "): Claude worked without it.") else NULL
      if (isTRUE(r$h_asked)) ms <- tagList(ms, if (isTRUE(r$h_n > 0)) tags$div(style = "background:#ecfeff; border:1px solid #a5f3fc; border-radius:6px; padding:4px 8px; margin-bottom:4px;",
        tags$b(sprintf("Review of your last %d trade(s) (previous 4 working days, from BigQuery): ", r$h_n)), if (nzchar(r$review %||% "")) r$review else "no review returned.")
        else tags$div(style = "color:#64748b;", "No trades found in BigQuery for the previous 4 working days."))
      if (!isTRUE(r$ok)) return(tags$div(style = "color:#b91c1c; font-weight:700; margin-top:6px;", ms, "Claude could not suggest trades: ", r$text, sprintf(" (after %.0f s). The call is saved in cc_claude_suggestions.", r$secs %||% NA)))
      rb <- rec_box(r$rec)
      if (!isTRUE(r$n > 0)) return(tags$div(style = "font-size:12.5px; margin-top:6px; background:#fef3c7; border:1px solid #fcd34d; border-radius:8px; padding:6px 10px;", ms, rb,
        if (nzchar(r$stand %||% "")) tags$div(tags$b("Cautions: "), r$stand), r$text, tags$div(style = "color:#64748b;", sprintf("Claude sees no trade worth taking now. Answer in %.0f s; saved in cc_claude_suggestions.", r$secs %||% NA))))
      tags$div(style = "font-size:12.5px; margin-top:6px; background:#f5f3ff; border:1px solid #ddd6fe; border-radius:8px; padding:6px 10px;",
        ms, rb, tags$b(sprintf("Claude suggested %d trade(s) %s; %d fit your plan (rows marked Claude in the table). ", r$n, if (isTRUE(r$used)) "using today's Morning Sheet" else "WITHOUT the Morning Sheet", r$fit)),
        r$text, if (nzchar(r$stand %||% "")) tags$div(tags$b("Cautions: "), r$stand), tags$div(style = "color:#64748b; margin-top:3px;", "Claude's chance is an estimate; the baseline comes from this market's candles and is not a forecast; see Evidence for what is proven. Nothing Claude writes is copied into your reasoning boxes.")) })

    # *********** the ticket keeps a chosen scenario's stop and target as DISTANCES: its levels follow the live price (as Send
    # always did), so the R:R shown, checked and sent is the scenario's. Typing your own stop or target makes them fixed prices.
    tk_anchor <- reactiveVal(NULL)
    tk_levels <- function(entry, d) { an <- tk_anchor(); stp <- tr_num0(input$o_stop, NA); tgt <- tr_num0(input$o_target, NA); tol <- 10^-d / 2 + 1e-12
      on <- !is.null(an) && identical(an$side, input$o_dir) && isTRUE(is.finite(entry) && is.finite(stp) && is.finite(tgt) && abs(stp - an$stop) <= tol && abs(tgt - an$target) <= tol)
      if (!on) return(list(stop = stp, target = tgt, shift = 0, follows = FALSE))
      sh <- cc_shift_levels(an$entry, entry, an$stop, an$target, d); list(stop = sh$stop, target = sh$target, shift = sh$shift, follows = TRUE) }
    ticket <- reactive({ f <- mkt(); a <- acct(); sz <- tr_num0(input$o_size, NA); type <- "MARKET"   # deals only: never a working order
      entry <- if (is.null(f)) NA else if (input$o_dir == "BUY") f$offer else f$bid
      if (is.null(f) || is.null(a)) return(list(errors = "Choose the market (tab 3 (Market & Patterns)) and read the account first.", warnings = character(0)))
      fx <- fx_info(f$currency, a$currency); lv <- tk_levels(entry, cc_px_decimals(f)); o_stop <- lv$stop; o_target <- lv$target
      b <- cc_budget(input$o_dir, entry, o_stop, o_target, sz, f$lot_size, fx$rate, a$balance, a$available, f$margin_factor, f$margin_unit,
                     f$offer - f$bid, open_risk(), input$s_risk, input$s_cap, rrr_min(), f$min_size, f$min_stop_distance)
      b$errors <- c(b$errors, cc_order_problems(input$o_dir, "MARKET", NA, o_stop, o_target, f$bid, f$offer, f$min_stop_distance), cc_market_closed(f, now_fn()),
                    cc_size_problems(sz, NA, f$max_size, f$size_step %||% NA))
      if (!isTRUE(client$is_demo())) b$errors <- c(b$errors, "The connection is not the DEMO environment: this app does not send orders.")
      mr <- setup_min(input$o_strategy %||% "PATTERN")   # ******** the minimum reward:risk of the ticket's set-up (general minimum when not set): a rule, the deal is blocked below it
      if (is.finite(mr) && is.finite(b$rrr) && b$rrr < mr - 1e-6) { b$warnings <- setdiff(b$warnings, grep("Reward:risk", b$warnings, value = TRUE))
        b$errors <- c(b$errors, sprintf("Reward:risk %.2f is below the minimum %.2f for %s: choose the scenario again (Analyse) rather than stretching the target.", b$rrr, mr, names(cc_setup_choices)[match(input$o_strategy, cc_setup_choices)] %||% "this set-up")) }
      ps <- tr_num0(input$p_size, NA)   # ****** never send more than the size you set (the 06/11 deal went out at 104.3 instead of 0.5)
      if (is.finite(ps) && ps > 0 && is.finite(sz) && sz > ps + 1e-9) b$errors <- c(b$errors, sprintf("Size %s is bigger than the size you set in box 1 (%s): this app never sends more than your size.", format(sz), format(ps)))
      b$errors <- unique(b$errors)
      s <- scan(); if (!is.null(s) && s$regime == "MIXED") b$warnings <- c(b$warnings, "Regime is MIXED (ADX between your thresholds): your plan says no trade.")
      d <- cc_px_decimals(f); stp <- o_stop
      if (!is.null(s) && is.finite(stp) && is.finite(entry)) { atr <- s$ctx$a[s$n]; sd <- abs(entry - stp)
        if (is.finite(atr) && atr > 0 && sd < 0.5 * atr) b$warnings <- c(b$warnings, sprintf("The stop is only %s from the entry (%.2f x ATR %s): ordinary %s-minute swings may hit it.", cc_fmt_px(sd, d), sd / atr, cc_fmt_px(atr, d), s$ctx$minutes)) }
      for (k in c("o_stop", "o_target")) { v <- if (k == "o_stop") o_stop else o_target; if (is.finite(v) && abs(v - round(v, d)) > 1e-9) b$warnings <- c(b$warnings, sprintf("%s has more than %d decimals: it will be sent as %s.", c(o_stop = "The stop", o_target = "The target")[[k]], d, cc_fmt_px(round(v, d), d))) }
      c(b, list(stop = o_stop, target = o_target, shift = lv$shift, follows = lv$follows, entry = entry, ccy = a$currency, fx = fx, d = d, now = if (input$o_dir == "BUY") f$offer else f$bid)) })
    output$o_checks <- renderUI({ t <- ticket()
      tagList(if (isTRUE(t$follows)) tags$div(style = "background:#ecfeff; border:1px solid #67e8f9; border-radius:8px; padding:6px 12px; margin:6px 0; font-size:13px; font-weight:600; color:#155e75;",
                sprintf("The stop and target follow the price, keeping the scenario's distances: at the price now they are stop %s and target %s%s. This is what is checked and sent. Type your own stop or target to fix them as prices.",
                        cc_fmt_px(t$stop, t$d), cc_fmt_px(t$target, t$d), if (isTRUE(abs(t$shift) >= 10^-t$d / 2)) sprintf(" (price moved %+.*f since the scenario)", as.integer(t$d), t$shift) else "")),
              if (is.finite(t$risk_account %||% NA)) tags$div(style = "background:#fff; border-radius:8px; padding:8px 12px; margin:6px 0; font-size:13px;",
                sprintf("Price now %s | entry %s | stop %s (%s from now) | target %s (%s from now) | risk %s points = %s (%s%% of balance) | reward %s | R:R %s | balance if stopped %s, if target %s | margin %s",
                        cc_fmt_px(t$now, t$d), cc_fmt_px(t$entry, t$d), cc_fmt_px(t$stop, t$d), cc_vs_now(t$stop, t$now, t$d),
                        cc_fmt_px(t$target, t$d), cc_vs_now(t$target, t$now, t$d), cc_fmt(t$risk_points, 4), cc_money(t$risk_account, t$ccy), cc_fmt(t$risk_pct, 2), cc_money(t$reward_account, t$ccy), cc_fmt(t$rrr, 2),
                        cc_money(t$balance_if_stop, t$ccy), cc_money(t$balance_if_target, t$ccy), cc_money(t$margin_account, t$ccy))),
        if (length(t$errors)) tags$div(style = "color:#b91c1c; font-weight:700;", icon("circle-xmark"), " ", paste(t$errors, collapse = " ")),
        if (length(t$warnings)) tags$div(style = "color:#b45309;", icon("triangle-exclamation"), " ", paste(t$warnings, collapse = " "))) })
    observeEvent(input$o_send, withProgress(message = "Checking the deal against your plan...", value = 0.3, { t <- ticket()
      if (length(t$errors)) { note(paste(t$errors, collapse = " "), "error"); return() }
      if (!isTRUE(input$o_ok)) { note("Tick the box to confirm you have checked the order.", "warning"); return() }
      pc <- plan_chk(); bad <- if (is.null(pc)) character(0) else pc$rule[cc_plan_hard(pc)]
      if (length(bad) && !nzchar(trimws(input$o_break %||% ""))) { note(paste0("This deal breaks your plan (", paste(bad, collapse = "; "), "). Write the reason in 'Reason for breaking a rule' to send it anyway."), "error"); return() }
      f <- mkt(); showModal(modalDialog(title = "Open this deal on the Capital.com DEMO account?",
        tags$p(sprintf("%s %s of %s at the market (a deal, active at once), stop %s, target %s, Reward:Risk %s.", input$o_dir, input$o_size, f$name %||% f$epic, cc_fmt_px(t$stop, t$d), cc_fmt_px(t$target, t$d), cc_fmt(t$rrr, 2))),
        tags$p(sprintf("Money at risk to the stop: %s (%s%% of your balance).", cc_money(t$risk_account, t$ccy), cc_fmt(t$risk_pct, 2))),
        if (grepl("^half_", input$s_mgr %||% "")) tags$p(style = "color:#5b21b6;", sprintf("Your exit rule (Setup) is '%s': this opens as TWO deals of half the size, the first with its target at +1 R, the second with the full target. The total risk is the same.", cc_manage_label[[input$s_mgr]])),
        if (length(t$warnings)) tags$p(style = "color:#b45309;", paste(t$warnings, collapse = " ")),
        footer = tagList(modalButton("No, go back"), actionButton(session$ns("o_confirm"), "Yes, send it", class = "btn-danger")))) }))
    observeEvent(input$o_confirm, withProgress(message = "Sending the deal to Capital.com and saving it to BigQuery...", value = 0.3, { removeModal(); f0 <- mkt(); a <- acct(); t <- ticket(); s <- scan()
      gt <- NA_real_
      # the price of this moment (the ticket may be minutes old), and every price rounded to the market's decimals
      f <- tryCatch(cc_market_facts(client$market(f0$epic)), error = function(e) f0); if (!is.finite(f$bid %||% NA)) f <- f0; mkt(f)
      d <- cc_px_decimals(f); typ <- "MARKET"; lvl <- NA_real_
      stp <- cc_round_px(t$stop %||% tr_num0(input$o_stop, NA), d); tgt <- cc_round_px(t$target %||% tr_num0(input$o_target, NA), d); shift_note <- ""
      if (typ == "MARKET") { now_px <- if (input$o_dir == "BUY") f$offer else f$bid; sh <- cc_shift_levels(t$entry, now_px, stp, tgt, d)
        if (is.finite(sh$shift) && abs(sh$shift) >= 10^-d / 2) {
          shift_note <- sprintf(" The price moved %s%s since the ticket was worked out (%s to %s), so the stop (%s) and the target (%s) moved with it, keeping their distances.",
                                if (sh$shift > 0) "+" else "-", cc_fmt_px(abs(sh$shift), d), cc_fmt_px(t$entry, d), cc_fmt_px(now_px, d), cc_fmt_px(sh$stop, d), cc_fmt_px(sh$target, d))
          stp <- sh$stop; tgt <- sh$target } }
      prob <- c(cc_order_problems(input$o_dir, typ, lvl, stp, tgt, f$bid, f$offer, f$min_stop_distance), cc_market_closed(f, now_fn()), cc_size_problems(input$o_size, f$min_size, f$max_size, f$size_step %||% NA))
      if (length(prob)) { cat("[C.C] order not sent:", paste(prob, collapse = " "), "\n"); note(paste(prob, collapse = " "), "error")
        output$o_result <- renderUI(tags$div(style = "margin-top:8px; font-weight:700; color:#b91c1c;", "Not sent (nothing reached Capital.com): ", paste(prob, collapse = " "),
                                             sprintf(" Price now: bid %s / offer %s.", cc_fmt_px(f$bid, d), cc_fmt_px(f$offer, d)))); return() }
      cat(sprintf("[C.C] sending %s %s size %s %s: entry %s, stop %s, target %s (%d decimals)%s\n", input$o_dir, typ, input$o_size, f$epic, if (typ == "MARKET") "at the market" else cc_fmt_px(lvl, d),
                  cc_fmt_px(stp, d), cc_fmt_px(tgt, d), d, if (nzchar(shift_note)) sprintf(", shifted %s", cc_fmt_px(sh$shift, d)) else ""))
      # 24 Dec 2026: an exit rule that takes half at +1 R opens two half deals (Capital.com cannot close part of a position):
      # the first has its target at +1 R, the second keeps the full target; the trade manager moves the second's stop.
      rule <- input$s_mgr %||% "be"; ent0 <- if (input$o_dir == "BUY") f$offer else f$bid
      parts <- if (grepl("^half_", rule)) cc_split_parts(input$o_dir, input$o_size, ent0, stp, tgt, f$size_step %||% NA, f$min_size %||% NA, d) else list(list(size = input$o_size, target = tgt, label = ""))
      grp <- if (length(parts) > 1) cc_id("GRP") else NA_character_; done <- list()
      split_note <- if (grepl("^half_", rule) && length(parts) == 1) " Sent as one deal: the size is too small to split in two halves." else ""
      for (pp in parts) { o_size <- pp$size; tgt <- pp$target
        res <- tryCatch(client$open_position(f$epic, input$o_dir, o_size, stp, tgt),   # a deal (position), never a working order
                        error = function(e) list(dealStatus = "ERROR", reason = conditionMessage(e)))
        if (!identical(toupper(res$dealStatus %||% ""), "ACCEPTED")) { res$reason <- cc_explain_error(res$reason %||% res$dealStatus); cat("[C.C] order not accepted:", res$reason, "\n") }
        accepted <- identical(toupper(res$dealStatus %||% ""), "ACCEPTED"); tid <- cc_id("CC"); scan_id <- NA_character_
        if (!is.null(s)) scan_id <- tryCatch(as.character(save_scan(trade_id = tid, note = "chart at order")), error = function(e) { cat("[C.C] scan not saved:", conditionMessage(e), "\n"); NA_character_ })
        row <- data.frame(trade_id = tid, record_version = 1L, source = "APP", environment = client$environment(), account_id = a$account_id, account_currency = a$currency,
          epic = f$epic, market_name = f$name, instrument_currency = f$currency, direction = input$o_dir, size = o_size, lot_size = f$lot_size, order_type = "MARKET",
          order_level = if (TRUE) NA else lvl, good_till = if (is.finite(gt)) now_fn() + gt * 3600 else NA, deal_reference = res$dealReference %||% NA,
          # market order: deal_id = the POSITION's id (as the positions list shows it), order_deal_id = the confirmation's id
          order_deal_id = res$dealId %||% NA, deal_id = if (TRUE) res$position_deal_id %||% res$dealId %||% NA else NA,
          status = if (!accepted) "REJECTED" else if (TRUE) "OPEN" else "ORDER_WORKING", placed_ts = now_fn(),
          entry_ts = if (accepted && TRUE) cc_ts(res$date) else NA, entry_level = if (accepted && TRUE) cc_num(res$level) else NA,
          stop_initial = stp, stop_level = stp, target_level = tgt, fx_rate = t$fx$rate, risk_account = t$risk_account, reward_account = t$reward_account,
          purpose = input$o_purpose, strategy = input$o_strategy, chart_period = if (nzchar(input$o_chart %||% "")) input$o_chart else "15 Min", expected_hours = { h <- tr_num0(input$o_hours, NA); if (is.finite(h)) h else tr_num0(input$s_hold, NA) },   # ******************
          setup_fund = input$o_fund, setup_tech = input$o_tech, trigger_text = input$o_trigger, execution_text = input$o_exec, stop_reason = input$o_stopwhy, target_reason = input$o_tgtwhy,
          mood_entry = input$o_mood, scan_id = scan_id, scenario_json = cc_scenario_snapshot(scen(), input$p_pick, isTRUE(input$o_c_incl), claude_info(), hold_h()),
          warnings = paste(c(t$warnings, { w <- tryCatch({ q <- isolate(plan_chk()); q$rule[cc_plan_warn(q)] }, error = function(e) character(0)); if (length(w)) paste0("Plan deviation (rule on Warn): ", paste(w, collapse = "; "), ".") }), collapse = " "), rules_version = rules_now(), edge_code = tryCatch({ k9 <- match(input$p_pick, scen()$id); scen()$edge_code[k9] }, error = function(e) NA_character_) %||% NA_character_, edge_exp_r = tryCatch({ k9 <- match(input$p_pick, scen()$id); as.numeric(scen()$sim_exp_r[k9]) }, error = function(e) NA_real_) %||% NA_real_, spread_entry = suppressWarnings(as.numeric(f$offer - f$bid)),
          notes = { nt <- c(if (nzchar(pp$label)) paste0("Split deal, ", pp$label, ", group ", grp, "."), if (!accepted) paste("Not accepted:", res$reason %||% res$dealStatus)); if (length(nt)) paste(nt, collapse = " ") else NA_character_ }, group_id = grp, stringsAsFactors = FALSE)
        if (accepted && TRUE && is.finite(row$entry_level)) {   # the money at risk from the real fill
          b2 <- cc_budget(input$o_dir, row$entry_level, stp, tgt, o_size, f$lot_size, t$fx$rate, a$balance, a$available)
          row$risk_account <- b2$risk_account; row$reward_account <- b2$reward_account }
        saved_where <- store$write("trades", row)
        cat(sprintf("[C.C] trade %s recorded (%s) as %s\n", tid, saved_where, row$status))
        store$write("events", data.frame(event_id = cc_id("EV"), trade_id = tid, event_type = "ORDER_MARKET", deal_reference = row$deal_reference, deal_id = res$dealId %||% NA,
                                         deal_status = res$dealStatus %||% NA, level = cc_num(res$level), stop_level = stp, target_level = tgt,
                                         request_json = cc_json(res$request %||% list()), response_json = cc_json(res[setdiff(names(res), "request")]), note = res$reason %||% NA))
        fs <- tryCatch({ sc0 <- scen(); k0 <- if (is.null(sc0)) NA_integer_ else match(input$p_pick %||% "", sc0$id); if (is.na(k0)) NULL else sc0[k0, , drop = FALSE] }, error = function(e) NULL)
        if (!is.null(fs) && is.finite(fs$ml_p %||% NA)) store$write("events", data.frame(event_id = cc_id("EV"), trade_id = tid, event_type = "ML_SCORE", note = fs$ml_line,
                                         response_json = cc_json(list(p = fs$ml_p, be = fs$ml_be, trust = fs$ml_trust)), stringsAsFactors = FALSE))
        store$write("events", data.frame(event_id = cc_id("EV"), trade_id = tid, event_type = "PRE_TRADE", note = sprintf("Mood %s, confidence %s (1-5)", input$o_mood, input$o_conf %||% NA),
                                         response_json = cc_json(list(mood = input$o_mood, confidence = input$o_conf)), stringsAsFactors = FALSE))
        pc <- isolate(plan_chk()); if (!is.null(pc)) { bad <- pc[cc_plan_hard(pc), , drop = FALSE]; wr <- pc$rule[cc_plan_warn(pc)]
          store$write("events", data.frame(event_id = cc_id("EV"), trade_id = tid, event_type = "PLAN_CHECK",
            note = paste0(if (nrow(bad)) paste0("Rules broken: ", paste(bad$rule, collapse = "; "), ". Reason: ", trimws(input$o_break %||% "")) else "All blocking plan rules met.",
                          if (length(wr)) paste0(" Rules on Warn broken (deviation): ", paste(wr, collapse = "; "), ".") else "", " | ", paste(sprintf("%s: %s", pc$rule, ifelse(is.na(pc$ok), ifelse(pc$mode %in% "off", "off", "not set"), ifelse(pc$ok, "ok", ifelse(pc$mode %in% "warn", "WARN", "BROKEN")))), collapse = "; ")), stringsAsFactors = FALSE)) }
        done[[length(done) + 1]] <- list(accepted = accepted, tid = tid, size = o_size, target = tgt, label = pp$label); if (!accepted) break }
      if (length(parts) > 1) shift_note <- paste0(shift_note, sprintf(" Opened as two deals: %s.", paste(vapply(done, function(z) sprintf("%s size %s, target %s (%s, %s)", z$label, format(z$size), cc_fmt_px(z$target, d), z$tid, if (z$accepted) "accepted" else "NOT accepted"), ""), collapse = "; ")))
      shift_note <- paste0(shift_note, split_note)
      touch(); read_account(); updateCheckboxInput(session, "o_ok", value = FALSE)
      output$o_result <- renderUI(tags$div(style = sprintf("margin-top:8px; font-weight:700; color:%s;", if (accepted) "#166534" else "#b91c1c"),
        if (accepted) sprintf("Deal opened on Capital.com (it is in Trades now): %s, deal %s%s. Stop %s, target %s. Saved as %s.%s", res$dealStatus, res$dealId %||% "-", if (TRUE) sprintf(", filled at %s", cc_fmt_px(cc_num(res$level), d)) else sprintf(", %s at %s", tolower(typ), cc_fmt_px(lvl, d)),
                              cc_fmt_px(stp, d), cc_fmt_px(tgt, d), tid, paste0(shift_note, if (identical(saved_where, "bigquery")) " Recorded in BigQuery (cc_trades) as OPEN. *****" else " Recorded; it is uploaded to BigQuery (cc_trades) when BigQuery is connected. *****"))
        else sprintf("Not accepted: %s Saved as %s with status REJECTED.", res$reason %||% res$dealStatus, tid)))
      note(if (accepted) "Deal opened." else "Deal not accepted.", if (accepted) "message" else "error") }))

    # ---- positions, orders, sync -------------------------------------------------------------------------------
    live <- reactiveVal(list(pos = data.frame(), ord = data.frame(), at = NULL))
    read_live <- function() { if (!client$connected()) return(invisible(NULL))
      p <- tryCatch(cc_positions_df(client$positions()), error = function(e) { note(conditionMessage(e), "error"); data.frame() })
      o <- tryCatch(cc_orders_df(client$working_orders()), error = function(e) data.frame()); live(list(pos = p, ord = o, at = now_fn())); invisible(TRUE) }
    output$closed_tbl <- save_renderDT({ t <- trades(); t <- t[t$status %in% "CLOSED", , drop = FALSE]
      if (nrow(t)) t <- t[is.na(t$exit_ts) | t$exit_ts >= now_fn() - 14 * 86400, , drop = FALSE]
      if (!nrow(t)) return(DT::datatable(data.frame(Note = "No closed trades in the last 14 days (press Sync)."), rownames = FALSE, options = list(dom = "t")))
      t <- t[order(t$exit_ts, decreasing = TRUE), , drop = FALSE]
      pnl <- ifelse(is.finite(t$pnl_account_booked), t$pnl_account_booked, t$pnl_account_est)
      d <- data.frame(Trade = t$trade_id, Market = t$market_name %||% t$epic, Side = t$direction, Size = t$size, Entry = t$entry_level,
                      Exit = ifelse(is.finite(t$exit_level) & t$exit_level > 0, format(t$exit_level), "not known yet"),
                      Closed = format(t$exit_ts, "%d %b %H:%M", tz = "Europe/London"), `Exit code` = t$exit_code,
                      Result = sprintf("%s%s", cc_money(pnl, t$account_currency), ifelse(is.finite(t$pnl_account_booked), " (booked)", " (estimate)")), check.names = FALSE)
      DT::datatable(d, rownames = FALSE, options = list(dom = "t", pageLength = 20)) })
    do_sync <- function() { if (!ready()) return(); read_live(); a <- read_account(); lv <- live()
      tr <- trades(); last <- if (nrow(tr)) suppressWarnings(max(c(tr$placed_ts, tr$entry_ts), na.rm = TRUE)) else -Inf
      from <- max(now_fn() - 7 * 86400, if (is.finite(as.numeric(last))) last - 86400 else now_fn() - 2 * 86400)
      act <- tryCatch(cc_activity_df(cc_activity_range(client, from, now_fn())), error = function(e) { note(paste("Activity:", conditionMessage(e)), "warning"); data.frame() })
      tx <- tryCatch(cc_transactions_df(cc_transactions_range(client, from, now_fn())), error = function(e) { note(paste("Transactions:", conditionMessage(e)), "warning"); data.frame() })
      if (nrow(act)) { act$row_id <- paste(act$deal_id, act$date_utc, act$type, act$status); old <- tbl("activity"); new <- act[!(act$row_id %in% old$row_id), , drop = FALSE]; if (nrow(new)) store$write("activity", new) }
      if (nrow(tx)) { tx$row_id <- paste(tx$reference, tx$date_utc, tx$type, tx$amount); old <- tbl("transactions"); new <- tx[!(tx$row_id %in% old$row_id), , drop = FALSE]; if (nrow(new)) store$write("transactions", new) }
      if (!is.null(a)) store$write("account", data.frame(snap_id = cc_id("AC"), account_id = a$account_id, currency = a$currency, balance = a$balance, deposit = a$deposit, profit_loss = a$profit_loss, available = a$available))
      # everything earlier syncs saved + what was just read (transactions: Capital.com gives only the last 24 hours)
      both <- function(old, new) { if (!nrow(new)) return(old); if (!nrow(old)) return(new); cm <- intersect(names(old), names(new))
        x <- rbind(old[, cm, drop = FALSE], new[, cm, drop = FALSE]); x[!duplicated(x$row_id, fromLast = TRUE), , drop = FALSE] }
      act <- both(tbl("activity"), act); tx <- both(tbl("transactions"), tx)
      rc <- cc_reconcile(tr, lv$pos, lv$ord, act, tx, account_currency = a$currency %||% NA, fx_fun = function(ccy) fx_info(ccy, a$currency %||% NA)$rate, now = now_fn())
      if (!is.null(rc$updated)) { up <- rc$updated; if (!is.null(a)) up$balance_after[up$status == "CLOSED" & is.na(up$balance_after)] <- a$balance; store$write("trades", up) }
      if (!is.null(rc$new)) store$write("trades", rc$new); if (!is.null(rc$events)) store$write("events", rc$events)
      touch(); output$sync_out <- renderUI(tags$div(style = "font-size:12.5px; margin:6px 0;", tags$b(sprintf("Synced at %s UK. ", format(now_fn(), "%H:%M:%S", tz = "Europe/London"))),
        if (length(rc$messages)) tags$ul(lapply(rc$messages, tags$li)) else "No changes needed.", tags$div(style = "margin-top:4px;", cc_trades_state(tbl("trades"))))) }
    # ***** recorded deals in Plan & Order: open ones from BigQuery, closed today; the check runs the same sync as Positions
    output$o_open_tbl <- save_renderDT({ tr <- trades(); now <- now_fn(); day <- format(now, "%Y-%m-%d", tz = "Europe/London")
      x <- tr[tr$status %in% c("OPEN", "ORDER_WORKING") | (tr$status %in% "CLOSED" & format(tr$exit_ts, "%Y-%m-%d", tz = "Europe/London") %in% day), , drop = FALSE]
      if (!nrow(x)) return(DT::datatable(data.frame(Note = "No deal recorded as open, and none closed today."), rownames = FALSE, options = list(dom = "t")))
      x <- x[order(x$status != "OPEN", -as.numeric(x$placed_ts)), , drop = FALSE]; pl <- ifelse(is.finite(x$pnl_account_booked), x$pnl_account_booked, x$pnl_account_est)
      DT::datatable(data.frame(Trade = x$trade_id, Status = x$status, Market = x$epic, Side = x$direction, Size = x$size, `Opened (UK)` = format(x$entry_ts, "%d/%m %H:%M", tz = "Europe/London"),
        Entry = x$entry_level, Stop = x$stop_level, Target = x$target_level, `Closed (UK)` = ifelse(is.na(x$exit_ts), "", format(x$exit_ts, "%d/%m %H:%M", tz = "Europe/London")),
        Exit = x$exit_level, Code = x$exit_code, `Result (acct ccy)` = round(pl, 2), `Deal id` = x$deal_id, check.names = FALSE),
        rownames = FALSE, options = list(dom = "t", pageLength = 20, scrollX = TRUE)) })
    observeEvent(input$o_check, withProgress(message = "Checking the recorded deals on Capital.com and BigQuery...", value = 0.3, { cat("[C.C] Check recorded deals pressed\n"); tryCatch({ if (!isTRUE(ready())) stop("Capital.com is not connected (API Configuration)."); do_sync(); output$o_check_out <- renderUI(tags$div(style = "color:#166534; font-weight:700; margin:6px 0;",
        icon("check"), sprintf(" Checked on Capital.com at %s UK; BigQuery updated. Details in the Positions tab.", format(now_fn(), "%H:%M:%S", tz = "Europe/London")))) },
      error = function(e) output$o_check_out <- renderUI(tags$div(style = "color:#b91c1c; font-weight:700;", "Check failed: ", conditionMessage(e)))) }))
    observeEvent(input$sync, withProgress(message = "Syncing deals from Capital.com to BigQuery...", value = 0.3, { cat("[C.C] Sync pressed\n"); tryCatch(do_sync(), error = function(e) { cat("[C.C] Sync failed:", conditionMessage(e), "\n")
      output$sync_out <- renderUI(tags$div(style = "color:#b91c1c; font-weight:700;", "Sync failed: ", conditionMessage(e))) }) }))
    # records check once per session, as soon as BigQuery is there: no Capital.com needed (uses the saved history)
    checked <- reactiveVal(FALSE)
    observe({ if (checked()) return(); if (!isTRUE(tryCatch(store$connected(), error = function(e) FALSE))) { invalidateLater(3000); return() }
      checked(TRUE)
      rc <- tryCatch(cc_repair_records(tbl("trades"), tbl("activity"), tbl("transactions")), error = function(e) { cat("[C.C] records check failed:", conditionMessage(e), "\n"); NULL })
      if (is.null(rc)) return()
      if (!is.null(rc$updated)) store$write("trades", rc$updated); if (!is.null(rc$events)) store$write("events", rc$events)
      cat("[C.C] records check:", if (length(rc$messages)) paste(rc$messages, collapse = " | ") else "all trades consistent", "\n")
      if (length(rc$messages)) { touch(); note(paste(rc$messages, collapse = " "), "message")
        output$sync_out <- renderUI(tags$div(style = "font-size:12.5px; margin:6px 0;", tags$b("Records check (from the saved history): "), tags$ul(lapply(rc$messages, tags$li)))) } })
    observe({ if (!isTRUE(input$auto_sync)) return(); invalidateLater(60000); isolate(if (client$connected()) read_live()) })
    output$pos_tbl <- save_renderDT({ p <- live()$pos; if (!nrow(p)) return(DT::datatable(data.frame(Note = "No open positions (press Sync)."), rownames = FALSE, options = list(dom = "t")))
      a <- acct(); cy <- a$currency %||% ""; fx <- vapply(p$currency, function(z) fx_info(z, cy)$rate, 0)
      DT::datatable(data.frame(Market = p$name, Epic = p$epic, Direction = p$direction, Size = p$size, Entry = p$level, Stop = p$stop_level, Target = p$profit_level,
                               `Open P/L` = cc_money(p$upl, p$currency), `Open P/L (account)` = cc_money(p$upl * fx, cy), Opened = p$created_utc, `Deal ID` = p$deal_id, check.names = FALSE),
                    rownames = FALSE, options = list(dom = "t", scrollX = TRUE)) })
    observe({ p <- live()$pos; updateSelectInput(session, "pos_pick", choices = if (nrow(p)) setNames(p$deal_id, sprintf("%s %s %s @ %s", p$direction, p$size, p$epic, p$level)) else c("(none)" = "")) })
    output$ord_tbl <- save_renderDT({ o <- live()$ord; if (!nrow(o)) return(DT::datatable(data.frame(Note = "No working orders."), rownames = FALSE, options = list(dom = "t")))
      DT::datatable(o[, c("name", "epic", "direction", "type", "size", "level", "stop_distance", "profit_distance", "good_till", "deal_id")], rownames = FALSE, options = list(dom = "t", scrollX = TRUE)) })
    observe({ o <- live()$ord; updateSelectInput(session, "ord_pick", choices = if (nrow(o)) setNames(o$deal_id, sprintf("%s %s %s %s @ %s", o$type, o$direction, o$size, o$epic, o$level)) else c("(none)" = "")) })
    trade_of <- function(deal_id) { t <- trades(); if (!nrow(t)) return(NULL); t <- t[!(t$status %in% "DUPLICATE"), , drop = FALSE]
      r <- t[t$deal_id %in% deal_id | t$order_deal_id %in% deal_id, , drop = FALSE]; if (nrow(r)) r[1, ] else NULL }
    new_version <- function(r, ...) { ch <- list(...); for (k in names(ch)) r[[k]] <- ch[[k]]; r$record_version <- (if (is.na(r$record_version)) 0L else r$record_version) + 1L; store$write("trades", r) }
    act_msg <- function(txt, ok = TRUE) output$act_out <- renderUI(tags$div(style = sprintf("margin-top:8px; font-weight:700; color:%s;", if (ok) "#166534" else "#b91c1c"), txt))
    # ****** in-trade management: on 04/11 price went 1.37 points (about 2R) in favour and then hit the stop; break-even at +1R would have saved it
    observeEvent(input$pos_be, withProgress(message = "Moving the stop to break-even on Capital.com...", value = 0.3, { p <- live()$pos; k <- match(input$pos_pick, p$deal_id); if (is.na(k)) { note("Choose the position first.", "warning"); return() }
      updateNumericInput(session, "pos_stop", value = as.numeric(p$level[k]))
      note(sprintf("New stop filled with the entry %s. Press 'Change stop / target' to send it (only when price is at least 1R in your favour).", p$level[k])) }))
    observeEvent(input$pos_update, withProgress(message = "Updating the position on Capital.com...", value = 0.3, { id <- input$pos_pick; if (!nzchar(id %||% "")) return()
      res <- tryCatch(client$update_position(id, tr_num0(input$pos_stop, NA), tr_num0(input$pos_tgt, NA)), error = function(e) list(dealStatus = "ERROR", reason = conditionMessage(e)))
      ok <- identical(toupper(res$dealStatus %||% ""), "ACCEPTED"); r <- trade_of(id)
      store$write("events", data.frame(event_id = cc_id("EV"), trade_id = if (is.null(r)) NA else r$trade_id, event_type = "LEVELS_CHANGED", deal_id = id, deal_status = res$dealStatus %||% NA,
                                       stop_level = tr_num0(input$pos_stop, NA), target_level = tr_num0(input$pos_tgt, NA), request_json = cc_json(res$request %||% list()), note = input$pos_why))
      if (ok && !is.null(r)) new_version(r, stop_level = if (is.finite(tr_num0(input$pos_stop, NA))) input$pos_stop else r$stop_level, target_level = if (is.finite(tr_num0(input$pos_tgt, NA))) input$pos_tgt else r$target_level)
      read_live(); touch(); act_msg(if (ok) "Stop / target changed." else paste("Not accepted:", res$reason %||% res$dealStatus), ok) }))
    observeEvent(input$pos_close, { id <- input$pos_pick; if (!nzchar(id %||% "")) return()
      showModal(modalDialog(title = "Close this position on the DEMO account?", footer = tagList(modalButton("No"), actionButton(session$ns("pos_close_ok"), "Yes, close it", class = "btn-warning")))) })
    observeEvent(input$pos_close_ok, withProgress(message = "Closing the position on Capital.com...", value = 0.3, { removeModal(); id <- input$pos_pick
      res <- tryCatch(client$close_position(id), error = function(e) list(dealStatus = "ERROR", reason = conditionMessage(e))); ok <- identical(toupper(res$dealStatus %||% ""), "ACCEPTED"); r <- trade_of(id)
      store$write("events", data.frame(event_id = cc_id("EV"), trade_id = if (is.null(r)) NA else r$trade_id, event_type = "CLOSE_REQUESTED", deal_id = id, deal_status = res$dealStatus %||% NA, level = cc_num(res$level), note = input$pos_why))
      if (ok && !is.null(r)) { xl <- cc_num(res$level); d <- if (toupper(r$direction) == "BUY") 1 else -1; pnl_i <- d * (xl - r$entry_level) * cc_value_per_point(r$size, r$lot_size)
        fx <- fx_info(r$instrument_currency, r$account_currency)$rate
        new_version(r, status = "CLOSED", exit_level = xl, exit_ts = now_fn(), pnl_instrument = pnl_i, fx_rate = fx, pnl_account_est = pnl_i * fx, exit_code = "ME") }
      read_live(); touch(); act_msg(if (ok) sprintf("Closed at %s (exit code ME: closed by hand). Sync later to add the amount Capital.com booked.", cc_fmt(cc_num(res$level), 4)) else paste("Not accepted:", res$reason %||% res$dealStatus), ok) }))
    observeEvent(input$ord_cancel, withProgress(message = "Cancelling the order on Capital.com...", value = 0.3, { id <- input$ord_pick; if (!nzchar(id %||% "")) return()
      res <- tryCatch(client$cancel_working_order(id), error = function(e) list(dealStatus = "ERROR", reason = conditionMessage(e))); ok <- identical(toupper(res$dealStatus %||% ""), "ACCEPTED"); r <- trade_of(id)
      store$write("events", data.frame(event_id = cc_id("EV"), trade_id = if (is.null(r)) NA else r$trade_id, event_type = "ORDER_CANCELLED", deal_id = id, deal_status = res$dealStatus %||% NA, note = input$pos_why))
      if (ok && !is.null(r)) new_version(r, status = "CANCELLED")
      read_live(); touch(); act_msg(if (ok) "Order cancelled." else paste("Not accepted:", res$reason %||% res$dealStatus), ok) }))

    # ---- journal -----------------------------------------------------------------------------------------------
    observe({ t <- trades(); if (!nrow(t)) { updateSelectInput(session, "j_trade", choices = c("(no trades yet)" = "")); return() }
      t <- t[order(t$placed_ts, t$entry_ts, decreasing = TRUE, na.last = TRUE), , drop = FALSE]
      cur <- isolate(input$j_trade)
      updateSelectInput(session, "j_trade", choices = setNames(t$trade_id, sprintf("%s | %s %s %s | %s | %s", t$trade_id, t$direction, t$size, t$market_name %||% t$epic, t$status,
                                                                                    format(t$entry_ts, "%d/%m %H:%M", tz = "Europe/London"))), selected = if (!is.null(cur) && cur %in% t$trade_id) cur else t$trade_id[1]) })
    jrow <- reactive({ t <- trades(); id <- input$j_trade %||% ""; if (!nzchar(id) || !nrow(t)) NULL else t[t$trade_id == id, , drop = FALSE][1, ] })
    observeEvent(input$j_trade, { r <- jrow(); if (is.null(r)) return()
      for (p in list(c("j_fund", "setup_fund"), c("j_tech", "setup_tech"), c("j_trigger", "trigger_text"), c("j_exec", "execution_text"), c("j_stopwhy", "stop_reason"), c("j_tgtwhy", "target_reason"),
                     c("j_why", "exit_reason"), c("j_lessons", "lessons"), c("j_analysis", "analysis"), c("j_devnote", "deviation_note")))
        updateTextAreaInput(session, p[1], value = if (!cc_blank(r[[p[2]]])) r[[p[2]]] else { au <- j_auto(); v <- if (is.null(au)) NULL else au[[p[2]]]; if (cc_blank(v)) "" else v })   # ****************** your words, else the app's
      updateSelectInput(session, "j_purpose", selected = r$purpose %||% "PRACTICE"); updateTextInput(session, "j_chart", value = j_chart_auto(r))
      updateNumericInput(session, "j_hours", value = j_hours_auto(r)); updateSelectInput(session, "j_code", selected = if (is.na(r$exit_code)) "" else r$exit_code)
      updateRadioButtons(session, "j_followed", selected = if (is.na(r$plan_followed)) "Y" else r$plan_followed); updateSelectInput(session, "j_devtype", selected = if (is.na(r$deviation_type)) "" else r$deviation_type)
      if (!is.na(r$mood_exit)) updateSliderInput(session, "j_mood", value = r$mood_exit) })
    output$j_facts <- renderUI({ r <- jrow(); if (is.null(r)) return(NULL); cy <- r$account_currency %||% ""; ic <- r$instrument_currency %||% ""
      pnl <- if (is.finite(r$pnl_account_booked)) r$pnl_account_booked else r$pnl_account_est
      tags$div(style = "display:flex; flex-wrap:wrap;",
        cc_rec_tile("Trade", sprintf("%s %s", r$direction, r$size), sprintf("%s | %s order | %s", r$market_name %||% r$epic, r$order_type, r$status)),
        cc_rec_tile("Entry", cc_fmt(r$entry_level, 4), format(r$entry_ts, "%d/%m/%Y %H:%M UK", tz = "Europe/London")),
        cc_rec_tile("Stop / Target", sprintf("%s / %s", cc_fmt(r$stop_level, 4), cc_fmt(r$target_level, 4)), sprintf("initial stop %s", cc_fmt(r$stop_initial, 4))),
        cc_rec_tile("Exit", cc_fmt(r$exit_level, 4), if (is.na(r$exit_ts)) "open" else format(r$exit_ts, "%d/%m/%Y %H:%M UK", tz = "Europe/London")),
        cc_rec_tile("P/L", cc_money(pnl, cy), sprintf("%s in %s; %s", cc_money(r$pnl_instrument, ic), ic, if (is.finite(r$pnl_account_booked)) "as booked by Capital.com" else "estimated at the day's rate")),
        cc_rec_tile("Risk at entry", cc_money(r$risk_account, cy), sprintf("exit code %s", if (is.na(r$exit_code)) "-" else r$exit_code))) })
    # ---- closed trade: full data (times, slippage, result in points / currency / R, best and worst while open)
    j_bars <- reactive({ r <- jrow(); if (is.null(r) || !identical(r$status, "CLOSED") || !client$connected()) return(NULL)
      t0 <- r$entry_ts; t1 <- r$exit_ts; if (is.na(t0)) return(NULL); if (is.na(t1)) t1 <- t0 + 3600
      span <- as.numeric(difftime(t1, t0, units = "mins")); res <- if (span <= 600) "MINUTE" else if (span <= 3000) "MINUTE_5" else "MINUTE_15"
      tryCatch(cc_fetch_bars(client, r$epic, res, t0 - 2 * 3600, min(now_fn(), t1 + 3 * 3600)), error = function(e) { cat("[C.C] candles for the trade:", conditionMessage(e), "\n"); NULL }) })
    j_sum <- reactive({ r <- jrow(); if (is.null(r) || !identical(r$status, "CLOSED")) return(NULL); cc_trade_summary(r, j_bars(), tbl("activity")) })
    output$j_summary <- renderUI({ sm <- j_sum(); if (is.null(sm)) return(NULL)
      tags$div(style = "background:#fff; border:1px solid #e2e8f0; border-radius:8px; padding:8px 12px; margin:6px 0; font-size:13px;",
        tags$b("Trade data (from Capital.com)"), tags$ul(style = "margin:4px 0 0 0;", lapply(cc_summary_lines(sm), tags$li))) })
    # ---- the Individual Trade Sheet: built from what is on screen, on demand (download, Dropbox) ------------------
    j_scan <- reactive({ r <- jrow(); if (is.null(r)) return(NULL); sc <- tbl("scans")
      sc <- sc[sc$trade_id %in% r$trade_id | (!is.na(r$scan_id) & sc$scan_id %in% r$scan_id), , drop = FALSE]; if (nrow(sc)) sc[nrow(sc), , drop = FALSE] else NULL })
    j_scen <- reactive({ r <- jrow(); if (is.null(r)) NULL else cc_scenario_read(r$scenario_json) })
    # ****************** what the sheet's boxes fall back to when the record and the screen are empty
    trade_day <- function(r) { t0 <- if (!is.null(r$entry_ts) && !is.na(r$entry_ts)) r$entry_ts else r$placed_ts; if (is.null(t0) || is.na(t0)) NA else as.Date(format(as.POSIXct(t0, tz = "UTC"), "%Y-%m-%d", tz = "Europe/London")) }
    j_ms <- reactive({ r <- jrow(); if (is.null(r)) return(NULL); day <- trade_day(r); if (is.na(day)) return(NULL); x <- tryCatch(morning_fn(day), error = function(e) NULL); if (isTRUE(x$ok)) x else NULL })
    j_auto <- reactive({ r <- jrow(); if (is.null(r)) return(NULL); sr <- j_scen()
      tryCatch(cc_auto_reasons(r, sr, tryCatch(j_pats(), error = function(e) NULL), j_scan(), j_ms(), NULL, if (is.finite(suppressWarnings(as.numeric(sr$d %||% NA)))) as.numeric(sr$d) else 3),
               error = function(e) { cat("[C.C] reasons not worked out:", conditionMessage(e), "\n"); NULL }) })
    j_chart_auto <- function(r) { if (!cc_blank(r$chart_period)) return(r$chart_period); sc <- j_scan(); if (!is.null(sc) && !is.na(sc$resolution[1])) cc_chart_label(sc$resolution[1]) else "15 Min" }
    j_hours_auto <- function(r) { h <- suppressWarnings(as.numeric(r$expected_hours)); if (isTRUE(is.finite(h))) return(h); h <- suppressWarnings(as.numeric(j_scen()$hold_h %||% NA))[1]
      if (isTRUE(is.finite(h))) h else tr_num0(input$s_hold, NA) }
    j_pats <- reactive({ sc <- j_scan(); if (is.null(sc)) NULL else cc_scan_patterns(sc$current_json) })
    c_latest <- function(tid) { e <- tbl("events"); e <- e[e$trade_id %in% tid & e$event_type %in% "C_ANALYSIS", , drop = FALSE]
      if (!nrow(e)) return(NULL); e <- e[order(e$saved_at), , drop = FALSE]; e[nrow(e), , drop = FALSE] }
    j_status_line <- function(r) { dd <- suppressWarnings(as.numeric(j_scen()$d)); cc_fmt <- function(x, k) cc_fmt_px(x, if (is.finite(dd)) dd else 3); switch(r$status %||% "",
      ORDER_WORKING = sprintf("Status: the %s order at %s has not been filled yet (placed %s UK). Nothing was bought or sold, so no money has been made or lost.", tolower(r$order_type), cc_fmt(r$order_level, 4), format(r$placed_ts, "%d/%m/%Y %H:%M", tz = "Europe/London")),
      CANCELLED = sprintf("Status: the %s order at %s was cancelled before it was filled. No trade took place.", tolower(r$order_type), cc_fmt(r$order_level, 4)),
      EXPIRED = sprintf("Status: the %s order at %s expired without being filled. No trade took place.", tolower(r$order_type), cc_fmt(r$order_level, 4)),
      REJECTED = sprintf("Status: Capital.com did not accept the order. %s", r$notes %||% ""),
      OPEN = "Status: the trade is still open; the exit part of the sheet is not filled yet.", "") }
    build_sheet <- function(want_pdf = FALSE) { r <- jrow(); if (is.null(r)) stop("Choose a trade first.")
      r <- as.data.frame(utils::modifyList(as.list(r), j_form(r)), stringsAsFactors = FALSE)   # the sheet always uses what is on screen
      au <- j_auto(); for (k in c("setup_fund", "setup_tech", "trigger_text", "execution_text", "stop_reason", "target_reason", "exit_reason")) if (cc_blank(r[[k]]) && !is.null(au) && !cc_blank(au[[k]])) r[[k]] <- au[[k]]   # ****************** no empty box
      if (cc_blank(r$chart_period)) r$chart_period <- j_chart_auto(r); if (!isTRUE(is.finite(suppressWarnings(as.numeric(r$expected_hours))))) r$expected_hours <- j_hours_auto(r)
      closed <- identical(r$status, "CLOSED"); sm <- if (closed) j_sum() else NULL
      dir <- file.path(tempdir(), paste0(r$trade_id, "_", format(Sys.time(), "%H%M%OS3"))); dir.create(dir, showWarnings = FALSE, recursive = TRUE); pics <- list(); f1 <- NA_character_
      sc <- j_scan()
      if (!is.null(sc)) { scf <- store$full_row("scans", sc$scan_id); if (nrow(scf)) sc <- scf[nrow(scf), , drop = FALSE]; rs <- tryCatch(cc_scan_restore(sc$bars_json), error = function(e) NULL)
        if (!is.null(rs)) { s0 <- rs$scan; ix <- s0$show_from:s0$n; bb <- s0$ctx$b[ix, ]
          sh <- lapply(s0$current, function(o) { if (!is.null(o$lines)) { o$lines$x0 <- o$lines$x0 - s0$show_from + 1; o$lines$x1 <- o$lines$x1 - s0$show_from + 1
              o$lines <- o$lines[o$lines$x1 >= 1, , drop = FALSE]; o$lines$x0 <- pmax(1, o$lines$x0) }; o })
          f1 <- file.path(dir, "order_chart.png")
          cc_chart_png(bb, f1, sprintf("%s when the order was placed, %s candles, patterns drawn", r$market_name %||% r$epic, names(cc_candles)[cc_candles == sc$resolution] %||% ""),
                       entry = if (is.finite(r$entry_level)) r$entry_level else r$order_level, stop = r$stop_initial, target = r$target_level, patterns = sh,
                       caption = paste("Own work: Capital.com prices; patterns found by the app's rules:", paste(s0$current_df$label, collapse = ", ")))
          pics[[length(pics) + 1]] <- data.frame(slot = "entry", event_id = NA, caption = if (nzchar(r$chart_period %||% "")) r$chart_period else "Entry chart", path = f1, stringsAsFactors = FALSE) } }
      if (closed) { b <- j_bars(); if (!is.null(b) && nrow(b)) { f2 <- file.path(dir, "exit_chart.png")
        cc_chart_png(b, f2, sprintf("%s: the trade, from 2 hours before entry to 3 hours after exit", r$market_name %||% r$epic), entry = r$entry_level, stop = r$stop_initial,
                     target = r$target_level, exit = r$exit_level, t_open = sm$open_ts, t_close = sm$close_ts, caption = "Own work: Capital.com prices (mid). Shaded: the trade was open.")
        pics[[length(pics) + 1]] <- data.frame(slot = "exit", event_id = NA, caption = "Exit and post-exit", path = f2, stringsAsFactors = FALSE) } }
      ctx <- cc_context_items(j_scen(), j_pats(), input$j_c %||% "", isTRUE(input$j_c_incl), f1, if (closed) "" else j_status_line(r))
      day <- as.Date(format(if (closed) sm$open_ts %||% r$entry_ts else r$placed_ts, "%Y-%m-%d", tz = "Europe/London"))
      docx <- file.path(dir, tr_trade_filename(r$market_name %||% r$epic, if (is.na(day)) Sys.Date() else day))
      cc_trade_sheet(r, sm, input$s_name %||% "", if (length(pics)) do.call(rbind, pics) else list(), docx, context = ctx)
      pdf <- if (want_pdf) tryCatch(tr_docx_to_pdf(docx), error = function(e) NA_character_) else NA_character_
      cat("[C.C] trade sheet built:", basename(docx), if (want_pdf) (if (!is.na(pdf)) "+ PDF" else "(no PDF: LibreOffice not found)") else "", "\n")
      list(docx = docx, pdf = pdf, trade_id = r$trade_id) }
    j_fname <- function(ext) { r <- jrow(); if (is.null(r)) return(paste0("trade_sheet.", ext))
      day <- as.Date(format(if (!is.na(r$entry_ts)) r$entry_ts else r$placed_ts, "%Y-%m-%d", tz = "Europe/London"))
      sub("\\.docx$", paste0(".", ext), tr_trade_filename(r$market_name %||% r$epic, if (is.na(day)) Sys.Date() else day)) }
    has_pdf <- !is.na(tryCatch(tr_find_soffice(), error = function(e) NA_character_))
    output$j_dl_ui <- renderUI({ if (is.null(jrow())) return(tags$span(style = "color:#64748b;", "Choose a trade above to download its sheet."))
      tagList(downloadButton(session$ns("j_dl_docx"), "Download Word", icon = icon("file-word")),
              if (has_pdf) downloadButton(session$ns("j_dl_pdf"), "Download PDF", icon = icon("file-pdf"))
              else tags$span(style = "color:#b45309; font-size:12px; margin-left:6px;", "PDF: LibreOffice is not installed on this PC (download the Word file and use Save as PDF).")) })
    dl_fail <- function(e) { cat("[C.C] trade sheet download failed:", conditionMessage(e), "\n"); showNotification(paste("The sheet could not be built:", conditionMessage(e)), type = "error", duration = 10); stop(e) }
    output$j_dl_docx <- downloadHandler(filename = function() j_fname("docx"),
      content = function(f) tryCatch({ x <- withProgress(message = "Building the Individual Trade Sheet (Word)...", value = 0.5, build_sheet(FALSE)); file.copy(x$docx, f, overwrite = TRUE) }, error = dl_fail),
      contentType = "application/vnd.openxmlformats-officedocument.wordprocessingml.document")
    output$j_dl_pdf <- downloadHandler(filename = function() j_fname("pdf"),
      content = function(f) tryCatch({ x <- withProgress(message = "Building the Individual Trade Sheet (PDF)...", value = 0.5, build_sheet(TRUE))
        if (is.na(x$pdf)) stop("LibreOffice could not convert the Word file to PDF."); file.copy(x$pdf, f, overwrite = TRUE) }, error = dl_fail),
      contentType = "application/pdf")
    observeEvent(input$j_drop, withProgress(message = "Building the sheet and saving it to Dropbox...", value = 0.3, { if (is.null(jrow())) return()
      out <- withProgress(message = "Writing the sheet to Dropbox...", value = 0.4, tryCatch({ x <- build_sheet(TRUE)
        x$saved <- tr_save_sheet(c(x$docx, x$pdf), "trade")
        if (!is.null(x$saved) && nrow(x$saved) && any(x$saved$ok)) tryCatch({ store$write("events", data.frame(event_id = cc_id("EV"), trade_id = jrow()$trade_id, event_type = "TRADE_SHEET", note = paste(basename(c(x$docx, x$pdf)), collapse = ", "), request_json = NA_character_, response_json = NA_character_, stringsAsFactors = FALSE)); touch() }, error = function(e) NULL)   # *********************
        x }, error = function(e) { cat("[C.C] Dropbox save failed:", conditionMessage(e), "\n"); list(error = conditionMessage(e)) }))
      output$j_sheet_out <- renderUI({ if (!is.null(out$error)) return(tags$div(style = "color:#b91c1c; font-weight:700; margin-top:6px;", "Not saved to Dropbox: ", out$error))
        sv <- out$saved; ok <- !is.null(sv) && nrow(sv) && any(sv$ok)
        tags$div(style = "margin-top:6px; font-size:12.5px;", tags$div(style = sprintf("font-weight:700; color:%s;", if (ok) "#166534" else "#b91c1c"),
            sprintf("%s %s%s", if (ok) "Saved to Dropbox:" else "Not saved to Dropbox:", basename(out$docx), if (!is.na(out$pdf)) " and the PDF" else " (no PDF: LibreOffice is not installed)")),
          if (!is.null(sv) && nrow(sv)) tags$ul(lapply(seq_len(nrow(sv)), function(k) tags$li(sprintf("%s: %s %s", sv$file[k], if (isTRUE(sv$ok[k])) "saved to" else "not saved", paste(sv$where[k], sv$note[k]))))) else NULL) }) }))
    # ---- C analysis ---------------------------------------------------------------------------------------------
    observeEvent(input$j_trade, { r <- jrow(); if (is.null(r)) return(); e <- c_latest(r$trade_id)
      updateTextAreaInput(session, "j_c", value = if (is.null(e) || is.na(e$note)) "" else e$note)
      inc <- if (!is.null(e)) isTRUE(tryCatch(jsonlite::fromJSON(e$response_json)$include, error = function(x) TRUE)) else isTRUE(cc_scenario_read(r$scenario_json)$include_c)
      updateCheckboxInput(session, "j_c_incl", value = inc) }, priority = -1)
    output$j_rec <- renderUI({ r <- jrow(); if (is.null(r)) return(NULL); sl <- cc_scenario_lines(j_scen()); p <- j_pats()
      tags$div(style = "background:#fff; border:1px solid #e9d5ff; border-radius:6px; padding:6px 10px; margin:6px 0; font-size:12.5px;",
        tags$b("Recommended trade saved with the order"),
        if (length(sl)) tags$ul(style = "margin:2px 0;", lapply(sl, tags$li)) else tags$div("No scenario was chosen in the app for this order (or it was placed before scenarios were saved in full)."),
        tags$div(sprintf("Chart at the order: %s. Patterns on it: %s.", if (is.null(j_scan())) "not saved" else "saved", if (is.null(p)) "none" else paste(p$Pattern, collapse = ", "))),
        { st <- j_status_line(r); if (nzchar(st)) tags$div(style = "color:#92400e;", st) }) })
    # the Morning Sheet of the day the order was placed (BigQuery), for the C analysis
    j_ms <- reactive({ r <- jrow(); if (is.null(r)) return(NULL)
      tryCatch({ t0 <- if (!is.na(r$placed_ts %||% NA)) r$placed_ts else r$entry_ts; day <- as.Date(format(t0, "%Y-%m-%d", tz = "Europe/London"))
        x <- tryCatch(morning_fn(day), error = function(e) list(ok = FALSE, why = paste("could not be read:", conditionMessage(e))))
        if (!is.list(x)) x <- list(ok = FALSE, why = "could not be read"); x$day <- day
        cat("[C.C] Morning Sheet of", format(day), "for the C analysis:", if (isTRUE(x$ok)) "loaded" else x$why, "\n"); x },
        error = function(e) list(ok = FALSE, why = paste("could not be read:", conditionMessage(e)), day = NA)) })
    # the tick box itself says whether the sheet of that day was loaded from BigQuery
    output$j_c_ms_ui <- renderUI({ x <- j_ms(); if (is.null(x)) return(NULL); dd <- if (inherits(x$day, "Date")) format(x$day, "%d/%m/%Y") else "the trade's day"
      if (isTRUE(x$ok)) tags$div(style = "background:#f0fdf4; border:1px solid #86efac; border-radius:6px; padding:2px 8px; margin:4px 0;",
        checkboxInput(session$ns("j_c_ms"), tags$span(style = "color:#166534; font-weight:700;", icon("check"),
          sprintf(" C uses the Morning Sheet of %s: LOADED from BigQuery%s", dd, if (!is.null(x$saved_at)) sprintf(" (saved %s UK)", format(x$saved_at, "%H:%M", tz = "Europe/London")) else "")),
          value = isolate(input$j_c_ms) %||% TRUE))
      else tags$div(style = "background:#fffbeb; border:1px solid #fcd34d; border-radius:6px; padding:6px 8px; margin:4px 0; font-size:12.5px; color:#92400e; font-weight:700;",
        icon("circle-xmark"), sprintf(" Morning Sheet of %s NOT loaded: %s. C writes without it (save that day's Morning Sheet in 2. Morning Sheet to include it).",
                                      dd, sub("\\.$", "", sub("^No Morning Sheet for [0-9/]+ in BigQuery", "there is none in BigQuery for that day", x$why %||% "not available")))) })
    c_msg <- reactiveVal(NULL)
    output$j_c_msg <- renderUI({ m <- c_msg(); if (is.null(m)) return(NULL); tags$div(style = sprintf("margin-top:6px; font-weight:700; color:%s;", if (m[[1]]) "#166534" else "#b91c1c"), m[[2]]) })
    observeEvent(input$j_c_write, withProgress(message = "The Claude API is writing the analysis...", value = 0.2, { r <- jrow(); if (is.null(r)) return()
      r <- as.data.frame(utils::modifyList(as.list(r), j_form(r)), stringsAsFactors = FALSE)
      ms <- j_ms(); use_ms <- isTRUE(ms$ok) && !isFALSE(input$j_c_ms); p <- cc_c_prompt(r, if (identical(r$status, "CLOSED")) j_sum() else NULL, j_scen(), j_pats(), if (use_ms) ms$text else NULL)
      out <- withProgress(message = "C is writing the analysis...", value = 0.5, tryCatch({ x <- c_fn(p); trimws(if (is.list(x)) x$text else x) }, error = function(e) structure(conditionMessage(e), class = "err")))
      if (inherits(out, "err") || !nzchar(out %||% "")) { c_msg(list(FALSE, paste("C could not write it:", if (inherits(out, "err")) unclass(out) else "empty answer"))); return() }
      updateTextAreaInput(session, "j_c", value = out); c_msg(list(TRUE, paste0("Written", if (use_ms) " with the Morning Sheet" else " without the Morning Sheet", ". Read it, edit if you want, then 'Save my entries to BigQuery' to keep it.")))
      cat("[C.C] C analysis written for", r$trade_id, "\n") }))
    # ******************* suggestions for the six boxes
    sug <- reactiveVal(NULL); sug_msg <- reactiveVal(NULL); sug_box <- c(setup_fund = "j_fund", setup_tech = "j_tech", trigger_text = "j_trigger", execution_text = "j_exec", stop_reason = "j_stopwhy", target_reason = "j_tgtwhy")
    observeEvent(input$j_trade, { r <- jrow(); sug(NULL); sug_msg(NULL); if (is.null(r)) return(); e <- tbl("events"); e <- e[e$trade_id %in% r$trade_id & e$event_type %in% "FIELD_SUGGESTIONS", , drop = FALSE]
      if (nrow(e)) { e <- e[order(e$saved_at), , drop = FALSE]; x <- tryCatch(as.data.frame(jsonlite::fromJSON(e$response_json[nrow(e)]), stringsAsFactors = FALSE), error = function(z) NULL)
        if (!is.null(x) && nrow(x)) { sug(x); sug_msg(list(TRUE, sprintf("Suggestions saved on %s UK.", format(e$saved_at[nrow(e)], "%d/%m/%Y %H:%M", tz = "Europe/London")))) } } }, ignoreInit = FALSE, priority = -1)
    observeEvent(input$j_sug_go, withProgress(message = "The Claude API is preparing suggestions for the six boxes...", value = 0.2, { r <- jrow(); if (is.null(r)) { sug_msg(list(FALSE, "Choose a trade first.")); return() }
      r <- as.data.frame(utils::modifyList(as.list(r), j_form(r)), stringsAsFactors = FALSE); ms <- j_ms()
      own <- lapply(stats::setNames(names(sug_box), names(sug_box)), function(k) r[[k]])
      p <- cc_field_prompt(r, if (identical(r$status, "CLOSED")) tryCatch(j_sum(), error = function(e) NULL) else NULL, j_scen(), tryCatch(j_pats(), error = function(e) NULL), if (isTRUE(ms$ok)) ms$text else NULL, j_auto(), own)
      setProgress(0.5, message = "Waiting for the Claude API...")
      out <- tryCatch({ x <- vision_fn(p); cc_field_parse(if (is.list(x)) x$text else x) }, error = function(e) structure(conditionMessage(e), class = "err"))
      if (inherits(out, "err") || is.null(out)) { sug_msg(list(FALSE, paste("No suggestions:", if (inherits(out, "err")) unclass(out) else "the answer could not be read. Try again."))); return() }
      sug(out); setProgress(0.9, message = "Saving the suggestions to BigQuery...")
      tryCatch({ store$write("events", data.frame(event_id = cc_id("EV"), trade_id = r$trade_id, event_type = "FIELD_SUGGESTIONS", note = sprintf("Suggestions for the six reason boxes%s", if (isTRUE(ms$ok)) ", with the Morning Sheet" else ""),
        request_json = NA_character_, response_json = as.character(jsonlite::toJSON(out, auto_unbox = TRUE)), stringsAsFactors = FALSE)); touch() }, error = function(e) cat("[C.C] suggestions not saved:", conditionMessage(e), "\n"))
      sug_msg(list(TRUE, paste0("Suggestions ready", if (isTRUE(ms$ok)) " (with that day's Morning Sheet)" else " (no Morning Sheet for that day)", "; saved to BigQuery. Copy only what you agree with.")))
      cat("[C.C] field suggestions written for", r$trade_id, "\n") }))
    lapply(names(sug_box), function(k) observeEvent(input[[paste0("j_sug_use_", k)]], { x <- sug(); if (is.null(x)) return(); v <- x$suggestion[x$field == k]; if (!length(v) || !nzchar(v)) return()
      updateTextAreaInput(session, sug_box[[k]], value = v); showNotification(sprintf("Copied into '%s'. Edit it so it says what you did, then save.", cc_field_names[[k]]), duration = 5) }))
    output$j_sug_msg <- renderUI({ m <- sug_msg(); if (is.null(m)) return(NULL); tags$div(style = sprintf("font-weight:700; color:%s; margin-top:6px;", if (isTRUE(m[[1]])) "#166534" else "#b91c1c"), m[[2]]) })
    output$j_sug_out <- renderUI({ x <- sug(); if (is.null(x)) return(NULL)
      tags$div(style = "display:grid; grid-template-columns:repeat(auto-fit,minmax(360px,1fr)); gap:8px; margin-top:8px;",
        lapply(seq_len(nrow(x)), function(i) tags$div(style = "background:#fff; border:1px solid #ddd6fe; border-radius:8px; padding:8px 10px; font-size:12.5px;",
          tags$div(style = "font-weight:800; color:#4c1d95; margin-bottom:3px;", x$label[i]),
          tags$div(tags$b("Suggested wording: "), x$suggestion[i]),
          tags$div(style = "color:#334155; margin-top:3px;", tags$b("Context: "), x$context[i]),
          tags$div(style = "color:#92400e; margin-top:3px;", tags$b("Check: "), x$check[i]),
          actionButton(session$ns(paste0("j_sug_use_", x$field[i])), "Copy into my box", icon = icon("arrow-up"), class = "btn-xs", style = "margin-top:5px;")))) })
    # ******************** one click: every market analysed, the best scenario chosen, all saved to BigQuery, the ticket filled for approval
    one_res <- reactiveVal(NULL)
    observeEvent(input$one_go, withProgress(message = "One click: preparing...", value = 0.02, {
      if (!ready()) return(); eps <- unique(toupper(trimws(unlist(strsplit(input$one_epics %||% "", "[,; ]+"))))); eps <- eps[nzchar(eps)]
      if (!length(eps)) { note("Type at least one market (epic).", "warning"); return() }
      sz <- tr_num0(input$one_size, NA); updateNumericInput(session, "p_size", value = if (is.finite(sz) && sz > 0) sz else NA)
      a <- read_account(); res <- list(); skipped <- character(0); run_id <- cc_id("OC")
      for (i in seq_along(eps)) { ep <- eps[i]; part <- function(v, m) setProgress((i - 1 + v) / (length(eps) + 0.3), message = sprintf("One click, market %d of %d (%s): %s", i, length(eps), ep, m))
        part(0.05, "reading Capital.com prices...")
        f <- tryCatch(cc_market_facts(client$market(ep)), error = function(e) NULL); if (is.null(f) || !is.finite(f$bid %||% NA)) { skipped <- c(skipped, sprintf("%s: not found on Capital.com", ep)); next }
        mkt(f); scan(NULL); scen(NULL); claude_info(NULL)
        part(0.15, "chart and patterns..."); do_load(); if (is.null(scan())) { skipped <- c(skipped, sprintf("%s: no chart", ep)); next }
        sid <- tryCatch(save_scan(note = paste("one click", run_id)), error = function(e) NA_character_)
        part(0.45, "working out the scenarios..."); do_build(size = sz); if (is.null(scen())) { skipped <- c(skipped, sprintf("%s: no scenario", ep)); next }
        if (any(!(scen()$blocked %in% TRUE)) || isTRUE(input$one_claude)) { part(0.6, "the Claude API with the Morning Sheet..."); tryCatch(do_suggest(), error = function(e) cat("[C.C] one click, Claude:", conditionMessage(e), "\n")) }
        res[[ep]] <- list(f = f, scan = scan(), meta = scan_meta(), scen = scen(), claude = claude_info(), scan_id = sid) }
      if (!length(res)) { one_res(list(ok = FALSE, text = paste("No market could be analysed.", paste(skipped, collapse = "; ")))); return() }
      setProgress(0.9, message = "One click: choosing the best scenario and saving the run to BigQuery...")
      all <- do.call(rbind, lapply(names(res), function(ep) { sc <- res[[ep]]$scen; f <- res[[ep]]$f; d <- attr(sc, "d") %||% 3; ccy <- attr(sc, "ccy") %||% ""; g <- function(k) if (k %in% names(sc)) as.character(sc[[k]]) else rep("", nrow(sc))
        data.frame(epic = ep, market = f$name %||% ep, id = sc$id, source = g("source"), side = sc$side, entry = cc_fmt_px(sc$entry, d), stop = cc_fmt_px(sc$stop, d), target = cc_fmt_px(sc$target, d), rrr = sc$rrr,
          size = suppressWarnings(as.numeric(g("size"))), score = suppressWarnings(as.numeric(g("score"))), chance = suppressWarnings(as.numeric(g("chance"))), be_pct = suppressWarnings(as.numeric(g("be_pct"))), evidence = g("evidence"), setup_rec = g("ev_record"),
          fit = g("fit"), htf = if ("htf_d" %in% names(sc)) paste0("daily ", sc$htf_d, ", 4-hour ", sc$htf_h4) else "", regime = res[[ep]]$scan$regime %||% "", news = g("news"), score_why = g("score_why"), blocked = as.logical(sc$blocked) %in% TRUE, checks = g("checks"),
          risk_txt = if ("risk_acc" %in% names(sc)) sprintf("%s %.2f", ccy, as.numeric(sc$risk_acc)) else "-", reward_txt = if ("reward_acc" %in% names(sc)) sprintf("%s %.2f", ccy, as.numeric(sc$reward_acc)) else "-", stringsAsFactors = FALSE) }))
      pk <- cc_oneclick_pick(all); b <- all[pk$k, ]; best <- res[[b$epic]]
      mkt(best$f); scan(best$scan); scan_meta(best$meta); scen(best$scen); claude_info(best$claude); rec_pending(b$id)
      updateRadioButtons(session, "p_pick", selected = b$id); if (pk$fits) do_use(quiet = TRUE, pick = b$id, size = sz)
      ms_used <- isTRUE(best$claude$used); why <- cc_oneclick_reasons(all, pk$k, length(res), if (is.finite(sz)) sz else b$size, ms_used = ms_used)
      tryCatch({ store$write("events", data.frame(event_id = run_id, trade_id = NA_character_, event_type = "ONE_CLICK", note = sprintf("Best: %s %s, score %s", b$epic, b$id, b$score),
        request_json = cc_json(list(markets = eps, size = sz, skipped = skipped, scans = vapply(res, function(z) z$scan_id %||% NA_character_, ""))),
        response_json = cc_json(list(best = as.list(b), reasons = why, scenarios = all[, c("epic", "id", "side", "score", "chance", "rrr", "evidence", "blocked")])), stringsAsFactors = FALSE)); touch() },
        error = function(e) cat("[C.C] one click not saved:", conditionMessage(e), "\n"))
      one_res(list(ok = TRUE, best = b, fits = pk$fits, why = why, n = nrow(all), markets = names(res), skipped = skipped, all = all[pk$order, c("market", "id", "score", "chance", "rrr", "blocked")]))
      cat(sprintf("[C.C] one click: %d markets, %d scenarios, best %s %s (score %s)\n", length(res), nrow(all), b$epic, b$id, b$score)) }))
    output$one_out <- renderUI({ r <- one_res(); if (is.null(r)) return(NULL); if (!isTRUE(r$ok)) return(tags$div(style = "color:#b91c1c; font-weight:700; margin-top:6px;", r$text))
      b <- r$best; col <- if (isTRUE(r$fits)) "#166534" else "#b91c1c"
      tags$div(style = sprintf("border:2px solid %s; background:#fff; border-radius:10px; padding:8px 12px; margin-top:8px;", col),
        tags$div(style = "font-size:15px; font-weight:800;", sprintf(if (isTRUE(r$fits)) "Best trade: %s on %s, score %s/100" else "NO TRADE now. Closest: %s on %s, score %s/100", if (startsWith(b$id, b$side)) b$id else paste(b$side, b$id), b$market, b$score)),
        tags$div(style = "font-size:12.5px;", sprintf("Entry about %s, stop %s, target %s, R:R %.2f. Markets analysed: %s.%s", b$entry, b$stop, b$target, b$rrr, paste(r$markets, collapse = ", "), if (length(r$skipped)) paste0(" Skipped: ", paste(r$skipped, collapse = "; "), ".") else "")),
        tags$ol(style = "font-size:12.5px; margin:6px 0; padding-left:20px;", lapply(r$why, tags$li)),
        if (isTRUE(r$fits)) tagList(
          tags$div(style = "font-size:12.5px; color:#334155;", "The ticket below is filled with this trade (size from the box above; change it there or in the ticket). Approving opens the usual confirmation with your plan check; the deal is sent only when you confirm there."),
          tags$button(type = "button", class = "btn", style = "background:#16a34a; color:#fff; font-weight:800; margin-top:6px;", onclick = sprintf("var c=document.getElementById('%s'); if(c && !c.checked){c.checked=true; $(c).trigger('change');} setTimeout(function(){document.getElementById('%s').click();}, 400);", session$ns("o_ok"), session$ns("o_send")), icon("check"), " Approve and place on Capital.com (DEMO)"))
        else tags$div(style = "color:#b91c1c; font-weight:700;", "Nothing passes your rules on these markets, so nothing can be sent. Standing aside costs nothing: run it again later in the session."),
        tags$details(tags$summary(style = "cursor:pointer; font-size:12.5px;", sprintf("All %d scenarios, best first", r$n)), save_renderDT(DT::datatable(transform(r$all, rrr = round(rrr, 2)), rownames = FALSE, options = list(dom = "t", pageLength = 40))))) })
    # ********************* Weeks 7-8: trade plan check-up (shown in Setup)
    output$plan_checkup <- renderUI({ ids <- c("risk", "cap", "minrrr", "adx_t", "adx_r", "hold", "pl_markets", "pl_setups", paste0("pl_r", 1:5), "pl_stopatr", "pl_stopatr_max", "pl_maxloss", "pl_maxday", "pl_lossrow", "pl_news", "pl_ctr", "pl_from", "pl_to", "pl_anyhours")
      x <- stats::setNames(lapply(ids, function(k) input[[paste0("s_", k)]]), ids); t <- cc_plan_checkup(x); n_ok <- sum(t$Status == "OK")
      col <- c(OK = "#166534", CHECK = "#b45309", MISSING = "#b91c1c")
      tags$div(tags$div(style = sprintf("font-weight:800; color:%s; margin-bottom:6px;", if (n_ok == nrow(t)) "#166534" else "#b45309"), sprintf("%d of %d plan items are complete and in line with the course and your written plan.", n_ok, nrow(t))),
        tags$table(class = "table table-condensed", style = "font-size:12.5px; background:#fff;", tags$tr(lapply(names(t), tags$th)),
          lapply(seq_len(nrow(t)), function(i) tags$tr(tags$td(t$Section[i]), tags$td(t$Item[i]), tags$td(t$Setting[i]), tags$td(style = sprintf("font-weight:800; color:%s;", col[[t$Status[i]]]), t$Status[i]), tags$td(style = "color:#475569;", t$Why[i]))))) })
    # ********************* Weeks 9-12: end-of-week assessed trading review (shown in E)
    wr <- reactiveVal(NULL)
    week_data <- function() { from <- as.Date(input$wr_from %||% (Sys.Date() - ((as.integer(format(Sys.Date(), "%u")) - 1) %% 7))); to <- from + 6
      ms <- if (is.null(records_store)) NULL else tryCatch(records_store$current("morning_sheets"), error = function(e) NULL)
      msd <- if (is.null(ms) || !nrow(ms)) character(0) else { d <- as.Date(ms$sheet_date); as.character(d[!is.na(d) & d >= from & d <= to]) }
      ev <- tbl("events"); tsh <- ev$trade_id[ev$event_type %in% "TRADE_SHEET" & as.Date(format(as.POSIXct(ev$saved_at, tz = "UTC"), "%Y-%m-%d", tz = "Europe/London")) >= from & as.Date(format(as.POSIXct(ev$saved_at, tz = "UTC"), "%Y-%m-%d", tz = "Europe/London")) <= to]
      cc_week_review(trades(), from, to, msd, tsh) }
    observeEvent(input$wr_go, withProgress(message = "End-of-week review: reading your trades and sheets from BigQuery...", value = 0.1, {
      w <- week_data(); sm <- NULL
      if (isTRUE(input$wr_claude) && is.function(c_fn)) { setProgress(0.4, message = "The Claude API is writing what worked and what did not...")
        p <- paste0("You help a trading student write the end-of-week review of the LAT assessed trading (Weeks 9-12). Use ONLY these facts; never invent trades. Write 4 to 6 short bullet lines in the first person, plain English, never mentioning AI: what worked, what did not, where the plan was not followed and whether that was a lapse or had reasons, and one or two concrete changes for next week. Give the number of trades with any rate you cite and say when the sample is too small to judge.\n\n",
          paste(cc_week_review_lines(w), collapse = "\n"), "\n\nTRADES:\n", if (is.null(w$trades)) "(none closed)" else paste(utils::capture.output(print(w$trades, row.names = FALSE)), collapse = "\n"))
        sm <- tryCatch({ x <- c_fn(p); txt <- if (is.list(x)) x$text else x; l <- trimws(unlist(strsplit(cc_no_ai_name(txt %||% ""), "\n"))); l[nzchar(l)] }, error = function(e) { note(paste("Claude API:", conditionMessage(e)), "warning"); NULL }) }
      setProgress(0.7, message = "Saving the review to BigQuery..."); rid <- cc_id("WR")
      tryCatch({ store$write("events", data.frame(event_id = rid, trade_id = NA_character_, event_type = "WEEK_REVIEW", note = cc_week_review_lines(w)[1], request_json = cc_json(list(from = format(w$from), to = format(w$to))),
        response_json = cc_json(list(stats = w$stats, lines = cc_week_review_lines(w), summary = sm, trades = w$trades)), stringsAsFactors = FALSE)); touch() }, error = function(e) note(paste("Not saved to BigQuery:", conditionMessage(e)), "warning"))
      setProgress(0.85, message = "Writing the review to Dropbox (Weekly Reviews)...")
      sv <- tryCatch({ f <- file.path(tempdir(), sprintf("Weekly_Review_%s.docx", format(w$from, "%d-%m-%Y"))); cc_week_review_docx(w, input$s_name, f, sm); pdf <- tryCatch(tr_docx_to_pdf(f), error = function(e) NA_character_)
        tr_save_sheet(c(f, pdf), "review") }, error = function(e) data.frame(file = "", where = "", ok = FALSE, note = conditionMessage(e)))
      wr(list(w = w, sm = sm, saved = sv)) }))
    output$wr_out <- renderUI({ x <- wr(); if (is.null(x)) return(cc_rec_note("Choose the Monday of the week and press the button. The review is saved to BigQuery (WEEK_REVIEW) and to Dropbox in 'Weekly Reviews' (Word and PDF)."))
      w <- x$w; sv <- x$saved
      tags$div(style = "font-size:12.5px;", tags$ul(lapply(cc_week_review_lines(w), tags$li)),
        if (!is.null(w$by_strategy)) tagList(tags$b("By strategy"), tags$table(class = "table table-condensed", tags$tr(lapply(names(w$by_strategy), tags$th)), lapply(seq_len(nrow(w$by_strategy)), function(i) tags$tr(lapply(w$by_strategy[i, ], function(v) tags$td(format(v))))))),
        if (!is.null(w$by_class)) tagList(tags$b("By asset class"), tags$table(class = "table table-condensed", tags$tr(lapply(names(w$by_class), tags$th)), lapply(seq_len(nrow(w$by_class)), function(i) tags$tr(lapply(w$by_class[i, ], function(v) tags$td(format(v))))))),
        if (length(x$sm)) tagList(tags$b("What worked, what did not, next week"), tags$ul(lapply(sub("^[-*] *", "", x$sm), tags$li))),
        tags$div(style = sprintf("font-weight:700; color:%s;", if (!is.null(sv) && nrow(sv) && any(sv$ok)) "#166534" else "#b91c1c"), if (!is.null(sv) && nrow(sv) && any(sv$ok)) paste("Saved in Dropbox:", paste(unique(sv$where[sv$ok]), collapse = ", ")) else paste("Not saved to Dropbox:", paste(sv$note, collapse = "; ")))) })
    j_form <- function(r) list(purpose = input$j_purpose, chart_period = input$j_chart, expected_hours = tr_num0(input$j_hours, NA), exit_code = if (nzchar(input$j_code %||% "")) input$j_code else r$exit_code,
                  setup_fund = input$j_fund, setup_tech = input$j_tech, trigger_text = input$j_trigger, execution_text = input$j_exec, stop_reason = input$j_stopwhy, target_reason = input$j_tgtwhy,
                  exit_reason = input$j_why, lessons = input$j_lessons, analysis = input$j_analysis, plan_followed = input$j_followed, deviation_type = input$j_devtype,
                  deviation_note = input$j_devnote, mood_exit = input$j_mood)
    # saves the form when anything differs from the saved trade; returns the version now saved (or NULL when nothing changed)
    j_store <- function(r) { f <- j_form(r); same <- vapply(names(f), function(k) { a <- f[[k]]; b <- r[[k]]
        a <- if (is.null(a) || (length(a) == 1 && is.na(a))) "" else as.character(a); b <- if (is.null(b) || (length(b) == 1 && is.na(b))) "" else as.character(b); identical(trimws(a), trimws(b)) }, TRUE)
      if (all(same)) return(NULL); do.call(new_version, c(list(r), f)); touch(); (if (is.na(r$record_version)) 0L else r$record_version) + 1L }
    observeEvent(input$j_save, withProgress(message = "Saving your entries to BigQuery...", value = 0.3, { r <- jrow(); if (is.null(r)) return(); v <- j_store(r)
      e <- c_latest(r$trade_id); ctext <- trimws(input$j_c %||% ""); inc <- isTRUE(input$j_c_incl)
      old_t <- if (is.null(e) || is.na(e$note)) "" else trimws(e$note); old_i <- if (is.null(e)) NA else isTRUE(tryCatch(jsonlite::fromJSON(e$response_json)$include, error = function(x) TRUE))
      c_saved <- FALSE
      if (!identical(ctext, old_t) || (nzchar(ctext) && !identical(inc, old_i))) {
        store$write("events", data.frame(event_id = cc_id("EV"), trade_id = r$trade_id, event_type = "C_ANALYSIS", note = ctext, response_json = cc_json(list(include = inc)), stringsAsFactors = FALSE)); touch(); c_saved <- TRUE }
      output$j_msg <- renderUI(tags$div(style = "color:#16a34a; margin-top:6px; font-weight:700;", icon("check"),
        if (is.null(v) && !c_saved) " Nothing changed since the last save." else paste0(
          if (!is.null(v)) sprintf(" Saved to BigQuery (cc_trades), %s version %d; earlier versions kept.", r$trade_id, v) else "",
          if (c_saved) " C analysis saved (cc_events, C_ANALYSIS)." else "", " ", format(Sys.time(), "%H:%M:%S")))) }))
    output$j_where_sheet <- renderUI({ tg <- tryCatch(tr_sheet_targets("trade"), error = function(e) list(local = "", api = "")); tok <- nzchar(tryCatch(tr_dropbox_token(), error = function(e) ""))
      cc_rec_note("Each button does one thing. The sheet is built from what is on screen when you press it (LAT fields, Capital.com's data, the charts, and at the bottom the context: chart and patterns at the order, the recommended trade, and the C analysis if ticked). ",
        "Orders that were never filled get a sheet that says so.",
        tags$ul(style = "margin:2px 0;",
          tags$li(tags$b("Save my entries to BigQuery: "), "your boxes above to cc_trades (new version, earlier kept) and the C analysis to cc_events. No file is written."),
          tags$li(tags$b("Save the sheet to Dropbox: "), "writes Word + PDF to ", if (nzchar(tg$local)) tags$code(tg$local) else "no folder on this PC (the LAT Dropbox folder was not found)",
                  if (tok) tagList(" and uploads to ", tags$code(tg$api)) else " (Dropbox upload off: no token set)", ". Nothing is saved to BigQuery."),
          tags$li(tags$b("Download Word / Download PDF: "), "builds the sheet and downloads it straight away; nothing is saved anywhere else."))) })
    output$j_tbl <- save_renderDT({ t <- trades(); if (!nrow(t)) return(NULL)
      DT::datatable(t[order(t$placed_ts, decreasing = TRUE), c("trade_id", "status", "purpose", "market_name", "direction", "size", "order_type", "entry_level", "stop_initial", "target_level", "exit_level", "exit_code",
                                                              "pnl_instrument", "instrument_currency", "pnl_account_est", "pnl_account_booked", "account_currency", "record_version")], rownames = FALSE, options = list(scrollX = TRUE, pageLength = 15)) })
    output$j_dl <- downloadHandler(filename = function() sprintf("cc_trades_%s.csv", format(Sys.Date())), content = function(f) utils::write.csv(trades(), f, row.names = FALSE))

    # ---- statistics ----------------------------------------------------------------------------------------------
    # 24 Dec 2026: IG trades (trading_trades) counted with the Capital.com ones
    ig_bump <- reactiveVal(0); ig_rows <- reactive({ ig_bump(); trades(); if (is.null(records_store)) return(NULL); tryCatch(tr_read_current(records_store, "trades"), error = function(e) NULL) })
    ig_cc <- reactive(tryCatch(ig_as_cc(ig_rows()), error = function(e) NULL))
    all_trades <- function(src = input$st_src %||% "BOTH") { a <- if (src %in% c("BOTH", "CC")) trades() else NULL; if (!is.null(a) && NROW(a)) a$source <- ifelse(is.na(a$source) | a$source %in% "APP", "Capital.com", a$source)
      b <- if (src %in% c("BOTH", "IG")) ig_cc() else NULL; x <- ig_bind(a, b); if (is.null(x)) trades()[0, , drop = FALSE] else x }
    output$st_src_note <- renderUI({ n_ig <- NROW(ig_cc()); n_cc <- NROW(trades()); tags$div(style = "font-size:12px; color:#475569; margin-top:26px;", sprintf("%d Capital.com and %d IG trades recorded.", n_cc, n_ig), if (is.null(records_store)) " (IG records are not available in this view.)") })
    ig_imp <- reactiveVal(NULL)
    observeEvent(input$ig_csv, { f <- input$ig_csv; req(f); x <- tryCatch({ m <- ig_map(ig_read_csv(f$datapath)); mt <- ig_match(m, ig_rows()); list(m = m, matched = mt, rows = ig_new_rows(m, mt)) }, error = function(e) list(err = conditionMessage(e))); ig_imp(x) })
    output$ig_prev_msg <- renderUI({ x <- ig_imp(); if (is.null(x)) return(NULL); if (!is.null(x$err)) return(tags$div(style = "color:#b91c1c; font-weight:700; margin:6px 0;", x$err))
      tags$div(style = "font-weight:700; margin:6px 0;", sprintf("%d closed deals in the file: %d already recorded, %d new.", nrow(x$m), sum(!is.na(x$matched)), sum(is.na(x$matched))),
        if (any(is.na(x$m$direction))) tags$span(style = "color:#b45309;", sprintf(" %d without a direction (it could not be worked out): check them after saving.", sum(is.na(x$m$direction))))) })
    output$ig_prev <- save_renderDT({ x <- ig_imp(); if (is.null(x) || is.null(x$m)) return(NULL); m <- x$m
      DT::datatable(data.frame(Closed = format(m$close_ts, "%d %b %Y %H:%M", tz = "Europe/London"), Market = m$market, Side = m$direction, Size = m$size, Open = m$open_level, Close = m$close_level, `P/L` = m$pnl, Reference = m$ref,
        Status = ifelse(is.na(x$matched), "new", paste("already recorded:", x$matched)), check.names = FALSE), rownames = FALSE, options = list(dom = "tip", pageLength = 10, scrollX = TRUE)) })
    observeEvent(input$ig_save, { x <- ig_imp(); if (is.null(x) || is.null(x$rows) || !nrow(x$rows)) return(note("There are no new IG trades to save.", "warning")); if (is.null(records_store)) return(note("The IG records are not available here.", "error"))
      w <- tryCatch(records_store$write("trades", x$rows), error = function(e) { note(paste("Not saved:", conditionMessage(e)), "error"); NULL }); if (is.null(w)) return()
      note(sprintf("%d IG trades saved to trading_trades%s.", nrow(x$rows), if (identical(w, "bigquery")) " in BigQuery" else ""), "message"); ig_imp(NULL); ig_bump(ig_bump() + 1) })
    stats <- reactive({ t <- all_trades(); if (!nrow(t)) return(NULL); scope <- input$st_scope %||% "ALL"; if (scope != "ALL") t <- t[t$purpose %in% scope, , drop = FALSE]
      ob <- tr_num0(input$s_balance, NA); if (!is.finite(ob) && !is.null(acct())) ob <- NA; cc_trade_stats(t, ob) })
    output$st_tiles <- renderUI({ s <- stats(); if (is.null(s)) return(cc_rec_note("No closed trades yet.")); cy <- s$trades$account_currency[1]
      tags$div(style = "display:flex; flex-wrap:wrap;", cc_rec_tile("Closed trades", s$n), cc_rec_tile("Win rate", sprintf("%.0f%%", 100 * s$wins / max(1, s$wins + s$losses)), sprintf("%d won, %d lost", s$wins, s$losses)),
        cc_rec_tile("Net P/L", cc_money(s$net, cy), "booked where known, else estimated"), cc_rec_tile("Average R", cc_fmt(s$avg_r, 2), "result / initial risk"),
        cc_rec_tile("Average win / loss", sprintf("%s / %s", cc_fmt(s$avg_win), cc_fmt(s$avg_loss)), cy)) })
    output$st_equity <- plotly::renderPlotly({ s <- stats(); if (is.null(s)) return(plotly::plotly_empty(type = "scatter", mode = "markers"))
      plotly::layout(plotly::plot_ly(x = seq_along(s$equity), y = s$equity, type = "scatter", mode = "lines+markers", line = list(color = "#0f766e")), title = list(text = "Equity by closed trade", font = list(size = 13)),
                     xaxis = list(title = "Trade", dtick = 1), yaxis = list(title = s$trades$account_currency[1] %||% "")) })
    grp <- function(by) { s <- stats(); if (is.null(s)) return(NULL); d <- s$trades; g <- d[[by]]; g[is.na(g) | !nzchar(g)] <- "(not set)"
      do.call(rbind, lapply(split(d, g), function(x) data.frame(Group = x[[by]][1] %||% "(not set)", Trades = nrow(x), Won = sum(x$pnl > 0, na.rm = TRUE), Net = round(sum(x$pnl, na.rm = TRUE), 2), `Avg R` = round(mean(x$real_r, na.rm = TRUE), 2), check.names = FALSE))) }
    output$st_dir <- save_renderTable(grp("direction")); output$st_code <- save_renderTable(grp("exit_code")); output$st_strat <- save_renderTable(grp("strategy"))
    output$st_pat <- save_renderDT({ s <- scan(); if (is.null(s) || !nrow(s$stats)) return(DT::datatable(data.frame(Note = "Load a chart in B. Analyse & Place to measure the patterns."), rownames = FALSE, options = list(dom = "t")))
      x <- merge(s$stats, cc_catalog[, c("key", "label", "step", "bias", "regime")], by = "key"); x <- x[order(-(x$targets + x$stops)), ]
      DT::datatable(data.frame(Step = x$step, Pattern = x$label, Bias = x$bias, Regime = x$regime, Found = x$n, `Target first` = x$targets, `Stop first` = x$stops, `Neither in time` = x$timeouts,
                               `Target first %` = round(x$win_pct), `Expectancy R` = round(x$exp_r, 2), check.names = FALSE), rownames = FALSE, options = list(pageLength = 20, scrollX = TRUE)) })

    # ---- currency & budget explanation ----------------------------------------------------------------------------
    output$fx_explain <- renderUI({ bump(); a <- acct(); f <- mkt(); cy <- a$currency %||% "your account currency"; ic <- f$currency %||% "the market's currency"
      fx <- if (!is.null(a) && !is.null(f)) fx_info(f$currency, a$currency) else list(rate = NA, how = "connect and choose a market")
      ex_size <- tr_num0(input$p_size, 1); vpp <- if (!is.null(f)) cc_value_per_point(ex_size, f$lot_size) else NA
      tags$div(style = "background:#fff; border:1px solid #e2e8f0; border-radius:8px; padding:12px 14px; font-size:13px; line-height:1.7;",
        tags$h4(style = "margin-top:0;", "How money is converted"),
        tags$ol(
          tags$li(sprintf("Your Capital.com account is kept in %s. The balance, the margin available and every amount booked to the account are in %s.", cy, cy)),
          tags$li(sprintf("Each market has its own quote currency: %s is priced in %s. A position's profit or loss is first made in %s: size x price change x lot size.", f$name %||% "the chosen market", ic, ic)),
          tags$li(sprintf("Capital.com converts that amount into %s when it books it (and shows open P/L converted on the platform). Its own conversion rate and any conversion charge apply: ", cy),
                  tags$b("the app does not know the exact charge"), ", so it shows the amount Capital.com actually booked (from the transactions history) next to its own estimate. The table below compares them."),
          tags$li(sprintf("The app's estimate uses Capital.com's own FX market, mid price, refreshed every 10 minutes: %s.", fx$how)),
          tags$li("Before a trade, the risk and reward are worked out in the market's currency and converted with that rate, so 'balance if stopped' and 'balance if target' are in your account currency. ",
                  "Spread is paid when you open (you buy at the offer and sell at the bid); funding for positions held overnight is charged separately by Capital.com and appears in the transactions.")),
        if (is.finite(vpp)) tags$div(style = "background:#ecfeff; border-radius:8px; padding:8px 10px;", tags$b("Worked example: "),
          sprintf("size %s of %s: a move of 1.00 in price = %s = %s at %s.", ex_size, f$name %||% f$epic, cc_money(vpp, ic, 3), cc_money(vpp * fx$rate, cy, 3), if (is.finite(fx$rate)) sprintf("1 %s = %.5f %s", ic, fx$rate, cy) else "an unknown rate"))) })
    output$fx_cmp <- save_renderDT({ t <- trades(); t <- t[t$status %in% "CLOSED", , drop = FALSE]; if (!nrow(t)) return(DT::datatable(data.frame(Note = "No closed trades yet."), rownames = FALSE, options = list(dom = "t")))
      DT::datatable(data.frame(Trade = t$trade_id, Market = t$market_name, `P/L (market currency)` = cc_money(t$pnl_instrument, t$instrument_currency), `Rate used` = round(t$fx_rate, 5),
                               `Estimate (account)` = cc_money(t$pnl_account_est, t$account_currency), `Booked by Capital.com` = cc_money(t$pnl_account_booked, t$account_currency),
                               `Difference` = cc_money(t$pnl_account_booked - t$pnl_account_est, t$account_currency),
                               `Difference %` = ifelse(is.finite(t$pnl_account_booked) & abs(t$pnl_account_est) > 0, round(100 * (t$pnl_account_booked - t$pnl_account_est) / abs(t$pnl_account_est), 2), NA), check.names = FALSE),
                    rownames = FALSE, options = list(dom = "tp", scrollX = TRUE)) })
    output$fx_tx <- save_renderDT({ x <- tbl("transactions"); if (!nrow(x)) return(DT::datatable(data.frame(Note = "Press Sync on tab 5 (Positions & Sync) to read the transactions."), rownames = FALSE, options = list(dom = "t")))
      DT::datatable(x[order(x$date_utc, decreasing = TRUE), c("date_utc", "instrument", "type", "amount", "currency", "reference", "note")], rownames = FALSE, options = list(pageLength = 10, scrollX = TRUE)) })
    output$fx_bal <- plotly::renderPlotly({ x <- tbl("account"); if (!nrow(x)) return(plotly::plotly_empty(type = "scatter", mode = "markers")); x <- x[order(x$saved_at), ]
      plotly::layout(plotly::plot_ly(x = x$saved_at, y = x$balance, type = "scatter", mode = "lines+markers", name = "Balance"), yaxis = list(title = x$currency[1]), xaxis = list(title = "")) })

    # ---- schema ---------------------------------------------------------------------------------------------------
    ddl_text <- reactive({ pj <- if (is.null(api_manager)) "<project>" else api_manager$bq_project_id %||% "<project>"; ds <- if (is.null(api_manager)) "<dataset>" else api_manager$bq_dataset_id %||% "<dataset>"
      paste(c(cc_ddl(pj, ds), if (exists("pm_ddl")) c("-- Step-by-Step Practice: the simulated pattern examples (created by the app when first used)", pm_ddl(pj, ds), "-- and their 4-8 line descriptions", pm_desc_ddl(pj, ds))), collapse = ";\n\n") })
    output$ddl <- renderText(ddl_text())
    output$ddl_dl <- downloadHandler(filename = "cc_tables.sql", content = function(f) writeLines(ddl_text(), f))
    invisible(list(scan = scan, trades = trades))
  })
}
tr_num0 <- function(x, d = NA_real_) { v <- suppressWarnings(as.numeric(if (is.null(x) || !length(x)) NA else x[1])); if (is.finite(v)) v else d }

# ********************* UI of the end-of-week review (placed in E. Statistics & Backtest by the desk)
cc_week_review_ui <- function(id) { ns <- NS(id); mon <- Sys.Date() - ((as.integer(format(Sys.Date(), "%u")) - 1) %% 7)
  tagList(cc_rec_note("Weeks 9-12 of the course end with a Friday review of the assessed trading. This builds it from your records: win rate against break-even, average Reward:Risk, total R, Sharpe, Sortino, maximum drawdown, the share of trades that followed your plan, deviations and lessons, and how many Morning Sheets and Trade Sheets you saved."),
    fluidRow(column(3, dateInput(ns("wr_from"), cc_rec_lab("Monday of the week"), mon, weekstart = 1)), column(4, tags$div(style = "margin-top:25px;", checkboxInput(ns("wr_claude"), "Add what worked and what did not (Claude API)", TRUE))),
             column(5, tags$div(style = "margin-top:25px;", actionButton(ns("wr_go"), "Write my end-of-week review (BigQuery, then Dropbox)", icon = icon("clipboard-check"), class = "btn-primary", style = "color:#fff; font-weight:700; white-space:normal;")))),
    uiOutput(ns("wr_out"))) }
