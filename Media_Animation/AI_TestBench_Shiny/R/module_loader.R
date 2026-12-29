# R/module_loader.R
# ------------------------------------------------------------------
# ModuleLoader (R6): reads modules/_module_registry.yml, sources each enabled module's
# ui.R and server.R, and builds the sidebar menu, the page bodies and the server wiring.
# Same pattern as the DALL-E sample app, extended with sections, icons and accent colours.
# ------------------------------------------------------------------

ModuleLoader <- R6::R6Class(
  "ModuleLoader",
  public = list(
    app = NULL,
    sections = NULL,
    modules = NULL,

    initialize = function(registry_path = "modules/_module_registry.yml") {
      if (!file.exists(registry_path)) stop("Module registry not found: ", registry_path, call. = FALSE)
      reg <- yaml::read_yaml(registry_path)
      self$app <- reg$app
      self$sections <- reg$sections
      mods <- Filter(function(m) isTRUE(m$enabled), reg$modules)
      self$modules <- mods[order(vapply(mods, function(m) as.numeric(m$order %||% 99), 0))]
      names(self$modules) <- vapply(self$modules, `[[`, "", "id")
    },

    module = function(id) self$modules[[id]],
    color = function(id) self$modules[[id]]$color %||% "#4F46E5",

    source_modules = function(env = parent.frame()) {
      for (m in self$modules) {
        for (f in c("ui.R", "server.R")) {
          p <- file.path("modules", m$id, f)
          if (!file.exists(p)) stop("Module '", m$id, "' is missing ", f, call. = FALSE)
          source(p, local = env, encoding = "UTF-8")
        }
        for (fn in paste0(m$id, c("_ui", "_server")))
          if (!exists(fn, envir = env)) stop("Module '", m$id, "' does not define ", fn, "()", call. = FALSE)
      }
      private$env <- env
      invisible(self)
    },

    sidebar_menu = function() {
      items <- list()
      for (s in self$sections) {
        ms <- Filter(function(m) identical(m$section, s$id), self$modules)
        if (length(ms) == 0) next
        items[[length(items) + 1]] <- tags$li(class = "header tb-section", s$label)
        for (m in ms) items[[length(items) + 1]] <-
          shinydashboard::menuItem(m$name, tabName = m$id, icon = icon(m$icon), selected = identical(m$id, self$modules[[1]]$id))
      }
      do.call(shinydashboard::sidebarMenu, c(list(id = "nav"), items))
    },

    tab_items = function() {
      do.call(shinydashboard::tabItems, unname(lapply(self$modules, function(m)
        shinydashboard::tabItem(tabName = m$id,
          tags$div(class = "tb-page", style = sprintf("--gc:%s;--gt:%s;--gs:%s;", m$color, hex_tint(m$color, 0.10), hex_tint(m$color, 0.22)),
                   get(paste0(m$id, "_ui"), envir = private$env)(m$id))))))
    },

    # Each server gets its id and the shared state; extra arguments (e.g. procs) only if it asks for them
    start_servers = function(st, ...) {
      extra <- list(...)
      for (m in self$modules) {
        fn <- get(paste0(m$id, "_server"), envir = private$env)
        args <- list(m$id, st)
        wanted <- intersect(names(formals(fn)), names(extra))
        do.call(fn, c(args, extra[wanted]))
      }
      invisible(self)
    },

    print = function(...) {
      cat("Modules:", length(self$modules), "\n")
      for (m in self$modules) cat("  -", m$id, ":", m$name, "\n")
      invisible(self)
    }
  ),
  private = list(env = NULL)
)
