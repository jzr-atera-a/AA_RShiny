# ---- module ----------------------------------------------
# id:           profiles_directory
# name:         Profiles directory
# icon:         users-viewfinder
# description:  Everyone's skills and interests in one place: find who to team up with for a startup, a bid, learning or client work
# packages:     shiny, DT
# -----------------------------------------------------------
# Members and the owner see profiles shared with the team; the owner also sees profiles kept owner-only.
# Partners do not see this tab (they see and edit only their own profile). Logic in R/profiles.R.

profiles_directory_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL, layout_columns(col_widths = c(3, 3, 3, 3),
      selectInput(ns("area"), "Interested in", c("Any area" = "", setNames(names(PROFILE_AREAS), vapply(PROFILE_AREAS, `[[`, "", "label")))),
      textInput(ns("skill"), "Skill or topic", placeholder = "e.g. Python, energy"),
      selectInput(ns("collab"), "Ways to collaborate", c("Any" = "", COLLAB_TYPES)),
      checkboxInput(ns("avail"), "Only people with time available", FALSE)),
      DTOutput(ns("table")), uiOutput(ns("owner_box"))),
    uiOutput(ns("view")))
}

profiles_directory_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    all <- reactive({
      p <- latest_profiles(ctx$table("profiles")())
      if (!ctx$is_owner()) p <- p[p$visibility != "owner" | p$email == tolower(ctx$user()), , drop = FALSE]
      if (ctx$is_partner()) p <- p[p$email == tolower(ctx$user()), , drop = FALSE]
      p
    })
    shown <- reactive({
      p <- all(); if (!nrow(p)) return(p)
      keep <- rep(TRUE, nrow(p))
      if (nzchar(input$area %||% "")) keep <- keep & vapply(seq_len(nrow(p)), function(i) {
        it <- profile_interests(p[i, ]); nt <- profile_interests(p[i, ], "interest_notes_json"); length(it[[input$area]]) > 0 || nzchar(nt[[input$area]]) }, TRUE)
      q <- tolower(trimws(input$skill %||% ""))
      if (nzchar(q)) keep <- keep & vapply(seq_len(nrow(p)), function(i) grepl(q, tolower(profile_text(p[i, ])), fixed = TRUE), TRUE)
      if (nzchar(input$collab %||% "")) keep <- keep & grepl(input$collab, p$collaboration_types, fixed = TRUE)
      if (isTRUE(input$avail)) keep <- keep & num(p$availability_hours) > 0
      p[keep, , drop = FALSE]
    })
    output$table <- renderDT({
      p <- shown()
      top_skills <- vapply(seq_len(nrow(p)), function(i) { s <- profile_skills(p[i, ]); s <- s[order(-match(s$level, SKILL_LEVELS)), , drop = FALSE]
                                                            paste(utils::head(s$name, 4), collapse = ", ") }, "")
      areas <- vapply(seq_len(nrow(p)), function(i) { it <- profile_interests(p[i, ])
        paste(vapply(PROFILE_AREAS, `[[`, "", "label")[lengths(it) > 0], collapse = ", ") }, "")
      datatable(data.frame(Name = p$display_name %|% p$email, Headline = p$headline, Organisation = p$organisation, `Top skills` = top_skills,
                           `Interested in` = areas, `Hours/month` = p$availability_hours, Updated = substr(p$updated_at, 1, 10), check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(dom = "ftip", pageLength = 10, scrollX = TRUE))
    })
    sel <- reactive({ i <- input$table_rows_selected; if (length(i)) shown()[i, , drop = FALSE] else NULL })
    output$view <- renderUI({ p <- sel(); if (is.null(p)) return(p(class = "small muted", "Select a person to see their full profile."))
      card(NULL, profile_view(p), div(class = "btn-row", downloadButton(ns("dl"), "Download (.html)", class = "btn-ghost sm"),
        if (nzchar(p$drive_path)) span(class = "small muted", icon("cloud"), " On Google Drive: ", p$drive_path))) })
    output$dl <- downloadHandler(filename = function() paste0("profile_", gsub("[^a-z0-9]+", "_", sel()$email), ".html"),
                                 content = function(file) writeLines(enc2utf8(profile_html(sel())), file, useBytes = TRUE))
    output$owner_box <- renderUI({ req(ctx$is_owner())
      div(class = "btn-row", style = "margin-top:8px",
          actionButton(ns("push"), "Copy all profiles to Google Drive", class = "btn-ghost sm", icon = icon("cloud-arrow-up")),
          actionButton(ns("pull"), "Bring back newer profiles from Google Drive", class = "btn-ghost sm", icon = icon("cloud-arrow-down")),
          uiOutput(ns("sync"))) })
    observeEvent(input$push, { req(ctx$is_owner()); p <- latest_profiles(store_read("profiles", fresh = TRUE)); n <- 0
      r <- tryCatch({ for (i in seq_len(nrow(p))) if (nzchar(profile_to_drive(p[i, ], ctx$settings()))) n <- n + 1; NULL }, error = function(e) safe_error_text(e))
      output$sync <- renderUI(if (is.null(r)) note("ok", sprintf("Copied %d profile(s) to Google Drive: Profiles/.", n)) else note("bad", r)) })
    # someone may edit their JSON copy on Drive: take it when it is newer than the app's copy
    observeEvent(input$pull, { req(ctx$is_owner())
      r <- tryCatch({
        s <- ctx$settings()
        texts <- if (drive_mode(s) == "folder") { f <- list.files(file.path(s$drive_local_path, "Profiles"), pattern = "\\.json$", full.names = TRUE)
                                                  lapply(f, function(x) paste(readLines(x, warn = FALSE, encoding = "UTF-8"), collapse = "\n")) }
                 else if (drive_mode(s) == "api") lapply(Filter(function(f) grepl("\\.json$", f$name), drive_find("name contains '.json' and trashed = false")),
                                                        function(f) tryCatch(drive_get_text(f$id), error = function(e) ""))
                 else stop("Google Drive is not set up (Admin > Google Drive).")
        have <- latest_profiles(store_read("profiles", fresh = TRUE)); n <- 0
        for (t in texts) { j <- tryCatch(jsonlite::fromJSON(t, simplifyVector = FALSE), error = function(e) NULL)
          if (is.null(j) || !identical(j$cp_type, "profile")) next
          row <- conform(as.data.frame(lapply(j[intersect(names(j), SCHEMAS$profiles)], function(v) as.character(v %||% "")), stringsAsFactors = FALSE), "profiles")
          h <- have[have$email == row$email, , drop = FALSE]
          if (!nrow(h) || row$updated_at > h$updated_at) { store_append("profiles", row, user = ctx$user()); n <- n + 1 } }
        n }, error = function(e) structure(safe_error_text(e), class = "err"))
      ctx$bump(); output$sync <- renderUI(if (inherits(r, "err")) note("bad", r) else note("ok", sprintf("%d newer profile(s) brought back from Google Drive.", r))) })
  })
}
