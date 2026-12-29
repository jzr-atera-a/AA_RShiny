# R/nav.R - builds the sidebar and the group pages from the registry

group_band <- function(g) {
  div(class = "group-band",
      span(class = "gb-ico", icon(g$icon %||% "circle")),
      div(div(class = "gb-t", g$label), div(class = "gb-b", g$blurb %||% "")))
}

coming_next <- function(g) {
  if (!length(g$planned)) return(NULL)
  card("Coming next in this group",
       p(class = "muted small", "These sub-tabs arrive in later build phases. ",
         if (!is.null(g$from)) HTML(paste0("They build on: <b>", htmltools::htmlEscape(g$from), "</b>."))),
       tags$ul(class = "planned", lapply(g$planned, tags$li)),
       class = "planned-card")
}

module_label <- function(loader, id) loader$modules[[id]]$name %||% id
module_icon  <- function(loader, id) loader$modules[[id]]$icon %||% "circle"

# The sub-tabs of one group as horizontal pills
group_tabs <- function(g, loader, role = "admin") {
  ids <- loader$group_modules(g, role)
  if (!length(ids)) return(NULL)
  panels <- lapply(ids, function(id) {
    ui_fn <- get(paste0(id, "_ui"), envir = .GlobalEnv)
    nav_panel(title = tagList(icon(module_icon(loader, id)), span(module_label(loader, id))), value = id,
              div(class = "tab-body", ui_fn(id)))
  })
  div(class = "tabs-wrap", do.call(navset_pill, c(list(id = paste0("sub_", g$id)), panels)))
}

group_page <- function(g, loader, role) {
  div(class = "grp",
      group_band(g),
      if (isTRUE(g$admin)) uiOutput("admin_area") else group_tabs(g, loader, role),
      if (!isTRUE(g$admin) && role != "partner") coming_next(g))
}

# A group is shown when the person may open at least one of its sub-tabs
# (team members also see groups that only have planned sub-tabs so far).
group_visible <- function(g, loader, role) {
  if (isTRUE(g$admin)) return(identical(role, "admin"))
  length(loader$group_modules(g, role)) > 0 || (role != "partner" && length(g$planned) > 0)
}

sidebar_links <- function(groups, loader, role) {
  tagList(lapply(groups, function(g) {
    if (!group_visible(g, loader, role)) return(NULL)
    actionLink(paste0("go_", g$id), class = paste("side-link", if (isTRUE(g$admin)) "side-admin"),
               tagList(icon(g$icon %||% "circle"), span(g$label),
                       if (!length(loader$group_modules(g, role))) span(class = "soon", "soon")))
  }))
}

app_shell <- function(loader, role) {
  groups <- loader$registry$groups
  pages <- lapply(groups, function(g) {
    if (!group_visible(g, loader, role)) return(NULL)
    nav_panel_hidden(value = g$id, group_page(g, loader, role))
  })
  pages <- Filter(Negate(is.null), pages)
  div(class = "shell",
      tags$aside(class = "side", sidebar_links(groups, loader, role),
                 div(class = "side-foot", paste("Version", APP_VERSION))),
      tags$main(class = "main", do.call(navset_hidden, c(list(id = "grp"), pages))))
}
