# live_claude_model(): every saved or configured model goes through here (guide section 17). Anthropic retires ids
# (claude-sonnet-4-5 was retired on 2026-11-30 and every call returned 404), so retired 3.x / 4.x ids map to the current
# model of the same family. Same rule as the phone app's liveClaudeModel() (lib/core/claude.dart).
claude_models <- c("claude-sonnet-5-5", "claude-opus-5-5", "claude-haiku-5-5", "claude-fable-5-2")
live_claude_model <- function(model) {
  m <- tolower(trimws(if (is.null(model) || !length(model) || is.na(model)) "" else as.character(model)[1]))
  if (!nzchar(m)) return("claude-sonnet-5-5")
  if (grepl("fable|mythos", m)) return(m)
  fam <- regmatches(m, regexpr("sonnet|opus|haiku", m)); if (!length(fam)) return("claude-sonnet-5-5")
  # old style "claude-3-5-sonnet-20241022": the version follows "claude-"; new style "claude-sonnet-4-5": it follows the
  # family. A date (8 digits) is never a version.
  v <- regmatches(m, regexec("^claude-([0-9]{1,2})-", m))[[1]]
  if (length(v) < 2) v <- regmatches(m, regexec("(?:sonnet|opus|haiku)-([0-9]{1,2})(?![0-9])", m, perl = TRUE))[[1]]
  major <- if (length(v) >= 2) as.integer(v[2]) else 0L
  if (major >= 5) m else paste0("claude-", fam, "-5-5")
}

# R/utils_api_manager.R
#
# ApiManager - shared credentials object, following the exact convention
# shown in the uploaded reference zips:
#   - API_Configuration_BigQ_Claude.zip: ONE bigquery_auth tab authenticates
#     ONE project+dataset+service-account for ALL suites; each suite gets its
#     own bq_table_<suite> / bq_full_table_<suite> pair. ONE claude_api_config
#     tab authenticates ONE Claude key/model for all suites.
#   - Atlassian_API.zip (gantt_api_config): calls
#     api_manager$set_trello_credentials()/test_trello_connection() and
#     set_jira_credentials()/test_jira_connection() - referenced but NOT
#     defined in that zip (only the module UI/server was included, not the
#     underlying ApiManager methods). Implemented below against the real
#     Trello and Jira Cloud REST APIs.
#
# This app has one BigQuery-backed suite so far: "economic_calendar_summary"
# (bq_table_economic_calendar / bq_full_table_economic_calendar), targeting
# atera-2.business_strategy.economic_calendar_summary — dataset "business_strategy"
# is the confirmed official dataset for this app, shared with the Business
# Operations suite (by design, not a naming collision). The TABLE, however, is
# a name of our own within that dataset, created fresh via CREATE TABLE IF NOT
# EXISTS in authenticate_bigquery() — deliberately NOT the plain "economic_calendar"
# name, since that could collide with a same-named table created by a different
# app/script with an incompatible column layout (this happened once already —
# every insert failed with an opaque "Job ... failed" error until traced back
# to a schema mismatch on a pre-existing table we didn't create). Using our own
# table name means CREATE TABLE IF NOT EXISTS actually creates it matching our
# schema on first connect, rather than silently no-op'ing against someone
# else's differently-shaped table of the same name.
# Added following the same bq_table_<suite> naming pattern the reference
# apps use for schedule/diet/exercise/events/funding/gantt_tasks/
# gantt_contacts/contacts/communications, so a future suite can be added
# here the same way.

library(bigrquery)
library(curl)

ApiManager <- R6::R6Class(
  "ApiManager",
  public = list(

    # ---- BigQuery: shared connection ------------------------------------
    bq_project_id    = "atera-2",
    bq_dataset_id    = "business_strategy",
    bq_authenticated = FALSE,
    bq_temp_file     = NULL,

    # ---- BigQuery: per-suite table names (add more here as new suites
    #      are added, same pattern as the reference apps) ------------------
    bq_table_economic_calendar      = "economic_calendar_summary",
    bq_full_table_economic_calendar = NULL,

    # ---- Claude: shared connection --------------------------------------
    claude_api_key       = NULL,
    claude_model          = "claude-sonnet-5-5",
    claude_max_tokens     = 8000,
    claude_timeout        = 3000,
    claude_authenticated  = FALSE,

    # ---- Trello: shared connection ---------------------------------------
    trello_key         = NULL,
    trello_token        = NULL,
    trello_board_id     = NULL,
    trello_authenticated = FALSE,

    # ---- Jira: shared connection -----------------------------------------
    jira_url            = NULL,
    jira_email           = NULL,
    jira_token           = NULL,
    jira_project_key     = NULL,
    jira_authenticated   = FALSE,

    # ---- Economic Calendar: last generated batch (shared across
    #      Trend Summary / Export tabs) ------------------------------------
    last_query_id       = NULL,
    last_query_date     = NULL,
    last_raw_response   = NULL,
    last_parsed_df      = NULL,

    initialize = function() {
      self$recompute_full_table_ids()
    },

    recompute_full_table_ids = function() {
      self$bq_full_table_economic_calendar <- paste0(self$bq_project_id, ".", self$bq_dataset_id, ".", self$bq_table_economic_calendar)
    },

    # ============================================================
    # BIGQUERY
    # ============================================================

    set_bigquery_credentials = function(project_id, dataset_id) {
      self$bq_project_id <- project_id
      self$bq_dataset_id <- dataset_id
      self$recompute_full_table_ids()
    },

    authenticate_bigquery = function(json_path = NULL, json_text = NULL) {
      cat("\n=== [BigQuery] authenticate_bigquery() START ===\n")
      cat("[BigQuery] target:", self$bq_project_id, "/", self$bq_dataset_id, "/", self$bq_table_economic_calendar, "\n")
      tryCatch({ bq_deauth() }, error = function(e) {})
      Sys.unsetenv("GOOGLE_APPLICATION_CREDENTIALS")

      if (!is.null(json_path)) {
        cat("[BigQuery] auth mode: file upload\n")
        json_content <- jsonlite::fromJSON(json_path)
        req <- c("type", "project_id", "private_key", "client_email")
        missing <- setdiff(req, names(json_content))
        if (length(missing) > 0) {
          cat("[BigQuery] ERROR: missing JSON fields:", paste(missing, collapse = ", "), "\n")
          stop("Missing JSON fields: ", paste(missing, collapse = ", "))
        }
        bq_auth(path = json_path, cache = FALSE)

      } else if (!is.null(json_text) && trimws(json_text) != "") {
        cat("[BigQuery] auth mode: pasted text\n")
        json_content <- jsonlite::fromJSON(json_text)
        req <- c("type", "project_id", "private_key", "client_email")
        missing <- setdiff(req, names(json_content))
        if (length(missing) > 0) {
          cat("[BigQuery] ERROR: missing JSON fields:", paste(missing, collapse = ", "), "\n")
          stop("Missing JSON fields: ", paste(missing, collapse = ", "))
        }
        temp_file <- tempfile(fileext = ".json")
        writeLines(json_text, temp_file)
        self$bq_temp_file <- temp_file
        bq_auth(path = temp_file, cache = FALSE)

      } else {
        cat("[BigQuery] ERROR: no credentials provided\n")
        stop("Provide a service-account JSON file or paste its contents")
      }

      cat("[BigQuery] Service-account auth accepted, checking project access...\n")
      # Quick connection check
      tryCatch({
        bq_project_datasets(self$bq_project_id)
        cat("[BigQuery] Project access OK\n")
      }, error = function(e) {
        cat("[BigQuery] ERROR: project access check failed:", e$message, "\n")
        stop("Could not access project '", self$bq_project_id, "': ", e$message)
      })

      # ── economic_calendar_summary: CREATE TABLE IF NOT EXISTS — safe no-op if it
      #    already exists, never alters or drops anything. Add further
      #    suites' CREATE TABLE blocks here, same pattern, as they're added.
      mark <- file.path(path.expand("~"), paste0(".lat_u3_bq_ready_", gsub("[^A-Za-z0-9_.-]", "_", self$bq_full_table_economic_calendar)))   # 23 Dec 2026: once per computer, not at every start
      if (file.exists(mark)) cat("[BigQuery] economic_calendar_summary checked before: skipped\n") else
      tryCatch({
        bq_project_query(self$bq_project_id, sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            row_id              STRING,
            query_id             STRING,
            query_date           DATE,
            query_timestamp      TIMESTAMP,
            event_id             STRING,
            event_date           DATE,
            event_name           STRING,
            event_description    STRING,
            event_importance     STRING,
            event_role           STRING,
            linked_to_event_id   STRING,
            asset_class          STRING,
            specific_asset       STRING,
            impact_direction     STRING,
            impact_rationale     STRING,
            source               STRING,
            created_at           TIMESTAMP
          )", self$bq_full_table_economic_calendar))
        cat("\u2713 [BigQuery] economic_calendar_summary table ready\n"); try(writeLines(format(Sys.time()), mark), silent = TRUE)
      }, error = function(e) {
        cat("[BigQuery] ERROR: CREATE TABLE check failed:", e$message, "\n")
        stop("economic_calendar_summary CREATE TABLE check failed: ", e$message)
      })

      self$bq_authenticated <- TRUE
      cat("=== [BigQuery] authenticate_bigquery() END (success) ===\n")
      invisible(TRUE)
    },

    bq_query = function(query) {
      job <- bq_project_query(self$bq_project_id, query)
      bq_table_download(job)
    },

    bq_insert_economic_calendar = function(data_frame) {
      cat("\n=== [BigQuery] bq_insert_economic_calendar() START \u2014", nrow(data_frame), "row(s) received ===\n")
      if (!self$bq_authenticated) {
        cat("[BigQuery] ERROR: not authenticated\n")
        stop("Not authenticated to BigQuery")
      }

      required_cols <- c("row_id", "query_id", "query_date", "query_timestamp",
                          "event_id", "event_date", "event_name", "event_description",
                          "event_importance", "event_role", "linked_to_event_id",
                          "asset_class", "specific_asset", "impact_direction",
                          "impact_rationale", "source", "created_at")

      now <- format(Sys.time(), "%Y-%m-%d %H:%M:%S", tz = "UTC")
      data_frame$created_at <- now
      missing_cols <- setdiff(required_cols, names(data_frame))
      if (length(missing_cols) > 0) cat("[BigQuery] filling missing columns with NA:", paste(missing_cols, collapse = ", "), "\n")
      for (col in required_cols) if (!col %in% names(data_frame)) data_frame[[col]] <- NA_character_
      data_frame <- data_frame[, required_cols]

      table_ref <- bq_table(self$bq_project_id, self$bq_dataset_id, self$bq_table_economic_calendar)

      # ── Proactive schema check ────────────────────────────────────────
      # A generic "Job ... failed" from bq_table_upload() is BigQuery's
      # normal response to a column mismatch between the data frame and an
      # ALREADY-EXISTING table (CREATE TABLE IF NOT EXISTS is a no-op if the
      # table is already there, so if it was created earlier with different
      # columns, every insert fails this way with no further detail). Check
      # the real live schema first so a mismatch is reported clearly by name
      # instead of surfacing as an opaque job failure.
      cat("[BigQuery] Checking existing table schema before upload...\n")
      existing_fields <- tryCatch(bigrquery::bq_table_fields(table_ref), error = function(e) NULL)
      if (!is.null(existing_fields)) {
        existing_names <- vapply(existing_fields, function(f) f$name, character(1))
        cat("[BigQuery] Existing table columns (", length(existing_names), "):", paste(existing_names, collapse = ", "), "\n")
        extra_in_data  <- setdiff(required_cols, existing_names)
        extra_in_table <- setdiff(existing_names, required_cols)
        if (length(extra_in_data) > 0 || length(extra_in_table) > 0) {
          cat("[BigQuery] SCHEMA MISMATCH DETECTED\n")
          if (length(extra_in_data) > 0)  cat("[BigQuery]   Columns we're sending that the table does NOT have:", paste(extra_in_data, collapse = ", "), "\n")
          if (length(extra_in_table) > 0) cat("[BigQuery]   Columns the table has that we're NOT sending:      ", paste(extra_in_table, collapse = ", "), "\n")
          cat("=== [BigQuery] bq_insert_economic_calendar() END (schema mismatch) ===\n")
          stop(
            "The table '", self$bq_full_table_economic_calendar, "' already exists with a different schema ",
            "than this app expects.\n  Table has: ", paste(existing_names, collapse = ", "),
            "\n  We tried to send: ", paste(required_cols, collapse = ", "),
            "\nThis table was likely created earlier (by a different version of this app, or manually) with a ",
            "different column layout. Either recreate the table to match this schema, or the insert logic needs ",
            "to be remapped to the table's real columns \u2014 tell me the exact column list above and I'll fix the mapping."
          )
        }
        cat("[BigQuery] Schema check OK \u2014 columns match\n")
      } else {
        cat("[BigQuery] Could not read existing schema (table may not exist yet \u2014 CREATE TABLE IF NOT EXISTS should have handled that during authenticate_bigquery())\n")
      }

      cat("[BigQuery] Uploading to", self$bq_full_table_economic_calendar, "...\n")
      tryCatch({
        bq_table_upload(table_ref, data_frame,
                         create_disposition = "CREATE_IF_NEEDED",
                         write_disposition  = "WRITE_APPEND")
      }, error = function(e) {
        cat("[BigQuery] ERROR: upload failed:", e$message, "\n")

        # Try to pull the full job error detail using the job id embedded in
        # the error message (format: project.job_XXXX.LOCATION), since
        # bq_table_upload()'s own error is often just this generic sentence
        # with the real reason only visible via the job's own status.
        job_id_match <- regmatches(e$message, regexpr("job_[A-Za-z0-9_-]+", e$message))
        if (length(job_id_match) > 0 && nchar(job_id_match) > 0) {
          cat("[BigQuery] Fetching full error detail for job", job_id_match, "...\n")
          tryCatch({
            job <- bigrquery::bq_job(project = self$bq_project_id, job = job_id_match, location = "US")
            meta <- bigrquery::bq_job_meta(job)
            err_result <- meta$status$errorResult
            all_errors <- meta$status$errors
            if (!is.null(err_result)) cat("[BigQuery] Job errorResult: reason =", err_result$reason %||% "?", "| message =", err_result$message %||% "?", "\n")
            if (!is.null(all_errors)) {
              for (er in all_errors) cat("[BigQuery] Job error detail: reason =", er$reason %||% "?", "| message =", er$message %||% "?", "\n")
            }
          }, error = function(e2) {
            cat("[BigQuery] Could not fetch job detail:", e2$message, "\n")
          })
        }
        cat("=== [BigQuery] bq_insert_economic_calendar() END (upload failed) ===\n")
        stop("BigQuery insert failed: ", e$message)
      })

      cat("\u2705 [BigQuery] Inserted", nrow(data_frame), "row(s) \u2192", self$bq_full_table_economic_calendar, "\n")
      cat("=== [BigQuery] bq_insert_economic_calendar() END (success) ===\n")
      invisible(nrow(data_frame))
    },

    bq_get_economic_calendar = function(date_from = NULL, date_to = NULL,
                                         asset_class = NULL, specific_asset = NULL) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery")

      where <- c("1=1")
      if (!is.null(date_from)) where <- c(where, sprintf("event_date >= DATE('%s')", date_from))
      if (!is.null(date_to))   where <- c(where, sprintf("event_date <= DATE('%s')", date_to))
      if (!is.null(asset_class) && asset_class != "All")
        where <- c(where, sprintf("asset_class = '%s'", gsub("'", "\\\\'", asset_class)))
      if (!is.null(specific_asset) && specific_asset != "All")
        where <- c(where, sprintf("specific_asset = '%s'", gsub("'", "\\\\'", specific_asset)))

      q <- sprintf("SELECT * FROM `%s` WHERE %s ORDER BY event_date DESC, event_id, asset_class",
                    self$bq_full_table_economic_calendar, paste(where, collapse = " AND "))
      self$bq_query(q)
    },

    # ============================================================
    # CLAUDE
    # ============================================================

    set_claude_credentials = function(api_key, model = NULL, max_tokens = NULL, timeout = NULL) {
      self$claude_api_key <- api_key
      if (!is.null(model))      self$claude_model      <- live_claude_model(model)
      if (!is.null(max_tokens)) self$claude_max_tokens <- max_tokens
      if (!is.null(timeout))    self$claude_timeout    <- min(max(as.numeric(timeout), 30), 3000)   # seconds; 3000 is the ceiling
      self$claude_authenticated <- TRUE
    },

    test_claude_connection = function() {
      cat("\n=== [Claude] test_claude_connection() START ===\n")
      if (is.null(self$claude_api_key) || nchar(self$claude_api_key) == 0) {
        cat("[Claude] ERROR: API key empty\n")
        stop("Claude API key is empty")
      }

      resp <- tryCatch({
        httr::POST(
          "https://api.anthropic.com/v1/messages",
          httr::add_headers("x-api-key" = self$claude_api_key,
                             "anthropic-version" = "2023-06-01",
                             "content-type" = "application/json"),
          body = jsonlite::toJSON(list(model = live_claude_model(self$claude_model), max_tokens = 16,
                                        messages = list(list(role = "user", content = "Reply with OK."))),
                                   auto_unbox = TRUE),
          encode = "raw"
        )
      }, error = function(e) {
        cat("[Claude] ERROR: request failed at network layer:", e$message, "\n")
        stop("Claude connection test failed at the network layer: ", e$message)
      })
      cat("[Claude] Test response: HTTP", httr::status_code(resp), "\n")
      if (httr::status_code(resp) != 200) {
        cat("=== [Claude] test_claude_connection() END (failed) ===\n")
        stop("Claude API test failed: HTTP ", httr::status_code(resp))
      }
      cat("=== [Claude] test_claude_connection() END (success) ===\n")
      invisible(TRUE)
    },

    # Streaming Claude call (SSE via curl) - same pattern as the reference
    # app's shared call_claude(). enable_web_search = TRUE so Claude looks up
    # real, currently-scheduled/released calendar events from reputable
    # sources rather than generating dates/figures from training data.
    #
    # Why streaming at all: a request with web search enabled routinely takes
    # 60-130+ seconds (Claude runs several searches before writing the
    # answer). A plain, non-streaming POST sends zero bytes back for that
    # entire time, and corporate proxies/VPNs/antivirus HTTPS-inspection
    # commonly kill a connection that looks "idle" for ~60s even though
    # nothing is wrong (documented failure mode: "TLS connection closed
    # abruptly... schannel: server closed abruptly"). Streaming (stream=TRUE
    # + SSE) makes small pieces of text arrive continuously instead, so the
    # connection never looks idle. This does NOT mean more data is sent —
    # total bytes are the same either way — only that it arrives gradually
    # rather than in one lump at the end. The high "chunk" count you may see
    # in the console is a byproduct of that (each chunk is one raw network
    # read off the open socket, not a unit of work or a sign of inefficiency)
    # and is logged sparingly for exactly that reason.
    # Vision call (non-streaming): one or more images + an instruction -> text reply.
    # Used by the Order Evidence tab to transcribe platform screenshots. No web search, temperature 0.
    # images: list of list(media_type = "image/png", data = <base64 string>) as built by tr_read_image().
    call_claude_vision = function(images, prompt, system = NULL, max_tokens = 8000, model = NULL) {
      cat("\n=== [Claude] call_claude_vision() START ===\n")
      if (!self$claude_authenticated || is.null(self$claude_api_key) || nchar(self$claude_api_key) == 0) {
        cat("[Claude] ERROR: not authenticated / empty key\n")
        stop("Claude API is not connected. Save your API key first (API Configuration > Claude API).")
      }
      mdl <- live_claude_model(model %||% self$claude_model)
      cat("[Claude] vision model:", mdl, "| images:", length(images), "| bytes(b64):", sum(nchar(vapply(images, function(i) i$data, ""))), "| max_tokens:", max_tokens, "\n")
      body <- tr_build_vision_body(mdl, system %||% tr_vision_system(), prompt, images, max_tokens)
      h <- curl::new_handle()
      curl::handle_setopt(h, post = TRUE, postfields = jsonlite::toJSON(body, auto_unbox = TRUE), timeout = self$claude_timeout)
      curl::handle_setheaders(h, "x-api-key" = self$claude_api_key, "anthropic-version" = "2023-06-01", "content-type" = "application/json")
      res <- tryCatch(curl::curl_fetch_memory("https://api.anthropic.com/v1/messages", handle = h),
                      error = function(e) { cat("[Claude] ERROR: request failed:", conditionMessage(e), "\n"); stop("Could not reach the Claude API: ", conditionMessage(e)) })
      txt <- rawToChar(res$content); Encoding(txt) <- "UTF-8"
      cat("[Claude] HTTP", res$status_code, "| response chars:", nchar(txt), "\n")
      parsed <- tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE), error = function(e) NULL)
      if (res$status_code >= 400) {
        msg <- if (!is.null(parsed$error$message)) parsed$error$message else substr(txt, 1, 300)
        cat("[Claude] ERROR:", msg, "\n")
        stop("Claude API error (HTTP ", res$status_code, "): ", msg)
      }
      blocks <- Filter(function(b) identical(b$type, "text"), parsed$content)
      out <- paste(vapply(blocks, function(b) b$text, ""), collapse = "")
      if (identical(parsed$stop_reason, "max_tokens") && max_tokens < 8000) {   # a long watchlist or calendar: read again with more room
        cat("[Claude] reply cut at", max_tokens, "tokens: retrying with 8000\n")
        return(self$call_claude_vision(images, prompt, system = system, max_tokens = 8000, model = model))
      }
      cat("=== [Claude] call_claude_vision() END (success) ===\n")
      list(text = out, usage = parsed$usage, model = parsed$model, stop_reason = parsed$stop_reason)
    },

    call_claude = function(prompt, max_tokens = NULL, progress_callback = NULL, enable_web_search = TRUE) {
      self$call_claude_web(prompt, max_tokens = max_tokens, progress_callback = progress_callback, enable_web_search = enable_web_search)$text
    },

    # Streamed call (web search optional) that keeps every content block, so the reply comes back WITH its web
    # sources, a search the API pauses (stop_reason "pause_turn") is continued automatically, and an HTTP error
    # shows the API's own message instead of "empty stream".
    # Why streaming at all: a request with web search routinely takes 1-3 minutes; a plain POST sends nothing back
    # for that long and some networks (Windows schannel) drop the idle connection. Streaming keeps bytes flowing.
    # Returns list(text, sources = data.frame(url, title, kind), usage, stop_reason, model).
    call_claude_web = function(prompt, max_tokens = NULL, progress_callback = NULL, enable_web_search = TRUE,
                               system = NULL, max_searches = 6, temperature = NULL, max_continuations = 3) {
      cat("\n=== [Claude] call_claude_web() START ===\n")
      if (!self$claude_authenticated || is.null(self$claude_api_key) || nchar(self$claude_api_key) == 0) {
        cat("[Claude] ERROR: not authenticated / empty key\n")
        stop("Claude API is not connected. Save your API key first (API Configuration > Claude API).")
      }
      # as in the Atera Hub: no length limit of our own (64,000 output tokens, lowered once if the model refuses), and an answer
      # cut off at max_tokens is continued automatically (up to CLAUDE_AUTO_CONTINUE times) and the parts are joined
      tokens <- max_tokens %||% max(self$claude_max_tokens %||% 0, CLAUDE_ANSWER_TOKENS)
      cat("[Claude] model:", self$claude_model, "| max_tokens:", tokens, "| web_search:", isTRUE(enable_web_search),
          "| timeout:", self$claude_timeout, "s\n")
      messages <- list(list(role = "user", content = prompt))
      all_blocks <- list(); usage <- list(input_tokens = 0, output_tokens = 0); stop_reason <- NULL
      text_acc <- ""; cut_n <- 0L; after_cut <- FALSE; turn <- 0L; pauses <- 0L
      repeat {
        turn <- turn + 1L
        body_list <- list(model = live_claude_model(self$claude_model), max_tokens = tokens, stream = TRUE, messages = messages)
        if (!is.null(system)) body_list$system <- system
        if (!is.null(temperature)) body_list$temperature <- temperature
        if (isTRUE(enable_web_search) && !after_cut) body_list$tools <- list(list(type = "web_search_20250305", name = "web_search", max_uses = max_searches))
        h <- curl::new_handle()
        curl::handle_setopt(h, post = TRUE, postfields = as.character(jsonlite::toJSON(body_list, auto_unbox = TRUE, null = "null")), timeout = self$claude_timeout)
        curl::handle_setheaders(h, "x-api-key" = self$claude_api_key, "anthropic-version" = "2023-06-01", "content-type" = "application/json")
        st <- tr_sse_state(); buf <- ""; raw_head <- ""; n <- 0
        if (!is.null(progress_callback)) progress_callback(if (turn == 1) "Connecting to Claude API..." else if (after_cut) sprintf("The answer was cut off at %d characters - asking Claude to continue (part %d)...", nchar(text_acc), cut_n + 1L) else "Continuing the search...")
        t0 <- proc.time()[["elapsed"]]
        res <- tryCatch(curl::curl_fetch_stream("https://api.anthropic.com/v1/messages", function(data) {
            n <<- n + 1; chunk <- rawToChar(data); Encoding(chunk) <- "UTF-8"
            if (nchar(raw_head) < 4000) raw_head <<- paste0(raw_head, chunk)
            buf <<- tr_sse_feed(st, paste0(buf, chunk))
            if (!is.null(progress_callback) && n %% 25 == 0) progress_callback(sprintf("Receiving... %d characters so far", nchar(tr_sse_text(st$blocks))))
          }, handle = h),
          error = function(e) { cat("[Claude] request FAILED:", conditionMessage(e), "\n"); stop("Claude request failed at the network layer: ", conditionMessage(e)) })
        cat("[Claude] HTTP", res$status_code, "after", round(proc.time()[["elapsed"]] - t0, 1), "s\n")
        if (res$status_code == 400 && tokens > 8000 && grepl("max_tokens", raw_head, ignore.case = TRUE)) {
          tokens <- max(8000L, as.integer(tokens / 2)); cat("[Claude] the model refused that max_tokens - asking again with", tokens, "\n")
          turn <- turn - 1L; next }
        if (res$status_code >= 400) { m <- tr_api_error_text(res$status_code, raw_head); cat("[Claude] ERROR:", m, "\n"); stop(m) }
        if (!is.null(st$error)) { cat("[Claude] STREAM ERROR:", st$error, "\n"); stop("Claude stream error: ", st$error) }
        for (k in names(st$usage)) if (is.numeric(st$usage[[k]])) usage[[k]] <- (usage[[k]] %||% 0) + st$usage[[k]]
        all_blocks <- c(all_blocks, st$blocks); stop_reason <- st$stop_reason %||% "unknown"
        part <- tr_sse_text(st$blocks)
        text_acc <- if (after_cut) claude_join_continuation(text_acc, part) else paste0(text_acc, part)
        cat("[Claude] stop_reason:", stop_reason, "| blocks:", length(st$blocks), "| text so far:", nchar(text_acc), "chars\n")
        if (identical(stop_reason, "pause_turn") && pauses < max_continuations) {
          pauses <- pauses + 1L; after_cut <- FALSE
          messages <- list(messages[[1]], list(role = "assistant", content = tr_sse_blocks_for_resend(st$blocks))); next }
        if (identical(stop_reason, "max_tokens") && cut_n < CLAUDE_AUTO_CONTINUE && nzchar(text_acc)) {
          cut_n <- cut_n + 1L; after_cut <- TRUE
          cat("[Claude] reply cut at max_tokens - continuing it (part", cut_n + 1L, ")\n")
          messages <- list(messages[[1]], list(role = "assistant", content = sub("\\s+$", "", text_acc)), list(role = "user", content = claude_continue_prompt(text_acc)))
          next }
        break
      }
      text <- text_acc; src <- tr_sse_sources(all_blocks)
      if (!nzchar(text)) { cat("=== [Claude] call_claude_web() END (no text) ===\n"); stop("No text received from Claude (stop reason: ", stop_reason, ")") }
      if (identical(stop_reason, "max_tokens")) cat("[Claude] WARNING: reply still cut at max_tokens after", cut_n, "automatic continuation(s)\n")
      cat("[Claude] SUCCESS:", nchar(text), "chars,", nrow(src), "source(s)\n=== [Claude] call_claude_web() END ===\n")
      list(text = text, sources = src, usage = usage, stop_reason = stop_reason, model = self$claude_model, continued = cut_n, complete = !identical(stop_reason, "max_tokens"))
    },

    # ============================================================
    # TRELLO
    # (methods referenced by Atlassian_API.zip's gantt_api_config/server.R
    # but not defined in that zip - implemented here against the real
    # Trello REST API: https://developer.atlassian.com/cloud/trello/rest/)
    # ============================================================

    set_trello_credentials = function(key, token, board_id = NULL) {
      self$trello_key      <- key
      self$trello_token     <- token
      self$trello_board_id  <- if (!is.null(board_id) && trimws(board_id) != "") trimws(board_id) else NULL
      self$trello_authenticated <- TRUE
    },

    test_trello_connection = function() {
      if (is.null(self$trello_key) || is.null(self$trello_token) ||
          nchar(self$trello_key) == 0 || nchar(self$trello_token) == 0)
        stop("Trello API Key and Token are both required")

      resp <- httr::GET("https://api.trello.com/1/members/me",
                         query = list(key = self$trello_key, token = self$trello_token))
      if (httr::status_code(resp) != 200)
        stop("Trello authentication failed: HTTP ", httr::status_code(resp), " - check your Key and Token")

      # Optional: if a board ID was given, confirm it's actually accessible
      # with these credentials (catches a valid key/token but wrong/typo'd
      # board id early, rather than failing later on first real use).
      if (!is.null(self$trello_board_id)) {
        board_resp <- httr::GET(paste0("https://api.trello.com/1/boards/", self$trello_board_id),
                                 query = list(key = self$trello_key, token = self$trello_token, fields = "name"))
        if (httr::status_code(board_resp) != 200)
          stop("Connected to Trello, but Board ID '", self$trello_board_id, "' is not accessible: HTTP ", httr::status_code(board_resp))
      }

      invisible(TRUE)
    },

    # ============================================================
    # JIRA
    # (same situation: referenced but not defined in the uploaded zip -
    # implemented against the real Jira Cloud REST API v3, Basic Auth with
    # email + API token per Atlassian's documented method)
    # ============================================================

    set_jira_credentials = function(url, email, token, project_key = NULL) {
      self$jira_url          <- sub("/+$", "", trimws(url))
      self$jira_email         <- email
      self$jira_token         <- token
      self$jira_project_key   <- if (!is.null(project_key) && trimws(project_key) != "") trimws(project_key) else NULL
      self$jira_authenticated <- TRUE
    },

    test_jira_connection = function() {
      if (is.null(self$jira_url) || is.null(self$jira_email) || is.null(self$jira_token) ||
          nchar(self$jira_url) == 0 || nchar(self$jira_email) == 0 || nchar(self$jira_token) == 0)
        stop("Jira URL, Email, and API Token are all required")

      resp <- httr::GET(paste0(self$jira_url, "/rest/api/3/myself"),
                         httr::authenticate(self$jira_email, self$jira_token, type = "basic"))
      if (httr::status_code(resp) != 200)
        stop("Jira authentication failed: HTTP ", httr::status_code(resp), " - check your URL, Email and API Token")

      if (!is.null(self$jira_project_key)) {
        proj_resp <- httr::GET(paste0(self$jira_url, "/rest/api/3/project/", self$jira_project_key),
                                httr::authenticate(self$jira_email, self$jira_token, type = "basic"))
        if (httr::status_code(proj_resp) != 200)
          stop("Connected to Jira, but Project Key '", self$jira_project_key, "' is not accessible: HTTP ", httr::status_code(proj_resp))
      }

      invisible(TRUE)
    }
  )
)
