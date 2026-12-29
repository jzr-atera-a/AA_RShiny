# R/viz_mx_ab.R — interactive tools for groups A (data architecture) and B (PII redaction).
# Figures come from the 9 December 2026 structural review (counts only), Extract 02 as reported in the
# mid-point deck, and the redaction plan. Everything else is simulated and labelled as such.

# ---------------------------------------------------------------- A1 data inventory
MX_INV <- data.frame(
  table = c("SchedJobExecution", "GoogleAnalyticsEvents", "HealthMetrics", "Audits", "PushNotificationTokens", "AspNetUsers", "PasswordHistory",
            "CommunityReplies", "Appointments", "AllowedAuthTokens", "SpeechTranscripts", "AiMessages", "UserSubscriptions", "DiaryJournalEntries"),
  rows = c(126142, 39628, 16480, 3210, 430, 253, 225, 135, 108, 98, 63, 26, 26, 24),
  class = c("High volume, no free text", "High volume, no free text", "High volume, no free text", "Logs that captured emails", "Credentials and tokens", "Identity",
            "Credentials and tokens", "Free text", "Free text", "Credentials and tokens", "Free text", "Free text", "Credentials and tokens", "Free text"),
  stringsAsFactors = FALSE)
MX_INV_COL <- c("High volume, no free text" = "#55736E", "Logs that captured emails" = "#9A5F12", "Credentials and tokens" = "#B23B22", "Identity" = "#7A6099", "Free text" = "#276B55")
MX_INV_ACTION <- c("High volume, no free text" = "Exclude from the redaction test", "Logs that captured emails" = "Exclude; review before any release",
                   "Credentials and tokens" = "Remove from every copy outside production", "Identity" = "Drop or tokenise by column", "Free text" = "Redaction route; first gold set")

MX_VIZ$mx_inventory <- list(title = "Test extract inventory (9 December 2026 review)",
  desc = "The largest and most sensitive tables in the 'All Tables' test copy: 166 table files, about 200,700 rows, 27 empty tables. Counts only, no record values. Pick a class to see what should happen to it.",
  ui = function(ns) fluidRow(column(4, checkboxGroupInput(ns("inv_cls"), "Show classes", choices = names(MX_INV_COL), selected = names(MX_INV_COL)),
                                     checkboxInput(ns("inv_log"), "Log scale", TRUE), uiOutput(ns("inv_act"))),
                              column(8, uiOutput(ns("inv_kpi")), plotlyOutput(ns("inv_plot"), height = "380px"))),
  server = function(input, output, session) {
    d <- reactive({ x <- MX_INV[MX_INV$class %in% (input$inv_cls %||% character(0)), ]; x[order(x$rows), ] })
    output$inv_kpi <- renderUI(mx_kpi_row(mx_kpi("166", "table files", MX$info), mx_kpi("~200,700", "rows in total", MX$accent),
      mx_kpi("27", "empty tables", MX$mute), mx_kpi(format(sum(MX_INV$rows[MX_INV$class == "Free text"]), big.mark = ","), "rows of free text in these tables", MX$ok)))
    output$inv_plot <- renderPlotly({ x <- d(); req(nrow(x))
      plot_ly(x, y = ~factor(table, levels = table), x = ~rows, type = "bar", orientation = "h", marker = list(color = unname(MX_INV_COL[x$class])),
              text = ~paste0(format(rows, big.mark = ","), " rows \u00B7 ", class), hoverinfo = "text") %>%
        mx_layout(xt = "rows", yt = "", legend = FALSE) %>% plotly::layout(xaxis = list(type = if (isTRUE(input$inv_log)) "log" else "linear")) })
    output$inv_act <- renderUI(tagList(lapply(input$inv_cls %||% character(0), function(k)
      tags$div(class = "mx-status", mx_badge(k, MX_INV_COL[[k]]), MX_INV_ACTION[[k]]))))
  })

# ---------------------------------------------------------------- A2 field register explorer
MX_FIELDS <- data.frame(
  field = c("DiaryJournalEntries.Content", "SpeechTranscripts.Transcript", "SpeechTranscripts.ContentJson", "SpeechTranscripts.DisplayName", "SecondEarEntries.Title",
            "Appointments.Title", "Appointments.Location", "Appointments.Notes", "PregnancyQuizDatas.OtherAnswer", "ChildcareProfileQuizData.FreeTextValue",
            "ChildcareProfileQuizData.NoteValue", "Pregnancies.EarlyDeliveryReason", "PregnancyHealthUpdates.ConditionDiagnosed", "UserProfiles.MedicalConditions",
            "CommunityQuestions.Question", "CommunityQuestions.Details", "CommunityReplies.Reply", "AiMessages.Content",
            "Names and nicknames", "Email addresses", "Phone numbers", "Dates of birth", "SelectedGP / GpName", "GpEmail", "MidwifeName", "LastLoginBrowserFingerprint",
            "DueDate, BirthDate, ConceptionDate", "BabyBirthDate",
            "SpeechTranscripts.TranscriptContentUrl", "SpeechTranscripts.AudioBlobKey", "Audits (captured emails)", "LoadingTime (captured emails)", "GoogleAnalyticsEvents bodies (UUIDs)"),
  tier = c(rep("1 Narrative", 18), rep("2 Structured", 10), rep("3 Generated or admin", 5)),
  family = c("Diary", "Transcript", "Transcript", "Transcript", "Diary", "Appointments", "Appointments", "Appointments", "Quiz", "Quiz", "Quiz", "Pregnancy", "Pregnancy", "Health",
             "Community", "Community", "Community", "AI chat", "Identity", "Identity", "Identity", "Identity", "Clinicians", "Clinicians", "Clinicians", "Identity", "Dates", "Dates",
             "Storage", "Storage", "Logs", "Logs", "Analytics"),
  handling = c(rep("Redaction route (layers 3-6)", 18), rep("Drop or tokenise by column", 8), rep("Generalise: gestation week or weeks after birth", 2),
               "Strip URL", "Exclude audio by default", "Exclude", "Exclude", "Replace UUIDs with new tokens"),
  stringsAsFactors = FALSE)
MX_VIZ$mx_field_register <- list(title = "Field register explorer",
  desc = "Fields named in the register summary, by tier and handling. The full register lists all 35 free-text fields (20 narrative, 10 structured, 5 generated or admin); structured identifiers are listed here as groups.",
  ui = function(ns) fluidRow(column(4, radioButtons(ns("fr_tier"), "Tier", c("All", unique(MX_FIELDS$tier)), "All"), plotlyOutput(ns("fr_donut"), height = "260px")),
                             column(8, uiOutput(ns("fr_tab")))),
  server = function(input, output, session) {
    output$fr_donut <- renderPlotly(plot_ly(labels = c("1 Narrative", "2 Structured", "3 Generated or admin"), values = c(20, 10, 5), type = "pie", hole = 0.55,
      marker = list(colors = c("#276B55", "#7A6099", "#9A5F12")), textinfo = "value+label", textfont = list(color = "#FFFFFF")) %>%
      mx_layout(legend = FALSE) %>% plotly::layout(annotations = list(list(text = "35 fields", showarrow = FALSE, font = list(color = "#FFFFFF", size = 14)))))
    output$fr_tab <- renderUI({ x <- if (identical(input$fr_tier, "All")) MX_FIELDS else MX_FIELDS[MX_FIELDS$tier == input$fr_tier, ]
      mx_table(data.frame(Field = paste0("<code>", mx_esc(x$field), "</code>"), Tier = x$tier, Family = x$family, Handling = x$handling, check.names = FALSE)) })
  })

# ---------------------------------------------------------------- A3 coverage and cleaning
MX_VIZ$mx_coverage <- list(title = "Extract 02: who has what (D1, real counts)",
  desc = "From D1. With 12 real users these are patterns to act on, not rates. Each bar shows its own denominator.",
  ui = function(ns) tagList(tags$span(class = "mx-src", "FROM D1"), plotlyOutput(ns("cov_plot"), height = "320px")),
  server = function(input, output, session) {
    output$cov_plot <- renderPlotly({
      lab <- c("Beta users joined after the birth", "Beta users with any check-in", "Beta users active in week 2", "Beta users active from week 6",
               "Pregnancy accounts with Medical History", "Beta users with a recorded outcome")
      n <- c(8, 10, 6, 0, 9, 0); d <- c(12, 12, 12, 12, 20, 12)
      plot_ly(y = factor(lab, levels = rev(lab)), x = 100 * n / d, type = "bar", orientation = "h", marker = list(color = c("#2E6F66", "#276B55", "#224B4D", "#B23B22", "#9A5F12", "#B23B22")),
              text = sprintf("%d of %d", n, d), textposition = "outside", hoverinfo = "text") %>%
        mx_layout(xt = "% of the denominator", yt = "", legend = FALSE) %>% plotly::layout(xaxis = list(range = c(0, 115))) })
  })

mx_dirty <- local({ set.seed(7); n <- 400
  acct <- sample(paste0("A", 1:8), n, TRUE, prob = c(0.55, 0.25, 0.12, 0.07, rep(0.0025, 4)))
  data.frame(acct = acct, sbp = ifelse(runif(n) < 0.18, 0, round(rnorm(n, 116, 11))), sleep = 0,
             steps = round(ifelse(acct == "A1", rnorm(n, 11000, 2500), rnorm(n, 6000, 2200))), created_bad = runif(n) < 0.12) })
MX_VIZ$mx_cleaning <- list(title = "What the cleaning rules change (simulated readings)",
  desc = "Simulated readings with the D1 defects built in: blood pressure stored as 0 when skipped (FD-06), sleep always 0, and a few accounts supplying almost all wearable rows. Switch rules on and watch the summary move.",
  ui = function(ns) fluidRow(column(4, checkboxInput(ns("cl_bp"), "Treat blood pressure 0 as missing", FALSE), checkboxInput(ns("cl_sleep"), "Treat sleep 0 as missing", FALSE),
                                     checkboxInput(ns("cl_norm"), "Summarise steps per account before pooling", FALSE)),
                             column(8, uiOutput(ns("cl_kpi")), plotlyOutput(ns("cl_plot"), height = "260px"))),
  server = function(input, output, session) {
    output$cl_kpi <- renderUI({ d <- mx_dirty
      bp <- if (isTRUE(input$cl_bp)) mean(d$sbp[d$sbp > 0]) else mean(d$sbp)
      sl <- if (isTRUE(input$cl_sleep)) NA else mean(d$sleep)
      st <- if (isTRUE(input$cl_norm)) mean(tapply(d$steps, d$acct, mean)) else mean(d$steps)
      mx_kpi_row(mx_kpi(sprintf("%.0f mmHg", bp), "mean systolic BP", if (isTRUE(input$cl_bp)) MX$ok else MX$err),
                 mx_kpi(if (is.na(sl)) "missing" else sprintf("%.1f h", sl), "mean sleep", if (is.na(sl)) MX$ok else MX$err),
                 mx_kpi(format(round(st), big.mark = ","), "mean daily steps", if (isTRUE(input$cl_norm)) MX$ok else MX$warn,
                        sub = if (isTRUE(input$cl_norm)) "each account counts once" else "one account dominates")) })
    output$cl_plot <- renderPlotly({ d <- mx_dirty; v <- if (isTRUE(input$cl_bp)) d$sbp[d$sbp > 0] else d$sbp
      plot_ly(x = v, type = "histogram", nbinsx = 40, marker = list(color = "#2E6F66")) %>% mx_layout(xt = "systolic BP (mmHg)", yt = "readings", legend = FALSE) })
  })

# ---------------------------------------------------------------- B1 layered catch simulator
MX_ID_TYPES <- c("Formatted (email, phone, postcode)", "Own known values (name, GP, places)", "Contextual (baby, partner, place in passing)", "Rare condition")
MX_VIZ$mx_layers <- list(title = "How layers combine: residual misses per 1,000 identifiers (simulated)",
  desc = "Set how often each layer catches each kind of identifier. Layers act in sequence on what is left, so misses multiply down. The defaults are illustrative, not measured: only the gold-set test can measure them.",
  ui = function(ns) fluidRow(
    column(4, sliderInput(ns("ly_k"), "Known-value matching: catch rate on own values", 0, 1, 0.97, 0.01),
              sliderInput(ns("ly_p"), "Pattern rules: catch rate on formatted identifiers", 0, 1, 0.98, 0.01),
              sliderInput(ns("ly_m"), "Claude: catch rate on contextual items", 0, 1, 0.92, 0.01),
              sliderInput(ns("ly_mr"), "Claude: catch rate on rare conditions", 0, 1, 0.85, 0.01),
              sliderInput(ns("ly_c"), "Check layer: share of remaining misses recovered", 0, 1, 0.3, 0.05),
              checkboxInput(ns("ly_nollm"), "Run without the model layer", FALSE)),
    column(8, uiOutput(ns("ly_kpi")), plotlyOutput(ns("ly_plot"), height = "320px"))),
  server = function(input, output, session) {
    res <- reactive({ mix <- c(250, 300, 350, 100)
      m <- if (isTRUE(input$ly_nollm)) 0 else input$ly_m; mr <- if (isTRUE(input$ly_nollm)) 0 else input$ly_mr
      # probability each type survives each layer
      surv <- rbind(known = c(1, 1 - input$ly_k, 1, 1), pattern = c(1 - input$ly_p, 1, 1, 1), model = c(1 - 0.5 * m, 1 - 0.5 * m, 1 - m, 1 - mr), check = rep(1 - input$ly_c, 4))
      left <- mix; out <- list()
      for (k in rownames(surv)) { left <- left * surv[k, ]; out[[k]] <- left }
      list(mix = mix, steps = out, final = left) })
    output$ly_kpi <- renderUI({ r <- res(); tot <- sum(r$final)
      mx_kpi_row(mx_kpi(sprintf("%.1f", tot), "missed per 1,000 identifiers", if (tot <= 10) MX$ok else MX$err, sub = sprintf("recall %.2f%%", 100 * (1 - tot / 1000))),
                 mx_kpi(MX_ID_TYPES[which.max(r$final)], "largest source of misses", MX$warn)) })
    output$ly_plot <- renderPlotly({ r <- res(); st <- c("Start", "After known values", "After patterns", "After model", "After check")
      mat <- rbind(r$mix, do.call(rbind, r$steps)); p <- plot_ly()
      for (j in 1:4) p <- add_trace(p, x = st, y = mat[, j], type = "scatter", mode = "lines+markers", name = MX_ID_TYPES[j], line = list(color = MX_SERIES[j], width = 3))
      p %>% mx_layout(yt = "identifiers not yet caught (log)") %>% plotly::layout(yaxis = list(type = "log"), xaxis = list(categoryorder = "array", categoryarray = st)) })
  })

# ---------------------------------------------------------------- B2 residency checker
MX_VIZ$mx_residency <- list(title = "Will this call keep data in the UK?",
  desc = "Pick a model and an inference option as they would appear in code. The verdict follows the AWS model cards checked on 22 December 2026.",
  ui = function(ns) fluidRow(column(5, selectInput(ns("rs_model"), "Model", c("Claude Opus 5.5", "Claude Sonnet 5.5", "Claude Sonnet 4.6", "Claude Sonnet 5.6", "Claude Fable 5.2")),
                                     radioButtons(ns("rs_prof"), "Inference option", c("In-Region (bare model ID)" = "in", "Geo profile (eu.)" = "eu", "Global profile (global.)" = "global")),
                                     textInput(ns("rs_region"), "Region called", "eu-west-2")),
                             column(7, uiOutput(ns("rs_out")))),
  server = function(input, output, session) {
    output$rs_out <- renderUI({
      id <- c("Claude Opus 5.5" = "anthropic.claude-opus-5-5", "Claude Sonnet 5.5" = "anthropic.claude-sonnet-5-5", "Claude Sonnet 4.6" = "anthropic.claude-sonnet-4-6",
              "Claude Sonnet 5.6" = "anthropic.claude-sonnet-5-6", "Claude Fable 5.2" = "anthropic.claude-fable-5-2")[[input$rs_model]]
      inreg <- input$rs_model %in% c("Claude Opus 5.5", "Claude Sonnet 5.5")
      full <- switch(input$rs_prof, "in" = id, eu = paste0("eu.", id), global = paste0("global.", id))
      region_ok <- identical(trimws(input$rs_region), "eu-west-2")
      verdict <- if (input$rs_prof != "in") list("Blocked", MX$err, "Geo and Global profiles route outside the UK. The IAM policy denies this ID.")
        else if (!region_ok) list("Not UK", MX$err, "In-Region keeps data in the Region you call; that Region is not London.")
        else if (input$rs_model == "Claude Sonnet 4.6") list("Unconfirmed", MX$warn, "Published sources conflict on London in-region support. Not recommended.")
        else if (!inreg) list("Not available", MX$err, "AWS lists this model as Global only in London.")
        else list("Stays in the UK", MX$ok, "In-Region in eu-west-2: AWS states requests never leave the Region you call.")
      tagList(mx_kpi_row(mx_kpi(verdict[[1]], "verdict", verdict[[2]])), tags$pre(class = "mx-pre",
        sprintf("region   = \"%s\"\nmodelId  = \"%s\"\nlogging  = invocation logging OFF", input$rs_region, full)), mx_callout(verdict[[3]], if (identical(verdict[[2]], MX$ok)) "ok" else "warn"))
    })
  })

# ---------------------------------------------------------------- B3 sample size for a recall claim
# one-sided exact (Clopper-Pearson) upper bound; with k = 0 this equals 1 - 0.05^(1/n), close to 3/n
mx_upper <- function(k, n, conf = 0.95) if (n <= 0 || k >= n) 1 else stats::qbeta(conf, k + 1, n - k)
MX_VIZ$mx_recall_n <- list(title = "How many labelled identifiers support your claim?",
  desc = "The 95% upper bound on the miss rate, from the number of labelled identifiers and the misses found. With zero misses this is close to the 'rule of three' (3 / n).",
  ui = function(ns) fluidRow(column(4, numericInput(ns("rn_n"), "Labelled identifiers in the gold set", 300, 10, 5000, 10),
                                     numericInput(ns("rn_k"), "Misses found", 0, 0, 100, 1), sliderInput(ns("rn_target"), "Target: miss rate below", 0.002, 0.05, 0.01, 0.001)),
                             column(8, uiOutput(ns("rn_kpi")), plotlyOutput(ns("rn_plot"), height = "280px"))),
  server = function(input, output, session) {
    output$rn_kpi <- renderUI({ n <- max(1, input$rn_n %||% 1); k <- min(n, max(0, input$rn_k %||% 0)); ub <- mx_upper(k, n)
      need <- ceiling(-log(0.05) / input$rn_target)
      mx_kpi_row(mx_kpi(sprintf("%.2f%%", 100 * ub), "95% upper bound on misses", if (ub <= input$rn_target) MX$ok else MX$err),
                 mx_kpi(sprintf("%.2f%%", 100 * k / n), "observed miss rate", MX$info),
                 mx_kpi(format(need, big.mark = ","), sprintf("identifiers needed with 0 misses for <%.1f%%", 100 * input$rn_target), MX$accent)) })
    output$rn_plot <- renderPlotly({ ns_ <- seq(20, 2000, 10); k <- max(0, input$rn_k %||% 0)
      ub <- vapply(ns_, function(n) if (n < k) NA else mx_upper(k, n), 0)
      plot_ly(x = ns_, y = 100 * ub, type = "scatter", mode = "lines", line = list(color = "#2E6F66", width = 3), name = sprintf("%d misses", k)) %>%
        add_trace(x = input$rn_n, y = 100 * mx_upper(min(k, input$rn_n), input$rn_n), mode = "markers", marker = list(size = 12, color = "#9A5F12"), name = "your gold set") %>%
        mx_layout(xt = "labelled identifiers", yt = "95% upper bound on miss rate (%)") %>%
        plotly::layout(shapes = list(list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = 100 * input$rn_target, y1 = 100 * input$rn_target, line = list(color = "#B23B22", dash = "dash")))) })
  })

mx_spans <- local({ set.seed(11); n <- 600; y <- rbinom(n, 1, 0.35)
  data.frame(y = y, conf = ifelse(y == 1, rbeta(n, 6, 1.6), rbeta(n, 1.6, 4.5))) })
MX_VIZ$mx_threshold <- list(title = "Recall against over-redaction (simulated spans)",
  desc = "Simulated candidate spans with a model confidence. Lowering the threshold removes more, raising recall and lowering precision. For redaction, recall is protected first.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("th_t"), "Remove spans with confidence at least", 0.05, 0.95, 0.5, 0.01)),
                             column(8, uiOutput(ns("th_kpi")), plotlyOutput(ns("th_plot"), height = "270px"))),
  server = function(input, output, session) {
    pr <- function(t) { d <- mx_spans; p <- d$conf >= t; tp <- sum(p & d$y == 1); c(recall = tp / sum(d$y == 1), precision = if (sum(p)) tp / sum(p) else 1) }
    output$th_kpi <- renderUI({ v <- pr(input$th_t)
      mx_kpi_row(mx_kpi(sprintf("%.1f%%", 100 * v[["recall"]]), "recall", if (v[["recall"]] >= 0.95) MX$ok else MX$err), mx_kpi(sprintf("%.1f%%", 100 * v[["precision"]]), "precision", MX$info)) })
    output$th_plot <- renderPlotly({ ts <- seq(0.02, 0.98, 0.01); m <- t(vapply(ts, pr, c(recall = 0, precision = 0))); cur <- pr(input$th_t)
      plot_ly(x = m[, "recall"], y = m[, "precision"], type = "scatter", mode = "lines", line = list(color = "#224B4D", width = 3), name = "trade-off") %>%
        add_trace(x = cur[["recall"]], y = cur[["precision"]], mode = "markers", marker = list(size = 13, color = "#9A5F12"), name = "current threshold") %>%
        mx_layout(xt = "recall", yt = "precision") })
  })

# ---------------------------------------------------------------- B4 fail-closed batch
MX_VIZ$mx_batch <- list(title = "Simulate one batch: released, retried and held",
  desc = "A batch of records runs through the route. Time-outs are retried; anything still failing, or failing the check, is held. The release record is generated from the counts.",
  ui = function(ns) fluidRow(column(4, numericInput(ns("bt_n"), "Records in the batch", 500, 10, 10000, 10), sliderInput(ns("bt_to"), "Time-out rate per call", 0, 0.2, 0.03, 0.005),
                                     sliderInput(ns("bt_retry"), "Retries per record", 0, 3, 2, 1), sliderInput(ns("bt_fail"), "Check failure rate", 0, 0.1, 0.01, 0.005),
                                     actionButton(ns("bt_go"), "Run batch", class = "mx-btn")),
                             column(8, uiOutput(ns("bt_kpi")), plotlyOutput(ns("bt_plot"), height = "220px"), uiOutput(ns("bt_rec")))),
  server = function(input, output, session) {
    r <- eventReactive(input$bt_go, { set.seed(as.integer(input$bt_go) + 3); n <- input$bt_n
      attempts <- matrix(runif(n * (input$bt_retry + 1)) < input$bt_to, n)
      timed_out <- apply(attempts, 1, all); chk_fail <- !timed_out & runif(n) < input$bt_fail
      list(n = n, retried = sum(attempts[, 1]), timed_out = sum(timed_out), chk_fail = sum(chk_fail), released = n - sum(timed_out) - sum(chk_fail)) }, ignoreNULL = FALSE)
    output$bt_kpi <- renderUI({ x <- r(); mx_kpi_row(mx_kpi(format(x$released, big.mark = ","), "ready for release (after signature)", MX$ok),
      mx_kpi(x$retried, "records retried", MX$info), mx_kpi(x$timed_out + x$chk_fail, "held", MX$err, sub = sprintf("%d time-outs, %d failed checks", x$timed_out, x$chk_fail))) })
    output$bt_plot <- renderPlotly({ x <- r(); plot_ly(x = c("Released", "Held: time-out", "Held: failed check"), y = c(x$released, x$timed_out, x$chk_fail), type = "bar",
      marker = list(color = c("#276B55", "#9A5F12", "#B23B22"))) %>% mx_layout(yt = "records", legend = FALSE) })
    output$bt_rec <- renderUI({ x <- r(); tags$pre(class = "mx-pre", sprintf(
      "RELEASE RECORD (draft)\nbatch date      %s\nsource          combined extract (consented + deactivated, pseudonymised)\nrules version   v1.0\nmodel ID        anthropic.claude-opus-5-5 (eu-west-2, In-Region)\nrecords         %d\nreleased        %d\nheld            %d (time-out %d, failed check %d)\nlogging         IDs and counts only\napprover        ____________________ (Matresa)\n",
      format(Sys.Date(), "%d %b %Y"), x$n, x$released, x$timed_out + x$chk_fail, x$timed_out, x$chk_fail)) })
  })
