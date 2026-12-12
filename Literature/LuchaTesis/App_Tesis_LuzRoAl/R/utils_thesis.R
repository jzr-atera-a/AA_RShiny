# ============================================================================
# THESIS MANAGER - R6 CLASS
# Shared state for all modules + persistence (like PhotoManager in the photo app)
#
# App folder  data/
#   config.json        admin settings (work folder, names, Claude defaults, …)
#   .claude_key        the Claude key, only if "Recordar la clave" is ticked
#   usage.json         number of Claude calls and tokens
#   app.log            activity / error log
#
# Work folder (chosen by the admin; default data/mi_tesis/)
#   proyecto.json      EVERYTHING the user writes (ideas, outline, texts, feedback)
#   textos/            readable copies (.md) of each part, rewritten on every save
#   retroalimentacion/ every Claude answer as a .md file
#   versiones/         snapshots saved with "Guardar versión"
#   respaldos/         automatic daily copy of proyecto.json (+ "Hacer respaldo ahora")
#   exportar/          the full thesis (.md / .html / .docx)
#   biblioteca/        "Mi biblioteca de apuntes" (see R/utils_library.R)
#   imagenes/          "Imágenes de mi tesis" (see R/utils_images.R)
# ============================================================================

# Version of proyecto.json. RULES (see DATOS_Y_MIGRACION.md): never rename or delete a field, only add
# fields with a default in empty_project(); when stored data changes meaning, raise this number and
# add the conversion step below. Older files must always open.
PROJECT_FORMAT <- 2
migrate_project <- function(prj) {
  v <- as.numeric(prj$version %||% 1)
  if (v < 2) {
    # 1 -> 2: Claude answers may carry references (refs, ref_map). Old answers simply have none.
    prj$feedback <- lapply(prj$feedback %||% list(), function(f) { if (is.null(f$refs)) f$refs <- list(); f })
  }
  prj$version <- PROJECT_FORMAT
  prj
}

# Read a library / reference file written by any version (format 1 = bare array, 2 = wrapped object)
read_rows_file <- function(path, field) {
  if (!file.exists(path)) return(NULL)
  x <- tryCatch(jsonlite::fromJSON(path, simplifyVector = TRUE), error = function(e) NULL)
  if (is.list(x) && !is.data.frame(x)) x <- x[[field]]
  if (is.data.frame(x) && nrow(x)) x else NULL
}

ThesisManager <- R6::R6Class(
  "ThesisManager",
  public = list(
    data_dir = NULL,
    config_file = NULL,
    key_file = NULL,
    usage_file = NULL,
    log_file = NULL,

    config = NULL,
    project = NULL,
    claude = NULL,

    cfg_trigger = NULL,     # admin settings changed
    proj_trigger = NULL,    # project content changed
    claude_trigger = NULL,  # connection state / usage changed
    fb_trigger = NULL,      # a new Claude answer was stored
    load_trigger = NULL,    # a (different) project file was loaded
    lib_trigger = NULL,     # the library (biblioteca) changed
    lib = NULL,             # LibraryManager (R/utils_library.R)
    img = NULL,             # ImageManager (R/utils_images.R)
    img_trigger = NULL,     # the images changed
    act_trigger = NULL,     # daily activity changed (minutes / words of today)
    nav_request = NULL,     # reactiveVal: list(tab, key) another module wants to open
    si_key_file = NULL,     # Smithsonian Open Access key (api.data.gov), only on this computer

    initialize = function(data_dir = "data") {
      dir.create(data_dir, showWarnings = FALSE, recursive = TRUE)
      self$data_dir <- normalizePath(data_dir, winslash = "/")
      self$config_file <- file.path(self$data_dir, "config.json")
      self$key_file <- file.path(self$data_dir, ".claude_key")
      self$usage_file <- file.path(self$data_dir, "usage.json")
      self$log_file <- file.path(self$data_dir, "app.log")
      self$si_key_file <- file.path(self$data_dir, ".si_key")

      self$cfg_trigger <- shiny::reactiveVal(0)
      self$proj_trigger <- shiny::reactiveVal(0)
      self$claude_trigger <- shiny::reactiveVal(0)
      self$fb_trigger <- shiny::reactiveVal(0)
      self$load_trigger <- shiny::reactiveVal(0)
      self$lib_trigger <- shiny::reactiveVal(0)
      self$img_trigger <- shiny::reactiveVal(0)
      self$act_trigger <- shiny::reactiveVal(0)
      self$nav_request <- shiny::reactiveVal(NULL)

      self$load_config()
      self$claude <- ClaudeClient$new()
      self$init_claude()
      self$load_project()
      self$lib <- LibraryManager$new(self)
      self$img <- ImageManager$new(self)
      self$auto_backup()
    },

    log = function(...) log_event(self$log_file, ...),

    # ---------------------------------------------------------------- config
    default_config = function() {
      list(
        admin_code = "718",
        work_folder = "",
        author_name = "",
        generacion = "",
        titulo_grado = paste("Licenciatura en", CARRERA),
        universidad = UNIVERSIDAD,
        citation_style = "Harvard",
        web_search = TRUE,        # let Claude search the web to find and confirm sources
        max_searches = 5,
        feedback_style = "detallado",
        extra_instructions = "",
        include_context = TRUE,
        font_scale = 110,
        autosave_secs = 2,
        chapter_target = 4000,
        claude_model = "claude-sonnet-5-5",
        claude_max_tokens = 4000,
        claude_timeout = 300,
        remember_key = FALSE,
        # 1.4.0: motivation and ease of use
        nombre_corto = "",          # how she likes to be called in greetings ("Luchis", "Luz María")
        meta_palabras = 150,        # daily goal: words (about one paragraph) ...
        meta_minutos = 20,          # ... or minutes of work
        bienvenida = TRUE,          # welcome window with "Continuar donde me quedé"
        modo_sencillo = TRUE,       # fewer buttons, larger text, more contrast
        tutor_calido = TRUE,        # Claude asks about her own experience
        familia_nombre = "Paco", familia_email = "", familia_whatsapp = "",
        # 1.4.0: images
        img_fuentes = c("commons", "openverse", "loc"),
        img_ugc = FALSE,            # also user uploads (Flickr…) from Openverse
        # 1.4.1: progress report for the administrator, saved in Google Drive
        reporte_drive_modo = "carpeta",   # "carpeta" (Google Drive for desktop) or "api" (googledrive package)
        reporte_drive_carpeta = "",       # e.g. G:/Mi unidad
        reporte_drive_email = "",
        reporte_auto = TRUE               # save one report a week automatically when the app opens
      )
    },

    load_config = function() {
      cfg <- self$default_config()
      if (file.exists(self$config_file)) {
        saved <- tryCatch(jsonlite::read_json(self$config_file, simplifyVector = TRUE),
                          error = function(e) { self$log("Could not read config: ", conditionMessage(e)); list() })
        cfg <- utils::modifyList(cfg, saved)
      }
      self$config <- cfg
    },

    save_config = function() {
      safe_write(self$config_file, function(p) jsonlite::write_json(self$config, p, auto_unbox = TRUE, pretty = TRUE))
      bump(self$cfg_trigger)
    },

    set_config = function(...) {
      vals <- list(...)
      for (n in names(vals)) self$config[[n]] <- vals[[n]]
      self$save_config()
    },

    # Tab to open: the one open when the app was last closed (Administrador → first user tab)
    remember_tab = function(tab) {
      if (is.null(tab) || !nzchar(tab) || identical(tab, self$config$last_tab)) return(invisible())
      self$config$last_tab <- tab
      safe_write(self$config_file, function(p) jsonlite::write_json(self$config, p, auto_unbox = TRUE, pretty = TRUE))
    },
    start_tab = function(tabnames) {
      user_tabs <- setdiff(tabnames, "admin_settings")
      t <- self$config$last_tab %||% ""
      if (t %in% user_tabs) t else user_tabs[1]
    },

    font_scale = function() as.numeric(self$config$font_scale %||% 110),
    si_key = function() if (file.exists(self$si_key_file)) trimws(read_utf8(self$si_key_file)) else Sys.getenv("SI_API_KEY"),
    set_si_key = function(key) {
      key <- trimws(key %||% "")
      if (nzchar(key)) write_utf8(key, self$si_key_file) else if (file.exists(self$si_key_file)) unlink(self$si_key_file)
    },
    admin_code = function() as.character(self$config$admin_code %||% "718"),

    # ---------------------------------------------------------------- Claude
    init_claude = function() {
      key <- ""
      if (file.exists(self$key_file)) key <- trimws(read_utf8(self$key_file))
      if (!nzchar(key)) key <- Sys.getenv("ANTHROPIC_API_KEY")
      self$claude$set_credentials(api_key = if (nzchar(key)) key else NULL,
                                  model = self$config$claude_model,
                                  max_tokens = self$config$claude_max_tokens,
                                  timeout = self$config$claude_timeout)
      if (file.exists(self$usage_file)) {
        u <- tryCatch(jsonlite::read_json(self$usage_file), error = function(e) list())
        self$claude$calls <- as.integer(u$calls %||% 0)
        self$claude$tokens_in <- as.numeric(u$tokens_in %||% 0)
        self$claude$tokens_out <- as.numeric(u$tokens_out %||% 0)
      }
    },

    remember_key = function(remember) {
      if (isTRUE(remember) && self$claude$has_key()) {
        write_utf8(self$claude$api_key, self$key_file)
      } else if (file.exists(self$key_file)) {
        unlink(self$key_file)
      }
      self$set_config(remember_key = isTRUE(remember))
    },

    save_usage = function() {
      safe_write(self$usage_file, function(p) jsonlite::write_json(
        list(calls = self$claude$calls, tokens_in = self$claude$tokens_in, tokens_out = self$claude$tokens_out),
        p, auto_unbox = TRUE))
    },

    # One call to Claude with the shared system prompt; stores the exchange as feedback
    # refs:   ask for Harvard citations + the <referencias> block, verify every source and store it
    # search: let Claude use the web search tool (NULL = decide by the kind of request)
    ask = function(prompt, tab, key, action, title, max_tokens = NULL, store = TRUE, refs = NULL, search = NULL) {
      if (is.null(refs)) refs <- !(action %in% NO_REFS_ACTIONS)
      if (is.null(search)) search <- refs && action %in% SEARCH_ACTIONS
      search <- isTRUE(search) && !identical(self$config$web_search, FALSE)
      ctx <- if (isTRUE(self$config$include_context)) self$project_context() else ""
      sys <- build_system_prompt(self$config, ctx, refs = refs, search = search)
      msgs <- list(list(role = "user", content = prompt))
      res <- self$claude$chat(system = sys, messages = msgs, max_tokens = max_tokens, web_search = search,
                              max_searches = self$config$max_searches %||% 5)
      self$save_usage()
      bump(self$claude_trigger)
      done <- self$process_refs(res, refs)
      fb <- list(id = new_id("fb"), time = now_str(), tab = tab, key = key, action = action, title = title,
                 model = res$model, refs = as.list(unname(done$map)), ref_map = as.list(done$map),
                 searches = res$search$n %||% 0, search_unavailable = isTRUE(res$search$unavailable),
                 messages = list(list(role = "user", content = prompt),
                                 list(role = "assistant", content = done$text)))
      if (store) self$add_feedback(fb)
      fb
    },

    # Take Claude's <referencias> block out of the answer, verify each source and register it
    process_refs = function(res, refs = TRUE) {
      if (!isTRUE(refs)) return(list(text = res$text, map = character()))
      x <- extract_refs_block(res$text)
      prog <- function(msg) tryCatch(shiny::setProgress(value = 0.8, message = "Comprobando las fuentes…", detail = msg), error = function(e) NULL)
      map <- tryCatch(self$lib$register_refs(x$refs, res$search$urls %||% character(), res$search$titles %||% character(), prog),
                      error = function(e) { self$log("register_refs: ", conditionMessage(e)); character() })
      if (length(map)) self$log("Referencias: ", length(map), " (", sum(self$lib$get_refs(unname(map))$estado == "sin_verificar"), " sin verificar)")
      list(text = x$text, map = map)
    },

    # Continue the conversation of a stored answer
    follow_up = function(fb_id, question) {
      i <- self$feedback_index(fb_id)
      if (is.na(i)) stop("No se encontró esa conversación.")
      fb <- self$project$feedback[[i]]
      msgs <- c(fb$messages, list(list(role = "user", content = question)))
      ctx <- if (isTRUE(self$config$include_context)) self$project_context() else ""
      search <- !identical(self$config$web_search, FALSE)
      res <- self$claude$chat(system = build_system_prompt(self$config, ctx, refs = TRUE, search = search), messages = msgs,
                              web_search = search, max_searches = self$config$max_searches %||% 5)
      self$save_usage()
      bump(self$claude_trigger)
      done <- self$process_refs(res, TRUE)
      fb$refs <- as.list(unique(c(unlist(fb$refs), unname(done$map))))
      fb$searches <- (fb$searches %||% 0) + (res$search$n %||% 0)
      fb$messages <- c(msgs, list(list(role = "assistant", content = done$text)))
      fb$time <- now_str()
      self$project$feedback[[i]] <- fb
      self$write_feedback_md(fb)
      self$save_project()
      bump(self$fb_trigger)
      fb
    },

    # --------------------------------------------------------- work folder
    default_work_dir = function() file.path(self$data_dir, "mi_tesis"),
    work_dir = function() {
      wf <- self$config$work_folder %||% ""
      if (nzchar(wf) && dir.exists(wf)) wf else self$default_work_dir()
    },
    work_dir_ok = function() {
      wf <- self$config$work_folder %||% ""
      !nzchar(wf) || dir.exists(wf)
    },
    project_file = function(dir = self$work_dir()) file.path(dir, "proyecto.json"),

    ensure_dirs = function(dir = self$work_dir()) {
      for (d in c("", "textos", "retroalimentacion", "versiones", "respaldos", "exportar", "imagenes"))
        dir.create(file.path(dir, d), showWarnings = FALSE, recursive = TRUE)
    },

    # Change where everything is saved. mode = "copy" (take my work there) or "open" (use what is there)
    set_work_folder = function(path, mode = c("copy", "open")) {
      mode <- match.arg(mode)
      path <- normalizePath(path, winslash = "/", mustWork = TRUE)
      if (mode == "copy") {
        old <- self$work_dir()
        self$ensure_dirs(path)
        for (sub in c("textos", "retroalimentacion", "versiones", "respaldos", "exportar")) {
          files <- list.files(file.path(old, sub), full.names = TRUE)
          if (length(files)) file.copy(files, file.path(path, sub), overwrite = FALSE)
        }
        if (dir.exists(file.path(old, "biblioteca")) && !dir.exists(file.path(path, "biblioteca")))
          file.copy(file.path(old, "biblioteca"), path, recursive = TRUE)
        if (dir.exists(file.path(old, "reportes")) && !dir.exists(file.path(path, "reportes")))
          file.copy(file.path(old, "reportes"), path, recursive = TRUE)
        if (dir.exists(file.path(old, "imagenes"))) {
          files <- list.files(file.path(old, "imagenes"), full.names = TRUE)
          if (length(files)) file.copy(files, file.path(path, "imagenes"), overwrite = FALSE)
        }
        self$config$work_folder <- path
        self$save_config()
        self$save_project()
        self$lib$load()
        self$img$load()
        self$log("Work folder set (copy): ", path)
      } else {
        self$config$work_folder <- path
        self$save_config()
        self$load_project()
        self$log("Work folder set (open): ", path)
      }
      bump(self$proj_trigger)
      bump(self$fb_trigger)
      invisible(TRUE)
    },

    # ---------------------------------------------------------------- import from another version / folder
    # path may be: the app folder of another version, its data/ folder, or a work folder.
    find_import = function(path) {
      path <- normalizePath(path, winslash = "/", mustWork = FALSE)
      cands <- c(path, file.path(path, "mi_tesis"), file.path(path, "data", "mi_tesis"))
      for (cf in c(file.path(path, "config.json"), file.path(path, "data", "config.json"))) if (file.exists(cf)) {
        wf <- tryCatch(jsonlite::read_json(cf)$work_folder, error = function(e) NULL)
        if (!is.null(wf) && nzchar(wf)) cands <- c(wf, cands)
      }
      for (d in cands) if (file.exists(file.path(d, "proyecto.json")) || file.exists(file.path(d, "biblioteca", "biblioteca.json"))) {
        prj <- tryCatch(jsonlite::read_json(file.path(d, "proyecto.json"), simplifyVector = FALSE), error = function(e) NULL)
        rows <- read_rows_file(file.path(d, "biblioteca", "biblioteca.json"), "apuntes")
        refs <- read_rows_file(file.path(d, "biblioteca", "referencias.json"), "referencias")
        imgs <- read_rows_file(file.path(d, "imagenes", "imagenes.json"), "imagenes")
        words <- sum(vapply(prj$sections %||% list(), function(s) word_count(s$text %||% ""), numeric(1)))
        return(list(dir = normalizePath(d, winslash = "/"), project = prj, rows = rows, refs = refs, imgs = imgs,
                    resumen = list(version = prj$app_version %||% "anterior a 1.3", guardado = prj$updated %||% "",
                                   ideas = length(prj$ideas %||% list()), capitulos = length(prj$outline$chapters %||% list()),
                                   palabras = words, comentarios = length(prj$feedback %||% list()),
                                   apuntes = if (is.null(rows)) 0 else nrow(rows), referencias = if (is.null(refs)) 0 else nrow(refs),
                                   imagenes = if (is.null(imgs)) 0 else nrow(imgs))))
      }
      NULL
    },
    # mode "merge": add what is missing, never overwrite.  mode "replace": use the imported data (a backup is made first).
    import_from = function(found, mode = c("merge", "replace")) {
      mode <- match.arg(mode)
      if (identical(found$dir, normalizePath(self$work_dir(), winslash = "/"))) stop("Esa es la carpeta que ya está en uso.")
      self$backup_now()
      old <- migrate_project(found$project %||% self$empty_project())
      n <- list(ideas = 0, textos = 0, versiones = 0, comentarios = 0, apuntes = 0, referencias = 0, imagenes = 0)
      if (mode == "replace") {
        base <- self$empty_project()
        for (k in names(old)) if (k == "outline") { for (m in names(old$outline)) base$outline[[m]] <- old$outline[[m]] } else base[[k]] <- old[[k]]
        self$project <- base
        n$ideas <- length(base$ideas); n$comentarios <- length(base$feedback); n$textos <- length(base$sections)
        bdir <- self$lib$dir()
        if (dir.exists(bdir)) file.rename(bdir, paste0(bdir, "_antes_de_importar_", format(Sys.time(), "%Y%m%d_%H%M%S")))
        self$lib$rows <- empty_lib(); self$lib$refs <- empty_refs()
        idir <- self$img$dir()
        if (dir.exists(idir)) file.rename(idir, paste0(idir, "_antes_de_importar_", format(Sys.time(), "%Y%m%d_%H%M%S")))
        dir.create(idir, showWarnings = FALSE, recursive = TRUE)
        self$img$rows <- empty_img()
      } else {
        have <- vapply(self$ideas(), function(x) x$id %||% "", "")
        add <- Filter(function(x) !(x$id %||% "") %in% have, old$ideas %||% list())
        self$project$ideas <- c(self$ideas(), add); n$ideas <- length(add)
        if (!nzchar(self$project$chosen_idea %||% "")) self$project$chosen_idea <- old$chosen_idea %||% ""
        haveF <- vapply(self$project$feedback %||% list(), function(x) x$id %||% "", "")
        addF <- Filter(function(x) !(x$id %||% "") %in% haveF, old$feedback %||% list())
        self$project$feedback <- c(self$project$feedback %||% list(), addF); n$comentarios <- length(addF)
        for (f in setdiff(names(old$outline), "chapters")) if (!nzchar(trimws(self$project$outline[[f]] %||% ""))) self$project$outline[[f]] <- old$outline[[f]] %||% ""
        if (!length(self$chapters())) self$project$outline$chapters <- old$outline$chapters %||% list()
        for (k in names(old$sections %||% list())) {
          txt <- old$sections[[k]]$text %||% ""; cur <- self$get_text(k)
          if (!nzchar(trimws(txt)) || identical(txt, cur)) next
          if (!nzchar(trimws(cur))) { self$project$sections[[k]] <- old$sections[[k]]; n$textos <- n$textos + 1 }
          else {   # both have text: keep mine, save the imported one as a version
            write_utf8(c("<!-- texto importado de otra versión -->", txt),
                       file.path(self$work_dir(), "versiones", sprintf("%s_%s.md", k, format(Sys.time() + n$versiones, "%Y%m%d_%H%M%S"))))
            n$versiones <- n$versiones + 1
          }
        }
        if (!isTRUE(self$project$guide_read)) self$project$guide_read <- isTRUE(old$guide_read)
        # activity and logros (1.4.0): add the days and logros that are missing here
        od <- old$actividad$dias %||% list(); md <- self$project$actividad$dias %||% list()
        for (k in setdiff(names(od), names(md))) md[[k]] <- od[[k]]
        self$project$actividad$dias <- md
        if (is.null(self$project$actividad$ultima) || !length(self$project$actividad$ultima)) self$project$actividad$ultima <- old$actividad$ultima
        ol <- old$logros %||% list(); ml <- self$project$logros %||% list()
        for (k in setdiff(names(ol), names(ml))) ml[[k]] <- ol[[k]]
        self$project$logros <- ml
      }
      # images (1.4.0): copy the files and add the ones that are missing (ids are kept)
      if (!is.null(found$imgs)) {
        im <- self$img$normalize(found$imgs); im <- im[!im$id %in% self$img$rows$id, , drop = FALSE]
        for (i in seq_len(nrow(im))) if (nzchar(im$archivo[i])) {
          src <- file.path(found$dir, "imagenes", im$archivo[i])
          if (file.exists(src)) file.copy(src, file.path(self$img$dir(), im$archivo[i]), overwrite = FALSE)
        }
        self$img$rows <- rbind(self$img$rows, im); n$imagenes <- nrow(im)
        self$img$save()
      }
      # library + references (ids are kept so links between apuntes, references and answers survive)
      if (!is.null(found$refs)) {
        rf <- self$lib$normalize_refs(found$refs); rf <- rf[!rf$id %in% self$lib$refs$id, , drop = FALSE]
        for (i in seq_len(nrow(rf))) if (!nzchar(rf$harvard[i])) rf$harvard[i] <- format_harvard(as.list(rf[i, ]))
        self$lib$refs <- rbind(self$lib$refs, rf); n$referencias <- nrow(rf)
      }
      if (!is.null(found$rows)) {
        rw <- self$lib$normalize(found$rows); rw <- rw[!rw$id %in% self$lib$rows$id, , drop = FALSE]
        for (i in seq_len(nrow(rw))) { rw$archivo[i] <- self$lib$write_md(rw[i, , drop = FALSE]); self$lib$rows <- rbind(self$lib$rows, rw[i, , drop = FALSE]) }
        n$apuntes <- nrow(rw)
      }
      self$lib$save()
      self$save_project()
      for (id in vapply(self$ideas(), function(x) x$id, "")) self$sync_idea(id)
      bump(self$load_trigger); self$touch(); bump(self$fb_trigger)
      self$log("Import (", mode, ") from ", found$dir, ": ", paste(names(n), unlist(n), collapse = ", "))
      n
    },

    # ---------------------------------------------------------------- project
    empty_project = function() {
      list(
        version = PROJECT_FORMAT, app_version = APP_VERSION, created = now_str(), updated = now_str(),
        guide_read = FALSE,
        ideas = list(),
        chosen_idea = "",
        outline = list(titulo = "", pregunta = "", hipotesis = "", objetivo_general = "",
                       objetivos_especificos = "", justificacion = "", marco_teorico = "",
                       metodologia = "", alcances = "", chapters = list()),
        sections = list(),
        feedback = list(),
        actividad = list(dias = structure(list(), names = character()), ultima = list()),
        logros = structure(list(), names = character())
      )
    },

    load_project = function() {
      dir <- self$work_dir()
      self$ensure_dirs(dir)
      pf <- self$project_file(dir)
      prj <- self$empty_project()
      if (file.exists(pf)) {
        saved <- tryCatch(jsonlite::read_json(pf, simplifyVector = FALSE),
                          error = function(e) { self$log("Could not read project: ", conditionMessage(e)); NULL })
        # shallow merge (modifyList would drop unnamed lists such as ideas, chapters and feedback)
        if (!is.null(saved)) for (n in names(saved)) {
          if (n == "outline" && is.list(saved$outline)) {
            for (m in names(saved$outline)) prj$outline[[m]] <- saved$outline[[m]]
          } else prj[[n]] <- saved[[n]]
        }
      }
      prj <- migrate_project(prj)
      # empty JSON arrays come back as list(); make sure the containers have the right type
      if (!is.list(prj$sections)) prj$sections <- list()
      if (!is.list(prj$outline$chapters)) prj$outline$chapters <- list()
      if (!is.list(prj$actividad)) prj$actividad <- list()
      if (!is.list(prj$actividad$dias)) prj$actividad$dias <- list()
      if (!is.list(prj$logros)) prj$logros <- list()
      self$project <- prj
      if (!is.null(self$lib)) self$lib$load()
      if (!is.null(self$img)) self$img$load()
      bump(self$proj_trigger)
      bump(self$load_trigger)
    },

    save_project = function(write_texts = TRUE) {
      dir <- self$work_dir()
      self$ensure_dirs(dir)
      self$project$updated <- now_str()
      self$project$version <- PROJECT_FORMAT; self$project$app_version <- APP_VERSION
      prj <- self$project
      if (length(prj$sections) == 0) prj$sections <- structure(list(), names = character())
      if (length(prj$actividad$dias) == 0) prj$actividad$dias <- structure(list(), names = character())
      if (length(prj$logros) == 0) prj$logros <- structure(list(), names = character())
      safe_write(self$project_file(dir), function(p) jsonlite::write_json(prj, p, auto_unbox = TRUE, pretty = TRUE, null = "null"))
      if (write_texts) tryCatch(self$write_text_files(), error = function(e) self$log("write_text_files: ", conditionMessage(e)))
      invisible(TRUE)
    },

    touch = function() bump(self$proj_trigger),

    auto_backup = function() {
      dir <- file.path(self$work_dir(), "respaldos")
      pf <- self$project_file()
      if (!file.exists(pf)) return(invisible(NULL))
      today <- format(Sys.Date(), "%Y%m%d")
      if (!any(grepl(paste0("^proyecto_", today), list.files(dir)))) {
        file.copy(pf, file.path(dir, sprintf("proyecto_%s_auto.json", format(Sys.time(), "%Y%m%d_%H%M%S"))))
        self$log("Daily backup created")
      }
    },

    backup_now = function() {
      self$save_project()
      dest <- file.path(self$work_dir(), "respaldos", sprintf("proyecto_%s.json", format(Sys.time(), "%Y%m%d_%H%M%S")))
      file.copy(self$project_file(), dest)
      dest
    },

    # ---------------------------------------------------------------- sections (texts)
    get_text = function(key) self$project$sections[[key]]$text %||% "",
    get_updated = function(key) self$project$sections[[key]]$updated %||% "",
    # count = FALSE when the text was not typed by her (a correction of Claude, an older version)
    set_text = function(key, text, count = TRUE) {
      if (identical(self$get_text(key), text)) return(invisible(FALSE))
      if (count) self$note_activity(palabras = max(0, word_count(text) - self$words(key)), key = key)
      self$project$sections[[key]] <- list(text = text, updated = now_str(), words = word_count(text))
      self$save_project()
      self$touch()
      invisible(TRUE)
    },
    words = function(key) word_count(self$get_text(key)),

    snapshot = function(key, label = "") {
      txt <- self$get_text(key)
      if (!nzchar(trimws(txt))) return(NULL)
      f <- file.path(self$work_dir(), "versiones", sprintf("%s_%s.md", key, format(Sys.time(), "%Y%m%d_%H%M%S")))
      write_utf8(c(if (nzchar(label)) paste0("<!-- ", label, " -->"), txt), f)
      f
    },
    versions = function(key) {
      f <- list.files(file.path(self$work_dir(), "versiones"), pattern = paste0("^", key, "_\\d{8}_\\d{6}\\.md$"), full.names = TRUE)
      rev(sort(f))
    },

    # ---------------------------------------------------------------- activity, parts and logros (1.4.0)
    note_activity = function(palabras = 0, minutos = 0, key = NULL, save = FALSE) {
      d <- hoy_str()
      a <- self$project$actividad %||% list(); dias <- a$dias %||% list()
      x <- dias[[d]] %||% list(palabras = 0, minutos = 0, partes = list())
      x$palabras <- as.numeric(x$palabras %||% 0) + as.numeric(palabras)
      x$minutos <- as.numeric(x$minutos %||% 0) + as.numeric(minutos)
      if (!is.null(key) && nzchar(key)) {
        x$partes <- as.list(unique(c(unlist(x$partes), key)))
        a$ultima <- list(tab = self$tab_of_key(key), key = key, titulo = self$part_title(key), cuando = now_str())
      }
      dias[[d]] <- x; a$dias <- dias
      self$project$actividad <- a
      if (save) self$save_project(write_texts = FALSE)
      bump(self$act_trigger)
      invisible(x)
    },
    today = function() dia_info(self$project$actividad$dias %||% list(), Sys.Date()),
    tab_of_key = function(key) {
      if (startsWith(key, "intro_")) "introduccion" else if (startsWith(key, "cap_")) "capitulos"
      else if (startsWith(key, "concl_")) "conclusion" else ""
    },
    # Parts of the thesis in reading order (images are attached to these keys)
    thesis_parts = function() {
      caps <- self$chapters()
      c(lapply(INTRO_PARTS, function(p) list(key = p$key, titulo = paste0("Introducción: ", sub("^\\d+\\.\\s*", "", p$titulo)), grupo = "Introducción")),
        lapply(seq_along(caps), function(i) list(key = self$chapter_key(caps[[i]]$id),
                                                 titulo = sprintf("Capítulo %d. %s", i, caps[[i]]$titulo %||% ""), grupo = "Capítulos")),
        lapply(Filter(function(p) p$key != "concl_biblio", CONCL_PARTS), function(p)
          list(key = p$key, titulo = paste0("Conclusiones: ", sub("^\\d+\\.\\s*", "", p$titulo)), grupo = "Conclusiones")),
        list(list(key = "anexos", titulo = "Anexos", grupo = "Anexos")))
    },
    part_title = function(key) {
      if (is.null(key) || !nzchar(key)) return("Sin asignar")
      for (p in self$thesis_parts()) if (identical(p$key, key)) return(p$titulo)
      if (identical(key, "concl_biblio")) return("Bibliografía")
      "Parte que ya no existe"
    },
    # New logros since the last check (they are recorded with today's date)
    check_logros = function() {
      have <- self$project$logros %||% list(); nuevos <- list()
      for (l in logros_def(self)) {
        if (!is.null(have[[l$id]])) next
        if (isTRUE(tryCatch(l$check(), error = function(e) FALSE))) {
          have[[l$id]] <- list(fecha = now_str(), titulo = l$titulo, emoji = l$emoji)
          nuevos[[length(nuevos) + 1]] <- l
        }
      }
      if (length(nuevos)) { self$project$logros <- have; self$save_project(write_texts = FALSE) }
      nuevos
    },

    # ---------------------------------------------------------------- ideas
    ideas = function() self$project$ideas %||% list(),
    idea_index = function(id) {
      ids <- vapply(self$ideas(), function(x) x$id %||% "", character(1))
      match(id, ids)
    },
    get_idea = function(id) { i <- self$idea_index(id); if (is.na(i)) NULL else self$project$ideas[[i]] },
    add_idea = function(titulo, descripcion = "", experiencia = "", materias = character(), origen = "usuario") {
      idea <- list(id = new_id("idea"), titulo = titulo, descripcion = descripcion, experiencia = experiencia,
                   materias = as.list(materias), estado = "nueva", origen = origen, created = now_str())
      self$project$ideas <- c(self$ideas(), list(idea))
      self$save_project(); self$touch()
      self$sync_idea(idea$id)
      idea$id
    },
    # Every idea is also an apunte of the library (Mi tesis › Mis ideas y temas), so it can be found
    # and classified like everything else. The user may move it; edits keep it in its place.
    sync_idea = function(id) {
      if (is.null(self$lib)) return(invisible())
      idea <- self$get_idea(id); in_lib <- self$lib$from_feedback(id)
      if (is.null(idea)) { for (ap in in_lib) self$lib$delete(ap); return(invisible()) }
      txt <- trimws(paste0(idea$descripcion %||% "", if (nzchar(idea$experiencia %||% "")) paste0("\n\n**Mi experiencia:** ", idea$experiencia) else ""))
      if (!nzchar(txt)) txt <- "(Idea por desarrollar)"
      tags <- paste(c("idea", if (identical(id, self$project$chosen_idea)) "mi tema"), collapse = ", ")
      if (length(in_lib)) for (ap in in_lib) self$lib$update(ap, titulo = idea$titulo, contenido = txt, etiquetas = tags)
      else self$lib$add(data.frame(categoria = "Mi tesis", tema = "Mis ideas y temas", topico = "Ideas para la tesis", titulo = idea$titulo,
                                   contenido = txt, tipo = "propio", origen = id, etiquetas = tags, stringsAsFactors = FALSE))
    },
    update_idea = function(id, ...) {
      i <- self$idea_index(id); if (is.na(i)) return(invisible(FALSE))
      vals <- list(...)
      for (n in names(vals)) self$project$ideas[[i]][[n]] <- vals[[n]]
      self$save_project(); self$touch()
      if (any(c("titulo", "descripcion", "experiencia") %in% names(vals))) self$sync_idea(id)
      invisible(TRUE)
    },
    delete_idea = function(id) {
      i <- self$idea_index(id); if (is.na(i)) return(invisible(FALSE))
      self$project$ideas[[i]] <- NULL
      if (identical(self$project$chosen_idea, id)) self$project$chosen_idea <- ""
      self$save_project(); self$touch()
      self$sync_idea(id)
      invisible(TRUE)
    },
    choose_idea = function(id) {
      self$project$chosen_idea <- id
      for (i in seq_along(self$project$ideas)) {
        if (identical(self$project$ideas[[i]]$id, id)) self$project$ideas[[i]]$estado <- "elegida"
        else if (identical(self$project$ideas[[i]]$estado, "elegida")) self$project$ideas[[i]]$estado <- "explorando"
      }
      self$save_project(); self$touch()
    },
    chosen = function() { id <- self$project$chosen_idea %||% ""; if (nzchar(id)) self$get_idea(id) else NULL },

    # ---------------------------------------------------------------- outline
    outline = function() self$project$outline,
    chapters = function() self$project$outline$chapters %||% list(),
    set_outline = function(fields, chapters = NULL) {
      for (n in names(fields)) self$project$outline[[n]] <- fields[[n]]
      if (!is.null(chapters)) self$project$outline$chapters <- chapters
      self$save_project(); self$touch()
    },
    outline_text = function() {
      o <- self$outline()
      caps <- self$chapters()
      lab <- c(titulo = "Título tentativo", pregunta = "Pregunta de investigación", hipotesis = "Hipótesis / tesis central",
               objetivo_general = "Objetivo general", objetivos_especificos = "Objetivos específicos",
               justificacion = "Justificación", marco_teorico = "Marco teórico", metodologia = "Metodología y fuentes",
               alcances = "Alcances (lugar, periodo, actores)")
      parts <- vapply(names(lab), function(n) paste0("**", lab[[n]], ":** ", o[[n]] %||% ""), character(1))
      capt <- if (length(caps)) paste0(seq_along(caps), ". ", vapply(caps, function(c) paste0(c$titulo, " — ", c$descripcion %||% ""), character(1)), collapse = "\n") else "(sin capítulos)"
      paste0(paste(parts, collapse = "\n"), "\n**Capítulos:**\n", capt)
    },
    outline_pct = function() {
      o <- self$outline()
      f <- c("titulo", "pregunta", "hipotesis", "objetivo_general", "objetivos_especificos",
             "justificacion", "marco_teorico", "metodologia", "alcances")
      filled <- sum(vapply(f, function(n) nzchar(trimws(o[[n]] %||% "")), logical(1)))
      round(100 * (filled + min(3, length(self$chapters()))) / (length(f) + 3))
    },

    # Short summary sent to Claude with every request
    project_context = function() {
      out <- character()
      t <- self$chosen()
      if (!is.null(t)) out <- c(out, paste0("Tema elegido: ", t$titulo, ". ", t$descripcion %||% ""),
                                if (nzchar(t$experiencia %||% "")) paste0("Experiencia personal relacionada: ", t$experiencia))
      if (self$outline_pct() > 0) out <- c(out, "Bosquejo:", self$outline_text())
      clip_text(paste(out, collapse = "\n"), 6000)
    },

    # ---------------------------------------------------------------- feedback
    feedback_index = function(id) {
      ids <- vapply(self$project$feedback %||% list(), function(x) x$id %||% "", character(1))
      match(id, ids)
    },
    add_feedback = function(fb) {
      self$project$feedback <- c(self$project$feedback %||% list(), list(fb))
      self$write_feedback_md(fb)
      self$save_project(write_texts = FALSE)
      bump(self$fb_trigger)
    },
    delete_feedback = function(id) {
      i <- self$feedback_index(id); if (is.na(i)) return(invisible(FALSE))
      self$project$feedback[[i]] <- NULL
      self$save_project(write_texts = FALSE)
      bump(self$fb_trigger)
    },
    feedback_for = function(keys = NULL, tab = NULL) {
      fb <- self$project$feedback %||% list()
      keep <- vapply(fb, function(x) (is.null(keys) || (x$key %||% "") %in% keys) && (is.null(tab) || identical(x$tab, tab)), logical(1))
      rev(fb[keep])
    },
    write_feedback_md = function(fb) {
      f <- file.path(self$work_dir(), "retroalimentacion", paste0(fb$id, "_", fb$action, ".md"))
      body <- vapply(fb$messages, function(m) paste0("### ", if (m$role == "user") "Pregunta" else "Claude", "\n\n", m$content), character(1))
      tryCatch(write_utf8(c(paste0("# ", fb$title), paste0("*", fmt_fecha(fb$time), " · ", fb$tab, "*"), "", body), f),
               error = function(e) self$log("feedback md: ", conditionMessage(e)))
    },

    # ---------------------------------------------------------------- progress
    part_target = function(parts) sum(vapply(parts, function(p) as.numeric(p$meta %||% 0), numeric(1))),
    parts_words = function(parts) sum(vapply(parts, function(p) self$words(p$key), numeric(1))),
    chapter_key = function(ch_id) paste0("cap_", ch_id),
    chapters_words = function() sum(vapply(self$chapters(), function(c) self$words(self$chapter_key(c$id)), numeric(1))),
    chapters_target = function() max(1, length(self$chapters())) * as.numeric(self$config$chapter_target %||% 4000),

    progress = function() {
      pct <- function(a, b) if (b <= 0) 0 else min(100, round(100 * a / b))
      st <- list(
        claude   = if (self$claude$connected) 100 else 0,
        guia     = if (isTRUE(self$project$guide_read)) 100 else 0,
        ideas    = pct(length(self$ideas()), 3),
        tema     = if (!is.null(self$chosen())) 100 else 0,
        bosquejo = self$outline_pct(),
        intro    = pct(self$parts_words(INTRO_PARTS), self$part_target(INTRO_PARTS)),
        caps     = if (length(self$chapters())) pct(self$chapters_words(), self$chapters_target()) else 0,
        concl    = pct(self$parts_words(CONCL_PARTS), self$part_target(CONCL_PARTS))
      )
      w <- c(claude = 3, guia = 4, ideas = 8, tema = 8, bosquejo = 15, intro = 15, caps = 35, concl = 12)
      overall <- round(sum(unlist(st)[names(w)] * w) / sum(w))
      nxt <- "¡Felicidades! Revise y exporte su tesis."
      for (r in RUTA) if (st[[r$key]] < 100) { nxt <- paste0("Siguiente: ", r$titulo); break }
      list(steps = st, overall = overall, next_step = nxt)
    },

    # ---------------------------------------------------------------- export
    write_text_files = function() {
      dir <- file.path(self$work_dir(), "textos")
      parts_md <- function(parts) paste(vapply(parts, function(p)
        paste0("## ", p$titulo, "\n\n", self$get_text(p$key)), character(1)), collapse = "\n\n")
      write_utf8(c("# Bosquejo", "", self$outline_text()), file.path(dir, "00_bosquejo.md"))
      write_utf8(c("# Introducción", "", parts_md(INTRO_PARTS)), file.path(dir, "01_introduccion.md"))
      caps <- self$chapters()
      old <- list.files(dir, pattern = "^02_capitulo_.*\\.md$", full.names = TRUE)
      keep <- character()
      for (i in seq_along(caps)) {
        f <- file.path(dir, sprintf("02_capitulo_%02d.md", i)); keep <- c(keep, f)
        write_utf8(c(sprintf("# Capítulo %d. %s", i, caps[[i]]$titulo), "", self$get_text(self$chapter_key(caps[[i]]$id))), f)
      }
      unlink(setdiff(old, keep))
      write_utf8(c("# Conclusiones", "", parts_md(CONCL_PARTS)), file.path(dir, "03_conclusiones.md"))
      ideas <- self$ideas()
      write_utf8(c("# Mis ideas", "", vapply(ideas, function(x)
        paste0("## ", x$titulo, if (identical(x$id, self$project$chosen_idea)) " ⭐ (mi tema)" else "", "\n\n",
               x$descripcion %||% "", "\n\n*Experiencia:* ", x$experiencia %||% ""), character(1))),
        file.path(dir, "ideas.md"))
    },

    # Full thesis as Markdown (used for .md, .html and .docx)
    thesis_markdown = function() {
      cfg <- self$config; o <- self$outline(); caps <- self$chapters()
      title <- if (nzchar(o$titulo %||% "")) o$titulo else "(Título de la tesis)"
      figs <- if (!is.null(self$img)) self$img$numbered() else NULL
      fig_md <- function(key) if (is.null(figs)) "" else self$img$figures_md(key, figs)
      parts_md <- function(parts) paste(vapply(parts, function(p) {
        t <- self$get_text(p$key); f <- fig_md(p$key)
        if (!nzchar(trimws(t)) && !nzchar(f)) return("")
        paste0("### ", sub("^\\d+\\.\\s*", "", p$titulo), "\n\n", t, if (nzchar(f)) paste0("\n\n", f) else "")
      }, character(1)), collapse = "\n\n")
      cap_md <- if (length(caps)) paste(vapply(seq_along(caps), function(i) {
        k <- self$chapter_key(caps[[i]]$id); f <- fig_md(k)
        paste0("## Capítulo ", i, ". ", caps[[i]]$titulo, "\n\n", self$get_text(k), if (nzchar(f)) paste0("\n\n", f) else "")
      }, character(1)), collapse = "\n\n") else ""
      nfig <- if (is.null(figs)) figs else figs[!is.na(figs$numero), , drop = FALSE]
      indice_fig <- if (!is.null(nfig) && nrow(nfig)) paste0("## Índice de figuras\n\n",
        paste(sprintf("Figura %d. %s", nfig$numero, nfig$pie), collapse = "\n\n"), "\n\n") else ""
      anexos <- fig_md("anexos")
      concl_parts <- Filter(function(p) p$key != "concl_biblio", CONCL_PARTS)
      paste0(
        "# ", title, "\n\n",
        "**Tesis para obtener el título de ", cfg$titulo_grado, "**\n\n",
        cfg$universidad, "\n\n",
        if (nzchar(cfg$author_name %||% "")) paste0("Presenta: **", cfg$author_name, "**\n\n") else "",
        format(Sys.Date(), "%Y"), "\n\n---\n\n",
        indice_fig,
        "## Introducción\n\n", parts_md(INTRO_PARTS), "\n\n",
        cap_md, "\n\n",
        "## Conclusiones\n\n", parts_md(concl_parts), "\n\n",
        "## Bibliografía\n\n", self$get_text("concl_biblio"), "\n",
        if (nzchar(anexos)) paste0("\n## Anexos: imágenes\n\n", anexos, "\n") else ""
      )
    },

    export_files = function() {
      dir <- file.path(self$work_dir(), "exportar")
      stamp <- format(Sys.time(), "%Y%m%d_%H%M")
      md <- self$thesis_markdown()
      f_md <- file.path(dir, paste0("Mi_tesis_", stamp, ".md"))
      write_utf8(md, f_md)
      f_html <- file.path(dir, paste0("Mi_tesis_", stamp, ".html"))
      write_utf8(thesis_html(md, self$outline()$titulo %||% "Mi tesis"), f_html)
      ratio <- function(file) {
        r <- if (!is.null(self$img)) self$img$rows[self$img$rows$archivo == file, , drop = FALSE] else NULL
        a <- suppressWarnings(as.numeric(r$ancho[1])); h <- suppressWarnings(as.numeric(r$alto[1]))
        if (length(a) && !is.na(a) && !is.na(h) && a > 0) h / a else 0.75
      }
      f_docx <- tryCatch(export_docx(md, file.path(dir, paste0("Mi_tesis_", stamp, ".docx")), base_dir = dir, ratio_fun = ratio), error = function(e) {
        self$log("docx export: ", conditionMessage(e)); NULL })
      Filter(Negate(is.null), list(md = f_md, html = f_html, docx = f_docx))
    },

    print = function() {
      cat("Work folder:", self$work_dir(), "\n")
      cat("Ideas:", length(self$ideas()), " · Chapters:", length(self$chapters()),
          " · Claude key:", self$claude$masked_key(), if (self$claude$mock) "(MOCK)" else "", "\n")
    }
  )
)

# Printable HTML page for the full thesis
thesis_html <- function(md, title) {
  body <- as.character(shiny::markdown(md))
  paste0('<!doctype html><html lang="es"><head><meta charset="utf-8"><title>', htmltools::htmlEscape(title), '</title>',
         '<style>body{font-family:"Times New Roman",Georgia,serif;max-width:800px;margin:40px auto;padding:0 24px;',
         'font-size:13pt;line-height:1.6;color:#222} h1{text-align:center;font-size:24pt;margin-top:120px}',
         'h2{page-break-before:always;font-size:18pt;border-bottom:1px solid #999;padding-bottom:4px}',
         'h3{font-size:14pt} p{text-align:justify} hr{display:none} img{display:block;max-width:100%;max-height:520px;margin:18px auto 6px}</style></head><body>', body, '</body></html>')
}

# Word file with the officer package (optional). Simple Markdown: #, ##, ###, paragraphs, lists, **bold**
export_docx <- function(md, path, base_dir = dirname(path), ratio_fun = function(f) 0.75) {
  if (!requireNamespace("officer", quietly = TRUE)) return(NULL)
  doc <- officer::read_docx()
  lines <- strsplit(md, "\n", fixed = TRUE)[[1]]
  para <- character()
  flush <- function() {
    if (length(para)) {
      txt <- gsub("\\*(.*?)\\*", "\\1", gsub("\\*\\*(.*?)\\*\\*", "\\1", paste(para, collapse = " ")))
      doc <<- officer::body_add_par(doc, txt, style = "Normal")
      para <<- character()
    }
  }
  first_h2 <- TRUE
  for (ln in lines) {
    if (grepl("^!\\[.*\\]\\(.*\\)\\s*$", ln)) {
      flush()
      src <- sub("^!\\[.*\\]\\((.*)\\)\\s*$", "\\1", ln)
      f <- file.path(base_dir, src)
      if (file.exists(f) && tolower(tools::file_ext(f)) %in% c("png", "jpg", "jpeg", "gif")) {
        r <- ratio_fun(basename(f)); w <- 6; h <- w * r
        if (h > 7.5) { h <- 7.5; w <- h / r }
        doc <- tryCatch(officer::body_add_img(doc, src = normalizePath(f), width = w, height = h), error = function(e) doc)
      }
    }
    else if (grepl("^# ", ln)) { flush(); doc <- officer::body_add_par(doc, sub("^# ", "", ln), style = "heading 1") }
    else if (grepl("^## ", ln)) {
      flush()
      if (!first_h2) doc <- officer::body_add_break(doc)
      first_h2 <- FALSE
      doc <- officer::body_add_par(doc, sub("^## ", "", ln), style = "heading 2")
    }
    else if (grepl("^### ", ln)) { flush(); doc <- officer::body_add_par(doc, sub("^### ", "", ln), style = "heading 3") }
    else if (grepl("^\\s*([-*]|\\d+\\.)\\s+", ln)) { flush(); doc <- officer::body_add_par(doc, gsub("\\*\\*(.*?)\\*\\*", "\\1", sub("^\\s*[-*]\\s+", "• ", ln)), style = "Normal") }
    else if (grepl("^---\\s*$", ln)) { flush(); doc <- officer::body_add_break(doc) }
    else if (!nzchar(trimws(ln))) flush()
    else para <- c(para, ln)
  }
  flush()
  print(doc, target = path)
  path
}
