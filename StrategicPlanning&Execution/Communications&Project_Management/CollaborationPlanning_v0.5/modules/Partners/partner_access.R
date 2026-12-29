# ---- module ----------------------------------------------
# id:           partner_access
# name:         Partner access
# icon:         key
# description:  Give a partner access to one opportunity, with an end date; revoke it
# packages:     shiny, DT
# -----------------------------------------------------------

partner_access_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "A partner sees only the opportunities listed here for them, until the end date. ",
         "Giving access to an Internal opportunity changes it to Shared. Only admins can give or remove access."),
    layout_columns(col_widths = c(5, 7),
      card("Give access",
        selectInput(ns("opp"), "Opportunity", ""),
        selectInput(ns("email"), "Partner (from the approved list)", ""),
        layout_columns(col_widths = c(6, 6),
          selectInput(ns("level"), "Level", c("View" = "view", "Contribute" = "contribute")),
          dateInput(ns("until"), "Access ends", Sys.Date() + 180)),
        textInput(ns("note"), "Reason", width = "100%"),
        actionButton(ns("grant"), "Give access", class = "btn-brand")),
      card("Current access", DTOutput(ns("list")),
        actionButton(ns("revoke"), "Remove selected access", class = "btn-ghost"))))
}

partner_access_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", ctx$data$all_programmes()))
    observe({
      u <- ctx$data$users(); u <- u[tolower(u$role) == "partner" & toupper(u$active) != "FALSE", , drop = FALSE]
      updateSelectInput(session, "email", choices = c("Choose..." = "", choices_of(u$email, paste0(u$email, if (nrow(u)) ifelse(nzchar(u$organisation), paste0(" (", u$organisation, ")"), "")))),
                        selected = isolate(input$email))
    })
    observe(updateDateInput(session, "until", value = Sys.Date() + num0(ctx$settings()$partner_access_days)))
    acc <- reactive(active_access(ctx$data$access()))
    output$list <- renderDT({
      a <- acc()
      datatable(data.frame(Partner = a$email, Opportunity = opp_name(a$programme_id, ctx$data$all_programmes()), Level = a$level,
                           Ends = a$expires_on, `Given by` = a$granted_by, Reviewed = a$reviewed_at, check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(pageLength = 10, dom = "ftip"))
    })
    observeEvent(input$grant, {
      req(ctx$is_admin())
      if (blank(input$opp) || blank(input$email)) return(showNotification("Choose an opportunity and a partner.", type = "warning"))
      o <- ctx$data$all_programmes(); o <- o[o$programme_id == input$opp, ]
      if (identical(sens_of(o$sensitivity), "internal")) update_opp(input$opp, list(sensitivity = "shared"), ctx$user(), "shared for partner access")
      store_append("access", data.frame(access_id = new_id("acc"), programme_id = input$opp, email = input$email, level = input$level,
        granted_by = ctx$user(), granted_at = now_ts(), expires_on = format(input$until), status = "active", reviewed_at = now_ts(),
        reviewed_by = ctx$user(), note = input$note %||% "", stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification(paste("Access given to", input$email), type = "message")
    })
    observeEvent(input$revoke, {
      req(ctx$is_admin()); i <- input$list_rows_selected
      if (!length(i)) return(showNotification("Select a row first.", type = "warning"))
      a <- acc()[i, ]
      store_append("access", transform(a, status = "revoked", granted_at = now_ts(), reviewed_by = ctx$user(), note = "revoked"), user = ctx$user())
      ctx$bump(); showNotification("Access removed.", type = "message")
    })
  })
}
