# modules/task_ui.R - the "Whole-task feedback & versions" tab of each unit: one sub-tab per task. Each task shows every
# part's answer box (the same text as the question tabs: edits in either place carry over), one button that sends the
# whole task to Claude, the feedback beside the answers, Save version + feedback (appended to the unit's .txt file), and
# the list of saved versions to load, compare and improve.

task_part_editor <- function(q) tags$div(class = "tpart",
  tags$div(class = "row-between", tags$div(tags$span(class = "tpart-label", q$label), tags$span(class = "pill pill-2", sprintf("%d marks", q$marks)), tags$span(class = "pill pill-3", sprintf("about %d words", q$words))), uiOutput(paste0("twc_", q$id), inline = TRUE)),
  tags$details(class = "tq", tags$summary("Question and criteria"), tags$p(class = "q-text", HTML(highlight_question(q$text))), tags$ul(class = "crit small", lapply(q$criteria, function(c) tags$li(tags$b(c$id), " ", c$text)))),
  textAreaInput(paste0("ttxt_", q$id), NULL, value = "", width = "100%", height = "300px", placeholder = sprintf("Your answer to %s, in your own words. The same text as in the %s tab.", q$label, q$label)))

task_panel <- function(tk, u) { tid <- tk$id
  tabPanel(tk$task, value = tid, tags$br(),
    tags$div(class = "card task-head", tags$div(class = "row-between",
        tags$div(tags$h4(class = "task-title", paste(u$short, "-", tk$task)), tags$span(class = "pill", sprintf("%d marks", tk$marks)), tags$span(class = "pill pill-2", sprintf("about %d words in all", tk$words)), tags$span(class = "pill pill-3", sprintf("%d part(s)", length(tk$parts)))),
        uiOutput(paste0("tstate_", tid), inline = TRUE)),
      uiOutput(paste0("twords_", tid)),
      tags$div(class = "task-actions",
        actionButton(paste0("tsend_", tid), "Send the whole task for feedback", icon = icon("paper-plane"), class = "btn-primary btn-lg"),
        actionButton(paste0("tsave_", tid), "Save version + feedback", icon = icon("floppy-disk"), class = "btn-success btn-lg"),
        tags$span(class = "tnote", textInput(paste0("tnote_", tid), NULL, placeholder = "Note for this version (what you changed), optional", width = "100%")),
        downloadButton(paste0("tdl_", tid), sprintf("Unit%s_Assignment.txt", sub("^u", "", u$id)), class = "btn-default")),
      tags$p(class = "muted", "Feedback only: Claude never writes or rewrites your text. Saving appends a new version (your text for every part, your references and the feedback) to the unit's text file; nothing is overwritten.")),
    tags$div(class = "row",
      tags$div(class = "col-lg-7 col-md-12", tags$div(class = "card", tags$h5("Your answers"), lapply(tk$parts, task_part_editor))),
      tags$div(class = "col-lg-5 col-md-12", tags$div(class = "tfb-sticky", uiOutput(paste0("tfb_", tid))))),
    tags$div(class = "card", tags$div(class = "row-between", tags$h5("Saved versions of this task"), tags$span(class = "muted", uiOutput(paste0("tfile_", tid), inline = TRUE))), uiOutput(paste0("tvers_", tid))),
    tags$div(class = "card", tags$h5("Compare two versions"), uiOutput(paste0("tcmpsel_", tid)), uiOutput(paste0("tcmp_", tid)))) }

task_page <- function(u) { ts <- unit_tasks(u)
  tagList(tags$div(class = "card intro-card", tags$b("How it works: "), "write every part of a task (here or in the question tabs), send the whole task for feedback, read it beside your answers, then ",
      tags$b("Save version + feedback"), ". Load any earlier version from the list, improve it, and send it again. Each unit keeps all its versions in one text file."),
    do.call(tabsetPanel, c(list(id = paste0("ttabs_", u$id), type = "pills"), unname(lapply(ts, task_panel, u = u))))) }

# ---- the feedback panel -------------------------------------------------------------------------------------------------
li_list <- function(xs, ordered = FALSE) if (length(xs)) (if (ordered) tags$ol else tags$ul)(lapply(xs, function(x) tags$li(as.character(x))))
task_fb_view <- function(res, tk, origin = NULL) { if (is.null(res)) return(tags$div(class = "card tfb-empty", tags$h5("Feedback"), tags$p(class = "muted", "No feedback yet for this task. Write every part (at least 40 words each), then press Send the whole task for feedback."), tags$p(class = "muted", "Load a saved version below to see the feedback it received.")))
  r <- fix_ready(res$readiness); t <- res$task %||% list()
  tags$div(class = "card fb-card tfb",
    tags$div(class = "row-between", tags$h5("Feedback on the whole task"), tags$span(class = "ready", style = sprintf("background:%s", READY_COL[[r]]), READY_TXT[[r]])),
    if (!is.null(origin)) tags$p(class = "origin", origin),
    tags$p(class = "muted", sprintf("%d of %d criteria met, %d partly. %d words. %s. %s%s", res$counts$met, res$counts$total, res$counts$partly, res$words %||% 0, MODEL_NAME(res$model %||% ""), fmt_cost(as.numeric(res$cost %||% NA)),
      if (isTRUE(res$removed > 0)) sprintf(". %d item(s) removed because they suggested wording.", res$removed) else "")),
    tags$div(class = "tfb-parts", lapply(res$parts, function(p) { q <- find_question(p$qid); pr <- fix_ready(p$readiness)
      tags$span(class = "tfb-chip", style = sprintf("border-color:%s", READY_COL[[pr]]), tags$b(q$label), sprintf(" %d/%d", p$counts$met, p$counts$total), tags$span(class = "dot", style = sprintf("background:%s", READY_COL[[pr]]))) })),
    tags$p(res$summary %||% ""),
    do.call(tabsetPanel, c(list(type = "tabs",
      tabPanel("Whole task", tags$br(),
        if (length(t$strengths)) tags$div(class = "fbsec good", tags$h6(icon("thumbs-up"), " Strengths"), li_list(t$strengths)),
        if (length(t$weaknesses)) tags$div(class = "fbsec weak", tags$h6(icon("triangle-exclamation"), " Weaknesses"), li_list(t$weaknesses)),
        if (length(t$criticism)) tags$div(class = "fbsec crit-sec", tags$h6(icon("gavel"), " Constructive criticism"), lapply(t$criticism, function(c) tags$div(class = "critic", tags$b(c$point), if (nzchar(c$why %||% "")) tags$div(class = "small", tags$span(class = "muted", "Why it matters: "), c$why), if (nzchar(c$question %||% "")) tags$div(class = "small", tags$i(icon("circle-question"), " ", c$question))))),
        if (nzchar(t$coherence %||% "")) tags$div(class = "fbsec", tags$h6(icon("link"), " How the parts work together"), tags$p(t$coherence)),
        if (length(t$priorities)) tags$div(class = "fbsec prio", tags$h6(icon("list-ol"), " Work on next"), li_list(t$priorities, TRUE)),
        if (length(t$understanding)) tags$div(class = "understand", tags$h6("Check your understanding (answer without notes)"), li_list(t$understanding)))),
      lapply(res$parts, function(p) { q <- find_question(p$qid); ids_text <- setNames(lapply(c(q$criteria, GENERIC_CRITERIA), `[[`, "text"), c(vapply(q$criteria, `[[`, "", "id"), vapply(GENERIC_CRITERIA, `[[`, "", "id")))
        tabPanel(q$label, tags$br(), fb_view(p, paste(q$label, "against its criteria"), ids_text), if (length(p$weaknesses)) tags$div(class = "fbsec weak", tags$h6("Weak points in this part"), li_list(p$weaknesses))) })))) }
