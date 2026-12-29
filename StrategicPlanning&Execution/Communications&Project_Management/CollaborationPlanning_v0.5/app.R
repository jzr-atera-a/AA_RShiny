# Collaboration Planning - choose funding programmes, team up with collaborators, and deliver.
# Run locally:   shiny::runApp()        Setup: see README.md
# Layout: sidebar groups (Home, 1 Discover ... 8 Learn, Admin), each with horizontal sub-tabs.

if (!exists("loader")) source("global.R")

theme <- bs_theme(
  version = 5, primary = "#1a9aa8", secondary = "#0f4a5c", success = "#2f9e6e",
  warning = "#e3a21a", danger = "#d6336c", "body-bg" = "#eef5f7", "body-color" = "#1d2b36",
  base_font = font_collection("Inter", "system-ui", "sans-serif"))

ui <- page(
  theme = theme, title = APP_NAME, lang = "en",
  tags$head(
    tags$link(rel = "preconnect", href = "https://fonts.googleapis.com"),
    tags$link(rel = "stylesheet", href = "https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;800&family=Poppins:wght@600;700&display=swap"),
    tags$link(rel = "stylesheet", href = "styles.css"),
    tags$meta(name = "viewport", content = "width=device-width, initial-scale=1")),
  div(class = "topbar",
      div(class = "brand", tags$img(src = "mark.png", alt = ""), span(APP_NAME)),
      uiOutput("whoami", inline = TRUE)),
  uiOutput("shell"),
  div(class = "app-foot", paste(APP_NAME, "-", APP_TAGLINE)))

server <- function(input, output, session) {
  auth  <- auth_server(input, output, session)
  admin <- admin_lock_server(input, auth)

  # one poll drives every table; reads are cached in the store
  tick <- reactiveVal(0)
  observe({ invalidateLater(30000, session); tick(isolate(tick()) + 1) })
  bump <- function() tick(isolate(tick()) + 1)
  rd <- function(tab) reactive({ tick(); store_read(tab) })

  ctx <- list(
    auth = auth, admin = admin, tick = tick, bump = bump,
    user = auth$email, is_admin = auth$is_admin,
    admin_ok = admin$unlocked,                    # admin AND unlocked (code, or Windows)
    settings = reactive({ tick(); get_settings() }),
    role = auth$role, is_partner = auth$is_partner,
    data = list(
      # opportunities this person may see (partners: only those shared with them; see R/opportunities.R)
      programmes = reactive({ tick(); req(auth$authed()); visible_opps(store_read("programmes"), auth$role(), auth$email()) }),
      all_programmes = reactive({ tick(); store_read("programmes") }),
      question_sets = rd("question_sets"), users = rd("allowed_emails"), login_log = rd("login_log"),
      changelog = rd("changelog"), access = rd("access"), view_log = rd("view_log")),
    read = function(tab) { tick(); store_read(tab) },   # call inside a reactive to read any other table
    log_view = function(entity, id, action = "view", sensitivity = "internal") log_view(auth$email(), entity, id, action, sensitivity),
    nav = function(group, sub = NULL) {
      nav_select("grp", group, session = session)
      if (!is.null(sub)) nav_select(paste0("sub_", group), sub, session = session)
    }
  )

  # ---- public invitation page (?invite=<code>), no sign-in needed ----------------------------
  invite_code <- reactive(parseQueryString(session$clientData$url_search %||% "")$invite %||% "")
  inv_pub <- invite_public_server(input, output, session, invite_code)

  # ---- shell: invitation page, sign-in page, or the app -------------------------------------
  output$shell <- renderUI({
    if (!auth$authed() && nzchar(invite_code())) {
      inv <- invitation_by_code(invite_code())
      opp <- if (is.null(inv)) NULL else { o <- store_read("programmes"); o[o$programme_id == inv$programme_id, , drop = FALSE] }
      if (is.null(inv) || !nrow(opp) || identical(sens_of(opp$sensitivity[1]), "confidential")) return(invite_public_ui(NULL, NULL, "missing"))
      return(invite_public_ui(inv, opp[1, ], inv_pub$state(), inv_pub$error()))
    }
    if (!auth$authed()) return(login_ui(auth$error(), auth$locked(), auth$attempts_left(),
                                        auth$step(), auth$pending_email(), auth$info()))
    app_shell(loader, auth$role())
  })

  output$whoami <- renderUI({
    req(auth$authed())
    div(class = "whoami",
        span(class = "avatar", toupper(substr(auth$name(), 1, 1))),
        span(class = "wn", auth$name()),
        if (auth$is_admin()) span(class = "pill pill-admin", "Admin"),
        actionLink("signout", "Sign out", class = "so"))
  })
  observeEvent(input$signout, { auth$sign_out(); admin$lock() })

  # a sign-in link can name the tab to open (go = "group" or "group/sub")
  observeEvent(auth$go(), {
    go <- auth$go(); req(nzchar(go), auth$authed())
    parts <- strsplit(go, "/", fixed = TRUE)[[1]]
    session$onFlushed(function() { ctx$nav(parts[1], if (length(parts) > 1) parts[2] else NULL); auth$clear_go() }, once = TRUE)
  })

  # sidebar links -> group pages
  for (g in loader$registry$groups) local({
    gid <- g$id
    observeEvent(input[[paste0("go_", gid)]], ctx$nav(gid), ignoreInit = TRUE)
  })

  # ---- Admin group: admins only, and locked by the admin code unless on Windows ------------
  admin_group <- Filter(function(g) isTRUE(g$admin), loader$registry$groups)[[1]]
  output$admin_area <- renderUI({
    if (!auth$is_admin()) return(note("bad", "Only administrators can open this group."))
    if (!admin$unlocked()) return(admin_lock_ui(admin$error(), admin$locked()))
    tagList(
      div(class = "admin-strip",
          if (IS_WINDOWS) span(icon("desktop"), " Running on Windows: no admin code needed.")
          else span(icon("unlock"), " Settings unlocked for this session."),
          if (!IS_WINDOWS) actionLink("admin_relock", tagList(icon("lock"), " Lock again"), class = "relock")),
      group_tabs(admin_group, loader, "admin"))
  })
  observeEvent(input$admin_relock, admin$lock())

  # ---- module servers -------------------------------------------------------------------
  for (id in loader$enabled_ids()) get(paste0(id, "_server"), envir = .GlobalEnv)(id, ctx)
}

shinyApp(ui, server)
