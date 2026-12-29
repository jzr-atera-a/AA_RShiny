# R/utils_techdesign_parse.R
# Parser / serializer / JSON conversion for Technical Designs.

TD_HEADER_KEYS <- c("design_id", "design_group", "design_type", "category", "domain", "genre", "topic", "title", "variant", "summary",
                    "when_to_use", "when_not_to_use", "complexity", "tags", "example_kind", "example_data",   # 1.4.59: algorithm worked example
                    "design_level", "architecture", "drawing")   # 1.4.61: advanced architectures
TD_BLOCK_KEYS <- list(
  component  = c("id", "label", "lane", "kind", "description", "technologies", "attributes", "methods"),
  connection = c("from", "to", "label", "type"),
  step       = c("order", "text", "components"),
  tradeoff   = c("kind", "text"),
  reference  = c("title", "author", "url"),
  scene      = c("order", "caption", "move", "components", "flow", "packet", "detail"),   # 1.4.31 Story mode
  trace      = c("order", "highlight", "pointers", "window", "state", "note"),   # 1.4.59 algorithm worked example
  zone       = c("name", "role", "note"),   # 1.4.61 advanced architectures
  layer      = c("layer", "component", "data", "why"),   # 1.4.68 data architecture by layer
  decision   = c("title", "text")   # 1.4.68 design decisions
)
TD_COLS <- list(
  components  = c("id", "label", "lane", "kind", "description", "technologies", "attributes", "methods"),
  connections = c("from", "to", "label", "type"),
  steps       = c("order", "text", "components"),
  tradeoffs   = c("kind", "text"),
  references  = c("title", "author", "url"),
  scenes      = c("order", "caption", "move", "components", "flow", "packet", "detail"),   # 1.4.31 Story mode
  traces      = c("order", "highlight", "pointers", "window", "state", "note"),   # 1.4.59
  zones       = c("name", "role", "note"),   # 1.4.61
  layers      = c("layer", "component", "data", "why"),   # 1.4.68
  decisions   = c("title", "text")   # 1.4.68
)

td_clean <- function(x) {
  if (is.null(x) || length(x) == 0 || is.na(x)) return("")
  x <- trimws(as.character(x))
  if (toupper(x) %in% c("N/A", "NA", "NONE", "(NONE)")) return("")
  x
}

td_blocks_to_df <- function(blocks, cols) {
  if (length(blocks) == 0) {
    df <- as.data.frame(setNames(replicate(length(cols), character(0), simplify = FALSE), cols), stringsAsFactors = FALSE)
    return(df)
  }
  rows <- lapply(blocks, function(b) {
    vals <- vapply(cols, function(cn) td_clean(b[[cn]]), character(1))
    as.data.frame(as.list(vals), stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

# Returns list(meta, components, connections, steps, tradeoffs, references, warnings)
# 20 Dec 2026 (1.4.19): leftover markup from the model's reply (e.g. a stray "</parameter>") never reaches the stored text
ai_strip_tags <- function(text) {
  if (is.null(text) || !length(text)) return(text)
  gsub("</?(parameter|invoke|function_calls|function_results|result|antml:[a-z_]+)\\b[^>]*>", "", as.character(text), perl = TRUE, ignore.case = TRUE)
}

parse_techdesign_text <- function(text) {
  text <- ai_strip_tags(text)
  text <- gsub("\r", "", text %||% "")
  text <- gsub("```[a-zA-Z]*", "", text)
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]

  header <- list()
  blocks <- list(component = list(), connection = list(), step = list(), tradeoff = list(), reference = list(), scene = list(), trace = list(), zone = list(), layer = list(), decision = list())
  cur_type <- NULL
  cur <- NULL
  last_key <- NULL
  warnings <- character(0)
  skipping <- FALSE

  flush <- function() {
    if (!is.null(cur_type) && length(cur) > 0) {
      blocks[[cur_type]][[length(blocks[[cur_type]]) + 1]] <<- cur
    }
  }

  for (raw in lines) {
    line <- trimws(raw)
    if (line == "") next

    m <- regmatches(line, regexec("^@(component|connection|step|tradeoff|reference|scene|trace|zone|layer|decision)\\s*$", line, ignore.case = TRUE))[[1]]
    if (length(m) == 2) {
      flush()
      cur_type <- tolower(m[2]); cur <- list(); last_key <- NULL; skipping <- FALSE
      next
    }
    if (grepl("^@[A-Za-z_]+\\s*$", line)) { flush(); cur_type <- NULL; cur <- NULL; last_key <- NULL; skipping <- TRUE; next }   # 1.4.68: a block this version does not know is skipped whole, never glued to the previous value
    if (isTRUE(skipping)) next

    km <- regmatches(line, regexec("^([a-z_]+)\\s*:\\s*(.*)$", line))[[1]]
    allowed <- if (is.null(cur_type)) TD_HEADER_KEYS else TD_BLOCK_KEYS[[cur_type]]
    if (length(km) == 3 && km[2] %in% allowed) {
      key <- km[2]; val <- trimws(km[3])
      if (is.null(cur_type)) header[[key]] <- val else cur[[key]] <- val
      last_key <- key
      next
    }

    # continuation of the previous value
    if (!is.null(last_key)) {
      if (is.null(cur_type)) header[[last_key]] <- paste(header[[last_key]], line)
      else cur[[last_key]] <- paste(cur[[last_key]], line)
    }
  }
  flush()

  group <- td_clean(header$design_group)
  if (!group %in% TD_GROUPS) stop("Missing or invalid design_group in the first header lines (expected one of: ",
                                  paste(TD_GROUPS, collapse = ", "), ").")
  design_type <- td_slug(td_clean(header$design_type))

  comps <- td_blocks_to_df(blocks$component, TD_COLS$components)
  conns <- td_blocks_to_df(blocks$connection, TD_COLS$connections)
  steps <- td_blocks_to_df(blocks$step, TD_COLS$steps)
  trade <- td_blocks_to_df(blocks$tradeoff, TD_COLS$tradeoffs)
  refs  <- td_blocks_to_df(blocks$reference, TD_COLS$references)
  scenes <- td_blocks_to_df(blocks$scene, TD_COLS$scenes)
  traces <- td_blocks_to_df(blocks$trace, TD_COLS$traces)
  layers <- td_blocks_to_df(blocks$layer, TD_COLS$layers); layers <- layers[nzchar(layers$layer), , drop = FALSE]   # 1.4.68
  decisions <- td_blocks_to_df(blocks$decision, TD_COLS$decisions); decisions <- decisions[nzchar(decisions$title) | nzchar(decisions$text), , drop = FALSE]

  if (nrow(comps) < 2) stop("Fewer than 2 components were found - the text looks incomplete (was the response cut off?).")
  comps <- comps[nchar(comps$id) > 0 & nchar(comps$label) > 0, , drop = FALSE]
  if (anyDuplicated(comps$id) > 0) {
    warnings <- c(warnings, paste("Duplicate component ids dropped:", paste(unique(comps$id[duplicated(comps$id)]), collapse = ", ")))
    comps <- comps[!duplicated(comps$id), , drop = FALSE]
  }
  if (nrow(comps) < 2) stop("Fewer than 2 valid components (each needs an id and a label).")

  bad <- !(conns$from %in% comps$id & conns$to %in% comps$id)
  if (any(bad)) {
    warnings <- c(warnings, sprintf("%d connection(s) referencing unknown component ids were dropped.", sum(bad)))
    conns <- conns[!bad, , drop = FALSE]
  }
  lonely <- setdiff(comps$id, c(conns$from, conns$to))
  if (length(lonely) > 0) warnings <- c(warnings, paste("Components without any connection:", paste(lonely, collapse = ", ")))

  steps$order_num <- suppressWarnings(as.integer(steps$order))
  if (nrow(steps) > 0) {
    steps <- steps[order(ifelse(is.na(steps$order_num), 999L, steps$order_num)), , drop = FALSE]
    steps$order <- as.character(seq_len(nrow(steps)))
  }
  steps$order_num <- NULL

  group_kind <- TD_GROUP_DIAGRAM_KIND[[group]]
  arch_type <- td_slug(td_clean(header$architecture)); is_arch <- nzchar(td_clean(header$architecture)) && arch_type %in% names(TD_ARCH_TYPES)   # 1.4.61
  if (is_arch) group_kind <- "layered"   # advanced drawings use the architecture box and arrow kinds in every group
  if (!"kind" %in% names(comps)) comps$kind <- ""
  comps$kind <- tolower(comps$kind); if (exists("td_kind")) comps$kind <- td_kind(comps$kind)   # Hub: datastore -> store, llm -> model, ...
  valid_kinds <- if (group_kind == "class") TD_NODE_KINDS_CLASS else TD_NODE_KINDS_LAYERED
  default_kind <- if (group_kind == "class") "class" else "service"
  comps$kind[!comps$kind %in% valid_kinds] <- default_kind
  conns$type <- tolower(conns$type)
  valid_edges <- if (group_kind == "class") TD_EDGE_TYPES_CLASS else TD_EDGE_TYPES_LAYERED
  conns$type[!conns$type %in% valid_edges] <- if (group_kind == "class") "uses" else "data"
  comps$lane[comps$lane == ""] <- if (group_kind == "class") "Classes" else "Components"

  meta <- list(
    design_id = td_clean(header$design_id),
    design_group = group, design_type = design_type,
    category = td_clean(header$category), domain = td_clean(header$domain %||% header$genre),
    genre = td_clean(header$genre %||% header$domain), topic = td_clean(header$topic),
    title = td_clean(header$title), variant = td_clean(header$variant),
    summary = td_clean(header$summary), when_to_use = td_clean(header$when_to_use),
    when_not_to_use = td_clean(header$when_not_to_use),
    complexity = td_clean(header$complexity), tags = td_clean(header$tags),
    diagram_kind = group_kind, example_kind = tolower(td_clean(header$example_kind)), example_data = td_clean(header$example_data)
  )
  if (meta$title == "") meta$title <- td_clean(header$design_type)

  arch <- NULL
  if (is_arch) {   # 1.4.61
    meta$diagram_kind <- arch_type
    dr <- td_slug(td_clean(header$drawing)); if (!nzchar(td_clean(header$drawing)) || !dr %in% names(TD_ARCH_TYPES)) dr <- ""
    z <- td_blocks_to_df(blocks$zone, TD_COLS$zones)
    arch <- list(type = arch_type, zones = if (nrow(z) || !nzchar(dr)) td_arch_zones(arch_type, z, comps) else NULL, drawing = dr)
    warnings <- warnings[!grepl("^Components without any connection", warnings)]   # many boxes of a dense drawing (a rule, an alarm, a criterion) need no arrow
    if (nzchar(dr)) { r <- tryCatch(td_arch_reference(dr), error = function(e) NULL); if (!is.null(r)) { arch$ops <- r$arch$ops; arch$box <- r$arch$box; arch$bg <- r$arch$bg } }
  }

  out <- list(meta = meta, components = comps, connections = conns, steps = steps,
       tradeoffs = trade, references = refs, scenes = scenes, traces = traces, warnings = warnings)
  if (nrow(layers)) out$layers <- layers; if (nrow(decisions)) out$decisions <- decisions   # 1.4.68: only when written, so older designs are unchanged
  if (is_arch) out$arch <- arch
  out
}

# ---- Category / Domain / Topic (20 Dec 2026): every saved visual of Technical Designs (designs, Market Matrix,
#      Infographic Studio) is filed Group > Category > Domain > Topic > Title, like every other suite of the app.
#      Designs saved before then only had Genre / Topic: Genre is shown as their Domain, Category as "General".
`%|d|%` <- function(a, b) { v <- if (is.null(a) || !length(a)) "" else as.character(a[[1]]); if (is.na(v) || !nzchar(trimws(v)) || toupper(trimws(v)) == "N/A") b else a }
td_cdt_of <- function(df) {
  n <- nrow(df); col <- function(k) if (k %in% names(df)) as.character(df[[k]]) else rep("", n)
  ok <- function(v) !is.na(v) & nzchar(trimws(v)) & toupper(trimws(v)) != "N/A"
  cat <- col("category"); dom <- col("domain"); gen <- col("genre")
  dom[!ok(dom)] <- gen[!ok(dom)]
  cat[!ok(cat)] <- "General"; dom[!ok(dom)] <- "(not set)"
  list(category = trimws(cat), domain = trimws(dom), topic = trimws(td_topic_of(df)))
}
# ---- Genre / Topic (14 Dec 2026): designs are filed Group > Genre > Topic > Title ----
td_na <- function(x) { x <- trimws(as.character(x %||% "")); if (!length(x) || is.na(x[1]) || toupper(x[1]) == "N/A") "" else x[1] }
# the drop-down values of saved rows: a design saved before genre / topic existed is "(not set)" / its design type
td_genre_of <- function(df) { g <- if ("genre" %in% names(df)) as.character(df$genre) else rep("", nrow(df)); g[is.na(g) | !nzchar(trimws(g)) | toupper(g) == "N/A"] <- "(not set)"; g }
td_topic_of <- function(df) {
  t <- if ("topic" %in% names(df)) as.character(df$topic) else rep("", nrow(df))
  ty <- gsub("_", " ", as.character(df$design_type %||% rep("", nrow(df)))); ty <- paste0(toupper(substr(ty, 1, 1)), substr(ty, 2, nchar(ty))); ty[!nzchar(ty)] <- "(not set)"
  bad <- is.na(t) | !nzchar(trimws(t)) | toupper(t) == "N/A"; t[bad] <- ty[bad]; t
}
td_title_label <- function(df) {
  v <- as.character(df$variant %||% ""); v[is.na(v)] <- ""
  d <- tryCatch(format(as.POSIXct(df$created_at), "%Y-%m-%d %H:%M"), error = function(e) as.character(df$created_at))
  paste0(df$title, ifelse(nzchar(v), paste0(" - ", v), ""), "  [", d, "]")
}

# ---- Serialize back to the editable text format -----------------------
techdesign_to_text <- function(d) {
  m <- d$meta
  one <- function(x) if (nchar(x %||% "") == 0) "N/A" else x
  out <- c(
    if (nchar(m$design_id %||% "") > 0) paste0("design_id: ", m$design_id),
    paste0("design_group: ", m$design_group), paste0("design_type: ", m$design_type),
    paste0("category: ", one(m$category)), paste0("domain: ", one(m$domain %|d|% m$genre)), paste0("topic: ", one(m$topic)),
    paste0("title: ", one(m$title)), paste0("variant: ", one(m$variant)),
    paste0("summary: ", one(m$summary)), paste0("when_to_use: ", one(m$when_to_use)),
    paste0("when_not_to_use: ", one(m$when_not_to_use)), paste0("complexity: ", one(m$complexity)),
    paste0("tags: ", one(m$tags)), if (nzchar(m$example_kind %||% "")) c(paste0("example_kind: ", one(m$example_kind)), paste0("example_data: ", one(m$example_data))),
    if (td_is_arch(d)) td_arch_text(d), ""   # 1.4.61
  )
  blk <- function(type, df, cols) {
    res <- character(0)
    for (i in seq_len(nrow(df))) {
      res <- c(res, paste0("@", type))
      for (cn in cols) res <- c(res, paste0(cn, ": ", one(df[[cn]][i])))
      res <- c(res, "")
    }
    res
  }
  all_lines <- c(out,
    blk("component", d$components, TD_COLS$components),
    blk("connection", d$connections, TD_COLS$connections),
    blk("step", d$steps, TD_COLS$steps),
    blk("tradeoff", d$tradeoffs, TD_COLS$tradeoffs),
    blk("reference", d$references, TD_COLS$references),
    blk("scene", d$scenes %||% td_json_to_df("[]", TD_COLS$scenes), TD_COLS$scenes),
    blk("trace", d$traces %||% td_json_to_df("[]", TD_COLS$traces), TD_COLS$traces),
    blk("layer", d$layers %||% td_json_to_df("[]", TD_COLS$layers), TD_COLS$layers),          # 1.4.68
    blk("decision", d$decisions %||% td_json_to_df("[]", TD_COLS$decisions), TD_COLS$decisions))
  paste(all_lines, collapse = "\n")
}

# ---- JSON <-> data.frame ---------------------------------------------
td_df_to_json <- function(df) {
  if (is.null(df) || nrow(df) == 0) return("[]")
  as.character(jsonlite::toJSON(df, dataframe = "rows", auto_unbox = TRUE, na = "null"))
}
td_json_to_df <- function(json, cols) {
  empty <- as.data.frame(setNames(replicate(length(cols), character(0), simplify = FALSE), cols), stringsAsFactors = FALSE)
  if (is.null(json) || is.na(json) || nchar(trimws(json)) == 0) return(empty)
  df <- tryCatch(jsonlite::fromJSON(json, simplifyDataFrame = TRUE), error = function(e) NULL)
  if (is.null(df) || !is.data.frame(df) || nrow(df) == 0) return(empty)
  for (cn in cols) if (!cn %in% names(df)) df[[cn]] <- ""
  df <- df[, cols, drop = FALSE]
  for (cn in cols) { df[[cn]] <- as.character(df[[cn]]); df[[cn]][is.na(df[[cn]])] <- "" }
  df
}

# One-row data.frame ready for bq_insert_techdesign()
techdesign_to_row <- function(d, design_id, design_name, change_type = "create", created_by = "claude_agent") {
  m <- d$meta
  data.frame(
    design_id = design_id, design_group = m$design_group, design_type = m$design_type,
    category = td_na(m$category), domain = td_na(m$domain %|d|% m$genre), genre = td_na(m$domain %|d|% m$genre), topic = td_na(m$topic),
    name = design_name, variant = m$variant, title = m$title, summary = m$summary,
    when_to_use = m$when_to_use, when_not_to_use = m$when_not_to_use,
    complexity_level = m$complexity, tags = m$tags, diagram_kind = m$diagram_kind,
    components_json = td_df_to_json(d$components), connections_json = td_df_to_json(d$connections),
    flow_steps_json = td_df_to_json(d$steps), tradeoffs_json = td_df_to_json(d$tradeoffs),
    references_json = td_df_to_json(d$references),
    extras_json = td_extras_json(d),   # 1.4.31 Story mode, 1.4.59 worked example
    schema_version = 1L, change_type = change_type, created_by = created_by,
    stringsAsFactors = FALSE
  )
}

# Row from BigQuery -> design list (same shape parse_techdesign_text returns)
techdesign_from_row <- function(row) {
  g <- function(cn) { v <- row[[cn]][1]; if (is.null(v) || is.na(v)) "" else as.character(v) }
  out <- list(
    meta = list(design_id = g("design_id"), design_group = g("design_group"), design_type = g("design_type"),
                category = if ("category" %in% names(row)) g("category") else "",
                domain = if ("domain" %in% names(row) && nzchar(g("domain"))) g("domain") else if ("genre" %in% names(row)) g("genre") else "",
                genre = if ("genre" %in% names(row)) g("genre") else "", topic = if ("topic" %in% names(row)) g("topic") else "", title = g("title"),
                variant = g("variant"), summary = g("summary"), when_to_use = g("when_to_use"),
                when_not_to_use = g("when_not_to_use"), complexity = g("complexity_level"),
                tags = g("tags"),
                diagram_kind = if (nchar(g("diagram_kind")) > 0) g("diagram_kind") else TD_GROUP_DIAGRAM_KIND[[g("design_group")]] %||% "layered",
    example_kind = tryCatch(as.character(jsonlite::fromJSON(if (nzchar(g("extras_json"))) g("extras_json") else "{}")$example_kind %||% ""), error = function(e) ""),
    example_data = tryCatch(as.character(jsonlite::fromJSON(if (nzchar(g("extras_json"))) g("extras_json") else "{}")$example_data %||% ""), error = function(e) "")),
    components = td_json_to_df(g("components_json"), TD_COLS$components),
    connections = td_json_to_df(g("connections_json"), TD_COLS$connections),
    steps = td_json_to_df(g("flow_steps_json"), TD_COLS$steps),
    tradeoffs = td_json_to_df(g("tradeoffs_json"), TD_COLS$tradeoffs),
    references = td_json_to_df(g("references_json"), TD_COLS$references),
    scenes = tryCatch({ x <- jsonlite::fromJSON(if (nzchar(g("extras_json"))) g("extras_json") else "{}", simplifyVector = FALSE)$scenes
                        if (is.null(x)) td_json_to_df("[]", TD_COLS$scenes) else td_json_to_df(as.character(jsonlite::toJSON(x, auto_unbox = TRUE)), TD_COLS$scenes) },
                      error = function(e) td_json_to_df("[]", TD_COLS$scenes)),
    traces = tryCatch({ x <- jsonlite::fromJSON(if (nzchar(g("extras_json"))) g("extras_json") else "{}", simplifyVector = FALSE)$trace
                        if (is.null(x)) td_json_to_df("[]", TD_COLS$traces) else td_json_to_df(as.character(jsonlite::toJSON(x, auto_unbox = TRUE)), TD_COLS$traces) },
                      error = function(e) td_json_to_df("[]", TD_COLS$traces)),
    warnings = character(0)
  )
  a <- td_arch_from_json(g("extras_json")); if (!is.null(a)) { out$arch <- a; out$meta$diagram_kind <- a$type }   # 1.4.61
  for (k in c("layers", "decisions")) {   # 1.4.68: data architecture by layer, design decisions
    x <- tryCatch(jsonlite::fromJSON(if (nzchar(g("extras_json"))) g("extras_json") else "{}", simplifyVector = FALSE)[[k]], error = function(e) NULL)
    if (length(x)) { df <- td_json_to_df(as.character(jsonlite::toJSON(x, auto_unbox = TRUE)), TD_COLS[[k]]); if (nrow(df)) out[[k]] <- df }
  }
  out
}

# 1.4.59: the extras column: story scenes and the algorithm's worked example (kind, data, trace)
td_extras_json <- function(d) {
  parts <- character(0)
  if (!is.null(d$scenes) && nrow(d$scenes)) parts <- c(parts, paste0('"scenes":', td_df_to_json(d$scenes)))
  if (!is.null(d$traces) && nrow(d$traces)) parts <- c(parts, paste0('"trace":', td_df_to_json(d$traces)))
  ek <- d$meta$example_kind %||% ""; if (nzchar(ek)) parts <- c(parts, paste0('"example_kind":', jsonlite::toJSON(ek, auto_unbox = TRUE)), paste0('"example_data":', jsonlite::toJSON(d$meta$example_data %||% "", auto_unbox = TRUE)))
  if (td_is_arch(d)) parts <- c(parts, paste0('"arch":', td_arch_extras(d$arch)))   # 1.4.61: advanced architecture
  if (!is.null(d$layers) && nrow(d$layers)) parts <- c(parts, paste0('"layers":', td_df_to_json(d$layers)))   # 1.4.68
  if (!is.null(d$decisions) && nrow(d$decisions)) parts <- c(parts, paste0('"decisions":', td_df_to_json(d$decisions)))
  paste0("{", paste(parts, collapse = ","), "}")
}
