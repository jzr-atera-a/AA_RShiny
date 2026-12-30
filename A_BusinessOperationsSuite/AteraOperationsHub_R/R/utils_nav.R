# R/utils_nav.R
# SECTION NAVIGATION: sidebar = tab group > topic section; the modules of a section are horizontal tabs in the page.
# (Pattern taken from the DaysPlanningFundingTravel reference app.)
#
# Registry (modules/_module_registry.yml). Each group keeps its flat `modules:` list and may add `sections:`:
#   - id: funding_programmes
#     modules: [generate_programme, funding_bulk_import, ...]          # membership
#     sections:
#       - id: sec_fund_find                  # becomes the sidebar tabName (must start with sec_)
#         label: "Find & Add"
#         icon: "hand-holding-usd"
#         modules: [generate_programme, funding_bulk_import]          # shown as horizontal tabs, in this order
#         tab_labels: {generate_programme: "Find Programmes"}         # optional shorter tab titles
#         blurb: "one line"                    # optional: shown at the top of the section page and on Start Here
# Rules (so nothing is ever lost):
#   * a section with ONE module is shown without tabs and keeps that module's own id as its tab name;
#   * a group with ONE section becomes a plain top-level sidebar item (no expand arrow);
#   * an enabled module of a group that no section lists gets its own sidebar item;
#   * a group without `sections:` behaves as before (every module is its own sidebar item).
# Module ids never change, so nav_goto(session, "<module id>") finds the right section + inner tab.

.nav_env <- new.env(parent = emptyenv())
.nav_env$map <- list()

nav_layout <- function(registry, enabled_ids) {
  meta <- registry$modules
  groups <- list(); map <- list()
  for (g in registry$groups) {
    gm <- intersect(unlist(g$modules), enabled_ids)
    if (!length(gm)) next
    secs <- list(); placed <- character()
    for (s in g$sections) {
      mods <- intersect(unlist(s$modules), gm); if (!length(mods)) next
      secs[[length(secs) + 1]] <- list(id = s$id, label = s$label, icon = s$icon %||% g$icon, modules = mods,
                                       tab_labels = s$tab_labels %||% list(), tone = s$tone, blurb = s$blurb, default = s$default)
      placed <- c(placed, mods)
    }
    for (mid in setdiff(gm, placed))        # modules no section lists (or a group with no sections): own sidebar item
      secs[[length(secs) + 1]] <- list(id = mid, label = meta[[mid]]$label, icon = meta[[mid]]$icon,
                                       modules = mid, tab_labels = list())
    secs <- lapply(secs, function(s) { if (length(s$modules) == 1) s$id <- s$modules; s })
    for (s in secs) for (mid in s$modules)
      map[[mid]] <- list(section = s$id, inner = if (length(s$modules) > 1) mid else NULL)
    groups[[length(groups) + 1]] <- list(id = g$id, label = g$label, icon = g$icon %||% "folder", blurb = g$blurb,
                                         expanded = isTRUE(g$expanded), sections = secs)
  }
  list(groups = groups, map = map)
}

nav_register <- function(layout) { .nav_env$map <- layout$map; invisible(layout) }

# Sidebar: one entry per group (single-section groups are plain items), one sub-item per section.
nav_sidebar_items <- function(layout) {
  lapply(layout$groups, function(g) {
    if (length(g$sections) == 1) {
      s <- g$sections[[1]]
      return(shinydashboard::menuItem(g$label, tabName = s$id, icon = shiny::icon(g$icon)))
    }
    subs <- lapply(g$sections, function(s) {
      it <- shinydashboard::menuSubItem(s$label, tabName = s$id, icon = shiny::icon(s$icon))
      # tone: green shade per former group (Health Tracker, Media Processing) - see .bos-tone-* in www/css/global.css
      if (!is.null(s$tone)) it <- htmltools::tagAppendAttributes(it, class = paste0("bos-tone bos-tone-", s$tone))
      it
    })
    do.call(shinydashboard::menuItem, c(list(text = g$label, icon = shiny::icon(g$icon),
                                             startExpanded = g$expanded, expandedName = g$id), subs))
  })
}

# 1.4.81 (owner, 30 Dec 2026): Number of URLs, LaTeX formulas and Source URL sit with the animation controls, in the box
# right above the Generate buttons, on their own row ("Sources and formulas"). Same input ids, so nothing else changes.
# A tab with no animation box keeps them where they were.
nav_move_src <- function(mid, ui) {
  q <- tryCatch(htmltools::tagQuery(ui), error = function(e) NULL); if (is.null(q)) return(ui)
  strips <- q$find(".hub-anim-row"); if (strips$length() < 1) return(ui)
  tabs <- unique(vapply(strips$selectedTags(), function(x) as.character(htmltools::tagGetAttribute(x, "data-hub-tab") %||% ""), ""))
  moved <- 0L
  if (!mid %in% tabs && q$find(paste0("#hubopt_src__", mid))$length() > 0) tabs <- c(tabs, paste0("@", mid))   # 1.4.81: one set for several kinds
  for (k0 in tabs[nzchar(tabs %||% "")]) {
    follow <- startsWith(k0, "@"); k <- sub("^@", "", k0)
    ids <- paste0(c("hubopt_nsrc__", "hubopt_latex__", "hubopt_src__"), k)
    has <- vapply(ids, function(i) q$find(paste0("#", i))$length() > 0, TRUE)
    if (!has[1] && !has[3]) next
    had_latex <- has[2]
    x <- q$find(paste0("#", ids[1])); if (x$length()) { x$closest(".hub-nsrc")$remove(); x <- q$find(paste0("#", ids[1])); if (x$length()) x$closest(".shiny-input-container")$remove() }
    for (i in ids[2:3]) { x <- q$find(paste0("#", i)); if (x$length()) { w <- x$closest(".hub-incl-wrap"); x$closest(".shiny-input-container")$remove()
      if (w$length() && w$find("input")$length() == 0) w$remove() } }
    row <- shiny::div(class = paste("hub-src-row", if (follow) "hub-src-follow"), `data-for` = k,
      style = "grid-column:1 / -1; flex-basis:100%; display:flex; flex-wrap:wrap; align-items:flex-end; gap:6px 34px; border-top:1px dashed #C9DEDC; padding-top:8px; margin-top:6px;",
      shiny::div(style = "font-weight:700;color:#002C3C;font-size:13px;align-self:center;min-width:150px;", shiny::icon("link"), " Sources and formulas"),
      shiny::div(class = "hub-nsrc", style = "width:260px;", shiny::sliderInput(ids[1], "Number of URLs", min = 1, max = 8, value = 1, step = 1, ticks = TRUE, width = "100%")),
      shiny::div(style = "display:flex;gap:22px;align-items:center;padding-bottom:10px;",
        if (had_latex) shiny::checkboxInput(ids[2], "LaTeX formulas", value = FALSE, width = "auto"),
        shiny::checkboxInput(ids[3], "Source URL", value = TRUE, width = "auto")),
      shiny::div(style = "font-size:12px;color:#4A5A63;padding-bottom:12px;flex:1 1 220px;",
        "Sources are searched on the web, checked by the app and shown as Harvard references.", if (had_latex) " Formulas appear under the diagram and in every saved format."))
    if (follow) q$find(".hub-anim-row")$filter(function(x, i) i == 1)$append(row, shiny::tags$script(shiny::HTML(NAV_SRC_FOLLOW_JS)))
    else q$find(".hub-anim-row")$filter(function(x, i) identical(htmltools::tagGetAttribute(x, "data-hub-tab"), k))$filter(function(x, i) i == 1)$append(row)
    moved <- moved + 1L
  }
  if (!moved) return(ui)
  q$allTags()
}

# The row of a tab with several kinds (Mind Maps & Knowledge Graphs) moves into the animation box of the kind on screen.
NAV_SRC_FOLLOW_JS <- "(function(){ if (window.__hubSrcFollow) return; window.__hubSrcFollow = 1;
  function go(){ document.querySelectorAll('.hub-src-follow').forEach(function(r){
    var tab = r.closest('.tab-pane') || document; var vis = null;
    tab.querySelectorAll('.hub-anim-row').forEach(function(s){ if (!vis && s.offsetParent !== null) vis = s; });
    if (vis && r.parentElement !== vis) vis.appendChild(r); }); }
  $(document).on('shiny:inputchanged shown.bs.tab click', function(){ setTimeout(go, 60); }); setInterval(go, 1500); })();"

# Every tab that generates content with Claude shows the same Content options bar first (R/hub_content.R).
nav_with_options <- function(mid, ui) { nav_move_src(mid, nav_with_options0(mid, ui)) }
nav_with_options0 <- function(mid, ui) {
  if (!exists("hub_options_bar", mode = "function")) return(ui)
  # 1.4.22: every Generate tab sits in a .hub-gen box: the same look for drop-downs, the main "Describe" box (several
  # lines, scrolls), optional boxes (smaller) and buttons (one size). Content of the drop-downs is not touched.
  # 1.4.47: tabs in the standard layout carry their Content options inside their Setup box (R/hub_layout.R)
  if (mid %in% HUB_STD_TABS) return(shiny::tagList(hub_gen_assets(), shiny::div(class = "hub-gen", `data-hub-tab` = mid, ui)))
  if (mid %in% HUB_GENERATOR_TABS) return(shiny::tagList(hub_gen_assets(), hub_options_bar(mid, latex = TRUE), shiny::div(class = "hub-gen", `data-hub-tab` = mid, ui)))
  if (mid %in% HUB_POST_TABS) return(shiny::tagList(hub_gen_assets(), hub_options_bar(mid, latex = FALSE), shiny::div(class = "hub-gen", `data-hub-tab` = mid, ui)))
  # 1.4.24: the other Generate tabs of the app get the same layout (no Content options: they are not diagrams)
  if (mid %in% HUB_LAYOUT_TABS) return(shiny::tagList(hub_gen_assets(), shiny::div(class = "hub-gen", `data-hub-tab` = mid, ui)))
  ui
}

HUB_LAYOUT_TABS <- c("generate_programme", "image_generation", "generate_schedule", "schedule_generate_prep", "generate_diet", "generate_workout")

hub_gen_assets <- function() shiny::singleton(shiny::tags$head(
  shiny::tags$style(shiny::HTML("
/* 1.4.22: one layout for every Generate tab */
.hub-gen .form-group { margin-bottom: 12px; }
.hub-gen .form-group > label, .hub-gen .control-label { font-weight: 600; font-size: 13px; color: #002C3C; margin-bottom: 4px; }
.hub-gen .shiny-input-container:not(.shiny-input-container-inline) { width: 100%; max-width: 100%; }
.hub-gen select.form-control, .hub-gen .selectize-input, .hub-gen input.form-control[type=text] { min-height: 38px; border-radius: 6px; border-color: #B0BEC5; font-size: 14px; }
.hub-gen .selectize-input { padding: 8px 10px; }
.hub-gen .selectize-control.single .selectize-input:after { right: 12px; }
.hub-gen textarea.form-control { border-radius: 6px; border-color: #B0BEC5; font-size: 14px; line-height: 1.45; resize: vertical; overflow-y: auto; width: 100% !important; }
.hub-gen textarea.hub-main-ask { min-height: 170px !important; height: 170px; max-height: 60vh; background: #FFFFFF; border: 1.5px solid #008A82; }
.hub-gen textarea.hub-main-ask:focus { box-shadow: 0 0 0 3px rgba(0,163,154,.18); }
.hub-gen textarea.hub-optional { min-height: 64px !important; height: 72px !important; max-height: 40vh; background: #FAFCFC; }
.hub-gen .hub-optional-label { font-weight: 500 !important; color: #4A5A63 !important; }
.hub-gen .btn-lg, .hub-gen .btn.hub-gen-btn { min-height: 44px; padding: 8px 14px; font-size: 15px; line-height: 1.2; border-radius: 6px;
  white-space: normal; display: inline-flex; align-items: center; justify-content: center; gap: 6px; }
.hub-gen .btn:not(.btn-xs):not(.btn-sm) { border-radius: 6px; }
.hub-gen .row > [class*='col-'] > .btn-lg, .hub-gen .row > [class*='col-'] > .shiny-download-link.btn-lg { width: 100%; margin-bottom: 8px; }
.hub-gen .btn-primary { background: #008A82; border-color: #00756E; }
.hub-gen .btn-primary:hover, .hub-gen .btn-primary:focus { background: #00756E; border-color: #005E58; }
")),
  shiny::tags$script(shiny::HTML("
(function(){
  // the main box = the first labelled text box that is not optional and not an output / editor box
  var OPT = /optional|additional|extra instructions|extra notes|preferences/i, OUT = /generated|paste or edit|post text|json will appear/i;
  function sizeTab(root){
    // one main box per part: a tab that shows several kinds (conditional panels) has one per kind
    var areas = root.querySelectorAll('textarea'), mains = new Map();
    areas.forEach(function(t){
      var part = t.closest('.shiny-panel-conditional') || root, mainSet = mains.get(part) || false;
      if (t.getAttribute('data-hub-sized')) { if (t.classList.contains('hub-main-ask')) mains.set(part, true); return; }
      var g = t.closest('.form-group, .shiny-input-container'), lab = g && g.querySelector('label');
      var txt = lab ? (lab.textContent || '') : '';
      t.setAttribute('data-hub-sized', '1');
      if (!txt.trim() || OUT.test(txt) || OUT.test(t.getAttribute('placeholder') || '')) return;   // editors keep their size
      if (OPT.test(txt)) { t.classList.add('hub-optional'); if (lab) lab.classList.add('hub-optional-label'); return; }
      if (!mainSet) { t.classList.add('hub-main-ask'); t.style.height = ''; mains.set(part, true); }
    });
  }
  function all(){ document.querySelectorAll('.hub-gen').forEach(sizeTab); }
  document.addEventListener('DOMContentLoaded', all);
  $(document).on('shiny:connected shiny:value shown.bs.tab', function(){ setTimeout(all, 50); });
  new MutationObserver(function(){ clearTimeout(window.__hubGenT); window.__hubGenT = setTimeout(all, 120); })
    .observe(document.documentElement, { childList: true, subtree: true });
})();
"))))

# Page bodies: a plain tabItem for one-module sections, a tabItem with horizontal tabs otherwise.
# 1.4.75: every section's screens are in the page from the start, as inert <template>s (prepared once and cached on
# disk until the app's files change), so opening a section shows it at once even while the R process is busy (e.g.
# connecting Claude and BigQuery after start-up). The browser fills a section the first time it is opened, or quietly in
# the background; its servers start once its screens are in place (nav_lazy_wire).
# (1.4.74 asked the R process for a section's screens when it was opened: on the owner's PC every tab waited.)
NAV_EAGER_GROUPS <- c("home")
nav_section_ui <- function(g, s, registry, ui_fn_of) {   # the content of one section
  meta <- registry$modules
  if (length(s$modules) == 1) { mid <- s$modules; return(nav_with_options(mid, ui_fn_of(mid)(mid))) }
  panels <- lapply(s$modules, function(mid) {
    ttl <- s$tab_labels[[mid]] %||% meta[[mid]]$label
    shiny::tabPanel(title = shiny::tagList(shiny::icon(meta[[mid]]$icon %||% "circle"), ttl),
                    value = mid, nav_with_options(mid, ui_fn_of(mid)(mid)))
  })
  # the section opens on its Claude Generate tab (registry "default"), else on its first tab
  sel <- if (!is.null(s$default) && s$default %in% s$modules) s$default else NULL
  shiny::div(class = "section-tabs", do.call(shiny::tabsetPanel, c(list(id = paste0("tabs_", s$id), type = "tabs", selected = sel), panels)))
}
.nav_cache <- new.env()
nav_cache_file <- function() file.path(tryCatch(content_root(), error = function(e) getwd()), "_hub_data", "ui_cache.rds")
nav_signature <- function() {   # the files the screens are made from (content, not dates)
  f <- c("global.R", list.files(c("R", "modules"), pattern = "\\.(R|yml|json)$", recursive = TRUE, full.names = TRUE),
         list.files("seed", pattern = "\\.json$", recursive = TRUE, full.names = TRUE))
  paste(get0("APP_VERSION", ifnotfound = ""), R.version.string, as.character(utils::packageVersion("shiny")),
        digest_md5(paste(f, unname(tools::md5sum(f)), collapse = "|")))
}
digest_md5 <- function(x) { tf <- tempfile(); on.exit(unlink(tf)); writeLines(x, tf); unname(tools::md5sum(tf)) }
# The screens of every section but Start Here, as HTML, plus what they need in the page head.
nav_prepare <- function(layout, registry, ui_fn_of) {
  if (!is.null(.nav_cache$sections)) return(invisible(.nav_cache))
  sig <- tryCatch(nav_signature(), error = function(e) "")
  f <- nav_cache_file()
  if (nzchar(sig) && file.exists(f)) {
    x <- tryCatch(readRDS(f), error = function(e) NULL)
    ok <- !is.null(x) && identical(x$sig, sig) &&
          all(vapply(x$deps, function(d) is.null(d$src$file) || dir.exists(d$src$file) || !is.null(d$package), TRUE))
    if (ok) { for (k in names(x)) assign(k, x[[k]], envir = .nav_cache); cat("[Nav] screens loaded from the cache\n"); return(invisible(.nav_cache)) }
  }
  t0 <- Sys.time(); cat("[Nav] preparing the screens of every tab (once after an update) ...\n")
  base <- htmltools::renderTags(shiny::tagList(hub_gen_assets(), hub_std_assets(), live_log_output("nav_cache_probe")))
  seen <- base$singletons; deps <- base$dependencies; secs <- list()
  for (g in layout$groups) if (!g$id %in% NAV_EAGER_GROUPS) for (s in g$sections) {
    r <- htmltools::renderTags(nav_section_ui(g, s, registry, ui_fn_of), singletons = seen)
    seen <- r$singletons; deps <- c(deps, r$dependencies)
    secs[[s$id]] <- paste0(as.character(r$head), as.character(r$html))
  }
  deps <- htmltools::resolveDependencies(deps)
  x <- list(sig = sig, sections = secs, head = as.character(base$head), deps = deps)
  for (k in names(x)) assign(k, x[[k]], envir = .nav_cache)
  tryCatch({ dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE); saveRDS(x, f) }, error = function(e) cat("[Nav] cache not saved:", conditionMessage(e), "\n"))
  cat(sprintf("[Nav] screens prepared in %.1f s (%d sections, %.1f MB)\n", as.numeric(difftime(Sys.time(), t0, units = "secs")), length(secs), sum(nchar(unlist(secs))) / 1e6))
  invisible(.nav_cache)
}
NAV_FILL_JS <- "
(function(){
  function fill(sec){ var ph = document.getElementById('lazy_' + sec), t = document.getElementById('tpl_' + sec);
    if (!ph || !t || ph.getAttribute('data-filled')) return false; ph.setAttribute('data-filled', '1');
    Shiny.renderContent(ph, {html: t.innerHTML, deps: []}); t.parentNode.removeChild(t); return true; }
  function open(sec){ if (!sec || !window.Shiny) return; try { fill(sec); } catch(e) { console.error('[Nav] ' + sec, e); }
    Shiny.setInputValue('nav_built', sec, {priority: 'event'}); }
  window.hubNavOpen = open;
  // 1.4.77: the section ON SCREEN is what counts. On the owner's PC the sidebar's own input (sidebar_menu) does not
  // always reach R, so no tab started, no table loaded and no key signed in. The page now reports the section that
  // is actually shown, as sidebar_menu, on every click and once a second; R and everything that waits for a
  // tab group then works the same whichever way the tab was opened.
  var lastSec = '';
  function onScreen(){ var el = document.querySelector('.content-wrapper .tab-content > .tab-pane.active[id^=shiny-tab-]') ||
                                document.querySelector('.tab-pane.active[id^=shiny-tab-]');
    return el ? el.id.replace('shiny-tab-', '') : ''; }
  function check(){ if (!window.Shiny || !Shiny.setInputValue || !Shiny.shinyapp || !Shiny.shinyapp.isConnected()) return;
    var sec = onScreen(); if (!sec || sec === lastSec) return; lastSec = sec;
    Shiny.setInputValue('sidebar_menu', sec); open(sec); }
  window.hubNavCheck = check;
  $(document).on('shiny:inputchanged', function(e){ if (e.name === 'sidebar_menu' && e.value && e.value !== lastSec) { lastSec = e.value; open(e.value); } });
  $(document).on('shown.bs.tab click', function(){ setTimeout(check, 120); });
  $(document).on('shiny:connected', function(){
    setTimeout(check, 300); setInterval(check, 1000);
    Shiny.addCustomMessageHandler('nav_fill', function(sec){ open(sec); });
    // the rest, quietly, when the browser is idle (each one is then instant to open)
    var ids = Array.prototype.map.call(document.querySelectorAll('template[id^=tpl_]'), function(t){ return t.id.slice(4); }), i = 0;
    var later = window.requestIdleCallback || function(f){ return setTimeout(function(){ f({timeRemaining: function(){ return 10; }}); }, 80); };
    function step(dl){ while (i < ids.length && dl.timeRemaining() > 6) { try { fill(ids[i]); } catch(e) {} i++; } if (i < ids.length) later(step); }
    setTimeout(function(){ later(step); }, 2500);
  });
})();"
nav_tab_items <- function(layout, registry, ui_fn_of) {
  pc <- nav_prepare(layout, registry, ui_fn_of)
  out <- list()
  blurb_of <- function(g, s) if (!is.null(s$blurb) && nzchar(s$blurb))
    shiny::div(class = "section-blurb", shiny::span(class = "section-blurb-path", paste0(g$label, " \u203a ", s$label)), " ", s$blurb)
  for (g in layout$groups) for (s in g$sections) {
    body <- if (g$id %in% NAV_EAGER_GROUPS) nav_section_ui(g, s, registry, ui_fn_of)
            else shiny::tagList(shiny::div(id = paste0("lazy_", s$id), class = "nav-lazy",
                                  shiny::div(class = "nav-lazy-wait", shiny::icon("spinner", class = "fa-spin"), " Opening ", s$label, "...")),
                                shiny::tags$template(id = paste0("tpl_", s$id), shiny::HTML(pc$sections[[s$id]] %||% "")))
    out[[length(out) + 1]] <- shinydashboard::tabItem(tabName = s$id, blurb_of(g, s), body)
  }
  out
}
# what the prepared screens need in the page: their CSS/JS libraries, the shared head blocks and the fill script
nav_page_head <- function() shiny::tagList(.nav_cache$deps, shiny::tags$head(shiny::HTML(.nav_cache$head %||% ""), shiny::tags$script(shiny::HTML(NAV_FILL_JS))))
nav_lazy_wire <- function(input, output, session, layout, registry, ui_fn_of, server_fn_of, api_manager, all_ids = character(0)) {
  where <- list(); started <- new.env(); built <- new.env(); logged <- new.env()
  for (g in layout$groups) for (s in g$sections) where[[s$id]] <- list(g = g, s = s)
  start <- function(mid) { if (isTRUE(started[[mid]])) return(invisible()); started[[mid]] <- TRUE
    t0 <- Sys.time(); tryCatch(server_fn_of(mid)(mid, api_manager), error = function(e) cat("[Nav] tab", mid, "failed to start:", conditionMessage(e), "\n"))
    dt <- as.numeric(difftime(Sys.time(), t0, units = "secs")); if (dt > 0.5) cat(sprintf("[Nav] tab %s started in %.1f s\n", mid, dt)) }
  build <- function(sec) {   # from nav_goto / Search / recent tabs: the browser fills the section, then says nav_built
    w <- where[[sec]]; if (is.null(w)) return(invisible(FALSE))
    if (w$g$id %in% NAV_EAGER_GROUPS) { for (mid in w$s$modules) start(mid); return(invisible(TRUE)) }
    if (!isTRUE(built[[sec]])) session$sendCustomMessage("nav_fill", sec)
    invisible(TRUE)
  }
  ready <- new.env(); session$userData$nav_ready <- ready   # sections whose screens are in the browser
  sec_of <- list(); for (g in layout$groups) for (s in g$sections) for (mid in s$modules) sec_of[[mid]] <- s$id
  session$userData$nav_sec_of <- sec_of
  for (g in layout$groups) if (g$id %in% NAV_EAGER_GROUPS) for (s in g$sections) { ready[[s$id]] <- TRUE; build(s$id) }
  # modules in no section (none today) start as before
  insec <- unlist(lapply(layout$groups, function(g) lapply(g$sections, function(s) s$modules)))
  for (mid in setdiff(all_ids, insec)) start(mid)
  session$userData$nav_build <- build
  shiny::observeEvent(input$sidebar_menu, build(input$sidebar_menu), ignoreNULL = TRUE)   # a second way in, should the browser's own one miss
  shiny::observeEvent(input$nav_built, { w <- where[[input$nav_built]]; if (is.null(w)) return()
    built[[input$nav_built]] <- TRUE; ready[[input$nav_built]] <- TRUE; t0 <- Sys.time(); for (mid in w$s$modules) start(mid)
    bb <- session$userData$bns; if (!is.null(bb)) {
      for (mid in w$s$modules) tryCatch(bb$build(mid), error = function(e) NULL)   # Knowledge Suite tabs
      tryCatch(bb$open_visible(input$nav_built), error = function(e) NULL) }       # ... and now their table
    n <- sum(vapply(w$s$modules, function(m) isTRUE(started[[m]]), TRUE))
    dt <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    if (!isTRUE(logged[[input$nav_built]])) { logged[[input$nav_built]] <- TRUE   # 1.4.77: always say what opened (once per section)
      cat(sprintf("[Nav] %s %s > %s: %d tab(s) running (%.1f s)\n", format(Sys.time(), "%H:%M:%S"), w$g$label, w$s$label, n, dt)) } })
  invisible(build)
}

# Go to a module's tab from server code (replaces updateTabItems(..., "sidebar_menu", selected = <module id>)).
# 1.4.26: tabs shown inside a combined tab's drop-down (Mind Maps & Knowledge Graphs): open the combined tab and pick it
NAV_WRAPPED <- c(generate_mindmap = "maps_generate", message_hierarchy = "maps_generate", generate_kg = "maps_generate",
                 edit_mindmap = "maps_edit", edit_kg = "maps_edit",
                 visualize_mindmap = "maps_view", visualize_kg_d3 = "maps_view", visualize_kg_cytoscape = "maps_view",
                 mindmap_browse = "maps_browse", kg_browse = "maps_browse", mindmap_about = "maps_about", kg_about = "maps_about",
                 # 1.4.46: Technical Designs groups shown in one tab (Design Group drop-down)
                 techdesign_ml = "techdesign_arch", techdesign_data = "techdesign_arch", techdesign_patterns = "techdesign_arch",
                 techdesign_soc_influence = "techdesign_social", techdesign_soc_romantic = "techdesign_social", techdesign_soc_business = "techdesign_social",
                 techdesign_soc_investors = "techdesign_social", techdesign_soc_collab = "techdesign_social")
nav_goto <- function(session, tab) {
  root <- tryCatch(session$rootScope(), error = function(e) session)
  if (tab %in% names(NAV_WRAPPED) && is.null(.nav_env$map[[tab]])) {
    w <- NAV_WRAPPED[[tab]]
    nav_goto(root, w)
    shiny::updateSelectInput(root, paste0(w, "-pick"), selected = tab)
    return(invisible(TRUE))
  }
  m <- .nav_env$map[[tab]]
  sec <- if (is.null(m)) tab else m$section
  b <- tryCatch(root$userData$nav_build, error = function(e) NULL); if (is.function(b)) b(sec)   # 1.4.74: build it first
  shinydashboard::updateTabItems(root, "sidebar_menu", selected = sec)
  if (!is.null(m$inner)) shiny::updateTabsetPanel(root, paste0("tabs_", sec), selected = m$inner)
  invisible(TRUE)
}
