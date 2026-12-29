# modules/ui_parts.R - the interface. A unit page has one horizontal tab per marked question; inside each, six stages:
# 1 Ideas & plan, 2 Write, 3 Checks, 4 Feedback, 5 Viva, 6 Versions & authorship. The question, its decoded command words and
# the criteria status stay on the left. Server logic is in app.R and modules/server_*.R.

STATUS_COL <- c(met = "#15803d", partly = "#b45309", not_met = "#b91c1c", none = "#94a3b8")
STATUS_TXT <- c(met = "Met", partly = "Partly", not_met = "Not yet", none = "Not checked")
READY_TXT <- c(not_ready = "Not ready", developing = "Developing", nearly_ready = "Nearly ready", ready = "Ready: every criterion met")
READY_COL <- c(not_ready = "#b91c1c", developing = "#b45309", nearly_ready = "#0e7490", ready = "#15803d")
st_badge <- function(s, txt = STATUS_TXT[[s]]) tags$span(class = "st", style = sprintf("background:%s", STATUS_COL[[s]]), txt)

q_left <- function(q, u) tagList(
  tags$div(class = "card q-card", tags$div(class = "q-head", tags$span(class = "pill", sprintf("%d marks", q$marks)), tags$span(class = "pill pill-2", sprintf("about %d words", q$words)), if (q$task_words != q$words) tags$span(class = "pill pill-3", sprintf("%s: %d words in all", q$task, q$task_words))),
    tags$h4(paste(u$short, "-", q$label)), tags$p(class = "q-text", HTML(highlight_question(q$text))), if (!is.null(q$split_note)) tags$p(class = "muted", q$split_note),
    tags$details(open = NA, tags$summary("What the highlighted words ask of you"), tags$ul(lapply(decode_question(q$text), function(k) tags$li(tags$b(k), ": ", COMMAND_WORDS[[k]]))))),
  tags$div(class = "card", tags$h5("Criteria"), uiOutput(paste0("crit_", q$id)),
    tags$details(tags$summary("Criteria that apply to every Level 5 answer"), tags$ul(lapply(GENERIC_CRITERIA, function(c) tags$li(tags$b(c$id), " ", c$text)))),
    tags$p(class = "muted", "From the question's own wording: a checklist, not LAT's official marking scheme.")),
  if (length(q$guidance)) tags$div(class = "card", tags$h5("Course guidance for this task"), tags$ul(lapply(q$guidance, tags$li))))

stage_ideas <- function(q) tabPanel("1. Ideas & plan", value = "ideas", tags$br(),
  tags$div(class = "card", tags$h5("Add an idea card (your own words)"), tags$p(class = "muted", "Capture claims, evidence, examples, counter-arguments and your judgements before you write. Tag each card to the criteria it serves; a Section card starts a part of your plan."),
    fluidRow(column(4, selectInput(paste0("ct_", q$id), "Type", CARD_TYPES, selectize = FALSE)), column(8, checkboxGroupInput(paste0("cc_", q$id), "Serves criteria", choices = setNames(vapply(q$criteria, `[[`, "", "id"), vapply(q$criteria, `[[`, "", "id")), inline = TRUE))),
    textAreaInput(paste0("cx_", q$id), NULL, "", width = "100%", height = "90px", placeholder = "One idea in a sentence or two, in your own words"),
    fluidRow(column(6, uiOutput(paste0("csrc_ui_", q$id))), column(3, numericInput(paste0("cb_", q$id), "Words (Section only)", NA, min = 0, step = 25)), column(3, tags$br(), actionButton(paste0("cadd_", q$id), "Add card", icon = icon("plus"), class = "btn-primary")))),
  uiOutput(paste0("igap_", q$id)), tags$div(class = "card", tags$div(class = "row-between", tags$h5("Your cards in plan order"), downloadButton(paste0("dlplan_", q$id), "Plan as Word", class = "btn-sm")), uiOutput(paste0("cards_", q$id))),
  tags$div(class = "card", tags$h5("Plan and word budget"), uiOutput(paste0("plan_", q$id))))

stage_write <- function(q) tabPanel("2. Write", value = "write", tags$br(), tags$div(id = paste0("write_", q$id), class = "card write-card",
  tags$div(class = "row-between", tags$h5("Your answer (your own words)"), uiOutput(paste0("wc_", q$id), inline = TRUE)),
  textAreaInput(paste0("txt_", q$id), NULL, value = "", width = "100%", height = "480px", placeholder = "Write here. It is saved on this computer as you type."),
  tags$div(class = "row-between", tags$div(actionButton(paste0("ver_", q$id), "Save a version", icon = icon("floppy-disk")),
      tags$span(class = "focus-ctl", numericInput(paste0("fmin_", q$id), NULL, 25, min = 5, max = 120, step = 5, width = "80px"), tags$button(type = "button", class = "btn btn-default", onclick = sprintf("coachFocus('%s', +document.getElementById('fmin_%s').value || 25)", q$id, q$id), icon("expand"), " Focus mode"))),
    uiOutput(paste0("saved_", q$id), inline = TRUE)),
  uiOutput(paste0("live_", q$id))))

stage_checks <- function(q) tabPanel("3. Checks", value = "checks", tags$br(), tags$p(class = "muted", "Instant checks made by the app itself, with no AI. They are signals to look at, not verdicts."), uiOutput(paste0("checks_", q$id)))

stage_feedback <- function(q) tabPanel("4. Feedback", value = "feedback", tags$br(),
  tags$div(class = "card", tags$h5("First, judge it yourself"), tags$p(class = "muted", "Mark each criterion as you see your draft. The app compares your view with the feedback, so you learn to judge your own work."), uiOutput(paste0("self_", q$id)),
    tags$div(class = "row-between", tags$div(actionButton(paste0("fb_", q$id), "Criteria feedback", icon = icon("comments"), class = "btn-primary"), actionButton(paste0("para_", q$id), "Paragraph by paragraph", icon = icon("paragraph")),
      actionButton(paste0("devil_", q$id), "Devil's advocate", icon = icon("user-secret")), actionButton(paste0("second_", q$id), "Second opinion", icon = icon("scale-balanced"))), uiOutput(paste0("calib_", q$id), inline = TRUE)),
    tags$p(class = "muted", "Feedback only: nothing is written for you. Replies are checked and any wording or invented quote is removed.")),
  uiOutput(paste0("fbout_", q$id)), uiOutput(paste0("modeout_", q$id)))

stage_viva <- function(q) tabPanel("5. Viva", value = "viva", tags$br(), tags$div(class = "card", tags$h5("Prove it is yours: a short viva"),
  tags$p(class = "muted", "Six open questions on the concepts behind this question and your draft. Answer each from memory, in your own words, then have the answers checked for understanding."),
  actionButton(paste0("vq_", q$id), "New viva questions", icon = icon("circle-question"), class = "btn-primary"), uiOutput(paste0("viva_", q$id))))

stage_versions <- function(q) tabPanel("6. Versions & authorship", value = "versions", tags$br(),
  tags$div(class = "card", tags$h5("Compare two versions"), uiOutput(paste0("vsel_", q$id)), uiOutput(paste0("vdiff_", q$id))),
  tags$div(class = "card", tags$h5("Criteria over the feedback rounds"), plotOutput(paste0("heat_", q$id), height = "300px")),
  tags$div(class = "card", tags$h5("Authorship log"), tags$p(class = "muted", "Time spent in this answer box and characters typed or pasted, recorded by the app on this computer: evidence that you wrote it."), uiOutput(paste0("auth_", q$id))),
  uiOutput(paste0("hist_", q$id)))

q_tab <- function(q, u) tabPanel(q$label, value = q$id, tags$br(), fluidRow(column(4, q_left(q, u)),
  column(8, tabsetPanel(id = paste0("stage_", q$id), type = "pills", selected = "write", stage_ideas(q), stage_write(q), stage_checks(q), stage_feedback(q), stage_viva(q), stage_versions(q)))))

unit_page <- function(u) tags$div(class = "unit-page",
  tags$div(class = "hero", tags$h3(u$title), tags$p(sprintf("Level 5 Diploma in Applied Financial Trading. Weighting %s. %d marks. %s-%s words, excluding references.", u$weighting, u$total, format(u$words[1], big.mark = ","), format(u$words[2], big.mark = ","))), tags$p(tags$b("Learning outcome: "), u$outcome), uiOutput(paste0("due_", u$id))),
  do.call(tabsetPanel, c(list(id = paste0("tabs_", u$id), type = "tabs"),
    list(tabPanel("Brief & progress", value = paste0(u$id, "_brief"), tags$br(), fluidRow(
      column(6, tags$div(class = "card", tags$h5("Instructions (from the answer sheet)"), tags$ol(lapply(LAT_INSTRUCTIONS, tags$li))), tags$div(class = "card", tags$h5("Learner statement: what you confirm by submitting"), tags$ul(lapply(LAT_LEARNER_STATEMENT, tags$li)))),
      column(6, tags$div(class = "card", tags$h5("Marking grid and where you are"), uiOutput(paste0("grid_", u$id)))))),
      tabPanel("Whole-task feedback & versions", value = paste0(u$id, "_tasks"), icon = icon("layer-group"), tags$br(), task_page(u))),
    lapply(u$questions, q_tab, u = u),
    list(tabPanel("Sources", value = paste0(u$id, "_sources"), tags$br(), fluidRow(
        column(5, tags$div(class = "card", tags$h5("Add a source you have read"), textInput(paste0("sa_", u$id), "Author(s) or organisation", placeholder = "e.g. Surname, A. and Surname, B."), fluidRow(column(4, textInput(paste0("sy_", u$id), "Year")), column(8, textInput(paste0("st_", u$id), "Title"))),
          textInput(paste0("sp_", u$id), "Publisher or journal"), fluidRow(column(8, textInput(paste0("su_", u$id), "Web address")), column(4, textInput(paste0("sd_", u$id), "Accessed (date)"))), textAreaInput(paste0("ss_", u$id), "What it supports (your note)", "", height = "60px"),
          actionButton(paste0("sadd_", u$id), "Add source", icon = icon("plus"), class = "btn-primary"))),
        column(7, tags$div(class = "card", tags$div(class = "row-between", tags$h5("Your sources"), actionButton(paste0("s2r_", u$id), "Put them in the References box", icon = icon("arrow-down"), class = "btn-sm")), uiOutput(paste0("slist_", u$id)))))),
      tabPanel("References", value = paste0(u$id, "_refs"), tags$br(), fluidRow(
        column(5, tags$div(class = "card", tags$h5("What the reference list must show"), tags$ul(lapply(REF_CRITERIA, function(c) tags$li(tags$b(c$id), " ", c$text)))), uiOutput(paste0("cites_", u$id))),
        column(7, tags$div(class = "card", tags$h5("Your reference list (Harvard, one per line)"), textAreaInput(paste0("txt_", u$id, "_refs"), NULL, "", width = "100%", height = "300px"),
          actionButton(paste0("fb_", u$id, "_refs"), "Check my references", icon = icon("list-check"), class = "btn-primary")), uiOutput(paste0("fbout_", u$id, "_refs"))))),
      tabPanel("Submission check", value = paste0(u$id, "_submit"), tags$br(), fluidRow(
        column(7, tags$div(class = "card", tags$h5("Before you submit: one pass / fail sheet"), uiOutput(paste0("check_", u$id)))),
        column(5, tags$div(class = "card", tags$h5("Export"), tags$p("The answer-sheet structure, from your own text only: your details, each task with its marks, word guidance and Word Count at the start, your answers and references."),
            downloadButton(paste0("dl_", u$id), "Word (.docx)"), downloadButton(paste0("dlpdf_", u$id), "PDF"), downloadButton(paste0("dlnotes_", u$id), "My notes (cards and sources)"), tags$p(class = "muted", "PDF needs LibreOffice on this computer; check the layout against the official LAT template.")),
          tags$div(class = "card", tags$h5("Statement on the use of AI"), tags$p(class = "muted", "Built from your authorship log and feedback counts. Edit it as you see fit; include it if LAT asks."), uiOutput(paste0("stmt_", u$id))))))))))

fb_view <- function(j, title = "Feedback", ids_text = NULL, self = NULL) { if (is.null(j)) return(NULL); r <- j$readiness %||% "developing"; crit <- j$criteria %||% list()
  tags$div(class = "card fb-card", tags$div(class = "row-between", tags$h5(title), tags$span(class = "ready", style = sprintf("background:%s", READY_COL[[r]]), READY_TXT[[r]])),
    if (!is.null(j$counts)) tags$p(class = "muted", sprintf("%d of %d criteria met, %d partly. %d words. %s", j$counts[["met"]], j$counts[["total"]], j$counts[["partly"]], j$words %||% 0, if (isTRUE(j$removed > 0)) sprintf("%d item(s) removed because they suggested wording.", j$removed) else "")),
    tags$p(j$summary %||% ""),
    tags$table(class = "fb-table", tags$thead(tags$tr(tags$th("Criterion"), if (!is.null(self)) tags$th("You said"), tags$th("Status"), tags$th("Feedback"), tags$th("Think about"))),
      tags$tbody(lapply(crit, function(c) tags$tr(tags$td(tags$b(c$id), if (!is.null(ids_text[[c$id]])) tags$div(class = "muted small", ids_text[[c$id]])), if (!is.null(self)) tags$td(if (!is.null(self[[c$id]])) st_badge(self[[c$id]]) else ""),
        tags$td(st_badge(c$status)), tags$td(c$feedback %||% "", if (nzchar(c$where %||% "")) tags$div(class = "quote", paste0("In your draft: \"", c$where, "\""))), tags$td(tags$i(c$question %||% "")))))),
    if (length(j$strengths)) tags$div(tags$h6("What already works"), tags$ul(lapply(j$strengths, tags$li))),
    if (length(j$priorities)) tags$div(tags$h6("Work on next"), tags$ol(lapply(j$priorities, tags$li))),
    if (length(j$accuracy)) tags$div(tags$h6("Check these in a source"), tags$ul(lapply(j$accuracy, function(a) tags$li(if (nzchar(a$where %||% "")) tags$span(class = "quote", paste0("\"", a$where, "\": ")), a$issue)))),
    if (length(j$understanding)) tags$div(class = "understand", tags$h6("Check your understanding: answer these without notes (added to your drills)"), tags$ul(lapply(j$understanding, tags$li)))) }

crit_view <- function(q, last, cov = NULL) { st <- if (is.null(last)) list() else setNames(lapply(last$criteria, `[[`, "status"), vapply(last$criteria, `[[`, "", "id"))
  tags$ul(class = "crit", lapply(q$criteria, function(c) { s <- st[[c$id]] %||% "none"; sh <- if (!is.null(cov)) cov$share[cov$id == c$id] else NA
    tags$li(st_badge(s), tags$b(c$id), " ", c$text, if (!is.na(sh)) tags$div(class = "covbar", title = "Rough: share of the criterion's key words in your draft", tags$div(style = sprintf("width:%d%%", round(100 * sh))))) })) }
