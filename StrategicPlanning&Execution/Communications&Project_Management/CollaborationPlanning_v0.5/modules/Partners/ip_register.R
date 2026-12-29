# ---- module ----------------------------------------------
# id:           ip_register
# name:         IP register
# icon:         scale-balanced
# description:  Background IP each partner brings and foreground IP each project creates, with owner and licence terms
# packages:     shiny, DT
# -----------------------------------------------------------

ip_register_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Background IP: what a partner already owns and brings. Foreground IP: what the project creates. ",
         "Record both before signing a collaboration agreement, so ownership and licences are clear."),
    layout_columns(col_widths = c(5, 7),
      card("Add",
        layout_columns(col_widths = c(6, 6),
          selectInput(ns("kind"), "Kind", c("Background" = "background", "Foreground" = "foreground")),
          selectInput(ns("org"), "Owner organisation", "")),
        selectInput(ns("opp"), "Opportunity or project", ""),
        textInput(ns("title"), "Title", width = "100%"),
        textAreaInput(ns("desc"), "Description", rows = 2, width = "100%"),
        textInput(ns("owner"), "Owner (person or legal entity)", width = "100%"),
        textInput(ns("terms"), "Licence terms", width = "100%", placeholder = "e.g. non-exclusive, royalty-free, for the project only"),
        selectInput(ns("sens"), "Sharing", SENSITIVITY, selected = "confidential"),
        actionButton(ns("add"), "Add", class = "btn-brand")),
      card("Register", DTOutput(ns("list")))))
}

ip_register_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    orgs <- reactive(latest_by(ctx$read("organisations"), "org_id"))
    observe({ o <- orgs(); updateSelectInput(session, "org", choices = c("Our company" = "", setNames(o$org_id, o$name)), selected = isolate(input$org)) })
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    output$list <- renderDT({
      ip <- ctx$read("ip_register"); ip <- ip[!nzchar(ip$programme_id) | ip$programme_id %in% ctx$data$programmes()$programme_id, , drop = FALSE]
      o <- orgs()
      datatable(data.frame(Kind = ip$kind, Title = ip$title, Organisation = ifelse(nzchar(ip$org_id), o$name[match(ip$org_id, o$org_id)], "Our company"),
                           Project = ifelse(nzchar(ip$programme_id), opp_name(ip$programme_id, ctx$data$all_programmes()), ""),
                           Owner = ip$owner, Licence = ip$licence_terms, Sharing = unname(sens_label(ip$sensitivity))),
                rownames = FALSE, options = list(pageLength = 12, dom = "ftip", scrollX = TRUE))
    })
    observeEvent(input$add, {
      team_only(ctx)
      if (blank(input$title)) return(showNotification("Give the IP a title.", type = "warning"))
      store_append("ip_register", data.frame(ip_id = new_id("ip"), programme_id = input$opp, org_id = input$org, kind = input$kind,
        title = input$title, description = input$desc, owner = input$owner, licence_terms = input$terms, sensitivity = input$sens,
        added_by = ctx$user(), added_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("Added to the register.", type = "message")
    })
  })
}
