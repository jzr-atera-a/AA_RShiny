# R/module_loader.R
# Module loader for the AeraGuard Console.
#
# Reads modules/_module_registry.yml. Two formats are accepted:
#   * suite format: `groups:` list + `modules:` map keyed by module id, each
#     with `group` and `priority` (the format this suite ships with)
#   * Atera v3/v4 format: `modules:` as a list of entries with `id`, `name`,
#     `enabled` and a `menu:` block (label/icon/tabname)
# Both are normalised to the same manifest shape, so modules from either
# lineage can be registered without editing their code.

library(R6)
library(yaml)

ModuleLoader <- R6Class(
  "ModuleLoader",

  public = list(
    registry_path = NULL,
    registry = NULL,

    initialize = function(registry_path = "modules/_module_registry.yml") {
      if (!file.exists(registry_path)) stop("Module registry not found: ", registry_path)
      self$registry_path <- registry_path
      # Read as UTF-8 whatever the locale (group labels use a middle dot).
      self$registry <- yaml::yaml.load(paste(readLines(registry_path, encoding = "UTF-8", warn = FALSE), collapse = "\n"))
    },

    app_info = function() self$registry$app %||% list(name = "App", version = "?"),

    # Sidebar groups in display order. Modules naming an unknown group are
    # collected under "other" so nothing silently disappears.
    get_groups = function() {
      groups <- lapply(self$registry$groups %||% list(), function(g) {
        list(id = g$id, label = g$label %||% g$id, icon = g$icon %||% "folder",
             colour = g$colour %||% "#00A39A")
      })
      known <- vapply(groups, `[[`, "", "id")
      used <- unique(vapply(self$get_enabled_modules(), function(m) m$manifest$group, ""))
      if (any(!used %in% known)) {
        groups[[length(groups) + 1]] <- list(id = "other", label = "Other",
                                              icon = "folder", colour = "#5D6D7E")
      }
      groups
    },

    get_enabled_modules = function() {
      raw <- self$registry$modules %||% list()
      entries <- if (is.null(names(raw))) {
        # Atera list format
        lapply(seq_along(raw), function(i) {
          m <- raw[[i]]
          list(id = m$id, enabled = m$enabled, group = m$group, priority = m$priority %||% (i * 10),
               name = m$menu$label %||% m$name, description = m$description,
               icon = m$menu$icon, tabname = m$menu$tabname)
        })
      } else {
        lapply(names(raw), function(id) c(list(id = id), raw[[id]]))
      }

      group_ids <- vapply(self$registry$groups %||% list(), `[[`, "", "id")
      out <- list()
      for (m in entries) {
        if (isFALSE(m$enabled)) next
        group <- m$group %||% "other"
        if (!group %in% group_ids) group <- "other"
        out[[length(out) + 1]] <- list(manifest = list(
          id = m$id,
          name = m$name %||% m$id,
          description = m$description %||% "",
          group = group,
          group_order = match(group, c(group_ids, "other")),
          priority = m$priority %||% 999,
          menu = list(label = m$name %||% m$id,
                      tabname = m$tabname %||% m$id,
                      icon = m$icon %||% "circle")
        ))
      }
      if (length(out) == 0) return(out)
      ord <- order(vapply(out, function(x) x$manifest$group_order, 0),
                   vapply(out, function(x) x$manifest$priority, 0))
      out[ord]
    },

    # Tab name for a module id, so modules can navigate to each other
    # without hard-coding tab names (Atera v4 hard-coded "route_map" while
    # the tab was actually called "routemap", so its "View on map" button
    # never worked).
    tabname_for = function(module_id) {
      for (m in self$get_enabled_modules()) {
        if (identical(m$manifest$id, module_id)) return(m$manifest$menu$tabname)
      }
      NULL
    },

    source_modules = function(verbose = TRUE) {
      for (mod in self$get_enabled_modules()) {
        f <- file.path("modules", paste0(mod$manifest$id, ".R"))
        if (file.exists(f)) {
          source(f, local = .GlobalEnv)
          if (verbose) cat(sprintf("  + %-22s [%s]\n", mod$manifest$name, mod$manifest$group))
        } else {
          warning("Module file not found: ", f)
        }
      }
      invisible(TRUE)
    }
  )
)

if (!exists("%||%")) `%||%` <- function(x, y) if (is.null(x)) y else x
