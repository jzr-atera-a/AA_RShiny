# R/hub_progress.R - 1.4.52 (owner 26 Dec 2026): one progress bar for every tab that makes visual content with the
# Editing Tool (Claude) or ChatGPT, like the Infographic Studio's: "Generating visualisation: <tab>" with the step
# under it. It replaces the turning circle of the Strategy, Six Sigma, Mind Map ... tabs (that circle could not show
# the steps: the page is only updated when the request has finished, while a progress bar is sent at once).
# A tab that already shows its own bar (withProgress: Infographic, Market Matrix ...) keeps it; the steps go into it.

HUB_PROGRESS_TABS <- function() unique(c(get0("HUB_GENERATOR_TABS", ifnotfound = character(0)), get0("HUB_STD_TABS", ifnotfound = character(0)),
  "diagram_recommender", "sixsigma_recommender", "app_diagram_recommender"))   # 1.4.81: the recommenders show the bar too (no turning circle)

hub_progress_label <- function(tab) {
  reg <- tryCatch(if (exists("loader")) loader$registry else NULL, error = function(e) NULL)
  if (!is.null(reg)) {
    for (g in reg$groups) for (sc in g$sections) if (tab %in% unlist(sc$modules)) return(sc$label)
    lab <- reg$modules[[tab]]$label; if (!is.null(lab) && nzchar(lab)) return(lab)
  }
  tab
}

# Returns list(cb = progress callback to pass on, close = function()). Never fails: with no browser session, or on a
# tab that makes no visual content, cb is the callback given and close does nothing.
hub_progress_open <- function(session = NULL, callback = NULL, what = "visualisation") {
  none <- list(cb = callback, close = function() invisible())
  if (isTRUE(getOption("bos.no_progress"))) return(none)
  d <- shiny::getDefaultReactiveDomain(); if (is.null(d)) return(none)
  session <- session %||% d
  tab <- tryCatch(shiny::isolate(hub_active_tab(session)), error = function(e) "") %||% ""
  if (!nzchar(tab) || !tab %in% HUB_PROGRESS_TABS()) return(none)
  st <- tryCatch(d$progressStack, error = function(e) NULL)
  outer <- tryCatch(if (!is.null(st) && st$size() > 0) st$peek() else NULL, error = function(e) NULL)
  t0 <- Sys.time(); mine <- NULL
  if (is.null(outer)) {
    mine <- tryCatch({ p <- shiny::Progress$new(d, min = 0, max = 1)
      p$set(value = 0.03, message = paste0("Generating ", what, ": ", hub_progress_label(tab)), detail = "Sending the request...")
      st$push(p); p }, error = function(e) NULL)
    if (is.null(mine)) return(none)
  }
  bar <- mine %||% outer
  cb <- function(msg) {
    el <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    v <- if (grepl("^Complete", msg %||% "")) 1 else min(0.95, 0.03 + 0.92 * (1 - exp(-el / 40)))   # moves on with time; full at the end
    try(if (!is.null(mine)) bar$set(value = v, detail = msg) else bar$set(detail = msg), silent = TRUE)
    if (is.function(callback)) callback(msg)
  }
  list(cb = cb, close = function() { if (!is.null(mine)) try({ st$pop(); mine$close() }, silent = TRUE); invisible() })
}

# The turning circles of the visual tabs are replaced by the bar above.
hub_progress_css <- function() shiny::tags$style(shiny::HTML(paste0(
  ".hub-std [id$='-loading_spinner'],",
  paste0("[id$='", c("generate_mindmap", "message_hierarchy", "edit_mindmap", "generate_kg", "edit_kg", "generate_diagram", "generate_sixsigma",
                     "generate_sankey", "generate_table", "generate_summary", "business_consulting"), "-loading_spinner']", collapse = ","),
  "{display:none!important}")))

# 1.4.53 (owner 26 Dec 2026): ONE API call per diagram. Every request to Claude or ChatGPT from a tab that makes visual
# content passes here first. A second request inside the same action (the same button press) is refused, whatever code
# asks for it. A new press of a button (Generate, Continue generation, Name branches ...) is a new action and may call once.
hub_call_guard <- function() {
  if (isTRUE(getOption("bos.allow_extra_call"))) return(invisible(TRUE))
  d <- shiny::getDefaultReactiveDomain(); if (is.null(d)) return(invisible(TRUE))
  tab <- tryCatch(shiny::isolate(hub_active_tab(d)), error = function(e) "") %||% ""
  if (!nzchar(tab) || !tab %in% HUB_PROGRESS_TABS()) return(invisible(TRUE))
  ctx <- tryCatch(shiny:::getCurrentContext()$id, error = function(e) NULL); if (is.null(ctx)) return(invisible(TRUE))
  ud <- tryCatch(d$userData, error = function(e) NULL); if (is.null(ud)) return(invisible(TRUE))
  if (identical(ud$hub_call_ctx, ctx)) {
    cat(sprintf("[Hub] second API call in the same action refused (tab %s) - one call per diagram\n", tab))
    stop("Only one API call per diagram: a second call in the same action was refused. Press the button again if you want another call.", call. = FALSE)
  }
  ud$hub_call_ctx <- ctx
  invisible(TRUE)
}

# ------------------------------------------------------------------------------------------------------------------
# 1.4.54 (owner 26 Dec 2026): next to the Generate button of every tab that calls Claude or ChatGPT: "API calls this
# request: N" and a Stop button. The count is per button press (it starts at 0 on every new Generate). Stop ends the
# request that is running at once (the browser sends hub_stop_req; the request checks it about twice a second).
# ------------------------------------------------------------------------------------------------------------------
hub_req_session <- function() { d <- shiny::getDefaultReactiveDomain(); if (is.null(d)) return(NULL); tryCatch(d$rootScope(), error = function(e) d) }
# While a request runs, the app's own page connection waits, so the Stop press is sent to a tiny listener of its own
# on this computer (127.0.0.1, a free port), read by the request about twice a second.
.hub_stop <- new.env()
hub_stop_port <- function() {
  if (!is.null(.hub_stop$port)) return(.hub_stop$port)
  .hub_stop$hit <- list()
  port <- tryCatch({
    p <- httpuv::randomPort()
    .hub_stop$server <- httpuv::startServer("127.0.0.1", p, list(call = function(req) {
      tok <- sub("^.*[?&]?t=([A-Za-z0-9]+).*$", "\\1", req$QUERY_STRING %||% "")
      if (nzchar(tok)) .hub_stop$hit[[tok]] <- TRUE
      list(status = 200L, headers = list("Content-Type" = "text/plain", "Access-Control-Allow-Origin" = "*"), body = "stopped") }))
    p }, error = function(e) { cat("[Hub] Stop listener not started:", conditionMessage(e), "\n"); NA })
  .hub_stop$port <- port; port
}
# called before every request is sent; returns the curl progress function that ends the request when Stop is pressed
hub_req_begin <- function(api = "Claude") {
  root <- hub_req_session(); if (is.null(root)) return(NULL)
  ud <- root$userData
  if (is.null(ud$hub_stop_tok)) ud$hub_stop_tok <- paste(sample(c(letters, 0:9), 16, TRUE), collapse = "")
  tok <- ud$hub_stop_tok; port <- hub_stop_port(); .hub_stop$hit[[tok]] <- NULL
  ctx <- tryCatch(shiny:::getCurrentContext()$id, error = function(e) NULL) %||% "none"
  if (!identical(ud$hub_count_ctx, ctx)) { ud$hub_count_ctx <- ctx; ud$hub_count <- 0L }
  ud$hub_count <- (ud$hub_count %||% 0L) + 1L; ud$hub_stopped <- FALSE
  try(root$sendCustomMessage("hub-calls", list(n = ud$hub_count, state = "running", api = api, port = port, tok = tok)), silent = TRUE)
  last <- 0
  function(down, up) {
    now <- as.numeric(Sys.time()); if (now - last < 0.4) return(TRUE); last <<- now
    try(later::run_now(0), silent = TRUE)   # lets the Stop listener answer (the page's own connection waits during a request)
    if (isTRUE(.hub_stop$hit[[tok]])) { ud$hub_stopped <- TRUE; .hub_stop$hit[[tok]] <- NULL; return(FALSE) }
    TRUE
  }
}
hub_req_stopped <- function() { root <- hub_req_session(); isTRUE(!is.null(root) && isTRUE(root$userData$hub_stopped)) }
hub_req_end <- function(state = "done") {
  root <- hub_req_session(); if (is.null(root)) return(invisible())
  st <- if (isTRUE(root$userData$hub_stopped)) "stopped" else state
  try(root$sendCustomMessage("hub-calls", list(n = root$userData$hub_count %||% 0L, state = st)), silent = TRUE)
  invisible()
}
HUB_STOPPED_MSG <- "Stopped by you (Stop button). Nothing was saved; press Generate to start again."

# the widget, placed by the browser next to every Generate button (www/js/hub_calls.js)
hub_calls_head <- function() shiny::tags$script(src = hub_v("js/hub_calls.js"))
