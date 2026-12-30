# R/stage_gate.R - moving an opportunity between stages, with a gate when moving forward
# Moving back, or within the same stage, needs no gate. Moving forward asks for the gate's
# checklist (GATE_CRITERIA in R/config.R) and an approver:
#   * an admin who has ticked every item can approve on the spot
#   * anyone else creates a gate review that an admin approves in Portfolio > Gate reviews

apply_gate <- function(review_id, decision, approver, comment = "") {
  g <- store_read("gate_reviews", fresh = TRUE)
  r <- g[g$review_id == review_id, , drop = FALSE]
  if (!nrow(r)) stop("Gate review not found")
  update_row("gate_reviews", "review_id", review_id,
             list(decision = decision, approver = approver, comment = comment, decided_at = now_ts()),
             user = approver, detail = paste("gate", decision))
  if (identical(decision, "approved"))
    update_opp(r$programme_id, list(stage = r$to_stage), approver,
               detail = sprintf("%s moved %s to %s (gate approved)", opp_name(r$programme_id), r$from_stage, r$to_stage))
  notify_event("gate", sprintf("%s: %s to %s %s by %s", opp_name(r$programme_id), r$from_stage, r$to_stage, decision, approver))
  invisible(TRUE)
}

request_stage_move <- function(opp, to, ticked, user, is_admin, approve_now = FALSE) {
  from <- if (opp$stage %in% STAGES) opp$stage else "Discover"
  if (identical(from, to)) return("Already at that stage.")
  if (!gate_needed(from, to)) {
    update_opp(opp$programme_id, list(stage = to), user, detail = sprintf("%s moved back to %s", opp$programme_name, to))
    return(paste("Moved back to", to))
  }
  # an opportunity with any eligibility condition "not met" cannot go to Decide or beyond
  if (match(to, STAGES) >= match("Decide", STAGES) && identical(eligibility_status(opp$programme_id), "ineligible"))
    return("Not moved: an eligibility condition is marked 'not met' (2 Qualify > Eligibility check).")
  crit <- gate_criteria_for(to)
  missing <- setdiff(crit, ticked)
  rid <- new_id("gate")
  store_append("gate_reviews", data.frame(review_id = rid, programme_id = opp$programme_id, from_stage = from, to_stage = to,
                                          ticked = paste(ticked, collapse = "; "), missing = paste(missing, collapse = "; "),
                                          requested_by = user, requested_at = now_ts(), decision = "pending",
                                          approver = "", comment = "", decided_at = "", stringsAsFactors = FALSE), user = user)
  if (isTRUE(approve_now) && isTRUE(is_admin) && !length(missing)) {
    apply_gate(rid, "approved", user, "Approved when requested; all checks ticked")
    return(paste("Gate passed: moved to", to))
  }
  notify_event("gate", sprintf("%s asks to move %s from %s to %s", user, opp$programme_name, from, to))
  if (length(missing)) paste0("Gate review sent to admins. Still open: ", paste(missing, collapse = "; "), ".")
  else "Gate review sent to admins for approval."
}

stage_mover_ui <- function(id) {
  ns <- NS(id)
  div(class = "stage-mover",
      selectInput(ns("to"), "Move to stage", STAGES, width = "220px"),
      uiOutput(ns("checks")),
      div(class = "btn-row",
          actionButton(ns("go"), "Move", class = "btn-brand", icon = icon("arrow-right")),
          uiOutput(ns("approve_now"), inline = TRUE)))
}

# opp: reactive returning one opportunity row (or NULL)
stage_mover_server <- function(id, ctx, opp) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    last_id <- reactiveVal("")
    observeEvent(opp(), {
      o <- opp(); req(o)
      if (identical(o$programme_id, last_id())) return()   # data refresh, same item: keep the choice
      last_id(o$programme_id)
      updateSelectInput(session, "to", selected = if (o$stage %in% STAGES) o$stage else "Discover")
    })
    output$checks <- renderUI({
      o <- isolate(opp()); req(o, input$to); last_id()
      from <- if (o$stage %in% STAGES) o$stage else "Discover"
      if (!gate_needed(from, input$to)) return(p(class = "small muted", "No gate needed for this move."))
      tagList(p(class = "small", tags$b("Gate to ", input$to, ":"), " tick what is done."),
              checkboxGroupInput(ns("ticked"), NULL, gate_criteria_for(input$to)))
    })
    output$approve_now <- renderUI({
      if (ctx$is_admin()) checkboxInput(ns("now"), "Approve now (admins, all ticked)", TRUE)
    })
    observeEvent(input$go, {
      req(!ctx$is_partner())
      o <- opp(); req(o)
      msg <- tryCatch(request_stage_move(o, input$to, input$ticked %||% character(0), ctx$user(),
                                         ctx$is_admin(), isTRUE(input$now)),
                      error = function(e) paste("Could not move:", safe_error_text(e)))
      ctx$bump()
      showNotification(msg, type = if (grepl("^Could not", msg)) "error" else "message", duration = 8)
    })
  })
}

# Keep a picker's choices current without losing the selection
update_opp_select <- function(session, id, df, types = NULL) {
  updateSelectInput(session, id, choices = opp_choices(df, types), selected = isolate(session$input[[id]]))
}

# opportunities at Decide or later: the ones that can have a project plan (work packages, RACI, risks, budget, milestones)
projects_only <- function(p) p[ifelse(p$stage %in% STAGES, match(p$stage, STAGES), 1) >= match("Decide", STAGES), , drop = FALSE]

team_only <- function(ctx) req(!isTRUE(ctx$is_partner()))
