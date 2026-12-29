# R/api_manager.R
#
# One shared APIManager R6 instance is created per session (see global.R) and
# passed into every module's server function. It centralizes:
#   - Claude LLM config + call_claude()
#   - BigQuery connection + generic bq_query()/bq_execute() + per-suite table
#     helpers (contacts, communications, funding)
#   - SMTP connection state + send_email()
#
# Plus generic helpers (%||%, safe_sql_escape) and the Funding Programmes
# text-format parser/prompt-builder/taxonomy-cascade helpers (ported from
# utils_funding_common.R, unchanged apart from now reading BigQuery via the
# shared api_manager$bq_query() instead of their own connection).

# ---------------------------------------------------------------------------
# Generic helpers
# ---------------------------------------------------------------------------

# x when it has a value, else y. NULL, a single NA and a single "" count as "no value" (also inside a one-element list).
# Never compares a function, list-of-lists or other non-simple value with "" (that raised "comparison (==) is possible
# only for atomic and list types" and stopped every infographic from being drawn).
`%||%` <- function(x, y) {
  if (is.null(x)) return(y)
  if (length(x) == 1) {
    v <- if (is.list(x)) x[[1]] else x
    if (is.atomic(v) && length(v) == 1 && (is.na(v) || identical(as.character(v), ""))) return(y)
  }
  x
}

# BigQuery (GoogleSQL) string literals escape with a backslash, not ''
safe_sql_escape <- function(x) gsub("'", "\\'", gsub("\\", "\\\\", x, fixed = TRUE), fixed = TRUE)

# ---- Gantt to Tickets suite helpers ----

safe_string <- function(x) if (is.null(x) || is.na(x)) "" else as.character(x)

parse_email <- function(assignee) {
  if (grepl("<.*@.*>", assignee)) return(gsub(".*<(.*)>.*", "\\1", assignee))
  assignee
}

is_valid_email <- function(email) grepl("@", email) && grepl("\\.", email)

replace_placeholders <- function(template, data_row) {
  result <- template
  for (col in names(data_row)) {
    placeholder <- paste0("{", col, "}")
    value <- ifelse(is.na(data_row[[col]]), "", as.character(data_row[[col]]))
    result <- gsub(placeholder, value, result, fixed = TRUE)
  }
  result
}

# ---- Project Application suite helpers ----

count_words <- function(text) {
  if (is.null(text) || nchar(trimws(text %||% "")) == 0) return(0)
  length(strsplit(trimws(text), "\\s+")[[1]])
}

format_word_count <- function(text, limit) {
  n <- count_words(text)
  paste("Words:", n, "/", limit, "| Remaining:", limit - n)
}

# Lightweight preview of an uploaded reference file - not sent to any LLM
# (neither diagram module actually forwards file contents to the API; this
# purely powers the "Select File" info box already present in both UIs).
preview_uploaded_file <- function(file_path, file_name) {
  ext <- tolower(tools::file_ext(file_name))
  size_kb <- round(file.info(file_path)$size / 1024, 1)
  if (ext %in% c("jpg", "jpeg", "png", "gif", "webp")) {
    sprintf("Image loaded: %s (%s KB)", file_name, size_kb)
  } else if (ext == "csv") {
    tryCatch({
      d <- read.csv(file_path)
      sprintf("CSV loaded: %s (%d rows x %d cols)", file_name, nrow(d), ncol(d))
    }, error = function(e) sprintf("CSV loaded: %s (could not preview: %s)", file_name, e$message))
  } else {
    sprintf("File loaded: %s (%s KB, %s)", file_name, size_kb, toupper(ext))
  }
}

create_status_ui <- function(success = TRUE, message = "") {
  if (success) div(class = "save-status-success", icon("check-circle"), message)
  else div(class = "save-status-error", icon("exclamation-circle"), message)
}

# ---- Audio Transcription suite helper ----
# Volume roots for shinyFiles-based native file/directory browsing. This
# suite is designed for local/desktop execution (see README) where the
# Shiny process has direct filesystem access matching the host OS.
get_volume_roots <- function() {
  if (.Platform$OS.type == "windows") {
    volumes <- c("C:" = "C:/", "D:" = "D:/", "E:" = "E:/", "Home" = fs::path_home())
    volumes <- volumes[sapply(volumes, dir.exists)]
  } else {
    volumes <- c(
      "Home" = fs::path_home(), "Root" = "/",
      "Documents" = path.expand("~/Documents"), "Desktop" = path.expand("~/Desktop"),
      "Downloads" = path.expand("~/Downloads")
    )
    volumes <- volumes[sapply(volumes, dir.exists)]
  }
  volumes
}

# ---- Receipt Processor suite helpers ----
# (get_folder_volumes is distinct from get_volume_roots above - it additionally
# merges shinyFiles::getVolumes()' auto-detected system volumes, as the source
# app did; kept separate rather than forcing both suites onto one function.)

encode_file <- function(file_path) {
  file_content <- readBin(file_path, "raw", file.info(file_path)$size)
  base64enc::base64encode(file_content)
}

get_media_type <- function(filename) {
  ext <- tolower(tools::file_ext(filename))
  if (ext %in% c("jpg", "jpeg")) "image/jpeg"
  else if (ext == "pdf") "application/pdf"
  else "image/jpeg"
}

create_safe_filename <- function(text, max_length = NULL) {
  safe_text <- gsub("[^a-zA-Z0-9 ]", "", text)
  safe_text <- gsub("\\s+", "_", safe_text)
  safe_text <- trimws(safe_text)
  if (!is.null(max_length) && nchar(safe_text) > max_length) safe_text <- substr(safe_text, 1, max_length)
  safe_text
}

create_renamed_filename <- function(provider, description, date, amount, original_ext) {
  provider_clean <- create_safe_filename(provider, max_length = 50)
  if (provider_clean == "" || provider_clean == "N_A") provider_clean <- "Unknown"

  desc_clean <- create_safe_filename(description, max_length = 40)
  if (desc_clean == "" || desc_clean == "N_A") desc_clean <- "NoDescription"

  date_formatted <- gsub("-", "", date)
  if (nchar(date_formatted) != 8 || date_formatted == "N_A") date_formatted <- format(Sys.Date(), "%Y%m%d")

  amount_formatted <- sprintf("%.2f", amount)

  paste0(provider_clean, "_", desc_clean, "_", date_formatted, "_", amount_formatted, original_ext)
}

get_folder_volumes <- function() {
  # Only drives that are really there, and each one once. Listing D: and E: when the PC has neither, and then
  # adding shinyFiles::getVolumes() which returns C: again, left duplicates and dead entries in the list; every
  # start-up printed "data length [5] is not a sub-multiple or multiple of the number of rows [3]" from inside
  # shinyFiles and the folder pickers could misbehave (owner's log, every run, 18 Dec 2026).
  # suppressWarnings as well as tryCatch: the "data length [5] is not a sub-multiple ..." warning is raised
  # INSIDE this call (its own matrix(volumes_info[-1], ...)), so filtering our own drive list afterwards never
  # silenced it. Nothing here needs the warning; a drive we cannot read is dropped below anyway.
  auto <- suppressWarnings(tryCatch(shinyFiles::getVolumes()(), error = function(e) character(0)))
  if (.Platform$OS.type == "windows") {
    drives <- c("C:" = "C:/", "D:" = "D:/", "E:" = "E:/")
    drives <- drives[vapply(drives, function(d) isTRUE(tryCatch(dir.exists(d), error = function(e) FALSE)), TRUE)]
    volumes <- c(drives, Home = fs::path_home(), auto)
  } else {
    volumes <- c(Root = "/", Home = fs::path_home(), auto)
  }
  volumes <- volumes[nzchar(names(volumes) %||% "") & nzchar(volumes)]
  volumes <- volumes[!duplicated(normalizePath(volumes, winslash = "/", mustWork = FALSE))]
  volumes <- volumes[!duplicated(names(volumes))]
  volumes
}

# ---- Visual Media suite helpers ----

cm_to_inches <- function(cm) cm / 2.54
inches_to_cm <- function(inches) inches * 2.54

calculate_width <- function(height, aspect_ratio, unit = "cm") {
  ratio_parts <- as.numeric(strsplit(aspect_ratio, ":")[[1]])
  width <- height * (ratio_parts[1] / ratio_parts[2])
  round(width, 2)
}

get_dalle_size <- function(aspect_ratio, model) {
  if (model == "dall-e-3") {
    size_map <- list("1:1" = "1024x1024", "4:3" = "1024x1024", "3:4" = "1024x1024",
                      "16:9" = "1792x1024", "9:16" = "1024x1792")
  } else {
    size_map <- list("1:1" = "1024x1024", "4:3" = "1024x1024", "3:4" = "1024x1024",
                      "16:9" = "1024x1024", "9:16" = "1024x1024")
  }
  size_map[[aspect_ratio]] %||% "1024x1024"
}

enhance_prompt <- function(description, style) {
  if (style == "art") {
    prefix <- "Create an artistic illustration of: "
    suffix <- ". Style: digital art, vibrant colors, creative composition, artistic interpretation."
  } else if (style == "photo") {
    prefix <- "Create a photorealistic photograph of: "
    suffix <- ". Style: high-resolution photography, natural lighting, sharp focus, professional quality."
  } else {
    prefix <- ""; suffix <- ""
  }
  paste0(prefix, description, suffix)
}

# Extracts up to n of the most dominant colors from an image as hex strings
# (used by the Image to PDF tab's page-gap-fill color picker).
get_top_colors <- function(file_path, n = 5) {
  tryCatch({
    img <- magick::image_read(file_path)
    if (length(img) > 1) img <- img[1]
    img <- magick::image_background(img, "white", flatten = TRUE)
    img_small <- magick::image_resize(img, "300x300>")
    img_quant <- magick::image_quantize(img_small, max = n, colorspace = "srgb")

    raster_mat <- if (exists("save_raster", mode = "function")) save_raster(img_quant) else grDevices::as.raster(img_quant)
    colors <- as.vector(raster_mat)
    color_counts <- sort(table(colors), decreasing = TRUE)

    if (length(color_counts) == 0) return(character(0))
    top_n <- min(n, length(color_counts))
    names(color_counts)[1:top_n]
  }, error = function(e) character(0))
}

# ---------------------------------------------------------------------------
# APIManager
# ---------------------------------------------------------------------------

# Model ids Anthropic has retired (for example claude-sonnet-4-5, retired 2026-11-30) are moved to the current model of
# the same family, so a model saved in a setting, a config file or an environment variable keeps working.
.live_model_said <- new.env()
live_claude_model <- function(m) {
  v <- trimws(as.character(m %||% ""))
  if (!length(v) || !nzchar(v[1])) return("claude-sonnet-5-5")
  v <- v[1]
  if (grepl("^claude-([0-9]|(sonnet|opus|haiku)-[1-4]([^0-9]|$))", v)) {
    to <- if (grepl("opus", v)) "claude-opus-5-5" else if (grepl("haiku", v)) "claude-haiku-5-5" else "claude-sonnet-5-5"
    if (is.null(.live_model_said[[v]])) { .live_model_said[[v]] <- TRUE   # 1.4.44: say once where a retired id came in
      cat(sprintf("[Claude] %s is retired; using %s instead. It came from: %s\n", v, to, paste(utils::head(vapply(sys.calls(), function(x) deparse(x[[1]])[1], ""), 6), collapse = " > "))) }
    return(to)
  }
  v
}


APIManager <- R6::R6Class("APIManager",
  public = list(

    # ---- Claude -------------------------------------------------------
    claude_api_key = NULL,
    claude_model = "claude-sonnet-5-5",
    # How long to wait for an answer from Claude. 600 s, as the other two managers (owner, 19 Dec 2026); it was
    # 120 s here and every one of the 68 call sites used that default, so long answers were cut off.
    claude_timeout = 600,
    claude_authenticated = FALSE,
    claude_tested = NA,            # NA = key not tested yet, TRUE/FALSE = result of the last live test (sidebar light)

    # ---- OpenAI (Project Application suite only) -------------------------------------------------------
    openai_api_key = NULL,
    openai_model = "gpt-4",
    openai_authenticated = FALSE,

    # ---- BigQuery -------------------------------------------------------
    bq_project_id = "atera-2",
    bq_dataset_id = "business_strategy",
    bq_table_contacts = "business_contacts",
    bq_table_communications = "contact_communications",
    bq_table_funding = "funding_programmes",
    bq_table_bm_canvas = "business_model_canvas",
    bq_table_de_canvas = "disciplined_entrepreneurship_canvas",
    bq_table_de_roadmap = "disciplined_entrepreneurship_roadmap",
    bq_table_gantt_tasks = "gantt_tasks",
    bq_full_table_contacts = NULL,
    bq_full_table_communications = NULL,
    bq_full_table_funding = NULL,
    bq_full_table_bm_canvas = NULL,
    bq_full_table_de_canvas = NULL,
    bq_full_table_de_roadmap = NULL,
    bq_full_table_gantt_tasks = NULL,
    bq_credentials_path = NULL,
    bq_authenticated = FALSE,
    # On-demand table loading: one "unit" per BigQuery-backed tab group (see R/utils_tables.R)
    bq_units_opened = list(),        # unit -> TRUE once the user opened that tab group this session
    bq_units_ready  = list(),        # unit -> TRUE once its tables are verified
    bq_time_zone_ready = list(),     # table key -> TRUE once its time_zone column is confirmed (funding)
    bq_unit_status  = list(),        # unit -> list(label, state, detail, at, since) shown in the sidebar TABLES box
    bq_unit_check_secs = list(),     # unit -> seconds the table check took
    status_hook = NULL,              # function() pushing bq_unit_status to the browser (set by tables_wire)
    cred_status = list(),            # start-up key auto-load result (see R/utils_local_creds.R)

    # ---- SMTP (Communications suite) -------------------------------------------------------
    smtp_host = "smtpout.secureserver.net",
    smtp_port = "465",
    smtp_username = NULL,
    smtp_password = NULL,
    smtp_tested = FALSE,
    smtp_connected = FALSE,

    # ---- Trello / Jira / Gantt-SMTP (Gantt to Tickets suite) -------------------------------------------------------
    # NOTE: this suite has its OWN email plumbing (gantt_smtp_config / gantt_email_connected /
    # send_gantt_email(), curl-based like Communications) deliberately kept separate from the smtp_* fields
    # above (curl-based, used by Communications) - same concept, different provider/shape,
    # so they must not share fields.
    trello_key = NULL,
    trello_token = NULL,
    trello_board_id = NULL,
    trello_connected = FALSE,

    jira_url = NULL,
    jira_email = NULL,
    jira_token = NULL,
    jira_project_key = NULL,
    jira_connected = FALSE,

    gantt_smtp_config = list(),
    gantt_email_connected = FALSE,

    gantt_data = NULL,                    # uploaded Gantt/task data.frame
    gantt_contacts_data = NULL,           # Country/City/Organization/Full_Name/LinkedIn/Email/Phone/Date_Added
    gantt_contacts_file = "contacts_database.xlsx",
    state_trigger_gantt = NULL,           # reactiveVal(0) - review_edit/email_send/manage_contacts/email_contacts depend on this
    dpet = NULL,                          # this session's DaysPlanningExerciseTravel manager (R/suite_dpet.R)
    gantt_time_zone = NULL,               # zone chosen in Gantt > Review & Edit, reused for Submit to Boards history rows

    # ---- Slack (Online Collaboration group) - token kept in memory only, never printed or logged ----------------
    slack_state = NULL,                   # reactiveVal: list(ok, team, bot_user, url, scopes...)
    slack_token = NULL,
    slack_users = NULL,                   # named vector: user id -> display name
    slack_log = NULL,                     # reactiveVal: character vector, newest first

    # ---- Whisper / ChatGPT (Audio Transcription suite) -------------------------------------------------------
    # NOTE: kept separate from api_manager$openai_api_key (Project Application) and from
    # each other, matching this suite's own source design - a user may reasonably want a
    # different/restricted-scope key for audio transcription vs. text analysis vs. other suites.
    whisper_api_key = "",
    whisper_model = "whisper-1",
    whisper_language = "",
    chatgpt_api_key = "",
    chatgpt_model = "gpt-4o-mini",
    chatgpt_temperature = 0.7,
    chatgpt_max_tokens = 1800,
    transcriptions = NULL,                 # data.frame log: timestamp/filename/word_count/processing_time/file_size
    state_trigger_audio = NULL,            # reactiveVal(0) - Analytics Dashboard depends on this

    # ---- Receipt Processor (OpenAI Vision) -------------------------------------------------------
    # NOTE: kept separate from openai_api_key/whisper_api_key/chatgpt_api_key for the same reason
    # as the other suites - a user may reasonably use a different/restricted key here.
    receipt_api_key = "",
    receipt_folder = "receipts",
    receipt_excel_filename = "receipt_data.xlsx",

    # ---- Visual Media (DALL-E image generation + ChatGPT text enrichment) -------------------------------------------------------
    # Uses the SAME shared api_manager$openai_api_key / call_openai() as
    # Project Application (per explicit user decision) - no separate key here.
    generated_images = NULL,               # data.frame log: timestamp/prompt/model/size/filepath
    pending_prompt_visual_media = NULL,     # reactiveVal("") - Image Generation -> Further Context handoff

    # ---- Shared reactive state -------------------------------------------------------
    state_trigger_contacts = NULL,   # reactiveVal(0) - Explore Contacts / Customise Comm depend on this
    state_trigger_funding = NULL,    # reactiveVal(0) - Funding taxonomy dropdowns depend on this
    state_trigger_canvas = NULL,     # reactiveVal(0) - Strategy Canvases taxonomy dropdowns depend on this
    pending_bulk_text_funding = NULL,# reactiveVal("") - Generate Programme -> Bulk Import handoff

    selected_contact = NULL,         # reactiveVal(NULL) - shared between Explore Contacts & Customise Comm
    selected_contact_email = NULL,   # reactiveVal(NULL)
    recent_messages = NULL,          # reactiveVal(NULL)
    communication_summary = NULL,    # reactiveVal(NULL)
    generated_message = NULL,        # reactiveVal(NULL)
    pending_email_subject = NULL,    # reactiveVal("") - Customise Comm -> Send Email handoff

    contacts_cache = NULL,           # plain data.frame cache (not reactive - modules wrap in reactiveVal via trigger)
    communications_cache = NULL,
    funding_taxonomy_cache = NULL,
    canvas_taxonomy_cache = NULL,    # distinct business_area/project/business_focus from the BM Canvas table

    initialize = function() {
      self$state_trigger_contacts <- shiny::reactiveVal(0)
      self$state_trigger_funding <- shiny::reactiveVal(0)
      self$state_trigger_canvas <- shiny::reactiveVal(0)
      self$state_trigger_gantt <- shiny::reactiveVal(0)
      self$state_trigger_audio <- shiny::reactiveVal(0)
      self$slack_state <- shiny::reactiveVal(list(ok = FALSE))
      self$slack_log <- shiny::reactiveVal(character())
      self$pending_bulk_text_funding <- shiny::reactiveVal("")

      self$selected_contact <- shiny::reactiveVal(NULL)
      self$selected_contact_email <- shiny::reactiveVal(NULL)
      self$recent_messages <- shiny::reactiveVal(NULL)
      self$communication_summary <- shiny::reactiveVal(NULL)
      self$generated_message <- shiny::reactiveVal(NULL)
      self$pending_email_subject <- shiny::reactiveVal("")

      self$recompute_full_table_ids()
      self$gantt_contacts_data <- self$empty_gantt_contacts_df()
      if (file.exists(self$gantt_contacts_file)) {
        tryCatch({
          self$gantt_contacts_data <- readxl::read_excel(self$gantt_contacts_file)
        }, error = function(e) NULL)
      }
      self$transcriptions <- self$empty_transcriptions_df()
      self$init_receipt_storage()
      self$generated_images <- self$empty_generated_images_df()
      self$pending_prompt_visual_media <- shiny::reactiveVal("")
      invisible(self)
    },

    recompute_full_table_ids = function() {
      self$bq_full_table_contacts <- paste0(self$bq_project_id, ".", self$bq_dataset_id, ".", self$bq_table_contacts)
      self$bq_full_table_communications <- paste0(self$bq_project_id, ".", self$bq_dataset_id, ".", self$bq_table_communications)
      self$bq_full_table_funding <- paste0(self$bq_project_id, ".", self$bq_dataset_id, ".", self$bq_table_funding)
      self$bq_full_table_bm_canvas <- paste0(self$bq_project_id, ".", self$bq_dataset_id, ".", self$bq_table_bm_canvas)
      self$bq_full_table_de_canvas <- paste0(self$bq_project_id, ".", self$bq_dataset_id, ".", self$bq_table_de_canvas)
      self$bq_full_table_de_roadmap <- paste0(self$bq_project_id, ".", self$bq_dataset_id, ".", self$bq_table_de_roadmap)
      self$bq_full_table_gantt_tasks <- paste0(self$bq_project_id, ".", self$bq_dataset_id, ".", self$bq_table_gantt_tasks)
    },

    # =====================================================================
    # CLAUDE
    # =====================================================================

    save_claude_config = function(api_key, model) {
      self$claude_api_key <- trimws(api_key)
      self$claude_model <- live_claude_model(model)
      self$claude_authenticated <- nchar(self$claude_api_key) > 0
      self$claude_tested <- NA
      invisible(self$claude_authenticated)
    },

    # Returns list(text=, stop_reason=, truncated=). Modules pass an optional
    # progress_callback(msg) for a live status line during long calls.
    # No length limit set by the app: at least 16,000 output tokens per part, and an answer stopped by the limit is
    # continued automatically (up to 3 times) and joined. truncated = still unfinished after that.
    # Content options of the tab (R/hub_content.R): rules added, web search on for sources, reply blocks cut off.
    hub_session = NULL,
    call_claude = function(prompt, progress_callback = NULL, max_tokens = 3000, system = NULL, timeout = NULL, hub = TRUE, attachments = NULL) {
      if (exists("hub_progress_open", mode = "function")) { pg <- hub_progress_open(self$hub_session, progress_callback); on.exit(pg$close(), add = TRUE); progress_callback <- pg$cb }   # 1.4.52
      ho <- if (isTRUE(hub) && is.function(get0("hub_active_opts", mode = "function"))) tryCatch(hub_active_opts(self$hub_session), error = function(e) NULL) else NULL
      tools <- NULL
      if (!is.null(ho)) {
        prompt <- paste0(prompt, hub_rules_text(ho$latex, ho$sources, ho$kind, isTRUE(ho$explain), ho$n_src %||% 2L))
        if (isTRUE(ho$sources)) tools <- list(list(type = "web_search_20250305", name = "web_search", max_uses = as.integer(min(8L, 1L + hub_nsrc_value(ho$n_src)))))
      }
      r <- self$call_claude_base(prompt, progress_callback, max_tokens, system, timeout, tools = tools, attachments = attachments)
      if (!is.null(ho)) {
        ws <- list(list(type = "web_search_20250305", name = "web_search", max_uses = 8L))
        more <- function(p, search) { q <- self$call_claude_base(p, progress_callback, 6000, NULL, timeout, tools = if (isTRUE(search)) ws else NULL); structure(q$text, claude_search_urls = q$search_urls) }
        pr <- hub_process_reply(r$text, ho, progress = progress_callback, more = more, search_urls = r$search_urls)
        hub_extras_notice(pr, ho)
        r$text <- pr$body; r$sources <- pr$sources; r$formulas <- pr$formulas; r$explanation <- pr$explanation
      }
      r
    },

    call_claude_base = function(prompt, progress_callback = NULL, max_tokens = 3000, system = NULL, timeout = NULL, tools = NULL, attachments = NULL) {
      if (is.null(timeout)) timeout <- self$claude_timeout %||% 600
      text <- ""; last <- NULL; continued <- 0L; found <- data.frame(url = character(0), title = character(0))
      for (round in seq_len(CLAUDE_AUTO_CONTINUE + 1L)) {   # 1.4.53: one call; "Continue generation" is a button
        first <- if (length(attachments)) c(attachments, list(list(type = "text", text = prompt))) else prompt
        msgs <- list(list(role = "user", content = first))
        if (nzchar(text)) {
          continued <- continued + 1L
          if (!is.null(progress_callback)) progress_callback(sprintf("The answer was cut off at %d characters - asking Claude to continue (part %d)...", nchar(text), continued + 1L))
          msgs <- c(msgs, list(list(role = "assistant", content = sub("\\s+$", "", text)), list(role = "user", content = claude_continue_prompt(text))))
        }
        res <- self$call_claude_once(prompt, progress_callback, max(max_tokens, 16000), system, max(timeout, 600), messages = msgs,
                                     tools = if (nzchar(text)) NULL else tools)
        text <- if (nzchar(text)) claude_join_continuation(text, res$text) else res$text
        if (is.data.frame(res$search_urls)) found <- rbind(found, res$search_urls)
        last <- res
        if (!identical(res$stop_reason, "max_tokens")) break
      }
      list(text = text, stop_reason = last$stop_reason, truncated = identical(last$stop_reason, "max_tokens"), continued = continued, search_urls = found)
    },

    call_claude_once = function(prompt, progress_callback = NULL, max_tokens = 3000, system = NULL, timeout = NULL, messages = NULL, tools = NULL) {
      if (exists("hub_call_guard", mode = "function")) hub_call_guard()   # 1.4.53: one call per diagram
      if (is.null(timeout)) timeout <- self$claude_timeout %||% 600
      if (is.null(self$claude_api_key) || nchar(self$claude_api_key) == 0) {
        stop("Claude API key not configured - set it in API Settings > Claude API Config")
      }
      if (!is.null(progress_callback)) progress_callback("Contacting Claude API...")

      body_list <- list(
        model = live_claude_model(if (exists("hub_model_for")) hub_model_for(self$hub_session, self$claude_model) else self$claude_model),   # 1.4.44: never a retired id   # 1.4.21
        max_tokens = max_tokens,
        messages = if (is.null(messages)) list(list(role = "user", content = prompt)) else messages
      )
      if (!is.null(system)) body_list$system <- system
      if (length(tools)) body_list$tools <- tools
      eff <- if (exists("hub_effort_for")) hub_effort_for(self$hub_session) else ""   # 1.4.22
      if (nzchar(eff)) body_list$output_config <- list(effort = eff)
      cat(sprintf("[Claude] model=%s | effort=%s\n", body_list$model, if (nzchar(eff)) eff else "default (high)"))

      # retried on overload / rate limit / dropped connection (2, 6 and 15 s), like the Knowledge client
      xf <- if (exists("hub_req_begin", mode = "function")) hub_req_begin("Claude") else NULL   # 1.4.54: count + Stop
      end_state <- "error"; on.exit(if (exists("hub_req_end", mode = "function")) hub_req_end(end_state), add = TRUE)
      for (attempt in 1:4) {
        response <- tryCatch(httr::POST(
          url = "https://api.anthropic.com/v1/messages",
          httr::add_headers(
            "x-api-key" = self$claude_api_key,
            "anthropic-version" = "2023-06-01",
            "content-type" = "application/json"
          ),
          body = jsonlite::toJSON(body_list, auto_unbox = TRUE),
          encode = "json",
          httr::timeout(timeout), if (is.function(xf)) httr::config(noprogress = FALSE, xferinfofunction = xf)
        ), error = function(e) e)
        if (exists("hub_req_stopped", mode = "function") && hub_req_stopped()) stop(HUB_STOPPED_MSG, call. = FALSE)
        retry <- inherits(response, "error") || httr::status_code(response) %in% c(429, 500, 502, 503, 504, 529)
        if (!retry || attempt == 4) break
        if (!is.null(progress_callback)) progress_callback(sprintf("Claude is busy - trying again (%d of 3)...", attempt))
        Sys.sleep(c(2, 6, 15)[attempt])
      }
      if (inherits(response, "error")) stop(conditionMessage(response))

      status <- httr::status_code(response)
      if (status != 200) {
        body_txt <- tryCatch(httr::content(response, "text", encoding = "UTF-8"), error = function(e) "")
        stop(sprintf("Claude API error %s: %s", status, substr(body_txt, 1, 300)))
      }

      if (!is.null(progress_callback)) progress_callback("Processing response...")
      end_state <- "done"

      parsed <- httr::content(response, "parsed")
      # with web search the answer is the text after the last search result (what comes before is "I'll search...")
      types <- vapply(parsed$content, function(block) block$type %||% "text", character(1))
      last_tool <- suppressWarnings(max(c(0L, which(types %in% c("web_search_tool_result", "server_tool_use", "web_fetch_tool_result")))))
      keep <- if (last_tool > 0) parsed$content[seq_along(parsed$content) > last_tool] else parsed$content
      text <- paste(vapply(keep, function(block) block$text %||% "", character(1)), collapse = "")
      if (last_tool > 0 && is.function(kp <- get0("claude_keep_answer", envir = if (exists("BNS_ENV")) BNS_ENV else globalenv()))) {   # 1.4.41: content written before the last search
        tx <- vapply(parsed$content[seq_len(last_tool)], function(block) if (identical(block$type, "text")) block$text %||% "" else "\u0001", character(1))
        text <- kp(text, strsplit(paste(tx, collapse = ""), "\u0001", fixed = TRUE)[[1]])
      }

      list(
        text = text,
        stop_reason = parsed$stop_reason %||% NA,
        truncated = identical(parsed$stop_reason, "max_tokens"),
        search_urls = claude_reply_urls(parsed$content)
      )
    },

    test_claude = function(timeout = 30) {
      res <- tryCatch(
        self$call_claude_once("Reply with exactly these three words: Claude connection OK", max_tokens = 20, timeout = timeout),
        error = function(e) { self$claude_tested <- FALSE; stop(e) })
      self$claude_tested <- TRUE
      res
    },

    # =====================================================================
    # OPENAI (used only by the Project Application suite - diagram_generator
    # and the AI-generation buttons in project_details/business_case/team_impact)
    # =====================================================================

    save_openai_config = function(api_key) {
      self$openai_api_key <- trimws(api_key)
      self$openai_authenticated <- nchar(self$openai_api_key) > 0
      invisible(self$openai_authenticated)
    },

    # Same contract as call_claude(): throws on failure, returns list(text=, stop_reason=, truncated=)
    call_openai = function(prompt, progress_callback = NULL, max_tokens = 1000, system = NULL, model = NULL) {   # 1.4.47: model = the tab's choice
      if (exists("hub_progress_open", mode = "function")) { pg <- hub_progress_open(self$hub_session, progress_callback); on.exit(pg$close(), add = TRUE); progress_callback <- pg$cb }   # 1.4.52
      if (is.null(self$openai_api_key) || nchar(self$openai_api_key) == 0) {
        stop("OpenAI API key not configured - set it in Project Application > OpenAI API Config")
      }
      if (exists("hub_call_guard", mode = "function")) hub_call_guard()   # 1.4.53: one call per diagram
      # 1.4.53: the Content options (sources for the whole diagram, explanation, LaTeX) go into this ONE ChatGPT call;
      # the sources are checked by the app afterwards - Claude is no longer called for them
      ho <- if (is.function(get0("hub_active_opts", mode = "function"))) tryCatch(hub_active_opts(self$hub_session), error = function(e) NULL) else NULL
      if (!is.null(ho)) prompt <- paste0(prompt, hub_rules_text(ho$latex, ho$sources, ho$kind, isTRUE(ho$explain), ho$n_src %||% 1L))
      if (!is.null(progress_callback)) progress_callback("Contacting OpenAI API...")

      messages <- list()
      if (!is.null(system)) messages <- c(messages, list(list(role = "system", content = system)))
      messages <- c(messages, list(list(role = "user", content = prompt)))

      xf <- if (exists("hub_req_begin", mode = "function")) hub_req_begin("ChatGPT") else NULL   # 1.4.54: count + Stop
      end_state <- "error"; on.exit(if (exists("hub_req_end", mode = "function")) hub_req_end(end_state), add = TRUE)
      response <- tryCatch(httr::POST(
        url = "https://api.openai.com/v1/chat/completions",
        if (is.function(xf)) httr::config(noprogress = FALSE, xferinfofunction = xf),
        httr::add_headers("Authorization" = paste("Bearer", self$openai_api_key), "Content-Type" = "application/json"),
        body = jsonlite::toJSON({
          m <- if (!is.null(model) && nzchar(model)) model else self$openai_model
          # 1.4.47: GPT-5 / GPT-6 and o-series models take max_completion_tokens and their own temperature
          if (grepl("^(gpt-[5-9]|o[0-9])", m)) list(model = m, messages = messages, max_completion_tokens = as.integer(max_tokens))
          else list(model = m, messages = messages, max_tokens = as.integer(max_tokens), temperature = 0.7)
        }, auto_unbox = TRUE),
        encode = "json",
        httr::timeout(240)
      ), error = function(e) { if (exists("hub_req_stopped", mode = "function") && hub_req_stopped()) stop(HUB_STOPPED_MSG, call. = FALSE); stop(e) })

      status <- httr::status_code(response)
      if (status != 200) {
        body_txt <- tryCatch(httr::content(response, "text", encoding = "UTF-8"), error = function(e) "")
        stop(sprintf("OpenAI API error %s: %s", status, substr(body_txt, 1, 300)))
      }

      parsed <- httr::content(response, "parsed")
      text <- parsed$choices[[1]]$message$content %||% ""
      finish_reason <- parsed$choices[[1]]$finish_reason %||% NA

      if (!is.null(ho) && nzchar(text)) { pr <- tryCatch(hub_process_reply(text, ho, progress = progress_callback, more = NULL), error = function(e) NULL)
        if (!is.null(pr)) { hub_extras_notice(pr, ho); text <- pr$body } }
      end_state <- "done"
      list(text = text, stop_reason = finish_reason, truncated = identical(finish_reason, "length"))
    },

    test_openai = function() {
      self$call_openai("Reply with exactly these three words: OpenAI connection OK", max_tokens = 20)
    },

    # =====================================================================
    # BIGQUERY - generic plumbing
    # =====================================================================

    # Ported from DaysPlanningFundingTravel (R/utils_api.R authenticate_bigquery):
    # clear any previous login + stray env credentials, log in with the
    # service-account JSON (file or pasted text, cache = FALSE), make a real
    # call to BigQuery, CREATE TABLE IF NOT EXISTS for this suite's tables
    # (never alters or drops anything), then tell every tab to reload.
    set_bigquery_credentials = function(project_id, dataset_id) {
      self$bq_project_id <- project_id
      self$bq_dataset_id <- dataset_id
      self$recompute_full_table_ids()
    },

    log_debug = function(msg, tag = "APIManager") {
      cat(sprintf("[%s] %s\n", tag, msg))
    },

    authenticate_bigquery = function(json_path = NULL, json_text = NULL) {
      tryCatch({
        tryCatch({ bigrquery::bq_deauth() }, error = function(e) {})
        Sys.unsetenv("GOOGLE_APPLICATION_CREDENTIALS")
        Sys.unsetenv("GCE_METADATA_HOST")

        if (!is.null(json_path)) {
          json_content <- jsonlite::fromJSON(json_path)
          required_fields <- c("type", "project_id", "private_key", "client_email")
          missing <- setdiff(required_fields, names(json_content))
          if (length(missing) > 0) stop("Missing JSON fields: ", paste(missing, collapse = ", "))
          bigrquery::bq_auth(path = json_path, cache = FALSE)
          self$bq_credentials_path <- json_path

        } else if (!is.null(json_text)) {
          json_content <- jsonlite::fromJSON(json_text)
          required_fields <- c("type", "project_id", "private_key", "client_email")
          missing <- setdiff(required_fields, names(json_content))
          if (length(missing) > 0) stop("Missing JSON fields: ", paste(missing, collapse = ", "))
          temp_file <- tempfile(fileext = ".json")
          writeLines(json_text, temp_file)
          self$bq_credentials_path <- temp_file
          bigrquery::bq_auth(path = temp_file, cache = FALSE)

        } else {
          stop("Provide JSON file path or text")
        }
        cat("🔐 [BigQuery] Authenticated as", json_content$client_email, "\n")

        # Quick connection check
        bigrquery::bq_project_datasets(self$bq_project_id)

        # That is ALL that happens at connect time (one quick round trip). Tables are no longer created/checked here:
        # each tab group verifies and reads its own tables the first time it is opened (bq_open_unit / bq_need).
        self$bq_units_ready <- list()          # a new connection / project: nothing verified yet
        self$bq_time_zone_ready <- list()
        self$bq_unit_check_secs <- list()
        self$funding_taxonomy_cache <- NULL
        self$canvas_taxonomy_cache <- NULL
        self$contacts_cache <- NULL
        self$communications_cache <- NULL
        self$bq_authenticated <- TRUE
        cat("\u2705 [BigQuery] Connected | project:", self$bq_project_id, "| dataset:", self$bq_dataset_id,
            "| tables are loaded on demand, when a tab group is opened\n")

        # only tab groups the user has ALREADY opened are refreshed now; a failure here must never undo a good connection
        tryCatch(self$bq_fire_opened(),
                 error = function(e) cat("[BigQuery] note: refresh of opened tab groups skipped:", conditionMessage(e), "\n"))
        return(TRUE)
      }, error = function(e) {
        self$bq_authenticated <- FALSE
        cat("❌ [BigQuery] Authentication failed:", conditionMessage(e), "\n")
        stop(paste("BigQuery authentication failed:", conditionMessage(e)))
      })
    },

    # DBI connection (still used by a few Communications helpers). The login
    # token from authenticate_bigquery() is reused - no re-login per query.
    bq_connect = function() {
      DBI::dbConnect(bigrquery::bigquery(),
                      project = self$bq_project_id,
                      dataset = self$bq_dataset_id,
                      billing = self$bq_project_id)
    },

    # Same as the working app: run the query as a BigQuery job and download it.
    bq_query = function(query) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery - go to API Settings > BigQuery Config and click 'Connect to BigQuery'")
      self$bq_need_for_query(query)      # make sure the tab group that owns the queried table is verified
      t0 <- Sys.time()
      short <- substr(gsub("\\s+", " ", trimws(query)), 1, 160)
      res <- tryCatch({
        job <- bigrquery::bq_project_query(self$bq_project_id, query)
        as.data.frame(bigrquery::bq_table_download(job))
      }, error = function(e) {
        cat(sprintf("❌ [BigQuery] Query failed (%s): %s\n", short, conditionMessage(e)))
        # offline answers (R/utils_gcp.R): on a network failure, the last answer of this same read, if there is one
        if (exists("bq_is_network_error") && bq_is_network_error(e)) {
          cached <- bq_cache_get(self$bq_project_id, query)
          if (!is.null(cached)) { cat(sprintf("[BigQuery] OFFLINE: showing the answer saved %s (%d rows)\n", attr(cached, "cached_at"), nrow(cached))); return(cached) }
        }
        stop(e)
      })
      if (is.null(attr(res, "cached_at")) && exists("bq_cache_put")) bq_cache_put(self$bq_project_id, query, res)
      cat(sprintf("[BigQuery] %d row(s) in %.1fs <- %s\n", nrow(res), as.numeric(difftime(Sys.time(), t0, units = "secs")), short))
      res
    },

    bq_execute = function(query) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery")
      bigrquery::bq_project_query(self$bq_project_id, query)
      invisible(TRUE)
    },

    # CREATE TABLE IF NOT EXISTS text for one app table (safe no-op if it exists; never alters or drops anything)
    bq_table_ddl = function(key) {
      switch(key,
        contacts = sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            contact_id STRING, full_name STRING, industry STRING, company STRING,
            job_title STRING, location STRING, country STRING, email STRING,
            phone STRING, linkedin STRING, areas_of_interest STRING, university STRING,
            academic_background STRING, user_notes STRING, last_interaction_date DATE,
            created_at TIMESTAMP, updated_at TIMESTAMP
          )", self$bq_full_table_contacts),
        communications = sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            message_id STRING, contact_id STRING, channel_type STRING,
            communication_purpose STRING, language STRING, message_length STRING,
            message_content STRING, created_at TIMESTAMP
          )", self$bq_full_table_communications),
        funding = sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            id INTEGER, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            category STRING, country STRING, city_region STRING,
            programme_name STRING, amount_of_money STRING, conditions STRING,
            key_sponsors STRING, key_organiser_profiles STRING, areas_of_application STRING,
            start_date_for_applying STRING, deadline STRING,
            recommendations_for_applying STRING, verified_urls STRING
          )", self$bq_full_table_funding),
        bm_canvas = sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            canvas_id STRING NOT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            business_area STRING, project STRING, business_focus STRING,
            key_partners STRING, key_activities STRING, key_resources STRING,
            value_propositions STRING, customer_relationships STRING, channels STRING,
            customer_segments STRING, cost_structure STRING, revenue_streams STRING
          )", self$bq_full_table_bm_canvas),
        de_canvas = sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            canvas_id STRING NOT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            business_area STRING, project STRING, business_focus STRING,
            raison_detre STRING, initial_market STRING, value_creation STRING,
            competitive_advantage STRING, customer_acquisition STRING, product_unit_economics STRING,
            sales STRING, overall_economics STRING, design_build STRING, scaling STRING
          )", self$bq_full_table_de_canvas),
        de_roadmap = sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            roadmap_id STRING NOT NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            business_area STRING, project STRING, business_focus STRING,
            step_01_market_segmentation STRING, step_02_select_beachhead_market STRING,
            step_03_build_end_user_profile STRING, step_04_calculate_tam_beachhead STRING,
            step_05_profile_persona STRING, step_06_full_life_cycle_use_case STRING,
            step_07_high_level_product_spec STRING, step_08_quantify_value_proposition STRING,
            step_09_identify_next_10_customers STRING, step_10_define_your_core STRING,
            step_11_chart_competitive_position STRING, step_12_determine_dmu STRING,
            step_13_map_process_acquire_customer STRING, step_14_calculate_tam_followon STRING,
            step_15_design_business_model STRING, step_16_set_pricing_framework STRING,
            step_17_calculate_ltv STRING, step_18_map_sales_process STRING,
            step_19_calculate_cac STRING, step_20_identify_key_assumptions STRING,
            step_21_test_key_assumptions STRING, step_22_define_mvbp STRING,
            step_23_dogs_eat_dog_food STRING, step_24_develop_product_plan STRING
          )", self$bq_full_table_de_roadmap),
        # append-only Gantt task log: one row per task per stage (Saved / Submitted_Trello / Submitted_Jira)
        gantt_tasks = sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            id INTEGER, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            upload_batch STRING, log_stage STRING,
            task_name STRING, description STRING, start_date STRING, end_date STRING,
            duration_days STRING, assignee STRING, priority STRING, status STRING,
            labels STRING, additional_notes STRING, submission_result STRING, time_zone STRING
          )", self$bq_full_table_gantt_tasks),
        NULL)
    },

    # =====================================================================
    # ON-DEMAND TABLE LOADING (one "unit" per BigQuery-backed tab group)
    # unit -> tab group:  contacts = Communications | funding = Funding Programmes | canvases = Strategy Canvases
    # =====================================================================
    bq_unit_tables = function(unit) switch(unit,
      contacts = c("contacts", "communications"),
      funding  = "funding",
      canvases = c("bm_canvas", "de_canvas", "de_roadmap"),
      gantt    = "gantt_tasks",
      character()),
    bq_unit_label = function(unit) switch(unit, contacts = "Communications", funding = "Funding Programmes",
                                          canvases = "Strategy Canvases", gantt = "Gantt to Tickets", unit),
    bq_unit_of_key = function(key) {
      for (u in c("contacts", "funding", "canvases", "gantt")) if (key %in% self$bq_unit_tables(u)) return(u)
      NULL
    },

    # Verifies one unit: ONE INFORMATION_SCHEMA query limited to its tables, then creates only what is missing.
    # Cheap when already done. Returns TRUE/FALSE; never raises (a failed unit is retried next time).
    bq_ensure_unit = function(unit, announce = TRUE) {
      if (!isTRUE(self$bq_authenticated)) return(FALSE)
      if (isTRUE(self$bq_units_ready[[unit]])) return(TRUE)
      keys <- self$bq_unit_tables(unit); if (!length(keys)) return(TRUE)
      label <- self$bq_unit_label(unit); t0 <- Sys.time()
      tnames <- vapply(keys, function(k) self[[paste0("bq_table_", k)]], "")
      self$bq_note_status(unit, "checking", sprintf("checking %d table%s...", length(keys), if (length(keys) > 1) "s" else ""))
      cat(sprintf("[BigQuery] %s: checking %s\n", label, paste(tnames, collapse = ", ")))
      ok <- tryCatch({
        known <- tryCatch({
          d <- bigrquery::bq_table_download(bigrquery::bq_project_query(self$bq_project_id, sprintf(
            "SELECT DISTINCT table_name FROM `%s.%s.INFORMATION_SCHEMA.COLUMNS` WHERE table_name IN (%s)",
            self$bq_project_id, self$bq_dataset_id, paste0("'", tnames, "'", collapse = ","))))
          as.character(d$table_name)
        }, error = function(e) {
          cat("\u26a0\ufe0f  [BigQuery] could not read INFORMATION_SCHEMA - falling back to CREATE IF NOT EXISTS:", conditionMessage(e), "\n")
          character()
        })
        for (i in seq_along(keys)) {
          if (!tnames[i] %in% known) self$bq_execute(self$bq_table_ddl(keys[i]))
          cat(sprintf("\u2713 [BigQuery] %s table ready (%s)\n", tnames[i], label))
        }
        # programmes keep the time zone their dates are in (added to older tables, once per connection)
        if ("funding" %in% keys && !isTRUE(self$bq_time_zone_ready[["funding"]])) self$bq_ensure_time_zone_column("funding")
        TRUE
      }, error = function(e) {
        cat("\u26a0\ufe0f  [BigQuery]", label, "table check failed:", conditionMessage(e), "\n")
        self$bq_note_status(unit, "failed", conditionMessage(e))
        FALSE
      })
      if (isTRUE(ok)) {
        secs <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
        self$bq_units_ready[[unit]] <- TRUE
        self$bq_unit_check_secs[[unit]] <- secs
        if (announce) self$bq_note_status(unit, "ready", sprintf("%d table%s ready in %.1f s", length(keys), if (length(keys) > 1) "s" else "", secs))
      }
      isTRUE(ok)
    },

    # Reads what the group's tabs need on screen (dropdown values, contacts ...) and wakes them up.
    # Runs once when the group is opened; the sidebar shows "loading data..." meanwhile.
    bq_fire_unit = function(unit) {
      t0 <- Sys.time(); n <- length(self$bq_unit_tables(unit))
      self$bq_note_status(unit, "loading", "loading data...")
      err <- tryCatch({
        switch(unit,
          contacts = { self$bq_load_contacts(strict = TRUE);                                self$bq_bump("state_trigger_contacts") },
          funding  = { self$funding_taxonomy_cache <- NULL; self$bq_get_funding_taxonomy(strict = TRUE); self$bq_bump("state_trigger_funding") },
          canvases = { self$canvas_taxonomy_cache <- NULL;  self$bq_get_canvas_taxonomy(strict = TRUE);  self$bq_bump("state_trigger_canvas") },
          NULL)
        NULL
      }, error = function(e) conditionMessage(e))
      secs <- (self$bq_unit_check_secs[[unit]] %||% 0) + as.numeric(difftime(Sys.time(), t0, units = "secs"))
      if (is.null(err)) {
        self$bq_note_status(unit, "ready", sprintf("%d table%s ready, data loaded in %.1f s", n, if (n > 1) "s" else "", secs))
        cat(sprintf("\u2713 [BigQuery] %s: data loaded (%.1f s)\n", self$bq_unit_label(unit), secs))
      } else {
        self$bq_note_status(unit, "failed", paste("data load failed:", err))
        cat("\u26a0\ufe0f  [BigQuery]", self$bq_unit_label(unit), "data load failed:", err, "\n")
      }
      invisible(is.null(err))
    },
    bq_bump = function(trig) {
      rv <- self[[trig]]
      if (is.function(rv)) tryCatch(shiny::isolate(rv(shiny::isolate(rv()) + 1)), error = function(e) NULL)
      invisible(NULL)
    },

    # Called when the user opens a tab group: verify its tables, then read its data.
    bq_open_unit = function(unit) {
      self$bq_units_opened[[unit]] <- TRUE
      if (!isTRUE(self$bq_authenticated)) return(invisible(FALSE))
      ok <- self$bq_ensure_unit(unit, announce = FALSE)
      if (isTRUE(ok)) self$bq_fire_unit(unit)
      invisible(ok)
    },
    bq_fire_opened = function() {
      for (u in names(self$bq_units_opened)) if (isTRUE(self$bq_units_opened[[u]])) self$bq_open_unit(u)
      invisible(TRUE)
    },
    # shorthand used at the top of data methods: make sure the owning tab group's tables are verified
    bq_need = function(key_or_unit) {
      # a unit name ("contacts", "funding", "canvases") or a table key ("communications", "bm_canvas" ...)
      unit <- if (key_or_unit %in% c("contacts", "funding", "canvases", "gantt")) key_or_unit else self$bq_unit_of_key(key_or_unit)
      if (is.null(unit)) return(invisible(TRUE))
      invisible(self$bq_ensure_unit(unit))
    },
    # finds which app tables a SQL text mentions and ensures their units (safety net for direct queries)
    bq_need_for_query = function(query) {
      for (k in c("contacts", "communications", "funding", "bm_canvas", "de_canvas", "de_roadmap", "gantt_tasks")) {
        tn <- self[[paste0("bq_table_", k)]]
        if (!is.null(tn) && grepl(sprintf("%s`", tn), query, fixed = TRUE)) self$bq_need(k)
      }
      invisible(TRUE)
    },
    # status notes for the sidebar TABLES box; every note is pushed to the browser immediately
    bq_note_status = function(unit, state, detail = "") {
      live <- c("checking", "loading", "waiting")
      prev <- self$bq_unit_status[[unit]]
      since <- if (!is.null(prev) && prev$state %in% live && state %in% live) prev$since else Sys.time()
      self$bq_unit_status[[unit]] <- list(label = self$bq_unit_label(unit), state = state, detail = detail, at = Sys.time(), since = since)
      if (is.function(self$status_hook)) tryCatch(self$status_hook(),
        error = function(e) cat("[Tables] could not update the sidebar indicator:", conditionMessage(e), "\n"))
      invisible(NULL)
    },

    # =====================================================================
    # CONTACTS (Communications suite)
    # =====================================================================

    empty_contacts_df = function() {
      data.frame(
        contact_id = character(), full_name = character(), industry = character(),
        company = character(), job_title = character(), location = character(),
        country = character(), email = character(), phone = character(),
        linkedin = character(), areas_of_interest = character(), university = character(),
        academic_background = character(), user_notes = character(),
        last_interaction_date = character(), created_at = character(), updated_at = character(),
        stringsAsFactors = FALSE
      )
    },

    bq_load_contacts = function(strict = FALSE) {
      df <- tryCatch(
        self$bq_query(sprintf("SELECT * FROM `%s`", self$bq_full_table_contacts)),
        error = function(e) { if (strict) stop(e); self$empty_contacts_df() }
      )
      self$contacts_cache <- df
      df
    },

    bq_insert_contact = function(record) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery")
      self$bq_need("contacts")
      con <- self$bq_connect()
      on.exit(DBI::dbDisconnect(con), add = TRUE)
      DBI::dbWriteTable(conn = con, name = self$bq_table_contacts, value = record, append = TRUE, row.names = FALSE)

      self$contacts_cache <- if (is.null(self$contacts_cache) || nrow(self$contacts_cache) == 0) record
                              else bos_rbind_fill(self$contacts_cache, record)   # rows may have source/repeated columns or not
      self$trigger_state_update_contacts()
      invisible(TRUE)
    },

    # Local-cache update. NOTE: BigQuery streaming-inserted rows sit in the
    # streaming buffer for up to ~90 min and cannot be targeted by UPDATE/DELETE
    # DML during that window. We update the in-memory cache immediately (so the
    # UI reflects the edit right away) and best-effort attempt a DML UPDATE,
    # swallowing the streaming-buffer error rather than failing the whole action.
    bq_update_contact = function(contact_id, updates) {
      if (!is.null(self$contacts_cache)) {
        row <- which(self$contacts_cache$contact_id == contact_id)
        for (col in names(updates)) self$contacts_cache[row, col] <- updates[[col]]
        self$contacts_cache[row, "updated_at"] <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
      }
      tryCatch({
        set_clause <- paste(sprintf("%s = '%s'", names(updates), vapply(updates, safe_sql_escape, character(1))), collapse = ", ")
        self$bq_execute(sprintf("UPDATE `%s` SET %s, updated_at = CURRENT_TIMESTAMP() WHERE contact_id = '%s'",
                                 self$bq_full_table_contacts, set_clause, safe_sql_escape(contact_id)))
      }, error = function(e) cat("⚠️  [bq_update_contact] DML skipped (likely streaming buffer):", e$message, "\n"))
      self$trigger_state_update_contacts()
      invisible(TRUE)
    },

    bq_delete_contact = function(contact_id) {
      if (!is.null(self$contacts_cache)) {
        self$contacts_cache <- self$contacts_cache[self$contacts_cache$contact_id != contact_id, ]
      }
      if (!is.null(self$communications_cache)) {
        self$communications_cache <- self$communications_cache[self$communications_cache$contact_id != contact_id, ]
      }
      tryCatch({
        self$bq_execute(sprintf("DELETE FROM `%s` WHERE contact_id = '%s'",
                                 self$bq_full_table_contacts, safe_sql_escape(contact_id)))
      }, error = function(e) cat("⚠️  [bq_delete_contact] DML skipped (likely streaming buffer):", e$message, "\n"))
      self$trigger_state_update_contacts()
      invisible(TRUE)
    },

    trigger_state_update_contacts = function() {
      self$state_trigger_contacts(self$state_trigger_contacts() + 1)
      cat("🔔 [Communications] contacts state trigger fired\n")
    },

    # =====================================================================
    # COMMUNICATIONS (messages)
    # =====================================================================

    bq_insert_communication = function(record) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery")
      self$bq_need("communications")
      con <- self$bq_connect()
      on.exit(DBI::dbDisconnect(con), add = TRUE)
      DBI::dbWriteTable(conn = con, name = self$bq_table_communications, value = record, append = TRUE, row.names = FALSE)

      self$communications_cache <- if (is.null(self$communications_cache) || nrow(self$communications_cache) == 0) record
                                    else bos_rbind_fill(self$communications_cache, record)
      invisible(TRUE)
    },

    # Contacts / messages imported from CollaborationPlanning carry where they came from (source, source_ref) and,
    # for contacts, repeated = "TRUE" when the person was already in our list. Added once per connection.
    bq_ensure_contact_source_columns = function() {
      if (isTRUE(self$bq_time_zone_ready[["contacts_source"]])) return(invisible(TRUE))
      self$bq_need("contacts")
      ok <- tryCatch({
        bigrquery::bq_project_query(self$bq_project_id, sprintf(paste("ALTER TABLE `%s` ADD COLUMN IF NOT EXISTS source STRING,",
          "ADD COLUMN IF NOT EXISTS source_ref STRING, ADD COLUMN IF NOT EXISTS repeated STRING"), self$bq_full_table_contacts))
        bigrquery::bq_project_query(self$bq_project_id, sprintf(paste("ALTER TABLE `%s` ADD COLUMN IF NOT EXISTS source STRING,",
          "ADD COLUMN IF NOT EXISTS source_ref STRING"), self$bq_full_table_communications))
        TRUE
      }, error = function(e) tryCatch({
        bigrquery::bq_project_query(self$bq_project_id, sprintf("SELECT source, source_ref, repeated FROM `%s` LIMIT 0", self$bq_full_table_contacts))
        bigrquery::bq_project_query(self$bq_project_id, sprintf("SELECT source, source_ref FROM `%s` LIMIT 0", self$bq_full_table_communications))
        TRUE }, error = function(e2) { cat("\u26a0\ufe0f  [BigQuery] could not add source columns to the contact tables:", conditionMessage(e), "\n"); FALSE }))
      self$bq_time_zone_ready[["contacts_source"]] <- isTRUE(ok)
      invisible(isTRUE(ok))
    },
    bq_load_communications = function() {
      self$bq_need("communications")
      df <- tryCatch(self$bq_query(sprintf("SELECT * FROM `%s`", self$bq_full_table_communications)), error = function(e) data.frame())
      self$communications_cache <- df
      df
    },

    bq_get_recent_messages = function(contact_id, n = 3) {
      self$bq_query(sprintf("
        SELECT * FROM `%s` WHERE contact_id = '%s' ORDER BY created_at DESC LIMIT %d
      ", self$bq_full_table_communications, safe_sql_escape(contact_id), n))
    },

    # =====================================================================
    # SMTP
    # =====================================================================

    smtp_test_connection = function(host, port, username, password) {
      # 1.4.30: arguments passed one by one (no shell), so a password with quotes or spaces cannot break the command
      result <- suppressWarnings(system2("curl", c("-v", "--url", shQuote(sprintf("smtps://%s:%s", host, port)),
                                                   "--user", shQuote(paste0(username, ":", password)), "--ssl-reqd"),
                                         stdout = TRUE, stderr = TRUE))
      ok <- any(grepl("250|220|AUTH", result, ignore.case = TRUE))
      self$smtp_tested <- ok
      if (!ok) stop("Connection test failed - please check credentials")
      invisible(TRUE)
    },

    smtp_open_connection = function(host, port, username, password) {
      if (!self$smtp_tested) stop("Test the connection first")
      self$smtp_host <- host
      self$smtp_port <- port
      self$smtp_username <- username
      self$smtp_password <- password
      self$smtp_connected <- TRUE
      invisible(TRUE)
    },

    smtp_close_connection = function() {
      self$smtp_connected <- FALSE
      self$smtp_tested <- FALSE
      self$smtp_username <- NULL
      self$smtp_password <- NULL
      invisible(TRUE)
    },

    send_email = function(to, subject, body, attachments = NULL, cc = NULL, calendar = NULL) {
      if (!self$smtp_connected) stop("Open the SMTP connection first (SMTP Configuration tab)")
      send_email_with_curl(
        from = self$smtp_username, to = to, subject = subject, body = body,
        host = self$smtp_host, port = self$smtp_port,
        username = self$smtp_username, password = self$smtp_password,
        attachments = attachments, cc = cc, calendar = calendar
      )
    },

    # =====================================================================
    # FUNDING PROGRAMMES
    # =====================================================================

    empty_funding_taxonomy = function() {
      data.frame(category = character(), country = character(), city_region = character(), stringsAsFactors = FALSE)
    },

    bq_get_funding_taxonomy = function(strict = FALSE) {
      if (!is.null(self$funding_taxonomy_cache)) return(self$funding_taxonomy_cache)
      if (!self$bq_authenticated) return(self$empty_funding_taxonomy())

      result <- tryCatch({
        self$bq_query(sprintf(
          "SELECT DISTINCT category, country, city_region FROM `%s` ORDER BY category, country, city_region",
          self$bq_full_table_funding
        ))
      }, error = function(e) {
        cat("⚠️  [bq_get_funding_taxonomy] Query failed:", e$message, "\n")
        if (strict) stop(e)
        NULL
      })

      if (is.null(result)) return(self$empty_funding_taxonomy())   # not cached, so it is retried next time
      self$funding_taxonomy_cache <- result
      result
    },

    # Adds a time_zone STRING column where it is missing (shared with DaysPlanningFundingTravel, which writes the same table).
    bq_ensure_time_zone_column = function(key) {
      full <- switch(key, funding = self$bq_full_table_funding, gantt_tasks = self$bq_full_table_gantt_tasks, NULL)
      if (is.null(full)) return(invisible(FALSE))
      if (identical(key, "gantt_tasks")) {
        # a gantt_tasks table first made by the FundingGantt app has no time_zone column yet
        ok <- tryCatch({
          bigrquery::bq_project_query(self$bq_project_id, sprintf("ALTER TABLE `%s` ADD COLUMN IF NOT EXISTS time_zone STRING", full)); TRUE
        }, error = function(e) tryCatch({ bigrquery::bq_project_query(self$bq_project_id, sprintf("SELECT time_zone FROM `%s` LIMIT 0", full)); TRUE },
                                        error = function(e2) FALSE))
        self$bq_time_zone_ready[[key]] <- isTRUE(ok)
        return(invisible(isTRUE(ok)))
      }
      ok <- tryCatch({
        # time_zone + where a row came from (source, source_ref, repeated: CollaborationPlanning imports, R/utils_collab_sync.R)
        bigrquery::bq_project_query(self$bq_project_id, sprintf(paste(
          "ALTER TABLE `%s` ADD COLUMN IF NOT EXISTS time_zone STRING, ADD COLUMN IF NOT EXISTS source STRING,",
          "ADD COLUMN IF NOT EXISTS source_ref STRING, ADD COLUMN IF NOT EXISTS repeated STRING"), full))
        TRUE
      }, error = function(e) {
        # no permission to alter? the column may already exist - check by reading it
        tryCatch({ bigrquery::bq_project_query(self$bq_project_id, sprintf("SELECT time_zone, source, source_ref, repeated FROM `%s` LIMIT 0", full)); TRUE },
                 error = function(e2) { cat("\u26a0\ufe0f  [BigQuery] could not add time_zone to", key, "-", conditionMessage(e), "\n"); FALSE })
      })
      self$bq_time_zone_ready[[key]] <- isTRUE(ok)
      if (isTRUE(ok)) cat("\u2713 [BigQuery]", key, "time_zone column ready\n")
      invisible(isTRUE(ok))
    },
    # Puts the zone column on rows to upload when the table has it (older tables without it still accept the rows).
    bq_attach_time_zone = function(data_frame, tz_vec, key) {
      self$bq_need(key)
      if (!isTRUE(self$bq_time_zone_ready[[key]])) self$bq_ensure_time_zone_column(key)
      if (isTRUE(self$bq_time_zone_ready[[key]])) data_frame$time_zone <- tz_vec
      data_frame
    },

    # What is already in funding_programmes, for the repeat check of imports (id, name, sponsors, source_ref)
    bq_funding_keys = function() {
      self$bq_need("funding")
      if (!isTRUE(self$bq_time_zone_ready[["funding"]])) self$bq_ensure_time_zone_column("funding")
      cols <- if (isTRUE(self$bq_time_zone_ready[["funding"]])) "id, programme_name, key_sponsors, source_ref" else "id, programme_name, key_sponsors, '' AS source_ref"
      d <- self$bq_query(sprintf("SELECT %s FROM `%s`", cols, self$bq_full_table_funding))
      if (is.null(d) || !nrow(d)) d <- data.frame(id = integer(0), programme_name = character(0), key_sponsors = character(0), source_ref = character(0))
      d
    },

    bq_insert_funding = function(data_frame) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery")
      self$bq_need("funding")

      required_cols <- c("id", "created_at", "category", "country", "city_region",
                        "programme_name", "amount_of_money", "conditions", "key_sponsors",
                        "key_organiser_profiles", "areas_of_application",
                        "start_date_for_applying", "deadline",
                        "recommendations_for_applying", "verified_urls")

      start_id <- tryCatch({
        res <- bigrquery::bq_table_download(bigrquery::bq_project_query(self$bq_project_id,
          sprintf("SELECT COALESCE(MAX(id), 0) as max_id FROM `%s`", self$bq_full_table_funding)))
        as.integer(res$max_id) + 1L
      }, error = function(e) 1L)

      data_frame$id <- seq(start_id, start_id + nrow(data_frame) - 1L)
      data_frame$created_at <- Sys.time()
      for (col in required_cols) if (!col %in% names(data_frame)) data_frame[[col]] <- ""
      tz_vec <- bos_tz_vector(data_frame$time_zone, nrow(data_frame))   # zone saved with each row
      prov <- lapply(c(source = "source", source_ref = "source_ref", repeated = "repeated"), function(k)   # imports only
        if (k %in% names(data_frame)) as.character(data_frame[[k]]) else NULL)
      data_frame <- data_frame[, required_cols]
      data_frame <- self$bq_attach_time_zone(data_frame, tz_vec, "funding")
      if (isTRUE(self$bq_time_zone_ready[["funding"]])) for (k in names(prov)) if (!is.null(prov[[k]])) data_frame[[k]] <- prov[[k]]

      table_ref <- bigrquery::bq_table(self$bq_project_id, self$bq_dataset_id, self$bq_table_funding)
      bigrquery::bq_table_upload(table_ref, data_frame, create_disposition = "CREATE_IF_NEEDED", write_disposition = "WRITE_APPEND")

      cat("✅ [BigQuery] Inserted", nrow(data_frame), "row(s) →", self$bq_full_table_funding, "\n")
      return(nrow(data_frame))
    },

    trigger_state_update_funding = function() {
      self$state_trigger_funding(self$state_trigger_funding() + 1)
      self$funding_taxonomy_cache <- NULL
      cat("🔔 [Funding Programmes] state trigger fired\n")
    },

    set_pending_bulk_text_funding = function(text) { self$pending_bulk_text_funding(text) },

    # =====================================================================
    # STRATEGY CANVASES (Business Model Canvas, Disciplined Entrepreneurship
    # Canvas, Disciplined Entrepreneurship Roadmap)
    #
    # All three share one taxonomy (business_area / project / business_focus)
    # sourced from the BM Canvas table only, matching the source app's design
    # (a single project identity ties its BM Canvas, DE Canvas and DE Roadmap
    # together) - the same pattern as bq_get_funding_taxonomy() above.
    # =====================================================================

    empty_canvas_taxonomy = function() {
      data.frame(business_area = character(), project = character(), business_focus = character(), stringsAsFactors = FALSE)
    },

    # kind: "bm" (Business Model Canvas), "de" (DE Canvas) or "roadmap" (DE Roadmap): each View tab lists only its own
    # canvases, so every choice loads (14 Dec 2026). One query for the three tables, cached until the next save.
    bq_get_canvas_taxonomy = function(strict = FALSE, kind = NULL) {
      if (is.null(self$canvas_taxonomy_cache)) {
        if (!self$bq_authenticated) return(self$empty_canvas_taxonomy())
        q <- paste(sprintf("SELECT '%s' AS kind, business_area, project, business_focus FROM `%s`",
                           c("bm", "de", "roadmap"), c(self$bq_full_table_bm_canvas, self$bq_full_table_de_canvas, self$bq_full_table_de_roadmap)),
                   collapse = " UNION ALL ")
        result <- tryCatch(self$bq_query(paste0("SELECT DISTINCT kind, business_area, project, business_focus FROM (", q, ") ORDER BY business_area, project, business_focus")),
          error = function(e) {
            cat("\u26a0\ufe0f  [bq_get_canvas_taxonomy] Query failed:", e$message, "\n")
            # a table that does not exist yet: fall back to the Business Model Canvas table alone
            tryCatch({ r <- self$bq_query(sprintf("SELECT DISTINCT business_area, project, business_focus FROM `%s`", self$bq_full_table_bm_canvas)); r$kind <- rep("bm", nrow(r)); r },
                     error = function(e2) { if (strict) stop(e2); NULL })
          })
        if (is.null(result)) return(self$empty_canvas_taxonomy())   # not cached, so it is retried next time
        self$canvas_taxonomy_cache <- result
      }
      r <- self$canvas_taxonomy_cache
      if (!is.null(kind) && "kind" %in% names(r)) r <- r[r$kind == kind, , drop = FALSE]
      r
    },

    trigger_state_update_canvas = function() {
      self$state_trigger_canvas(self$state_trigger_canvas() + 1)
      self$canvas_taxonomy_cache <- NULL
      cat("🔔 [Strategy Canvases] state trigger fired\n")
    },

    make_canvas_id = function(business_area, project, business_focus) {
      paste0(
        gsub("[^A-Za-z0-9]", "_", business_area), "_",
        gsub("[^A-Za-z0-9]", "_", project), "_",
        gsub("[^A-Za-z0-9]", "_", business_focus), "_",
        format(Sys.time(), "%Y%m%d%H%M%S")
      )
    },

    bq_insert_bm_canvas = function(fields) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery")
      self$bq_need("bm_canvas")
      record <- data.frame(
        canvas_id = self$make_canvas_id(fields$business_area, fields$project, fields$business_focus),
        created_at = Sys.time(), updated_at = Sys.time(),
        business_area = fields$business_area, project = fields$project, business_focus = fields$business_focus,
        key_partners = fields$key_partners, key_activities = fields$key_activities, key_resources = fields$key_resources,
        value_propositions = fields$value_propositions, customer_relationships = fields$customer_relationships,
        channels = fields$channels, customer_segments = fields$customer_segments,
        cost_structure = fields$cost_structure, revenue_streams = fields$revenue_streams,
        stringsAsFactors = FALSE
      )
      table_ref <- bigrquery::bq_table(self$bq_project_id, self$bq_dataset_id, self$bq_table_bm_canvas)
      bigrquery::bq_table_upload(table_ref, record, create_disposition = "CREATE_IF_NEEDED", write_disposition = "WRITE_APPEND")
      self$trigger_state_update_canvas()
      record$canvas_id
    },

    bq_insert_de_canvas = function(fields) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery")
      self$bq_need("de_canvas")
      record <- data.frame(
        canvas_id = self$make_canvas_id(fields$business_area, fields$project, fields$business_focus),
        created_at = Sys.time(), updated_at = Sys.time(),
        business_area = fields$business_area, project = fields$project, business_focus = fields$business_focus,
        raison_detre = fields$raison_detre, initial_market = fields$initial_market, value_creation = fields$value_creation,
        competitive_advantage = fields$competitive_advantage, customer_acquisition = fields$customer_acquisition,
        product_unit_economics = fields$product_unit_economics, sales = fields$sales,
        overall_economics = fields$overall_economics, design_build = fields$design_build, scaling = fields$scaling,
        stringsAsFactors = FALSE
      )
      table_ref <- bigrquery::bq_table(self$bq_project_id, self$bq_dataset_id, self$bq_table_de_canvas)
      bigrquery::bq_table_upload(table_ref, record, create_disposition = "CREATE_IF_NEEDED", write_disposition = "WRITE_APPEND")
      self$trigger_state_update_canvas()
      record$canvas_id
    },

    bq_insert_de_roadmap = function(fields) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery")
      self$bq_need("de_roadmap")
      record <- data.frame(
        roadmap_id = self$make_canvas_id(fields$business_area, fields$project, fields$business_focus),
        created_at = Sys.time(), updated_at = Sys.time(),
        business_area = fields$business_area, project = fields$project, business_focus = fields$business_focus,
        step_01_market_segmentation = fields$step_01, step_02_select_beachhead_market = fields$step_02,
        step_03_build_end_user_profile = fields$step_03, step_04_calculate_tam_beachhead = fields$step_04,
        step_05_profile_persona = fields$step_05, step_06_full_life_cycle_use_case = fields$step_06,
        step_07_high_level_product_spec = fields$step_07, step_08_quantify_value_proposition = fields$step_08,
        step_09_identify_next_10_customers = fields$step_09, step_10_define_your_core = fields$step_10,
        step_11_chart_competitive_position = fields$step_11, step_12_determine_dmu = fields$step_12,
        step_13_map_process_acquire_customer = fields$step_13, step_14_calculate_tam_followon = fields$step_14,
        step_15_design_business_model = fields$step_15, step_16_set_pricing_framework = fields$step_16,
        step_17_calculate_ltv = fields$step_17, step_18_map_sales_process = fields$step_18,
        step_19_calculate_cac = fields$step_19, step_20_identify_key_assumptions = fields$step_20,
        step_21_test_key_assumptions = fields$step_21, step_22_define_mvbp = fields$step_22,
        step_23_dogs_eat_dog_food = fields$step_23, step_24_develop_product_plan = fields$step_24,
        stringsAsFactors = FALSE
      )
      table_ref <- bigrquery::bq_table(self$bq_project_id, self$bq_dataset_id, self$bq_table_de_roadmap)
      bigrquery::bq_table_upload(table_ref, record, create_disposition = "CREATE_IF_NEEDED", write_disposition = "WRITE_APPEND")
      self$trigger_state_update_canvas()
      record$roadmap_id
    },

    bq_load_canvas_row = function(full_table_id, business_area, project, business_focus) {
      query <- sprintf(
        "SELECT * FROM `%s` WHERE business_area = '%s' AND project = '%s' AND business_focus = '%s' ORDER BY updated_at DESC LIMIT 1",
        full_table_id, safe_sql_escape(business_area), safe_sql_escape(project), safe_sql_escape(business_focus)
      )
      self$bq_query(query)
    },

    bq_load_bm_canvas = function(business_area, project, business_focus) {
      self$bq_load_canvas_row(self$bq_full_table_bm_canvas, business_area, project, business_focus)
    },
    bq_load_de_canvas = function(business_area, project, business_focus) {
      self$bq_load_canvas_row(self$bq_full_table_de_canvas, business_area, project, business_focus)
    },
    bq_load_de_roadmap = function(business_area, project, business_focus) {
      self$bq_load_canvas_row(self$bq_full_table_de_roadmap, business_area, project, business_focus)
    },

    # =====================================================================
    # GANTT TO TICKETS (Trello, Jira, Gantt-suite email, Gantt-suite contacts)
    # =====================================================================

    set_trello_credentials = function(key, token, board_id = NULL) {
      self$trello_key <- key
      self$trello_token <- token
      self$trello_board_id <- board_id
    },

    test_trello_connection = function() {
      if (is.null(self$trello_key) || is.null(self$trello_token)) stop("Trello credentials not set")
      response <- httr::GET(url = "https://api.trello.com/1/members/me",
                             query = list(key = self$trello_key, token = self$trello_token))
      if (httr::status_code(response) != 200) {
        self$trello_connected <- FALSE
        stop(paste("Connection failed:", httr::status_code(response)))
      }
      self$trello_connected <- TRUE
      user_data <- httr::content(response)
      list(success = TRUE, name = user_data$fullName)
    },

    get_trello_lists = function() {
      if (is.null(self$trello_board_id)) stop("Trello board ID not set")
      response <- httr::GET(url = paste0("https://api.trello.com/1/boards/", self$trello_board_id, "/lists"),
                             query = list(key = self$trello_key, token = self$trello_token))
      if (httr::status_code(response) != 200) stop(paste("Failed to load lists:", httr::status_code(response)))
      httr::content(response)
    },

    create_trello_card = function(list_id, name, description) {
      response <- httr::POST(url = "https://api.trello.com/1/cards",
                              query = list(key = self$trello_key, token = self$trello_token,
                                           idList = list_id, name = name, desc = description))
      httr::status_code(response) == 200
    },

    # ---- Trello cards that are UPDATED on resubmit (as CollaborationPlanning does), instead of one new card each time ----
    trello_call = function(method, path, query = list()) {
      base <- getOption("bos.trello_base", "https://api.trello.com/1")
      resp <- httr::VERB(method, paste0(base, "/", path), query = c(list(key = self$trello_key, token = self$trello_token), query))
      if (httr::status_code(resp) >= 300) stop("Trello said (", httr::status_code(resp), "): ", substr(httr::content(resp, as = "text", encoding = "UTF-8"), 1, 200), call. = FALSE)
      jsonlite::fromJSON(httr::content(resp, as = "text", encoding = "UTF-8"), simplifyVector = FALSE)
    },
    trello_board_cards = function() {
      cs <- self$trello_call("GET", paste0("boards/", self$trello_board_id, "/cards/all"),
                             list(fields = "name,idList,dueComplete,closed,url,shortUrl,desc"))
      if (!length(cs)) return(data.frame(id = character(), name = character(), idList = character(), closed = logical(),
                                         dueComplete = logical(), url = character(), desc = character(), stringsAsFactors = FALSE))
      data.frame(id = vapply(cs, function(x) x$id, ""), name = vapply(cs, function(x) x$name %||% "", ""),
                 idList = vapply(cs, function(x) x$idList %||% "", ""), closed = vapply(cs, function(x) isTRUE(x$closed), TRUE),
                 dueComplete = vapply(cs, function(x) isTRUE(x$dueComplete), TRUE),
                 url = vapply(cs, function(x) x$shortUrl %||% x$url %||% "", ""), desc = vapply(cs, function(x) x$desc %||% "", ""),
                 stringsAsFactors = FALSE)
    },
    # card_id "" = create in list_id; otherwise update name/description/due (the card stays in the list it was moved to)
    trello_card_upsert = function(card_id, list_id, name, desc, due = "") {
      q <- list(name = name, desc = desc)
      if (nzchar(due %||% "")) q$due <- due
      card <- if (nzchar(card_id %||% "")) self$trello_call("PUT", paste0("cards/", card_id), q)
              else self$trello_call("POST", "cards", c(q, list(idList = list_id, pos = "bottom")))
      list(id = card$id, url = card$shortUrl %||% card$url %||% "")
    },

    set_jira_credentials = function(url, email, token, project_key) {
      self$jira_url <- url
      self$jira_email <- email
      self$jira_token <- token
      self$jira_project_key <- project_key
    },

    test_jira_connection = function() {
      if (is.null(self$jira_url) || is.null(self$jira_email) || is.null(self$jira_token)) stop("Jira credentials not set")
      auth_encoded <- openssl::base64_encode(charToRaw(paste0(self$jira_email, ":", self$jira_token)))
      response <- httr::GET(url = paste0(self$jira_url, "/rest/api/3/myself"),
                             httr::add_headers(Authorization = paste("Basic", auth_encoded), "Content-Type" = "application/json"))
      if (httr::status_code(response) != 200) {
        self$jira_connected <- FALSE
        stop(paste("Connection failed:", httr::status_code(response)))
      }
      self$jira_connected <- TRUE
      user_data <- httr::content(response)
      list(success = TRUE, name = user_data$displayName)
    },

    create_jira_issue = function(summary, description, issue_type, priority = NULL, labels = NULL) {
      auth_encoded <- openssl::base64_encode(charToRaw(paste0(self$jira_email, ":", self$jira_token)))
      issue_data <- list(fields = list(project = list(key = self$jira_project_key), summary = summary,
                                        description = description, issuetype = list(name = issue_type)))
      if (!is.null(priority)) issue_data$fields$priority <- list(name = priority)
      if (!is.null(labels) && length(labels) > 0) issue_data$fields$labels <- labels

      response <- httr::POST(url = paste0(self$jira_url, "/rest/api/3/issue"),
                              httr::add_headers(Authorization = paste("Basic", auth_encoded), "Content-Type" = "application/json"),
                              body = jsonlite::toJSON(issue_data, auto_unbox = TRUE), encode = "json")

      if (httr::status_code(response) == 201) list(success = TRUE, key = httr::content(response)$key)
      else list(success = FALSE, error = httr::status_code(response))
    },

    set_gantt_smtp_config = function(host, port, user, password, use_ssl) {
      self$gantt_smtp_config <- list(host = host, port = port, user = user, password = password, ssl = use_ssl)
    },

    test_gantt_email_connection = function() {
      if (length(self$gantt_smtp_config) == 0) stop("Email configuration not set")
      cfg <- self$gantt_smtp_config
      self$gantt_email_connected <- FALSE
      send_email_with_curl(from = cfg$user, to = cfg$user, subject = "Test Email - Gantt to Tickets",
                           body = "Test Email\n\nThis is a test email from the Gantt to Tickets Converter suite.\nYour email configuration is working correctly!",
                           host = cfg$host, port = cfg$port, username = cfg$user, password = cfg$password, ssl = isTRUE(cfg$ssl))
      self$gantt_email_connected <- TRUE
      invisible(TRUE)
    },

    send_gantt_email = function(to, subject, body, cc = NULL) {
      if (!self$gantt_email_connected) stop("Email not configured")
      cfg <- self$gantt_smtp_config
      send_email_with_curl(from = cfg$user, to = to, cc = cc, subject = subject, body = body,
                           host = cfg$host, port = cfg$port, username = cfg$user, password = cfg$password, ssl = isTRUE(cfg$ssl))
      invisible(TRUE)
    },

    empty_gantt_contacts_df = function() {
      data.frame(Country = character(), City = character(), Organization = character(), Full_Name = character(),
                 LinkedIn = character(), Email = character(), Phone = character(), Date_Added = character(),
                 stringsAsFactors = FALSE)
    },

    save_gantt_contacts = function() {
      writexl::write_xlsx(self$gantt_contacts_data, self$gantt_contacts_file)
    },

    # ---- Gantt task log in BigQuery (from FundingGanttContactsCollaboration) ----
    # Append-only: every save / submission adds rows, nothing is overwritten.
    bq_insert_gantt_tasks = function(data_frame, log_stage, upload_batch) {
      if (isTRUE(self$bq_authenticated)) self$bq_need("gantt_tasks")
      if (!isTRUE(self$bq_authenticated)) stop("Not authenticated to BigQuery")
      cols <- c("id", "created_at", "upload_batch", "log_stage", "task_name", "description", "start_date", "end_date",
                "duration_days", "assignee", "priority", "status", "labels", "additional_notes", "submission_result",
                "time_zone")
      data_frame$upload_batch <- upload_batch
      data_frame$log_stage <- log_stage
      if (is.null(data_frame$time_zone)) data_frame$time_zone <- bos_tz_value(self$gantt_time_zone)
      for (col in cols) if (!col %in% names(data_frame)) data_frame[[col]] <- ""
      start_id <- tryCatch({
        res <- bigrquery::bq_table_download(bigrquery::bq_project_query(self$bq_project_id,
          sprintf("SELECT COALESCE(MAX(id), 0) AS max_id FROM `%s`", self$bq_full_table_gantt_tasks)))
        as.integer(res$max_id) + 1L
      }, error = function(e) 1L)
      data_frame$id <- seq(start_id, length.out = nrow(data_frame))
      data_frame$created_at <- Sys.time()
      if (!isTRUE(self$bq_time_zone_ready[["gantt_tasks"]])) self$bq_ensure_time_zone_column("gantt_tasks")
      if (!isTRUE(self$bq_time_zone_ready[["gantt_tasks"]])) cols <- setdiff(cols, "time_zone")   # older table: still accepts the rows
      data_frame <- data_frame[, cols]
      for (col in setdiff(cols, c("id", "created_at"))) data_frame[[col]] <- as.character(data_frame[[col]])
      bigrquery::bq_table_upload(bigrquery::bq_table(self$bq_project_id, self$bq_dataset_id, self$bq_table_gantt_tasks),
                                 data_frame, create_disposition = "CREATE_IF_NEEDED", write_disposition = "WRITE_APPEND")
      cat("\u2705 [BigQuery] Inserted", nrow(data_frame), "row(s) ->", self$bq_full_table_gantt_tasks, "\n")
      nrow(data_frame)
    },
    bq_get_gantt_tasks = function(limit = 500) {
      if (isTRUE(self$bq_authenticated)) self$bq_need("gantt_tasks")
      if (!isTRUE(self$bq_authenticated)) return(data.frame())
      tryCatch(self$bq_query(sprintf("SELECT * FROM `%s` ORDER BY created_at DESC LIMIT %d",
                                     self$bq_full_table_gantt_tasks, as.integer(limit))),
               error = function(e) { cat("\u26a0\ufe0f  [bq_get_gantt_tasks] Query failed:", conditionMessage(e), "\n"); data.frame() })
    },

    # ---- Slack session (Online Collaboration) ----
    slack_set_session = function(token, info) {
      self$slack_token <- token
      self$slack_state(c(list(ok = TRUE), info))
    },
    slack_sign_out = function() {
      self$slack_token <- NULL
      self$slack_users <- NULL
      self$slack_state(list(ok = FALSE))
    },
    slack_log_add = function(method, result, secs = NA) {
      line <- sprintf("[%s] %s - %s%s", format(Sys.time(), "%H:%M:%S"), method, result,
                      if (is.na(secs)) "" else sprintf(" (%.1fs)", secs))
      self$slack_log(head(c(line, self$slack_log()), 500))
    },

    trigger_state_update_gantt = function() {
      self$state_trigger_gantt(self$state_trigger_gantt() + 1)
      cat("🔔 [Gantt to Tickets] state trigger fired\n")
    },

    # =====================================================================
    # AUDIO TRANSCRIPTION (Whisper + ChatGPT/OpenAI, separate keys from
    # both each other and from api_manager$openai_api_key - see field comments above)
    # =====================================================================

    set_whisper_credentials = function(api_key, model = "whisper-1", language = "") {
      self$whisper_api_key <- api_key
      self$whisper_model <- model
      self$whisper_language <- language
      invisible(self)
    },

    set_chatgpt_credentials = function(api_key, model = "gpt-4o-mini", temperature = NULL, max_tokens = NULL) {
      self$chatgpt_api_key <- api_key
      self$chatgpt_model <- model
      if (!is.null(temperature) && !is.na(temperature)) self$chatgpt_temperature <- as.numeric(temperature)
      if (!is.null(max_tokens) && !is.na(max_tokens)) self$chatgpt_max_tokens <- as.integer(max_tokens)
      invisible(self)
    },

    test_whisper_connection = function() {
      if (nchar(trimws(self$whisper_api_key)) == 0) return(list(success = FALSE, message = "API key not set"))
      tryCatch({
        response <- httr::GET("https://api.openai.com/v1/models",
                               httr::add_headers(Authorization = paste("Bearer", self$whisper_api_key)),
                               httr::timeout(10))
        if (httr::status_code(response) == 200) list(success = TRUE, message = "✓ API connection successful!")
        else list(success = FALSE, message = paste("✗ HTTP Error:", httr::status_code(response)))
      }, error = function(e) list(success = FALSE, message = paste("✗ Connection failed:", e$message)))
    },

    test_chatgpt_connection = function() {
      if (nchar(trimws(self$chatgpt_api_key)) == 0) return(list(success = FALSE, message = "API key not set"))
      tryCatch({
        response <- httr::GET("https://api.openai.com/v1/models",
                               httr::add_headers(Authorization = paste("Bearer", self$chatgpt_api_key)),
                               httr::timeout(10))
        if (httr::status_code(response) == 200) list(success = TRUE, message = "✓ API connection successful!")
        else list(success = FALSE, message = paste("✗ HTTP Error:", httr::status_code(response)))
      }, error = function(e) list(success = FALSE, message = paste("✗ Connection failed:", e$message)))
    },

    # Sends ONE file to Whisper. It is only re-sent when OpenAI explicitly
    # refused it without processing (HTTP 429 rate limit / 5xx) or the
    # connection could not be opened at all. Timeouts and dropped connections
    # are NOT retried: the old behaviour re-uploaded the same file up to 3
    # times, which is why the same audio was transcribed (and billed) 3-4 times.
    # `log` is an optional function(msg) used for live progress messages.
    transcribe_audio = function(file_path, use_timeout = FALSE, timeout_seconds = NULL, log = NULL) {
      say <- function(msg) if (is.function(log)) log(msg) else cat("[Whisper]", msg, "\n")
      if (nchar(trimws(self$whisper_api_key)) == 0) stop("Whisper API key not set")

      file_size_mb <- file.size(file_path) / (1024^2)
      if (file_size_mb > 25) {
        stop("File too large. OpenAI Whisper API limit is 25MB. Current file: ", round(file_size_mb, 2),
             "MB - split it first in 'Audio Converter & Splitter'")
      }

      actual_timeout <- if (isTRUE(use_timeout) && !is.null(timeout_seconds) && timeout_seconds > 0) {
        timeout_seconds
      } else {
        max(180, min(1800, ceiling(file_size_mb * 60)))
      }

      url <- "https://api.openai.com/v1/audio/transcriptions"
      body <- list(file = httr::upload_file(file_path), model = self$whisper_model %||% "whisper-1")
      if (nchar(self$whisper_language %||% "") > 0) body$language <- self$whisper_language

      max_attempts <- 3
      for (attempt in seq_len(max_attempts)) {
        if (attempt > 1) say(sprintf("   ↻ Retry %d of %d", attempt - 1, max_attempts - 1))

        response <- tryCatch(
          httr::POST(
            url, httr::add_headers(Authorization = paste("Bearer", self$whisper_api_key)),
            body = body, encode = "multipart", httr::timeout(actual_timeout),
            httr::config(connecttimeout = 60)
          ),
          error = function(e) e
        )

        if (inherits(response, "error")) {
          msg <- conditionMessage(response)
          never_sent <- grepl("resolve host|Failed to connect|Couldn't connect|Could not connect", msg, ignore.case = TRUE)
          if (never_sent && attempt < max_attempts) {
            say(sprintf("   ⚠️ Could not reach OpenAI (%s) - waiting %d sec", msg, 2^attempt))
            Sys.sleep(2^attempt)
            next
          }
          if (grepl("timed out|timeout", msg, ignore.case = TRUE)) {
            stop(sprintf("No response from Whisper within %d sec. Not re-sending (to avoid duplicate transcriptions). Tick 'Use custom timeout' and set a higher value.", actual_timeout))
          }
          stop("Network error: ", msg)
        }

        status <- httr::status_code(response)
        if (status == 200) {
          return(httr::content(response, "parsed")$text)
        }
        detail <- substr(httr::content(response, "text", encoding = "UTF-8"), 1, 300)
        if (status == 401) stop("Authentication failed (HTTP 401). Check your API key.")
        if (status == 413) stop("File too large for API (max 25MB).")
        if ((status == 429 || status >= 500) && attempt < max_attempts) {
          wait <- if (status == 429) 5 * attempt else 2^attempt
          say(sprintf("   ⚠️ OpenAI returned HTTP %d (request not processed) - waiting %d sec", status, wait))
          Sys.sleep(wait)
          next
        }
        stop(sprintf("HTTP %d: %s", status, detail))
      }
      stop("Transcription failed after ", max_attempts, " attempts")
    },

    analyze_text = function(text, max_words = 500, custom_prompt = NULL, timeout_seconds = NULL, max_tokens = NULL) {
      if (nchar(trimws(self$chatgpt_api_key)) == 0) stop("ChatGPT API key not set")

      system_prompt <- if (!is.null(custom_prompt) && nchar(trimws(custom_prompt)) > 0) {
        custom_prompt
      } else {
        paste0("Summarize the following text in no more than ", max_words, " words. Focus on the key points and main ideas.")
      }

      body <- list(
        model = self$chatgpt_model,
        messages = list(list(role = "system", content = system_prompt), list(role = "user", content = text)),
        max_tokens = if (!is.null(max_tokens)) as.integer(max_tokens) else max_words * 2,
        temperature = if (!is.null(self$chatgpt_temperature)) self$chatgpt_temperature else 0.7
      )

      response <- httr::POST(
        "https://api.openai.com/v1/chat/completions",
        httr::add_headers(Authorization = paste("Bearer", self$chatgpt_api_key), "Content-Type" = "application/json"),
        body = jsonlite::toJSON(body, auto_unbox = TRUE), encode = "raw",
        httr::timeout(if (!is.null(timeout_seconds)) timeout_seconds else 180)
      )

      status <- httr::status_code(response)
      if (status != 200) stop("API Error ", status, ": ", httr::content(response, "text", encoding = "UTF-8"))

      httr::content(response, "parsed")$choices[[1]]$message$content
    },

    empty_transcriptions_df = function() {
      data.frame(timestamp = character(), filename = character(), word_count = numeric(),
                 processing_time = numeric(), file_size = numeric(), stringsAsFactors = FALSE)
    },

    add_transcription_record = function(filename, word_count, processing_time, file_size) {
      new_row <- data.frame(timestamp = as.character(Sys.time()), filename = filename, word_count = word_count,
                             processing_time = processing_time, file_size = file_size, stringsAsFactors = FALSE)
      self$transcriptions <- rbind(self$transcriptions, new_row)
      self$trigger_state_update_audio()
    },

    trigger_state_update_audio = function() {
      self$state_trigger_audio(self$state_trigger_audio() + 1)
    },

    # =====================================================================
    # RECEIPT PROCESSOR (OpenAI Vision - gpt-4o)
    # =====================================================================

    init_receipt_storage = function() {
      if (!dir.exists(self$receipt_folder)) dir.create(self$receipt_folder, recursive = TRUE)
      if (!file.exists(self$receipt_excel_filename)) {
        empty_df <- data.frame(
          receipt_id = character(), filename = character(), provider = character(), amount = numeric(),
          date = character(), description = character(), processed_timestamp = character(),
          Labour = integer(), Overheads = integer(), Materials = integer(), Capital_Usage = integer(),
          TS = integer(), Contractor = integer(), stringsAsFactors = FALSE
        )
        openxlsx::write.xlsx(empty_df, self$receipt_excel_filename)
      }
    },

    test_receipt_api_connection = function() {
      if (nchar(trimws(self$receipt_api_key)) == 0) {
        return(list(success = FALSE, message = "Please enter and save your API key first."))
      }
      tryCatch({
        response <- httr::POST(
          url = "https://api.openai.com/v1/chat/completions",
          httr::add_headers(Authorization = paste("Bearer", self$receipt_api_key), "Content-Type" = "application/json"),
          body = list(model = "gpt-4o", messages = list(list(role = "user",
                      content = "Say 'API test successful' if you receive this message.")), max_tokens = 10),
          encode = "json", httr::timeout(30)
        )
        status <- httr::status_code(response)
        if (status == 200) {
          list(success = TRUE, message = paste("✓ Success! API connection is working correctly. You can now process receipts.\n\nResponse received at:", format(Sys.time(), "%Y-%m-%d %H:%M:%S")))
        } else if (status == 401) {
          list(success = FALSE, message = "✗ Authentication Failed (401): Your API key is invalid or has expired. Please check your key at https://platform.openai.com/api-keys")
        } else if (status == 429) {
          list(success = FALSE, message = "✗ Rate Limit Exceeded (429): Too many requests. Please wait a moment and try again.")
        } else {
          list(success = FALSE, message = paste("✗ Error: API returned status code:", status))
        }
      }, error = function(e) list(success = FALSE, message = paste("✗ Connection Error: Could not connect to OpenAI API:", e$message)))
    },

    # Extracts provider/amount/date/description from a receipt image via
    # OpenAI Vision. Returns a list with those fields, or list(error=...).
    call_receipt_api = function(file_path, filename) {
      if (nchar(trimws(self$receipt_api_key)) == 0) return(list(error = "API key not set"))

      base64_data <- encode_file(file_path)
      media_type <- get_media_type(filename)
      if (media_type == "application/pdf") {
        return(list(error = "PDF files are not supported with OpenAI Vision API. Please use JPG/JPEG images only."))
      }

      body <- list(
        model = "gpt-4o",
        messages = list(list(role = "user", content = list(
          list(type = "image_url", image_url = list(url = paste0("data:", media_type, ";base64,", base64_data))),
          list(type = "text", text = paste0(
            "Please analyze this purchase receipt and extract the following information:\n\n",
            "1. Provider/Seller name\n",
            "2. Final amount paid - IMPORTANT: Return ONLY the numeric value without any currency symbols (£, $, etc.). Just the number like 18.34\n",
            "3. Date of payment (in YYYY-MM-DD format if possible)\n",
            "4. Description of items or services purchased (brief summary)\n\n",
            "Respond ONLY with a valid JSON object in this exact format:\n{\n",
            '  "provider": "Name of provider/seller",\n  "amount": 18.34,\n  "date": "2025-11-13",\n  "description": "Brief description of items/services"\n}\n\n',
            "CRITICAL: The amount field must be a NUMBER (like 18.34), NOT a string with currency symbol.\n",
            "DO NOT include any text outside the JSON object. DO NOT use markdown code blocks or backticks. Return ONLY the JSON object."
          ))
        ))),
        max_tokens = 500
      )

      response <- tryCatch({
        httr::POST(url = "https://api.openai.com/v1/chat/completions",
                    httr::add_headers(Authorization = paste("Bearer", self$receipt_api_key), "Content-Type" = "application/json"),
                    body = body, encode = "json", httr::timeout(60))
      }, error = function(e) list(error = paste("API request failed:", e$message)))

      if ("error" %in% names(response)) return(response)

      status <- httr::status_code(response)
      if (status == 200) {
        content <- httr::content(response, "parsed")
        if (!is.null(content$choices) && length(content$choices) > 0) {
          response_text <- content$choices[[1]]$message$content
          response_text <- trimws(gsub("```json\\s*|```\\s*", "", response_text))
          tryCatch(jsonlite::fromJSON(response_text), error = function(e) {
            list(error = paste("Failed to parse JSON response:", e$message, "\nRaw response:", substr(response_text, 1, 200)))
          })
        } else {
          list(error = "API returned empty response")
        }
      } else if (status == 401) {
        list(error = "Authentication failed (401). Your API key is invalid. Check Settings tab.")
      } else if (status == 429) {
        list(error = "Rate limit exceeded (429). Please wait a moment and try again.")
      } else if (status == 400) {
        error_content <- tryCatch(httr::content(response, "text", encoding = "UTF-8"), error = function(e) "Unknown error")
        list(error = paste("Bad request (400):", error_content))
      } else {
        list(error = paste("API error: Status code", status))
      }
    },

    # For train/accommodation receipts, asks the model to condense the
    # description into a short route/city string for the saved filename.
    get_receipt_smart_description = function(provider, description) {
      provider_lower <- tolower(provider)
      description_lower <- tolower(description)
      smart_description <- description

      if (grepl("train|rail|railway|trainline", provider_lower) || grepl("train|rail|railway", description_lower)) {
        train_response <- tryCatch({
          httr::POST(
            url = "https://api.openai.com/v1/chat/completions",
            httr::add_headers(Authorization = paste("Bearer", self$receipt_api_key), "Content-Type" = "application/json"),
            body = list(model = "gpt-4o", messages = list(list(role = "user", content = paste0(
              "From this train receipt description: '", description,
              "'\n\nExtract ONLY the origin station and destination station.\n",
              "Format: OriginStation to DestinationStation\nExample: 'London Euston to Manchester Piccadilly'\n",
              "Keep station names clear and concise. Maximum 40 characters total.\nReturn ONLY the formatted route, nothing else."
            ))), max_tokens = 50),
            encode = "json", httr::timeout(30)
          )
        }, error = function(e) NULL)

        if (!is.null(train_response) && httr::status_code(train_response) == 200) {
          train_content <- httr::content(train_response, "parsed")
          if (!is.null(train_content$choices) && length(train_content$choices) > 0) {
            extracted_route <- trimws(train_content$choices[[1]]$message$content)
            if (nchar(extracted_route) > 0 && nchar(extracted_route) <= 60) smart_description <- extracted_route
          }
        }
      }

      if (grepl("booking\\.com|airbnb|hotel|hostel|accommodation", provider_lower) || grepl("hotel|accommodation|stay|night", description_lower)) {
        city_match <- gsub(".*?\\b(in|at)\\s+([A-Za-z\\s]+).*", "\\2", description, ignore.case = TRUE)
        if (city_match != description && nchar(city_match) > 0 && nchar(city_match) < 30) smart_description <- city_match
      }

      smart_description
    },

    # =====================================================================
    # VISUAL MEDIA (DALL-E image generation + ChatGPT text enrichment)
    # =====================================================================

    empty_generated_images_df = function() {
      data.frame(timestamp = character(), prompt = character(), model = character(),
                 size = character(), filepath = character(), stringsAsFactors = FALSE)
    },

    # Calls OpenAI's image-generation endpoint using the shared openai_api_key.
    # Returns list(success=TRUE, filepath=<temp .png>, b64_data=, revised_prompt=) or throws.
    generate_dalle_image = function(prompt, model = "dall-e-3", size = "1024x1024", quality = "standard", style = "vivid") {
      if (nchar(trimws(self$openai_api_key)) == 0) {
        stop("OpenAI API key not set. Please configure in API Settings > ChatGPT API Config.")
      }

      url <- "https://api.openai.com/v1/images/generations"

      body <- if (model == "dall-e-3") {
        list(model = model, prompt = prompt, n = 1, size = size, quality = quality, style = style, response_format = "b64_json")
      } else {
        list(model = model, prompt = prompt, n = 1, size = size, response_format = "b64_json")
      }

      response <- httr::POST(
        url, httr::add_headers(Authorization = paste("Bearer", self$openai_api_key), "Content-Type" = "application/json"),
        body = jsonlite::toJSON(body, auto_unbox = TRUE), encode = "raw",
        httr::timeout(120), httr::config(connecttimeout = 60)
      )

      status <- httr::status_code(response)
      if (status != 200) {
        error_content <- httr::content(response, "text", encoding = "UTF-8")
        if (status == 401) stop("Authentication failed. Check your ChatGPT/OpenAI API key in API Settings.")
        else if (status == 429) stop("Rate limit exceeded. Wait a few minutes and try again.")
        else if (status == 400) stop(paste("Bad request. Please check your prompt and try again. Details:", error_content))
        else stop(paste("API Error (Status", status, "):", error_content))
      }

      content_result <- httr::content(response, "parsed", encoding = "UTF-8")
      if (is.null(content_result$data) || length(content_result$data) == 0) stop("No image data returned from DALL-E")

      b64_image <- content_result$data[[1]]$b64_json
      if (is.null(b64_image) || nchar(b64_image) == 0) stop("Empty image data from DALL-E")

      image_binary <- base64enc::base64decode(b64_image)
      temp_file <- tempfile(fileext = ".png")
      writeBin(image_binary, temp_file)

      new_record <- data.frame(timestamp = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), prompt = substr(prompt, 1, 100),
                                model = model, size = size, filepath = temp_file, stringsAsFactors = FALSE)
      self$generated_images <- rbind(self$generated_images, new_record)

      list(success = TRUE, filepath = temp_file, b64_data = b64_image,
           revised_prompt = content_result$data[[1]]$revised_prompt %||% prompt)
    },

    # Converts/saves a generated image (PNG source) to jpg/png/gif/tiff/svg/pdf.
    save_image_with_format = function(source_path, output_path, format, dpi = 300) {
      tryCatch({
        img <- magick::image_read(source_path)
        info <- magick::image_info(img)

        if (format %in% c("jpg", "jpeg")) {
          img <- magick::image_convert(img, format = "jpeg")
          magick::image_write(img, path = output_path, format = "jpeg", quality = 100, density = dpi)
        } else if (format == "png") {
          img <- magick::image_convert(img, format = "png")
          magick::image_write(img, path = output_path, format = "png", density = dpi)
        } else if (format == "gif") {
          img <- magick::image_convert(img, format = "gif")
          magick::image_write(img, path = output_path, format = "gif")
        } else if (format == "tiff") {
          img <- magick::image_convert(img, format = "tiff")
          magick::image_write(img, path = output_path, format = "tiff", compression = "LZW", density = dpi)
        } else if (format == "svg") {
          img_png <- magick::image_convert(img, format = "png")
          png_b64 <- base64enc::base64encode(magick::image_write(img_png, format = "png"))
          svg_content <- sprintf(
            '<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" viewBox="0 0 %d %d">\n  <image width="%d" height="%d" xlink:href="data:image/png;base64,%s"/>\n</svg>',
            info$width, info$height, info$width, info$height, info$width, info$height, png_b64
          )
          writeLines(svg_content, output_path)
        } else if (format == "pdf") {
          img_pdf <- magick::image_convert(img, format = "pdf")
          magick::image_write(img_pdf, path = output_path, format = "pdf", density = dpi)
        } else {
          stop("Unsupported format: ", format)
        }

        list(success = TRUE, message = paste0("Image saved successfully as ", toupper(format), "!"))
      }, error = function(e) list(success = FALSE, message = paste("Error:", e$message)))
    },

    set_pending_prompt_visual_media = function(text) { self$pending_prompt_visual_media(text) }
  )
)

# ---------------------------------------------------------------------------
# SMTP raw-send helper (used by APIManager$send_email)
# ---------------------------------------------------------------------------

# Sends one email through the SMTP server with curl (Titan / GoDaddy: smtpout.secureserver.net:465; also Gmail, Outlook).
# Port 465 = SSL from the start (smtps://); other ports (587) = plain connection upgraded to TLS (STARTTLS, smtp:// + --ssl-reqd).
# Used by Communications > Send Email and Gantt to Tickets. Stops with curl's message when the server refuses the email.
# calendar: optional list(text = <.ics text>, method = "REQUEST", filename = "invite.ics"). It goes in as an inline
# text/calendar part (email apps then show Yes / No / Maybe) and again as an .ics attachment.
send_email_with_curl <- function(from, to, subject, body, host, port, username, password, attachments = NULL, cc = NULL, ssl = TRUE,
                                 calendar = NULL) {
  boundary <- paste0("----=_Part_", sprintf("%.0f", as.numeric(Sys.time()) * 1000), "_", sample.int(1e6, 1))   # (as.integer overflowed to NA)
  cc <- cc[nzchar(trimws(cc %||% character(0)))]

  email_content <- c(
    paste0("From: ", from),
    paste0("To: ", paste(to, collapse = ", ")),
    if (length(cc)) paste0("Cc: ", paste(cc, collapse = ", ")),
    paste0("Subject: ", subject),
    paste0("Date: ", format(Sys.time(), "%a, %d %b %Y %H:%M:%S %z")),
    "MIME-Version: 1.0"
  )

  if ((!is.null(attachments) && length(attachments) > 0) || !is.null(calendar)) {
    email_content <- c(email_content, paste0('Content-Type: multipart/mixed; boundary="', boundary, '"'), "", paste0("--", boundary))
    if (is.null(calendar)) {
      email_content <- c(email_content, "Content-Type: text/plain; charset=UTF-8", "Content-Transfer-Encoding: 8bit", "", body, "")
    } else {
      alt <- paste0(boundary, "_alt")
      method <- calendar$method %||% "REQUEST"
      email_content <- c(email_content,
        paste0('Content-Type: multipart/alternative; boundary="', alt, '"'), "",
        paste0("--", alt), "Content-Type: text/plain; charset=UTF-8", "Content-Transfer-Encoding: 8bit", "", body, "",
        paste0("--", alt), paste0("Content-Type: text/calendar; charset=UTF-8; method=", method),
        "Content-Transfer-Encoding: base64", "",
        base64enc::base64encode(charToRaw(enc2utf8(calendar$text)), linewidth = 76, newline = "\r\n"), "",
        paste0("--", alt, "--"), "",
        paste0("--", boundary),
        paste0('Content-Type: application/ics; name="', calendar$filename %||% "invite.ics", '"'),
        "Content-Transfer-Encoding: base64",
        paste0('Content-Disposition: attachment; filename="', calendar$filename %||% "invite.ics", '"'), "",
        base64enc::base64encode(charToRaw(enc2utf8(calendar$text)), linewidth = 76, newline = "\r\n"), "")
    }

    for (att in attachments) {
      if (file.exists(att$path)) {
        file_raw <- readBin(att$path, "raw", file.info(att$path)$size)
        file_b64 <- base64enc::base64encode(file_raw, linewidth = 76, newline = "\r\n")

        ext <- tolower(tools::file_ext(att$name))
        content_type <- switch(ext,
                               "pdf" = "application/pdf",
                               "doc" = "application/msword",
                               "docx" = "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                               "xls" = "application/vnd.ms-excel",
                               "xlsx" = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                               "txt" = "text/plain",
                               "csv" = "text/csv",
                               "jpg" = "image/jpeg",
                               "jpeg" = "image/jpeg",
                               "png" = "image/png",
                               "gif" = "image/gif",
                               "zip" = "application/zip",
                               "application/octet-stream")

        email_content <- c(
          email_content,
          paste0("--", boundary),
          paste0('Content-Type: ', content_type, '; name="', att$name, '"'),
          "Content-Transfer-Encoding: base64",
          paste0('Content-Disposition: attachment; filename="', att$name, '"'),
          "", file_b64, ""
        )
      }
    }
    email_content <- c(email_content, paste0("--", boundary, "--"))
  } else {
    email_content <- c(email_content, "Content-Type: text/plain; charset=UTF-8", "Content-Transfer-Encoding: 8bit", "", body)
  }

  email_file <- tempfile(fileext = ".eml")
  on.exit(if (file.exists(email_file)) file.remove(email_file), add = TRUE)
  con <- file(email_file, "wb")
  writeBin(charToRaw(enc2utf8(paste(gsub("\r?\n", "\r\n", email_content), collapse = "\r\n"))), con)
  close(con)

  scheme <- if (as.character(port) %in% getOption("bos.smtps_ports", "465")) "smtps" else "smtp"   # implicit-TLS ports
  args <- c("--silent", "--show-error", "--url", shQuote(sprintf("%s://%s:%s", scheme, host, port)),
            if (isTRUE(ssl)) "--ssl-reqd",
            "--mail-from", shQuote(from), "--user", shQuote(paste0(username, ":", password)),
            "--upload-file", shQuote(email_file))
  for (recipient in c(to, cc)) args <- c(args, "--mail-rcpt", shQuote(recipient))

  out <- suppressWarnings(system2("curl", args, stdout = TRUE, stderr = TRUE))
  status <- attr(out, "status") %||% 0L
  if (!identical(as.integer(status), 0L)) {
    stop(sprintf("the mail server did not accept the email (curl %s): %s", status, paste(out, collapse = " ")))
  }
  TRUE
}

# rbind for data frames whose columns differ (missing ones are filled with NA)
bos_rbind_fill <- function(a, b) {
  for (c in setdiff(names(b), names(a))) a[[c]] <- if (nrow(a)) NA else logical(0)
  for (c in setdiff(names(a), names(b))) b[[c]] <- if (nrow(b)) NA else logical(0)
  rbind(a, b[, names(a), drop = FALSE])
}

# ---------------------------------------------------------------------------
# FUNDING PROGRAMMES - text format parser, prompt builder, taxonomy cascades
# (ported unchanged from utils_funding_common.R; all now source taxonomy via
# the shared api_manager$bq_get_funding_taxonomy())
# ---------------------------------------------------------------------------

PROGRAMME_FIELDS <- c(
  "programme_name", "category", "country", "city_region",
  "amount_of_money", "conditions", "key_sponsors", "key_organiser_profiles",
  "areas_of_application", "start_date_for_applying", "deadline",
  "recommendations_for_applying", "verified_urls"
)

# 20 Dec 2026 (1.4.19): leftover markup from the model's reply (e.g. a stray "</parameter>") never reaches the stored text
ai_strip_tags <- function(text) {
  if (is.null(text) || !length(text)) return(text)
  gsub("</?(parameter|invoke|function_calls|function_results|result|antml:[a-z_]+)\\b[^>]*>", "", as.character(text), perl = TRUE, ignore.case = TRUE)
}

parse_programme_text <- function(text, default_tz = BOS_DEFAULT_TZ) {
  text <- ai_strip_tags(text)
  lines <- strsplit(text, "\n")[[1]]
  entries <- list()
  current_entry <- list()
  last_field <- NULL

  flush_entry <- function() {
    if (length(current_entry) > 0 && !is.null(current_entry$programme_name)) {
      entries[[length(entries) + 1]] <<- current_entry
    }
  }

  for (line in lines) {
    line <- trimws(line)
    if (line == "") next
    matched <- FALSE

    for (field in PROGRAMME_FIELDS) {
      pat <- paste0("^\\[", field, "\\]:\\s*(.*)$")
      if (grepl(pat, line, ignore.case = TRUE)) {
        value <- trimws(sub(pat, "\\1", line, ignore.case = TRUE))
        if (field == "programme_name") { flush_entry(); current_entry <- list() }
        current_entry[[field]] <- value
        last_field <- field
        matched <- TRUE
        break
      }
    }

    if (!matched && length(current_entry) > 0 && !is.null(last_field) && !grepl("^\\[", line)) {
      current_entry[[last_field]] <- paste(current_entry[[last_field]], line)
    }
  }
  flush_entry()

  if (length(entries) == 0) stop("No valid programme entries found in text")

  parsed_df <- data.frame(
    category = character(), country = character(), city_region = character(),
    programme_name = character(), amount_of_money = character(), conditions = character(),
    key_sponsors = character(), key_organiser_profiles = character(),
    areas_of_application = character(), start_date_for_applying = character(),
    deadline = character(), recommendations_for_applying = character(),
    verified_urls = character(), stringsAsFactors = FALSE
  )

  for (entry in entries) {
    parsed_df <- rbind(parsed_df, data.frame(
      category = entry$category %||% "",
      country = entry$country %||% "",
      city_region = entry$city_region %||% "All",
      programme_name = entry$programme_name %||% "",
      amount_of_money = entry$amount_of_money %||% "",
      conditions = entry$conditions %||% "",
      key_sponsors = entry$key_sponsors %||% "",
      key_organiser_profiles = entry$key_organiser_profiles %||% "",
      areas_of_application = entry$areas_of_application %||% "",
      start_date_for_applying = entry$start_date_for_applying %||% "",
      deadline = entry$deadline %||% "",
      recommendations_for_applying = entry$recommendations_for_applying %||% "",
      verified_urls = entry$verified_urls %||% "",
      stringsAsFactors = FALSE
    ))
  }
  # zone recorded in the text ("[time_zone]: ..."), else the one chosen on the tab
  if (nrow(parsed_df)) parsed_df$time_zone <- bos_tz_from_text(text, bos_tz_value(default_tz))
  parsed_df
}

overwrite_programme_taxonomy <- function(text, category, country, city_region) {
  lines <- strsplit(text, "\n")[[1]]
  for (i in seq_along(lines)) {
    if (grepl("^\\[category\\]:", lines[i], ignore.case = TRUE)) lines[i] <- paste0("[category]: ", category)
    else if (grepl("^\\[country\\]:", lines[i], ignore.case = TRUE)) lines[i] <- paste0("[country]: ", country)
    else if (grepl("^\\[city_region\\]:", lines[i], ignore.case = TRUE)) lines[i] <- paste0("[city_region]: ", city_region)
  }
  paste(lines, collapse = "\n")
}

generate_programme_prompt <- function(category, country, city_region, search_focus, n_results = 4) {
  region_text <- if (identical(city_region, "All") || nchar(trimws(city_region)) == 0) country
                 else paste0(city_region, ", ", country)
  focus_text <- if (nchar(trimws(search_focus)) > 0) search_focus
                else "No further focus provided - use your best judgement for relevant, well-known programmes."

  paste0(
    'You are a research assistant specializing in startup/business funding programmes. ',
    'Find up to ', n_results, ' real, well-known ', category, ' programmes relevant to ', region_text, '. ',
    'Focus area: ', focus_text, '\n\n',
    'CRITICAL ACCURACY RULES:\n',
    '- Only include programmes you have genuine knowledge of. Do NOT invent fictional programmes.\n',
    '- If you are not confident about a specific date, amount, or URL, say so explicitly in that field ',
    '(e.g. "Check official site - exact deadline varies by year") rather than guessing a precise-looking but unverified value.\n',
    '- Dates should be in the format YYYY-MM-DD when known and confident.\n\n',
    'For EACH programme, output EXACTLY this format (no markdown, no extra commentary):\n\n',
    '[programme_name]: Full official name of the programme\n',
    '[category]: ', category, '\n',
    '[country]: ', country, '\n',
    '[city_region]: ', city_region, '\n',
    '[amount_of_money]: Funding amount or range offered (e.g. "Up to EUR 2.5 million" or "Equity-free grant, USD 50,000")\n',
    '[conditions]: Key eligibility conditions (company stage, sector, location requirements, etc.)\n',
    '[key_sponsors]: Who funds/sponsors this programme\n',
    '[key_organiser_profiles]: Names/roles of key people who run or represent the programme, if known\n',
    '[areas_of_application]: Sectors or fields this programme applies to\n',
    '[start_date_for_applying]: When applications open (YYYY-MM-DD if known, otherwise a description)\n',
    '[deadline]: Application deadline (YYYY-MM-DD if known, otherwise a description, e.g. "Rolling basis")\n',
    '[recommendations_for_applying]: Practical tips for a strong application\n',
    '[verified_urls]: Official URL(s) for this programme, comma-separated. Only include URLs you are ',
    'reasonably confident are correct.\n\n',
    'Separate each programme with a blank line. Every field must be present for every programme ',
    '(if something is genuinely unknown, write "Not confirmed - verify on official site").\n\n',
    'Now find and list the programmes.'
  )
}

FUNDING_CATEGORY_ADD_NEW_VALUE <- "__ADD_NEW_CATEGORY_FUND__"
FUNDING_DEFAULT_CATEGORIES <- c("Grant", "Incubator", "Accelerator", "Competition")

funding_category_dropdown_ui <- function(ns) {
  tagList(
    selectInput(ns("category_select"), "Category: *",
                choices = c(setNames(FUNDING_DEFAULT_CATEGORIES, FUNDING_DEFAULT_CATEGORIES),
                            "+ Add New Category" = FUNDING_CATEGORY_ADD_NEW_VALUE)),
    conditionalPanel(
      condition = sprintf("input['%s'] == '%s'", ns("category_select"), FUNDING_CATEGORY_ADD_NEW_VALUE),
      textInput(ns("new_category_text"), "New Category Name:", placeholder = "e.g., Fellowship, Award")
    )
  )
}

setup_funding_category_cascade <- function(input, output, session, api_manager) {
  taxonomy <- reactive({
    api_manager$state_trigger_funding()
    if (!api_manager$bq_authenticated) return(data.frame(category = character(), stringsAsFactors = FALSE))
    tryCatch(api_manager$bq_get_funding_taxonomy(), error = function(e) data.frame(category = character(), stringsAsFactors = FALSE))
  })

  observeEvent(taxonomy(), {
    tax <- taxonomy()
    stored <- sort(unique(tax$category[nchar(trimws(tax$category)) > 0]))
    all_categories <- sort(unique(c(FUNDING_DEFAULT_CATEGORIES, stored)))
    choices <- c(setNames(all_categories, all_categories), "+ Add New Category" = FUNDING_CATEGORY_ADD_NEW_VALUE)
    current <- isolate(input$category_select)
    selected <- if (!is.null(current) && current %in% choices) current else all_categories[1]
    updateSelectInput(session, "category_select", choices = choices, selected = selected)
  }, ignoreNULL = FALSE)

  reactive({
    if (identical(input$category_select, FUNDING_CATEGORY_ADD_NEW_VALUE)) trimws(input$new_category_text %||% "")
    else input$category_select %||% ""
  })
}

FUNDING_COUNTRY_ADD_NEW_VALUE <- "__ADD_NEW_COUNTRY_FUND__"
FUNDING_CITYREGION_ADD_NEW_VALUE <- "__ADD_NEW_CITYREGION_FUND__"

funding_country_cityregion_dropdown_ui <- function(ns) {
  tagList(
    selectInput(ns("country_select"), "Country: *",
                choices = c("+ Add New Country" = FUNDING_COUNTRY_ADD_NEW_VALUE)),
    conditionalPanel(
      condition = sprintf("input['%s'] == '%s'", ns("country_select"), FUNDING_COUNTRY_ADD_NEW_VALUE),
      textInput(ns("new_country_text"), "New Country Name:", placeholder = "e.g., Germany")
    ),
    selectInput(ns("cityregion_select"), "City / Region:",
                choices = c("All" = "All", "+ Add New City/Region" = FUNDING_CITYREGION_ADD_NEW_VALUE)),
    conditionalPanel(
      condition = sprintf("input['%s'] == '%s'", ns("cityregion_select"), FUNDING_CITYREGION_ADD_NEW_VALUE),
      textInput(ns("new_cityregion_text"), "New City/Region Name:", placeholder = "e.g., Bavaria, Berlin")
    )
  )
}

setup_funding_country_cityregion_cascade <- function(input, output, session, api_manager) {
  taxonomy <- reactive({
    api_manager$state_trigger_funding()
    if (!api_manager$bq_authenticated) return(data.frame(country = character(), city_region = character(), stringsAsFactors = FALSE))
    tryCatch(api_manager$bq_get_funding_taxonomy(), error = function(e) data.frame(country = character(), city_region = character(), stringsAsFactors = FALSE))
  })

  observeEvent(taxonomy(), {
    tax <- taxonomy()
    countries <- sort(unique(tax$country[nchar(trimws(tax$country)) > 0]))
    choices <- c("+ Add New Country" = FUNDING_COUNTRY_ADD_NEW_VALUE, setNames(countries, countries))
    current <- isolate(input$country_select)
    selected <- if (!is.null(current) && current %in% choices) current else FUNDING_COUNTRY_ADD_NEW_VALUE
    updateSelectInput(session, "country_select", choices = choices, selected = selected)
  }, ignoreNULL = FALSE)

  observeEvent(input$country_select, {
    tax <- taxonomy()
    base_choices <- c("All" = "All", "+ Add New City/Region" = FUNDING_CITYREGION_ADD_NEW_VALUE)
    if (is.null(input$country_select) || input$country_select == FUNDING_COUNTRY_ADD_NEW_VALUE) {
      updateSelectInput(session, "cityregion_select", choices = base_choices)
      return()
    }
    regions <- sort(unique(tax$city_region[tax$country == input$country_select &
                                            nchar(trimws(tax$city_region)) > 0 & tax$city_region != "All"]))
    if (length(regions) == 0) {
      updateSelectInput(session, "cityregion_select", choices = base_choices)
    } else {
      updateSelectInput(session, "cityregion_select",
                        choices = c("All" = "All", setNames(regions, regions),
                                    "+ Add New City/Region" = FUNDING_CITYREGION_ADD_NEW_VALUE))
    }
  }, ignoreInit = TRUE)

  reactive({
    country <- if (identical(input$country_select, FUNDING_COUNTRY_ADD_NEW_VALUE)) trimws(input$new_country_text %||% "") else input$country_select %||% ""
    city_region <- if (identical(input$cityregion_select, FUNDING_CITYREGION_ADD_NEW_VALUE)) trimws(input$new_cityregion_text %||% "") else input$cityregion_select %||% "All"
    list(country = country, city_region = city_region)
  })
}

# ---------------------------------------------------------------------------
# STRATEGY CANVASES - shared taxonomy cascade for the 3 "view" subtabs
# (BM Canvas, DE Canvas, DE Roadmap). Every view module names its selectInputs
# "business_area" / "project" / "business_focus" / "load_btn" inside its own
# module namespace, so this one function works for all three unchanged.
# ---------------------------------------------------------------------------

# 1.4.24 (owner 06:50): the canvas View tabs get the same two buttons as the other groups, under the canvas:
#   "Save to BigQuery" (stores the canvas on screen as a new version) and
#   "Save, draw & export (HTML, PDF, PNG)" (stores it, then saves the files ticked in the Save bar to the folder).
canvas_view_actions_ui <- function(ns) shiny::fluidRow(style = "margin:10px 0 6px 0;",
  shiny::column(6, shiny::actionButton(ns("cv_pipe"), "Save, draw & export (HTML, PDF, PNG)", icon = shiny::icon("wand-magic-sparkles"), class = "btn-warning btn-lg", width = "100%",
                                       title = "Save this canvas to BigQuery, then save it as HTML, PDF and PNG in the save folder")),
  shiny::column(6, shiny::actionButton(ns("cv_bq"), "Save to BigQuery", icon = shiny::icon("cloud-upload-alt"), class = "btn-success btn-lg", width = "100%",
                                       title = "Store the canvas shown as a new version in BigQuery")))

canvas_view_actions_server <- function(input, session, api_manager, loaded, insert, saver) {
  store <- function() {
    r <- loaded()
    if (is.null(r)) { shiny::showNotification("Load a canvas first (or make one in the Generate tab) - the template is not stored.", type = "warning"); return(FALSE) }
    if (!isTRUE(api_manager$bq_authenticated)) { shiny::showNotification("Please authenticate first (API Settings > BigQuery Config)", type = "error"); return(FALSE) }
    f <- lapply(as.list(r[1, , drop = FALSE]), function(v) if (length(v)) as.character(v[[1]]) else "")
    id <- tryCatch(insert(f), error = function(e) e)
    if (inherits(id, "error")) { shiny::showNotification(paste("Not saved to BigQuery:", conditionMessage(id)), type = "error", duration = 15); return(FALSE) }
    shiny::showNotification(paste("\u2713 Saved to BigQuery:", as.character(id)[1]), type = "message"); TRUE
  }
  shiny::observeEvent(input$cv_bq, store())
  shiny::observeEvent(input$cv_pipe, {
    if (!store()) return()
    shiny::showNotification("Saving the files (HTML, PDF, PNG)...", type = "message")
    # 1.4.40: says "saved" only when the files are there (before, it said so even when the files had failed)
    saver$auto_save(function(ok, txt) if (isTRUE(ok)) auto_pipe_say(session, paste0("Save, draw & export finished: saved to BigQuery, and saved as HTML, PDF, PNG.\n", txt), stay = TRUE, open = attr(txt, "open")) else auto_pipe_fail(session, 3, txt))
  })
}

setup_canvas_selection_cascade <- function(input, output, session, api_manager, kind = NULL) {
  taxonomy <- reactive({
    api_manager$state_trigger_canvas()
    if (!api_manager$bq_authenticated) return(api_manager$empty_canvas_taxonomy())
    tryCatch(api_manager$bq_get_canvas_taxonomy(kind = kind), error = function(e) api_manager$empty_canvas_taxonomy())
  })

  observeEvent(taxonomy(), {
    areas <- sort(unique(taxonomy()$business_area[nchar(trimws(taxonomy()$business_area)) > 0]))
    none <- sprintf("No %s saved yet - make one in the Generate tab", c(bm = "Business Model Canvases", de = "DE Canvases", roadmap = "DE Roadmaps")[[kind %||% "bm"]])
    updateSelectInput(session, "business_area", choices = if (length(areas)) c("Select..." = "", areas) else setNames("", none))
  }, ignoreNULL = FALSE)

  observeEvent(input$business_area, {
    if (is.null(input$business_area) || input$business_area == "") {
      updateSelectInput(session, "project", choices = c("Select..." = ""))
      return()
    }
    tax <- taxonomy()
    projects <- sort(unique(tax$project[tax$business_area == input$business_area & nchar(trimws(tax$project)) > 0]))
    if (length(projects) == 0) updateSelectInput(session, "project", choices = c("No projects available" = ""))
    else updateSelectInput(session, "project", choices = c("Select..." = "", projects))
  }, ignoreInit = TRUE)

  observeEvent(input$project, {
    if (is.null(input$project) || input$project == "") {
      updateSelectInput(session, "business_focus", choices = c("Select..." = ""))
      return()
    }
    tax <- taxonomy()
    focuses <- sort(unique(tax$business_focus[tax$business_area == input$business_area & tax$project == input$project &
                                                 nchar(trimws(tax$business_focus)) > 0]))
    if (length(focuses) == 0) updateSelectInput(session, "business_focus", choices = c("No business focus available" = ""))
    else updateSelectInput(session, "business_focus", choices = c("Select..." = "", focuses))
  }, ignoreInit = TRUE)
}

# Renders an HTML fragment for a canvas text field: newline -> <br>, with an
# optional extra class (e.g. "two-column-content" for Cost Structure/Revenue Streams).
canvas_html_field <- function(text, extra_class = "") {
  cls <- paste("section-content", extra_class)
  HTML(paste0('<div class="', trimws(cls), '">', gsub("\n", "<br>", text %||% ""), '</div>'))
}

de_box_html_field <- function(text) {
  HTML(paste0('<div class="de-box-content">', gsub("\n", "<br>", text %||% ""), '</div>'))
}

# ---------------------------------------------------------------------------
# STRATEGY CANVASES - shared field/label constants (used by both the
# "generate" and "view" modules; defined here so they're always available
# regardless of which of those modules is enabled in the registry).
# ---------------------------------------------------------------------------

BM_CANVAS_FIELDS <- c("key_partners", "key_activities", "key_resources", "value_propositions",
                       "customer_relationships", "channels", "customer_segments",
                       "cost_structure", "revenue_streams")
BM_CANVAS_LABELS <- c("Key Partners", "Key Activities", "Key Resources", "Value Propositions",
                       "Customer Relationships", "Channels", "Customer Segments",
                       "Cost Structure", "Revenue Streams")

DE_CANVAS_FIELDS <- c("raison_detre", "initial_market", "value_creation", "competitive_advantage",
                       "customer_acquisition", "product_unit_economics", "sales", "overall_economics",
                       "design_build", "scaling")
DE_CANVAS_LABELS <- c("Raison d'Être", "Initial Market", "Value Creation", "Competitive Advantage",
                       "Customer Acquisition", "Product Unit Economics", "Sales", "Overall Economics",
                       "Design & Build", "Scaling")

ROADMAP_STEP_TITLES <- c(
  "Market Segmentation", "Select a Beachhead Market", "Build an End User Profile",
  "Calculate TAM Size for Beachhead Market", "Profile the Persona for the Beachhead Market",
  "Full Life Cycle Use Case", "High-Level Product Specification", "Quantify the Value Proposition",
  "Identify Your Next 10 Customers", "Define Your Core", "Chart Your Competitive Position",
  "Determine the Customer's Decision-Making Unit", "Map Process to Acquire Paying Customer",
  "Calculate TAM Size for Follow-on Markets", "Design a Business Model", "Set Your Pricing Framework",
  "Calculate Lifetime Value of an Acquired Customer", "Map Sales Process to Acquire a Customer",
  "Calculate the Cost of Customer Acquisition", "Identify Key Assumptions", "Test Key Assumptions",
  "Define the Minimum Viable Business Product (MVBP)", "Show That \"The Dogs Will Eat the Dog Food\"",
  "Develop a Product Plan"
)
ROADMAP_STEP_FIELDS <- sprintf("step_%02d", 1:24)

# Category (for the 5-color legend) each of the 24 roadmap steps belongs to,
# matching the source app's static roadmap-cat1..5 box coloring.
ROADMAP_STEP_CATEGORY <- c(1,1,1,1, 1,2,2,2, 1,2,2,1, 3,3,4,4, 4,3,4,4, 5,5,5,5)
