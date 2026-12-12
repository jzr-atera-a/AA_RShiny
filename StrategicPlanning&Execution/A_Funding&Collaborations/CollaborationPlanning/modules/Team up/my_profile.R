# ---- module ----------------------------------------------
# id:           my_profile
# name:         My profile
# icon:         id-card
# description:  Your overview, skills and areas of interest for upcoming collaborations; change any point at any time; copied to Google Drive
# packages:     shiny
# -----------------------------------------------------------
# Everyone who signs in (members, partners, the owner) keeps their own profile here. Logic in R/profiles.R.

my_profile_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Tell the team what you are good at and what you would like to work on next: startups, funding bids, learning, ",
         "work development, research or client work. You can change any point at any time; every save is also copied to Google Drive."),
    layout_columns(col_widths = c(7, 5),
      tagList(
        card("1. Overview",
          layout_columns(col_widths = c(6, 6),
            textInput(ns("display_name"), "Name", width = "100%"),
            textInput(ns("headline"), "One-line headline", width = "100%", placeholder = "e.g. Data scientist building AI for energy")),
          layout_columns(col_widths = c(4, 4, 4),
            textInput(ns("role_title"), "Role", width = "100%"),
            textInput(ns("organisation"), "Organisation", width = "100%"),
            textInput(ns("location"), "Location", width = "100%", placeholder = "e.g. Cambridge, UK")),
          textAreaInput(ns("bio"), "About you", rows = 4, width = "100%", placeholder = "What you do, what you have done, what you enjoy"),
          layout_columns(col_widths = c(6, 6),
            textInput(ns("linkedin"), "LinkedIn (optional)", width = "100%"), textInput(ns("website"), "Website (optional)", width = "100%"))),
        card("2. Skills",
          p(class = "small muted", "Add each skill with your level. Learning = still learning; Expert = you could teach it."),
          uiOutput(ns("skills_ui")),
          layout_columns(col_widths = c(6, 4, 2),
            textInput(ns("new_skill"), NULL, placeholder = "e.g. Python, bid writing, negotiation", width = "100%"),
            selectInput(ns("new_level"), NULL, SKILL_LEVELS, "Working knowledge", width = "100%"),
            actionButton(ns("add_skill"), "Add", class = "btn-ghost", icon = icon("plus")))),
        card("3. Areas of interest for upcoming collaborations",
          p(class = "small muted", "Pick from the suggestions or type your own and press Enter. Add a note to say more."),
          lapply(names(PROFILE_AREAS), function(k) div(class = "q-block",
            h5(PROFILE_AREAS[[k]]$label), p(class = "small muted", PROFILE_AREAS[[k]]$hint),
            layout_columns(col_widths = c(7, 5),
              selectizeInput(ns(paste0("int_", k)), NULL, PROFILE_AREAS[[k]]$choices, multiple = TRUE, width = "100%",
                             options = list(create = TRUE, placeholder = "Choose or type...")),
              textInput(ns(paste0("note_", k)), NULL, width = "100%", placeholder = "Note (optional)"))))),
        card("4. How and when",
          checkboxGroupInput(ns("collab_types"), "Ways you would like to collaborate", COLLAB_TYPES, inline = TRUE),
          layout_columns(col_widths = c(6, 6),
            textInput(ns("sectors"), "Sectors you know (separated by ;)", width = "100%", placeholder = "e.g. Energy; Logistics; Health"),
            textInput(ns("languages"), "Languages", width = "100%", placeholder = "e.g. English; Spanish")),
          layout_columns(col_widths = c(4, 4, 4),
            numericInput(ns("hours"), "Hours a month you could give", NA, min = 0, max = 200, step = 1),
            textInput(ns("from"), "Available from (YYYY-MM-DD)", placeholder = "2027-01-05"),
            selectInput(ns("mentoring"), "Mentoring", MENTORING)),
          radioButtons(ns("visibility"), "Who can see your profile", c("The team (members and the owner)" = "team", "Only the owner" = "owner"), inline = TRUE)),
        div(class = "btn-row",
            actionButton(ns("save"), "Save my profile", class = "btn-brand", icon = icon("floppy-disk")),
            downloadButton(ns("dl"), "Download (.html)", class = "btn-ghost")),
        uiOutput(ns("status"))),
      card("How your profile looks", uiOutput(ns("preview")))))
}

my_profile_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    me <- reactive(tolower(ctx$user()))
    mine <- reactive({ p <- latest_profiles(ctx$table("profiles")()); p[p$email == me(), , drop = FALSE] })
    skills <- reactiveVal(data.frame(name = character(0), level = character(0), stringsAsFactors = FALSE))
    loaded <- reactiveVal("")

    # fill the form once per person (and again after the app is redrawn), never while they are typing
    observe({
      ctx$table("profiles")(); req(nzchar(me()))
      # refill when a new person signs in, or when the form was redrawn empty (app redrawn after sign-in or tab setup)
      key <- paste(me(), ctx$auth$role())
      if (identical(isolate(loaded()), key) && nzchar(isolate(input$display_name) %||% "")) return()
      p <- isolate(mine()); u <- get_users(); ur <- u[tolower(u$email) == me(), , drop = FALSE]
      ppl <- latest_people(); pr <- ppl[ppl$email == me(), , drop = FALSE]
      v <- function(k, fb = "") if (nrow(p) && nzchar(p[[k]])) p[[k]] else fb
      updateTextInput(session, "display_name", value = v("display_name", ur$name[1] %|% pr$name[1] %|% ""))
      updateTextInput(session, "organisation", value = v("organisation", ur$organisation[1] %|% pr$organisation[1] %|% ""))
      updateTextInput(session, "role_title", value = v("role_title", pr$role_title[1] %|% ""))
      for (k in c("headline", "location", "linkedin", "website", "sectors", "languages")) updateTextInput(session, k, value = v(k))
      updateTextAreaInput(session, "bio", value = v("bio"))
      updateTextInput(session, "from", value = v("available_from"))
      updateNumericInput(session, "hours", value = if (nzchar(v("availability_hours"))) num(v("availability_hours")) else NA)
      updateSelectInput(session, "mentoring", selected = v("mentoring", "none"))
      updateRadioButtons(session, "visibility", selected = v("visibility", "team"))
      updateCheckboxGroupInput(session, "collab_types", selected = split_list(gsub(",", ";", v("collaboration_types"))))
      if (nrow(p)) {
        it <- profile_interests(p); nt <- profile_interests(p, "interest_notes_json")
        for (k in names(PROFILE_AREAS)) {
          updateSelectizeInput(session, paste0("int_", k), choices = unique(c(PROFILE_AREAS[[k]]$choices, it[[k]])), selected = it[[k]])
          updateTextInput(session, paste0("note_", k), value = nt[[k]])
        }
        skills(profile_skills(p))
      }
      loaded(key)
    })

    output$skills_ui <- renderUI({
      s <- skills(); if (!nrow(s)) return(p(class = "small muted", "No skills yet. Add your first one below."))
      tags$table(class = "qs-table", tags$tbody(lapply(seq_len(nrow(s)), function(i) tags$tr(
        tags$td(tags$b(s$name[i])),
        tags$td(style = "width:210px", selectInput(ns(paste0("lv_", i)), NULL, SKILL_LEVELS, s$level[i], width = "100%")),
        tags$td(style = "width:50px", tags$button(class = "btn btn-ghost sm", title = "Remove", onclick = js_click(ns("rm_skill"), i), icon("xmark")))))))
    })
    current_skills <- function() { s <- skills(); if (nrow(s)) s$level <- vapply(seq_len(nrow(s)), function(i) input[[paste0("lv_", i)]] %||% s$level[i], ""); s }
    observeEvent(input$add_skill, {
      nm <- trimws(input$new_skill %||% ""); if (!nzchar(nm)) return()
      s <- current_skills(); s <- s[tolower(s$name) != tolower(nm), , drop = FALSE]
      skills(rbind(s, data.frame(name = nm, level = input$new_level, stringsAsFactors = FALSE))); updateTextInput(session, "new_skill", value = "")
    })
    observeEvent(input$rm_skill, { s <- current_skills(); skills(s[-as.integer(input$rm_skill), , drop = FALSE]) })

    form_row <- reactive({
      url <- function(x) { x <- trimws(x %||% ""); if (nzchar(x) && !grepl("^https?://", x)) paste0("https://", x) else x }
      data.frame(email = me(), display_name = trimws(input$display_name %||% ""), headline = trimws(input$headline %||% ""),
        organisation = trimws(input$organisation %||% ""), role_title = trimws(input$role_title %||% ""), location = trimws(input$location %||% ""),
        bio = trimws(input$bio %||% ""), linkedin = url(input$linkedin), website = url(input$website),
        skills_json = as.character(jsonlite::toJSON(current_skills(), dataframe = "rows")),
        interests_json = as.character(jsonlite::toJSON(setNames(lapply(names(PROFILE_AREAS), function(k) I(as.character(input[[paste0("int_", k)]] %||% character(0)))), names(PROFILE_AREAS)), auto_unbox = TRUE)),
        interest_notes_json = as.character(jsonlite::toJSON(setNames(lapply(names(PROFILE_AREAS), function(k) trimws(input[[paste0("note_", k)]] %||% "")), names(PROFILE_AREAS)), auto_unbox = TRUE)),
        sectors = trimws(input$sectors %||% ""), languages = trimws(input$languages %||% ""), collaboration_types = paste(input$collab_types, collapse = "; "),
        availability_hours = if (is.na(input$hours %||% NA)) "" else as.character(input$hours), available_from = trimws(input$from %||% ""),
        mentoring = input$mentoring %||% "none", visibility = input$visibility %||% "team", updated_at = now_ts(),
        drive_path = mine()$drive_path[1] %||% "", drive_synced_at = mine()$drive_synced_at[1] %||% "", stringsAsFactors = FALSE)
    })
    output$preview <- renderUI(profile_view(form_row()))

    observeEvent(input$save, {
      r <- form_row()
      if (!nzchar(r$display_name)) return(output$status <- renderUI(note("warn", "Add your name.")))
      if (nzchar(r$available_from) && is.na(suppressWarnings(as.Date(r$available_from, optional = TRUE))))
        return(output$status <- renderUI(note("warn", "Write the date as YYYY-MM-DD, for example 2027-01-05.")))
      path <- withProgress(message = "Saving and copying to Google Drive...", tryCatch(profile_to_drive(r, ctx$settings()), error = function(e) structure(safe_error_text(e), class = "err")))
      if (!inherits(path, "err") && nzchar(path)) { r$drive_path <- path; r$drive_synced_at <- now_ts() }
      store_append("profiles", r, user = ctx$user())
      if (ctx$is_partner() || !nrow(mine())) notify(cfg$admin_emails, "profile", paste("Profile", if (nrow(mine())) "updated:" else "added:", r$display_name),
                                                     r$headline, "teamup", "profiles_directory", r$email, skip = ctx$user())
      ctx$bump()
      output$status <- renderUI(if (inherits(path, "err")) note("warn", "Saved in the app, but not copied to Google Drive: ", path)
                                else if (nzchar(path)) note("ok", "Saved and copied to Google Drive: ", path)
                                else note("ok", "Saved. (Google Drive is not set up yet, so no copy was made there.)"))
    })
    output$dl <- downloadHandler(filename = function() paste0("profile_", gsub("[^a-z0-9]+", "_", me()), ".html"),
                                 content = function(file) writeLines(enc2utf8(profile_html(form_row())), file, useBytes = TRUE))
  })
}
