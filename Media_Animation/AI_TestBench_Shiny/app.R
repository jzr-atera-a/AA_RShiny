# app.R - AI Video Studio (AI Test Bench v4)
# The page list, sidebar and server wiring come from modules/_module_registry.yml through the
# ModuleLoader in R/module_loader.R. Run with:  shiny::runApp()

if (!exists("LOADER")) source("global.R", local = TRUE, encoding = "UTF-8")

header <- dashboardHeader(
  title = tags$span(class = "tb-logo", tags$span(class = "tb-logo-mark", icon("clapperboard")), tags$b("Video"), tags$span("Studio")),
  titleWidth = 260,
  tags$li(class = "dropdown tb-head", uiOutput("head_status", inline = TRUE)))

sidebar <- dashboardSidebar(width = 260,
  tags$div(class = "tb-brand",
    tags$div(class = "tb-brand-k", APP$kicker),
    tags$div(class = "tb-brand-t", APP$name),
    tags$div(class = "tb-brand-s", APP$tagline)),
  LOADER$sidebar_menu(),
  uiOutput("side_foot"))

body <- dashboardBody(
  tags$head(tags$meta(charset = "utf-8"), tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
            tags$link(rel = "stylesheet", href = "css/app.css"), tags$script(src = "js/app.js")),
  LOADER$tab_items())

ui <- dashboardPage(skin = "black", title = APP$name, header, sidebar, body)

server <- function(input, output, session) {
  st <- new_state()

  # ---- background jobs: one poller per browser session ------------------------
  procs <- new.env()
  observe({ invalidateLater(1500); jobs_poll(st, procs) })
  session$onSessionEnded(function() for (id in ls(procs)) try(get(id, envir = procs)$kill(), silent = TRUE))

  # ---- navigation from cards, pills and pipeline steps -----------------------------
  observeEvent(input$goto_tab, updateTabItems(session, "nav", input$goto_tab))

  # ---- ask before paying (request_paid() in R/costs.R opens this) -----------------
  observeEvent(st$confirm, {
    c <- st$confirm
    q <- c$quote
    units <- if (isTRUE(q$credits > 0) && nzchar(q$unit %||% "")) sprintf("%s %s", fmt_n(q$credits), q$unit) else ""
    showModal(modalDialog(
      title = tagList(icon("coins"), " Confirm a paid request"),
      tags$p(tags$b(c$label)),
      tags$div(class = "tb-modal-cost", tags$span(class = "v", sprintf("$%.3f", q$usd)), tags$span(class = "u", units)),
      tags$p(class = "tb-small", q$note),
      tags$p(class = "tb-small", "An estimate from the prices in Settings. Raise \"Ask before paid requests over\" in Settings to skip this step for small amounts."),
      footer = tagList(modalButton("Cancel"), actionButton("confirm_ok", "Run it", icon = icon("play"), class = "tb-btn tb-btn-primary")),
      easyClose = TRUE))
  })
  observeEvent(input$confirm_ok, {
    removeModal()
    pend <- isolate(st$pend_env); fn <- pend$fn; pend$fn <- NULL
    if (is.function(fn)) fn()
  })

  # ---- header: what is connected, what is running, what has been spent ------------
  output$head_status <- renderUI({
    r <- readiness(st)
    n_jobs <- active_jobs(st$jobs)
    spent <- spent_total(st$ledger); cap <- st$budget
    pill <- function(label, on, tab = "settings", state = if (on) "on" else "") tags$span(class = paste("tb-hp", state), `data-goto` = tab,
      title = if (on) paste(label, "is ready") else paste(label, "is not set up: open Settings"), tb_dot(if (on) "ok" else "off"), label)
    tags$span(class = "tb-head-pills",
      pill("Claude", r$anthropic), pill("Gemini", r$gemini), pill("fal.ai", r$fal), pill("ffmpeg", r$ffmpeg),
      tags$span(class = "tb-hp-sep"),
      tags$span(class = paste("tb-hp", if (n_jobs > 0) "run"), `data-goto` = "jobs", tb_dot(if (n_jobs > 0) "run" else "off"),
                if (n_jobs > 0) sprintf("%d rendering", n_jobs) else "No jobs"),
      tags$span(class = paste("tb-hp tb-hp-money", if (cap > 0 && spent / cap >= 0.8) "warn"), `data-goto` = "usage",
                icon("wallet"), sprintf("%s of %s", fmt_usd(spent), fmt_usd(cap, 0))))
  })

  output$side_foot <- renderUI({
    spent <- spent_total(st$ledger); reserved <- reserved_total(st$jobs); cap <- st$budget
    tags$div(class = "tb-side-foot",
      tags$div(class = "tb-side-k", "SESSION BUDGET"),
      tags$div(class = "tb-side-v", sprintf("%s spent \u00B7 %s reserved", fmt_usd(spent), fmt_usd(reserved))),
      tb_meter(if (cap > 0) (spent + reserved) / cap else 0),
      tags$div(class = "tb-side-ver", sprintf("%s %s \u00B7 free first %s", APP$name, APP$version, if (isTRUE(st$free_first)) "on" else "off")))
  })

  LOADER$start_servers(st, procs = procs)
}

shinyApp(ui, server)
