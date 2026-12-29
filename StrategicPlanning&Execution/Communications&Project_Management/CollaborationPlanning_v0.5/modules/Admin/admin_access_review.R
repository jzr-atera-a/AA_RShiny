# ---- module ----------------------------------------------
# id:           admin_access_review
# name:         Access review
# icon:         user-check
# description:  Confirm or remove partner access that is ending or overdue for review; see who viewed what
# packages:     shiny, DT
# -----------------------------------------------------------

admin_access_review_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Partner access should be confirmed regularly (every 'review days' in General settings) and ends on its date. ",
         "Confirm what is still needed, remove the rest."),
    card("Needs review", DTOutput(ns("due")),
      div(class = "btn-row",
          actionButton(ns("confirm"), "Confirm selected (extend by the default length)", class = "btn-brand"),
          actionButton(ns("remove"), "Remove selected", class = "btn-ghost"))),
    card("Sign-in access ending in 30 days", DTOutput(ns("users"))),
    card("Views of shared and confidential items, and downloads", DTOutput(ns("views"))))
}

admin_access_review_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    due <- reactive({
      req(ctx$admin_ok())
      a <- active_access(ctx$data$access()); s <- ctx$settings()
      last <- as.Date(substr(ifelse(nzchar(a$reviewed_at), a$reviewed_at, a$granted_at), 1, 10))
      soon <- nzchar(a$expires_on) & a$expires_on <= format(Sys.Date() + 30)
      a[soon | is.na(last) | last + num0(s$review_days) <= Sys.Date(), , drop = FALSE]
    })
    output$due <- renderDT({
      a <- due()
      datatable(data.frame(Partner = a$email, Opportunity = opp_name(a$programme_id, ctx$data$all_programmes()), Level = a$level,
                           Ends = a$expires_on, `Last reviewed` = substr(a$reviewed_at, 1, 10), `Given by` = a$granted_by, check.names = FALSE),
                rownames = FALSE, selection = "multiple", options = list(pageLength = 10, dom = "tip"))
    })
    act <- function(status) {
      req(ctx$admin_ok()); i <- input$due_rows_selected
      if (!length(i)) return(showNotification("Select rows first.", type = "warning"))
      a <- due()[i, , drop = FALSE]
      a$status <- status; a$granted_at <- now_ts(); a$reviewed_at <- now_ts(); a$reviewed_by <- ctx$user()
      if (status == "active") a$expires_on <- format(Sys.Date() + num0(ctx$settings()$partner_access_days))
      store_append("access", a, user = ctx$user()); ctx$bump()
      showNotification(sprintf("%d row(s) %s.", nrow(a), if (status == "active") "confirmed" else "removed"), type = "message")
    }
    observeEvent(input$confirm, act("active"))
    observeEvent(input$remove, act("revoked"))
    output$users <- renderDT({
      req(ctx$admin_ok()); u <- get_users()
      u <- u[nzchar(u$expires_on) & u$expires_on <= format(Sys.Date() + 30), , drop = FALSE]
      datatable(u[, c("email", "role", "organisation", "expires_on")], rownames = FALSE, options = list(dom = "tip"))
    })
    output$views <- renderDT({
      req(ctx$admin_ok()); v <- ctx$data$view_log(); v <- v[order(v$timestamp, decreasing = TRUE), , drop = FALSE]
      datatable(utils::head(v, 500), rownames = FALSE, options = list(pageLength = 10, dom = "ftip"))
    })
  })
}
