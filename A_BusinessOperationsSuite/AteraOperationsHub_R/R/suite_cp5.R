# R/suite_cp5.R - 1.4.76 CollaborationPlanning's planning, partner and portfolio tabs inside Funding & Projects.
# =============================================================================================================
# The tabs are CollaborationPlanning 0.5's own screens (R/collab_planning05/modules/*.R, unchanged), run on THIS
# app's copy of CollaborationPlanning 0.8.0's storage code (R/collab_planning/, CP_ENV, R/suite_cp.R) - the version
# the external team uses - so every row is read and written exactly as their app does:
#   * same BigQuery tables (<dataset>.cp_<table>, and their Google Sheet when one is set), same ids and change log;
#   * the tables both versions have keep 0.8.0's columns. Where 0.5 keyed planning rows by programme and 0.8.0 keys
#     them by project (tasks, weekly, raci, milestones, budget, risks), rows are translated on the way in and out:
#     a programme's project is the one 0.8.0 made for it (created with 0.8.0's own create_project_for() if missing);
#   * the programme fields only 0.5 has (opportunity type, TRL, RICE, expected value ...) are kept in a separate
#     table, cp_programme_extra, so cp_programmes keeps 0.8.0's shape;
#   * tables only 0.5 has (organisations, agreements, ip_register, funding_rounds, gate_reviews, access, view_log)
#     are new cp_ tables next to theirs; 0.8.0 ignores them.
# Their reads need BigQuery (API Settings) and happen only when one of these tabs is opened.
# =============================================================================================================

CP5_ENV <- new.env(parent = CP_ENV)
local({
  for (f in c("config", "utils", "opportunities", "integrations", "claude", "qualify", "decide", "stage_gate"))
    sys.source(file.path("R", "collab_planning05", paste0(f, ".R")), envir = CP5_ENV, keep.source = FALSE)
  for (f in list.files(file.path("R", "collab_planning05", "modules"), pattern = "\\.R$", full.names = TRUE))
    sys.source(f, envir = CP5_ENV, keep.source = FALSE)
})
CP5_MODULES <- sub("\\.R$", "", list.files(file.path("R", "collab_planning05", "modules"), pattern = "\\.R$"))

# ---- tables: 0.5-only ones join 0.8.0's list; programme extras get their own table -------------------------------
CP5_ONLY_TABLES <- c("access", "view_log", "gate_reviews", "funding_rounds", "organisations", "agreements", "ip_register",
                     "insights", "learning_cards", "pocs")   # 1.4.82: Go/no-go saves an insight; the evidence score reads all three
CP5_PROG_EXTRA <- setdiff(CP5_ENV$SCHEMAS$programmes, CP_ENV$SCHEMAS$programmes)
local({
  sch <- CP_ENV$SCHEMAS
  for (t in CP5_ONLY_TABLES) if (is.null(sch[[t]])) sch[[t]] <- CP5_ENV$SCHEMAS[[t]]
  sch$programme_extra <- c("programme_id", CP5_PROG_EXTRA, "updated_at", "updated_by")
  assign("SCHEMAS", sch, envir = CP_ENV)
})
CP5_BY_PROGRAMME <- c("raci", "milestones", "budget", "risks")   # 0.5: programme_id   0.8.0: project_id
CP5_PROJECT_COL <- c("tasks", "weekly")                         # project_id holds a programme id in 0.5, a project id in 0.8.0

# ---- translation --------------------------------------------------------------------------------------------------
cp5_projects <- function() { p <- CP_ENV$store_read("projects"); if (!nrow(p)) p else CP_ENV$latest_by(p, "project_id") }
cp5_to05 <- function(tab, df) {
  if (!nrow(df) || !(tab %in% c(CP5_BY_PROGRAMME, CP5_PROJECT_COL))) return(df)
  pr <- cp5_projects(); prog <- setNames(pr$programme_id, pr$project_id)
  m <- function(x) { v <- unname(prog[x]); ifelse(is.na(v) | !nzchar(v), x, v) }
  if (tab %in% CP5_BY_PROGRAMME) df$programme_id <- m(df$project_id) else df$project_id <- m(df$project_id)
  # 0.5 gives each budget line an id; 0.8.0's budget has none, its line is (project, partner, category), latest wins.
  # So the id here is "bud|<partner>|<category>" (never stored), and a line removed here is stored as amount 0, note "removed".
  if (tab == "budget") {
    df <- df[order(df$updated_at), , drop = FALSE]; k <- paste(df$project_id, df$partner, df$category, sep = "|")
    df <- df[!duplicated(k, fromLast = TRUE), , drop = FALSE]; df <- df[df$note != "removed", , drop = FALSE]
    df$budget_id <- if (nrow(df)) paste("bud", df$partner, df$category, sep = "|") else character(0)
  }
  df
}
cp5_to08 <- function(tab, df, user) {
  # who saved it: 0.8.0 tables keep updated_by; 0.5 screens leave it out on some tables
  if (nrow(df) && "updated_by" %in% (CP_ENV$SCHEMAS[[tab]] %||% character(0))) {
    if (is.null(df$updated_by)) df$updated_by <- ""
    df$updated_by[is.na(df$updated_by) | !nzchar(df$updated_by)] <- user %||% ""
  }
  if (!nrow(df) || !(tab %in% c(CP5_BY_PROGRAMME, CP5_PROJECT_COL))) return(df)
  if (tab == "budget" && "category" %in% names(df)) {   # a line removed in 0.5 (category "deleted") -> 0.8.0: that line at 0, "removed"
    del <- df$category == "deleted" & grepl("^bud\\|", df$budget_id %||% "")
    if (any(del)) { df$category[del] <- sub("^bud\\|[^|]*\\|", "", df$budget_id[del]); df$amount_gbp[del] <- "0"; df$note[del] <- "removed" }
  }
  col <- if (tab %in% CP5_BY_PROGRAMME) "programme_id" else "project_id"
  pr <- cp5_projects(); known_proj <- pr$project_id
  ids <- unique(df[[col]][nzchar(df[[col]] %||% "")])
  map <- setNames(vapply(ids, function(x) if (x %in% known_proj) x else CP_ENV$create_project_for(x, user), ""), ids)
  df$project_id <- unname(ifelse(df[[col]] %in% names(map), map[df[[col]]], df[[col]]))
  df
}
cp5_prog_read <- function(fresh = FALSE) {
  p <- CP_ENV$store_read("programmes", fresh = fresh); x <- CP_ENV$store_read("programme_extra", fresh = fresh)
  if (nrow(x)) x <- CP_ENV$latest_by(x, "programme_id")
  for (c in setdiff(c("programme_id", CP5_PROG_EXTRA), names(x))) x[[c]] <- character(nrow(x))
  x <- x[, c("programme_id", CP5_PROG_EXTRA), drop = FALSE]   # only the extras (both tables have updated_at)
  out <- merge(p, x, by = "programme_id", all.x = TRUE, sort = FALSE)
  for (c in CP5_PROG_EXTRA) { if (is.null(out[[c]])) out[[c]] <- ""; out[[c]][is.na(out[[c]])] <- "" }
  out[, unique(c(CP5_ENV$SCHEMAS$programmes, names(p))), drop = FALSE]
}
cp5_prog_extra_rows <- function(df, user) {   # only rows that carry any 0.5 field
  have <- intersect(CP5_PROG_EXTRA, names(df)); if (!length(have) || !nrow(df)) return(NULL)
  keep <- apply(df[, have, drop = FALSE], 1, function(r) any(nzchar(r %||% "") & !is.na(r))); if (!any(keep)) return(NULL)
  e <- df[keep, c("programme_id", have), drop = FALSE]; e$updated_at <- CP_ENV$now_ts(); e$updated_by <- user; e
}
cp5_ok <- function(ok, tab) { if (!isTRUE(ok)) stop(sprintf("Could not save to cp_%s (BigQuery / Sheet): see the Debug Console.", tab), call. = FALSE); invisible(TRUE) }

# ---- the store as 0.5's screens expect it (overrides in CP5_ENV only) ---------------------------------------------
local({
  e <- CP5_ENV
  e$store_read <- function(tab, fresh = FALSE) {
    cp5_ensure()
    if (identical(tab, "programmes")) return(cp5_prog_read(fresh))
    cp5_to05(tab, CP_ENV$store_read(tab, fresh = fresh))
  }
  e$store_append <- function(tab, df, user = "system", log = TRUE) {
    cp5_ensure(); df <- as.data.frame(df, stringsAsFactors = FALSE)
    if (identical(tab, "programmes")) { x <- cp5_prog_extra_rows(df, user); ok <- CP_ENV$store_append("programmes", df, user, log)
      if (!is.null(x)) cp5_ok(CP_ENV$store_append("programme_extra", x, user, FALSE), "programme_extra"); return(cp5_ok(ok, tab)) }
    cp5_ok(CP_ENV$store_append(tab, cp5_to08(tab, df, user), user, log), tab)   # cp5_to08 also fills updated_by
  }
  e$store_replace <- function(tab, df, user = "system", detail = "") {
    cp5_ensure(); df <- as.data.frame(df, stringsAsFactors = FALSE)
    if (identical(tab, "programmes")) { ok <- CP_ENV$store_replace("programmes", df, user, detail)
      x <- cp5_prog_extra_rows(df, user); if (!is.null(x)) CP_ENV$store_replace("programme_extra", x, user, detail); return(cp5_ok(ok, tab)) }
    cp5_ok(CP_ENV$store_replace(tab, cp5_to08(tab, df, user), user, detail), tab)
  }
  e$get_settings <- function() utils::modifyList(e$SETTING_DEFAULTS %||% list(), tryCatch(CP_ENV$get_settings(), error = function(x) list()))
  # notifications go to the app log here (Slack / e-mail: Communications & Web)
  e$notify_event <- function(kind, text, ...) { cat("[CollaborationPlanning]", kind, ":", text, "\n"); invisible(TRUE) }
  e$claude_key <- function() tryCatch(cp5_state$api$claude_api_key %||% "", error = function(x) "")
  e$trello_key <- function() ""; e$trello_token <- function() ""
  # 0.5 lays out with bslib's layout_columns (Bootstrap 5); here: Bootstrap 3 rows with the same widths
  e$layout_columns <- function(..., col_widths = NULL, fill = NULL, fillable = NULL, gap = NULL, row_heights = NULL, height = NULL, class = NULL) {
    kids <- Filter(Negate(is.null), list(...)); n <- length(kids); if (!n) return(NULL)
    w <- if (is.null(col_widths)) rep(max(1L, 12L %/% n), n) else rep(abs(as.integer(col_widths)), length.out = n)
    shiny::div(class = paste("row cp5-row", class %||% ""), lapply(seq_len(n), function(i) shiny::div(class = sprintf("col-sm-%d", min(12L, w[i])), kids[[i]])))
  }
})

# ---- per session: the app's BigQuery connection, the owner, a shared refresh -------------------------------------
CP5_DEFAULT_OWNER <- "owner@atera-analytics.co.uk"
cp5_state <- new.env()
cp5_ensure <- function() {
  api <- cp5_state$api; if (is.null(api)) stop("Open the tab from the app.", call. = FALSE)
  cp_connect(api); invisible(TRUE)
}
cp5_owner <- function(api) {
  s <- tryCatch(collab_load_settings(), error = function(e) list())
  e <- s$exported_by %||% ""
  if (!nzchar(e)) e <- tryCatch(api$dpet$titan_credentials()$user %||% "", error = function(x) "")
  if (!nzchar(e)) e <- tryCatch({ u <- CP_ENV$get_users(); a <- u$email[u$role == "admin"]; if (length(a)) a[1] else "" }, error = function(x) "")
  tolower(if (nzchar(e)) e else CP5_DEFAULT_OWNER)
}
cp5_ctx <- function(session, api) {
  root <- tryCatch(session$rootScope(), error = function(e) session)
  if (!is.null(root$userData$cp5_ctx)) return(root$userData$cp5_ctx)
  cp5_state$api <- api
  tick <- shiny::reactiveVal(0); bump <- function() tick(shiny::isolate(tick()) + 1)
  e <- CP5_ENV; me <- function() cp5_owner(api)
  rd <- function(tab) shiny::reactive({ tick(); tryCatch(e$store_read(tab), error = function(x) { shiny::validate(shiny::need(FALSE, conditionMessage(x))) }) })
  ctx <- list(tick = tick, bump = bump, user = me, is_admin = function() TRUE, admin_ok = function() TRUE, role = function() "admin",
    is_partner = function() FALSE, settings = shiny::reactive({ tick(); e$get_settings() }),
    data = list(programmes = rd("programmes"), all_programmes = rd("programmes"), question_sets = rd("question_sets"),
                users = rd("allowed_emails"), changelog = rd("changelog"), access = rd("access"), view_log = rd("view_log")),
    read = function(tab) { tick(); tryCatch(e$store_read(tab), error = function(x) shiny::validate(shiny::need(FALSE, conditionMessage(x)))) },
    log_view = function(entity, id, action = "view", sensitivity = "internal") e$log_view(me(), entity, id, action, sensitivity),
    nav = function(group, sub = NULL) invisible(NULL))
  root$userData$cp5_ctx <- ctx; ctx
}

# The hub's tab for one of 0.5's screens (modules/Collaboration Planning/cp_<id>.R call these)
CP5_CSS <- "
.cp5 .cp-card{background:#fff;border-radius:12px;box-shadow:0 4px 14px rgba(0,44,60,.10);padding:14px 16px;margin-bottom:14px;border:0}
.cp5 .cp-card > h3,.cp5 .cp-card-title{color:#002C3C;font-weight:700;font-size:16px;margin:0 0 10px}
.cp5 .note{border-radius:8px;padding:8px 12px;margin:0 0 12px;font-size:13.5px}
.cp5 .note.info{background:#E8F6F7;border-left:4px solid #00A39A;color:#0E4F55}.cp5 .note.ok{background:#d4edda;border-left:4px solid #1e9e5a;color:#155d3b}
.cp5 .note.warn{background:#fff3cd;border-left:4px solid #f39c12;color:#6e4c06}.cp5 .note.bad{background:#fdecea;border-left:4px solid #c0392b;color:#7b241c}
.cp5 .btn-brand{background:#008A82;border-color:#00756E;color:#fff;border-radius:6px}.cp5 .btn-brand:hover{background:#00756E;color:#fff}
.cp5 .btn-ghost{background:#fff;border:1px solid #008A82;color:#008A82;border-radius:6px}.cp5 .sm{padding:3px 9px;font-size:12.5px}
.cp5 .btn-row{display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin:6px 0}.cp5 .align-bottom{align-items:flex-end}
.cp5 .muted{color:#6b7a86}.cp5 .small{font-size:12.5px}.cp5 .warn-text{color:#b9770e}
.cp5 .pill{display:inline-block;border-radius:12px;padding:1px 8px;font-size:11.5px;background:#E8F6F7;color:#0E4F55;margin-right:4px}
.cp5 .pill-ok{background:#d4edda;color:#155d3b}.cp5 .pill-off{background:#eceff1;color:#546e7a}.cp5 .pill-bad{background:#fdecea;color:#7b241c}.cp5 .pill-warn{background:#fff3cd;color:#6e4c06}.cp5 .pill-example{background:#EDE7F6;color:#5E35B1}
.cp5 .stat-row{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px;margin-bottom:12px}
.cp5 .stat{background:#fff;border-radius:12px;padding:10px 12px;box-shadow:0 4px 14px rgba(0,44,60,.10);border-top:4px solid #008A82}
.cp5 .stat-n{font-size:24px;font-weight:800;color:#002C3C;line-height:1.1}.cp5 .stat-l{font-size:12px;color:#6b7a86;text-transform:uppercase;letter-spacing:.3px}
.cp5 table.qs-table{width:100%;border-collapse:collapse;font-size:13px}.cp5 .qs-table th,.cp5 .qs-table td{border-bottom:1px solid #eef2f2;padding:5px 6px;vertical-align:top}
.cp5 .qs-table th{color:#002C3C;background:#F7FBFB}.cp5 .raci select{padding:2px}
.cp5 .gate-item{padding:4px 0}.cp5 .link-chip{display:inline-block;background:#F2F8F8;border-radius:10px;padding:1px 8px;margin:2px;font-size:12px}
.cp5 .kv{display:grid;grid-template-columns:max-content 1fr;gap:3px 12px;font-size:13px}.cp5 .summary{font-size:13.5px}
.cp5 .cp5-row{margin-left:-8px;margin-right:-8px}.cp5 .cp5-row > [class*='col-']{padding-left:8px;padding-right:8px}
.cp5-src{font-size:12px;color:#6b7a86;margin:-4px 0 10px}
"
cp5_ui <- function(mod, id) {
  f <- get0(paste0(mod, "_ui"), envir = CP5_ENV, inherits = FALSE)
  shiny::div(class = "cp5", shiny::tags$style(shiny::HTML(CP5_CSS)),
    shiny::div(class = "cp5-src", shiny::icon("people-arrows"), " Shared with CollaborationPlanning: the same BigQuery tables (cp_...) the external team's app uses."),
    shiny::uiOutput(shiny::NS(id)("cp5_who")),   # 1.4.83: warns when saves would carry the default address
    if (is.null(f)) shiny::p("Tab not found: ", mod) else f(id))
}
# 1.4.83: the 'your email is not set' warning above every screen
cp5_who_server <- function(id, ctx) {
  shiny::moduleServer(id, function(input, output, session) {
    output$cp5_who <- shiny::renderUI({
      if (!identical(tryCatch(ctx$user(), error = function(e) CP5_DEFAULT_OWNER), CP5_DEFAULT_OWNER)) return(NULL)
      shiny::div(class = "note warn", "Your email is not set, so what you save here would show ", shiny::tags$b(CP5_DEFAULT_OWNER),
                 " to the CollaborationPlanning team. Set 'Shared by' (an email of yours in that app) in API Settings > Google Data & Drive > Google Drive (CollaborationPlanning box), or sign in to Titan.")
    })
  })
}
cp5_server <- function(mod, id, api_manager) {
  f <- get0(paste0(mod, "_server"), envir = CP5_ENV, inherits = FALSE); if (is.null(f)) return(invisible())
  session <- shiny::getDefaultReactiveDomain()
  ctx <- cp5_ctx(session, tryCatch(hub_main_mgr(api_manager), error = function(e) api_manager))
  cp5_who_server(id, ctx)
  f(id, ctx)
}
cat(sprintf("✓ [CollaborationPlanning 0.5 tabs] %d tabs on the 0.8.0 tables\n", length(CP5_MODULES)))
