# R/utils_api.R
# APIManager R6 class: the one shared Claude API connection and the one shared BigQuery connection of the app.
# =================================================================
# Every suite has its OWN table and schema in the same project / dataset, so the BigQuery methods are named per suite
# (bq_insert_books, bq_get_flex_taxonomy, ...). What they have in common lives once, in the private helpers at the bottom:
# numbering new rows, filling missing columns, uploading, caching a suite's list and firing its refresh trigger.
# The Generate -> Bulk Import hand-offs (pending_bulk_text_*) are also per suite, so one suite's text never lands in another's box.

# The Claude Messages endpoint. CLAUDE_API_URL can point the app at a gateway or a test double; unset, it is Anthropic's API.
CLAUDE_API_URL <- Sys.getenv("CLAUDE_API_URL", "https://api.anthropic.com/v1/messages")

# suite key -> name shown in log lines
APP_SUITE_LABELS <- c(books = "Book Summary", flex = "Flex Table", mindmap = "Mind Map", kg = "Knowledge Graph", sankey = "Sankey Graph",
                      diagram = "Strategic Analysis", sixsigma = "Six Sigma Analysis", techdesign = "Technical Designs")

APIManager <- R6::R6Class(
  "APIManager",

  public = list(
    # ---- the browser session: its tab's Content options (R/hub_content.R) ----
    hub_session = NULL,
    # ---- Claude API credentials (shared) ----
    claude_api_key = NULL,
    claude_model = "claude-sonnet-5-5",
    claude_max_tokens = 16000,
    claude_timeout = 600,
    claude_model_max = NULL,   # the largest max_tokens the model accepted (set once if it refuses CLAUDE_ANSWER_TOKENS)
    claude_authenticated = FALSE,
    claude_tested = NA,   # NA = key loaded but never used; TRUE = a call worked; FALSE = a call was refused (401/403)

    # ---- BigQuery credentials (shared project/dataset, 4 tables) ----
    bq_project_id = "atera-2",
    bq_dataset_id = "Wonderfulp_March",
    bq_table_books = "book_summaries_test3",
    bq_table_flex = "flex_comparison_tables",
    bq_table_mindmap = "mindmap_nodes",
    bq_table_kg = "knowledge_graph",
    bq_table_sankey = "sankey_graphs",
    bq_table_diagram = "strategy_diagrams",
    bq_table_sixsigma = "six_sigma_diagrams",
    bq_table_techdesign = "technical_designs",
    bq_full_table_books = NULL,
    bq_full_table_flex = NULL,
    bq_full_table_mindmap = NULL,
    bq_full_table_kg = NULL,
    bq_full_table_sankey = NULL,
    bq_full_table_diagram = NULL,
    bq_full_table_sixsigma = NULL,
    bq_full_table_techdesign = NULL,
    hub_extras_cache = NULL,   # 1.4.21: sources / formulas read from BigQuery, by item id
    bq_authenticated = FALSE,     # TRUE once at least one suite has been opened (its table checked and its lists loaded)
    bq_connected = FALSE,         # signed in to BigQuery; suites load lazily when their tab is opened
    bq_groups_loaded = character(0),    # suites whose table was checked and whose list was loaded in this session
    bq_groups_checked = character(0),   # suites whose table check has started: before that their lists are empty (no query is sent)
    bq_schema_done = character(0),
    bq_schema_cache = NULL,
    bq_conn_tick = NULL,
    techdesign_list_cache = NULL,
    bq_temp_file = NULL,
    bq_key_path = NULL,           # path of the service-account key BigQuery signed in with (Google Drive can reuse it)

    # ⭐ Reactive triggers for cross-module updates - deliberately SCOPED
    # PER SUB-APP (not one shared trigger), so an upload/edit in one
    # suite doesn't cause another suite's taxonomy/table reactives to
    # needlessly re-fire and re-query BigQuery. Each sub-app's modules
    # only ever listen to (and fire) their own trigger.
    state_trigger_books = NULL,
    state_trigger_flex = NULL,
    state_trigger_mindmap = NULL,
    state_trigger_kg = NULL,
    state_trigger_sankey = NULL,
    state_trigger_diagram = NULL,
    state_trigger_sixsigma = NULL,
    state_trigger_techdesign = NULL,

    # ⭐ PERFORMANCE: taxonomy result cache, one per sub-app. Because
    # shinydashboard doesn't lazy-load hidden tabs, EVERY module across
    # all four suites is reactively alive simultaneously regardless of
    # which tab is visible - so a single trigger fire (e.g. right after
    # connecting to BigQuery) can wake up several independent reactive
    # blocks that all want the SAME taxonomy data at once (e.g. Table
    # Viewer AND Generate Table both want Flex Table's Category/Topic
    # list). Without this cache, each of those fires its own BigQuery
    # query even though the data is identical - with it, only the
    # FIRST caller per trigger increment actually queries BigQuery; the
    # rest reuse the cached result instantly. Set to NULL to force a
    # fresh fetch (done automatically whenever the matching trigger fires).
    books_taxonomy_cache = NULL,
    flex_taxonomy_cache = NULL,
    mindmap_taxonomy_cache = NULL,
    kg_taxonomy_cache = NULL,
    # Small per-(category,domain,topic) caches for the "which map/graph IDs
    # exist under this exact topic" follow-on lookups, separate from the
    # taxonomy caches above - without this, two independent reactive
    # contexts asking for the same topic (e.g. Knowledge Graph's D3 and
    # Cytoscape visualize tabs, both alive simultaneously) each hit
    # BigQuery separately for an identical result. Cleared alongside the
    # matching taxonomy cache whenever that suite's trigger fires.
    mindmap_ids_for_topic_cache = NULL,
    kg_ids_for_topic_cache = NULL,
    sankey_taxonomy_cache = NULL,
    diagram_taxonomy_cache = NULL,
    sixsigma_taxonomy_cache = NULL,

    # Generate -> Bulk Import handoff, SCOPED PER SUITE. Book Summary
    # and Flex Table each have their own independent "Generate then
    # copy to Bulk Import" flow - sharing one field would let one
    # suite's generated content leak into the other's Bulk Import box.
    pending_bulk_text_books = NULL,
    pending_bulk_text_flex = NULL,
    pending_bulk_text_sankey = NULL,
    pending_bulk_text_diagram = NULL,
    pending_bulk_text_sixsigma = NULL,

    # Tool Recommender -> Generate Diagram handoff (Strategic Analysis
    # only). Clicking a recommended framework's name stores its
    # diagram_type id here; Generate Diagram's server watches this and
    # auto-selects the matching Diagram Group + Framework dropdowns, same
    # "store it, watch it, switch tabs" handoff shape as the pending_bulk_
    # text_* fields above, just carrying a single id instead of a block
    # of text.
    pending_diagram_selection = NULL,

    # Tool Recommender -> Generate Six Sigma Diagram handoff (Six Sigma
    # Analysis only). Same shape as pending_diagram_selection above.
    pending_sixsigma_selection = NULL,

    # Technical Designs handoffs.
    #  - pending_techdesign_selection: list(group, design_type, context) from the
    #    Design Recommender / Design Guide to a generate subtab.
    #  - pending_bulk_text_techdesign: design text from a generate subtab to the
    #    Technical Designs Bulk Import subtab.
    #  - pending_techdesign_load: design_id (and optional row id) from the
    #    Design Library to the Design Editor.
    pending_techdesign_selection = NULL,
    pending_bulk_text_techdesign = NULL,
    pending_techdesign_load = NULL,

    initialize = function() {
      self$bq_conn_tick <- shiny::reactiveVal(0)
      for (g in self$bq_group_names()) self[[paste0("state_trigger_", g)]] <- shiny::reactiveVal(0)
      for (g in c("books", "flex", "sankey", "diagram", "sixsigma", "techdesign")) self[[paste0("pending_bulk_text_", g)]] <- shiny::reactiveVal("")
      for (f in c("pending_diagram_selection", "pending_sixsigma_selection", "pending_techdesign_selection", "pending_techdesign_load")) self[[f]] <- shiny::reactiveVal(NULL)
      private$recompute_full_table_ids()
      cat("🔌 API Manager initialized (", paste(APP_SUITE_LABELS, collapse = " + "), ")\n")
    },

    # "This suite's data changed": its modules re-read their lists (the cached copy is dropped first). One trigger per suite,
    # so a save in one suite never makes another suite query BigQuery again.
    trigger_state_update_books = function() private$fire_trigger("books"),
    trigger_state_update_flex = function() private$fire_trigger("flex"),
    trigger_state_update_mindmap = function() private$fire_trigger("mindmap"),
    trigger_state_update_kg = function() private$fire_trigger("kg"),
    trigger_state_update_sankey = function() private$fire_trigger("sankey"),
    trigger_state_update_diagram = function() private$fire_trigger("diagram"),
    trigger_state_update_sixsigma = function() private$fire_trigger("sixsigma"),
    trigger_state_update_techdesign = function() private$fire_trigger("techdesign"),

    # hand-offs between tabs: the sending tab stores a value, the receiving tab watches it
    set_pending_bulk_text_books = function(text) self$pending_bulk_text_books(text),
    set_pending_bulk_text_flex = function(text) self$pending_bulk_text_flex(text),
    set_pending_bulk_text_sankey = function(text) self$pending_bulk_text_sankey(text),
    set_pending_bulk_text_diagram = function(text) self$pending_bulk_text_diagram(text),
    set_pending_bulk_text_sixsigma = function(text) self$pending_bulk_text_sixsigma(text),
    set_pending_bulk_text_techdesign = function(text) self$pending_bulk_text_techdesign(text),
    set_pending_diagram_selection = function(diagram_type) self$pending_diagram_selection(diagram_type),
    set_pending_sixsigma_selection = function(diagram_type) self$pending_sixsigma_selection(diagram_type),
    set_pending_techdesign_selection = function(sel) self$pending_techdesign_selection(sel),
    set_pending_techdesign_load = function(x) self$pending_techdesign_load(x),

    log_debug = function(msg, tag = "APIManager") {
      cat(sprintf("[%s] [%s] %s\n", format(Sys.time(), "%H:%M:%OS3"), tag, msg))
    },

    empty_books_taxonomy = function() {
      data.frame(genre = character(), topic = character(),
                 book_name = character(), author = character(), stringsAsFactors = FALSE)
    },
    empty_flex_taxonomy = function() {
      data.frame(category = character(), topic = character(),
                 table_title = character(), row_dimension_label = character(),
                 column_dimension_label = character(), stringsAsFactors = FALSE)
    },
    empty_mindmap_taxonomy = function() {
      data.frame(category = character(), domain = character(), topic = character(),
                 map_id = character(), map_title = character(), stringsAsFactors = FALSE)
    },
    empty_kg_taxonomy = function() {
      data.frame(category = character(), domain = character(), topic = character(),
                 graph_id = character(), graph_title = character(), stringsAsFactors = FALSE)
    },
    empty_sankey_taxonomy = function() {
      data.frame(sankey_id = character(), title = character(),
                 category = character(), domain = character(), topic = character(),
                 num_columns = integer(), num_initial_rows = integer(),
                 is_template = logical(), created_at = character(), stringsAsFactors = FALSE)
    },
    empty_diagram_taxonomy = function() {
      data.frame(diagram_id = character(), diagram_name = character(), diagram_type = character(),
                 diagram_group = character(),
                 category = character(), domain = character(), topic = character(), title = character(),
                 is_template = logical(), created_at = character(), stringsAsFactors = FALSE)
    },
    empty_sixsigma_taxonomy = function() self$empty_diagram_taxonomy(),

    # ============================================================
    # CLAUDE API METHODS (identical across all three source apps)
    # ============================================================

    set_claude_credentials = function(api_key, model = NULL, max_tokens = NULL, timeout = NULL) {
      if (!identical(self$claude_api_key, api_key)) self$claude_tested <- NA
      self$claude_api_key <- api_key
      if (!is.null(model)) self$claude_model <- live_claude_model(model)
      if (!is.null(max_tokens)) self$claude_max_tokens <- max_tokens
      if (!is.null(timeout)) self$claude_timeout <- timeout
    },

    test_claude_connection = function() {
      if (is.null(self$claude_api_key)) stop("Editing Tool API key not set")

      tryCatch({
        response <- POST(
          url = CLAUDE_API_URL,
          add_headers(
            "x-api-key" = self$claude_api_key,
            "anthropic-version" = "2023-06-01",
            "content-type" = "application/json"
          ),
          body = toJSON(list(
            model = live_claude_model(self$claude_model), max_tokens = 100,
            messages = list(list(role = "user", content = "Hello, test message."))
          ), auto_unbox = TRUE),
          encode = "json",
          config = httr::config(timeout = 60)
        )

        if (status_code(response) == 200) {
          self$claude_authenticated <- TRUE
          self$claude_tested <- TRUE
          # NOTE: deliberately NOT firing any trigger_state_update_*() calls
          # here. Those triggers exist to tell each suite's Generate/
          # Visualize dropdowns "BigQuery data may have changed, requery" -
          # Claude authenticating successfully has no bearing on that
          # whatsoever, and firing all 7 of them here used to cause a
          # second, completely redundant multi-minute BigQuery requery
          # cascade across every suite every time someone connected Claude
          # AFTER already connecting BigQuery (the common order), on top of
          # the one authenticate_bigquery() already correctly triggers.
          # Whether Claude itself is ready to generate is checked directly
          # via api_manager$claude_authenticated inside each Generate tab's
          # own button handler - it was never gated behind these triggers.
          return(TRUE)
        } else {
          status <- status_code(response)
          error_content <- tryCatch(content(response, "parsed", encoding = "UTF-8"),
                                    error = function(e) content(response, "text", encoding = "UTF-8"))
          detail <- if (is.list(error_content) && !is.null(error_content$error$message)) {
            error_content$error$message
          } else if (is.character(error_content)) error_content else "(no error detail in response body)"
          stop(sprintf("Status code: %d - %s", status, detail))
        }
      }, error = function(e) {
        self$claude_authenticated <- FALSE
        self$claude_tested <- FALSE
        stop(paste("Connection failed:", app_err_text(e)))
      })
    },

    diagnose_network = function() {
      lines <- c()
      log_line <- function(msg) { self$log_debug(msg, tag = "diagnose_network"); lines <<- c(lines, msg) }

      log_line("Starting network diagnostics...")

      cv <- tryCatch(curl::curl_version(), error = function(e) NULL)
      if (!is.null(cv)) {
        log_line(sprintf("curl version: %s | ssl_version: %s | libssh2: %s",
                         cv$version, cv$ssl_version %||% "unknown", cv$libssh2_version %||% "n/a"))
      } else {
        log_line("Could not read curl::curl_version()")
      }

      start_time <- Sys.time()
      reach <- tryCatch({
        r <- httr::GET(sub("^(https?://[^/]+).*$", "\\1", CLAUDE_API_URL), httr::timeout(15))
        elapsed <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
        list(ok = TRUE, status = httr::status_code(r), elapsed = elapsed)
      }, error = function(e) {
        elapsed <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
        list(ok = FALSE, error = app_err_text(e), elapsed = elapsed)
      })

      if (reach$ok) {
        log_line(sprintf("Reachability check to api.anthropic.com: OK (HTTP %d, %.2fs)", reach$status, reach$elapsed))
      } else {
        log_line(sprintf("Reachability check to api.anthropic.com: FAILED after %.2fs - %s", reach$elapsed, reach$error))
      }

      log_line("Diagnostics complete. Full detail above in R console.")
      return(lines)
    },

    # wrapper: records whether the key actually worked (drives the amber / green / red light in the sidebar)
    # The answer is never limited by the app: every call asks for CLAUDE_ANSWER_TOKENS output tokens (streamed, so only
    # what Claude writes is used). An answer stopped by the length limit, or by a connection that dropped after text
    # arrived, is continued automatically (up to CLAUDE_AUTO_CONTINUE times) and the parts are joined. The result's
    # attribute "claude_stop_reason" is "end_turn" when the answer is complete; claude_incomplete(x) tells the rest.
    # `partial`: carry on from this text (the "Continue generation" button).
    # The tab's Content options (LaTeX, verified sources) are applied here, once, for every generating tab: the rules
    # are added to the prompt, web search is switched on for sources, and the |||SOURCES||| / |||FORMULAS||| blocks
    # are cut off the reply (sources verified, both kept in the extras store) before any parser sees it.
    call_claude = function(prompt, max_tokens = NULL, progress_callback = NULL, attachments = NULL, tools = NULL, partial = "", hub = TRUE) {
      if (exists("hub_progress_open", mode = "function")) { pg <- hub_progress_open(self$hub_session, progress_callback); on.exit(pg$close(), add = TRUE); progress_callback <- pg$cb }   # 1.4.52
      ho <- if (isTRUE(hub) && is.function(get0("hub_active_opts", mode = "function"))) tryCatch(hub_active_opts(self$hub_session), error = function(e) NULL) else NULL
      if (is.null(ho) || nzchar(partial %||% "")) return(self$call_claude_base(prompt, max_tokens, progress_callback, attachments, tools, partial))
      own_research <- !is.null(tools)                      # Market Matrix / Infographic research with their own evidence
      if (own_research) { ho$sources <- FALSE; ho$explain <- FALSE }
      prompt <- paste0(prompt, hub_rules_text(ho$latex, ho$sources, ho$kind, isTRUE(ho$explain), ho$n_src %||% 2L))
      if (isTRUE(ho$sources)) tools <- list(claude_web_search_tool(min(8L, 1L + hub_nsrc_value(ho$n_src))))
      out <- self$call_claude_base(prompt, max_tokens, progress_callback, attachments, tools, partial)
      # 1.4.38: no verified source or no explanation -> asked for again (own web search), up to twice
      more <- function(p, search) self$call_claude_base(p, NULL, progress_callback, NULL, if (isTRUE(search)) list(claude_web_search_tool(8L)) else NULL, "")
      pr <- hub_process_reply(as.character(out), ho, progress = progress_callback, more = more, search_urls = attr(out, "claude_search_urls"))
      hub_extras_notice(pr, ho)
      body <- pr$body
      for (a in setdiff(names(attributes(out)), "class")) attr(body, a) <- attr(out, a)
      attr(body, "hub_sources") <- pr$sources; attr(body, "hub_formulas") <- pr$formulas; attr(body, "hub_explanation") <- pr$explanation
      if (!is.null(progress_callback) && nrow(pr$sources))
        progress_callback(sprintf("Sources: %d of %d verified.", sum(pr$sources$ok), nrow(pr$sources)))
      body
    },

    call_claude_base = function(prompt, max_tokens = NULL, progress_callback = NULL, attachments = NULL, tools = NULL, partial = "") {
      user_content <- if (length(attachments) > 0) c(attachments, list(list(type = "text", text = prompt))) else prompt
      text <- partial %||% ""
      last <- NULL; continued <- 0L
      rounds <- if (nzchar(text)) CLAUDE_AUTO_CONTINUE else CLAUDE_AUTO_CONTINUE + 1L
      for (round in seq_len(rounds)) {
        more <- nzchar(text)
        msgs <- list(list(role = "user", content = user_content))
        if (more) {
          continued <- continued + 1L
          if (!is.null(progress_callback)) progress_callback(sprintf("The answer was cut off at %d characters - asking the Editing Tool to continue (part %d)...", nchar(text), continued + 1L))
          msgs <- c(msgs, list(list(role = "assistant", content = sub("\\s+$", "", text)), list(role = "user", content = claude_continue_prompt(text))))
        }
        res <- tryCatch(self$call_claude_raw(prompt, max_tokens, progress_callback, attachments, if (more) NULL else tools, messages = msgs, partial_ok = TRUE),
          error = function(e) {
            if (grepl("401|403|authentication|invalid x-api-key|permission", conditionMessage(e), ignore.case = TRUE)) self$claude_tested <- FALSE
            stop(e)
          })
        text <- if (more) claude_join_continuation(text, as.character(res)) else as.character(res)
        last <- res
        sr <- attr(res, "claude_stop_reason") %||% "unknown"
        self$log_debug(sprintf("ANSWER | part %d | stop_reason=%s | part_chars=%d | total_chars=%d", round, sr, nchar(as.character(res)), nchar(text)), tag = "call_claude")
        if (sr %in% c("end_turn", "stop_sequence", "refusal", "tool_use")) break
      }
      self$claude_tested <- TRUE
      out <- text
      for (a in setdiff(names(attributes(last)), "class")) attr(out, a) <- attr(last, a)
      attr(out, "claude_continued") <- continued
      self$log_debug(sprintf("RESULT | %s | chars=%d | stop_reason=%s | continued=%d",
                             if (claude_incomplete(out)) sprintf("INCOMPLETE - still cut off after %d automatic continuation(s)", continued) else "COMPLETE",
                             nchar(out), attr(out, "claude_stop_reason") %||% "unknown", continued), tag = "call_claude")
      if (!is.null(progress_callback)) progress_callback(if (claude_incomplete(out)) "The answer is still unfinished." else "Complete!")
      out
    },

    call_claude_raw = function(prompt, max_tokens = NULL, progress_callback = NULL, attachments = NULL, tools = NULL, messages = NULL, partial_ok = FALSE) {
      if (exists("hub_call_guard", mode = "function")) hub_call_guard()   # 1.4.53: one call per diagram
      if (!self$claude_authenticated) stop("Not authenticated to Editing Tool API. Please save credentials first.")
      if (is.null(self$claude_api_key) || nchar(self$claude_api_key) == 0) stop("Editing Tool API key is empty. Please configure credentials.")

      tokens <- min(self$claude_model_max %||% CLAUDE_ANSWER_TOKENS, max(max_tokens %||% 0, self$claude_max_tokens %||% 0, CLAUDE_ANSWER_TOKENS))
      if (!is.null(progress_callback)) progress_callback("Connecting to Editing Tool API...")

      call_id <- paste(sample(c(letters, LETTERS, 0:9), 8, replace = TRUE), collapse = "")
      start_time <- Sys.time()

      # 1.4.22: the model and effort actually sent (Model / Effort drop-downs of the open tab), and that tab
      use_model <- live_claude_model(if (exists("hub_model_for")) hub_model_for(self$hub_session, self$claude_model) else self$claude_model)   # 1.4.44
      use_effort <- if (exists("hub_effort_for")) hub_effort_for(self$hub_session) else ""
      use_tab <- tryCatch(shiny::isolate(hub_active_tab(self$hub_session)), error = function(e) "") %||% ""
      self$log_debug(sprintf(
        "[%s] Sending STREAMING request | model=%s | effort=%s | tab=%s | max_tokens=%d | timeout=%ds | prompt_chars=%d",
        call_id, use_model, if (nzchar(use_effort)) use_effort else "default (high)", use_tab, tokens, self$claude_timeout, nchar(prompt)
      ), tag = "call_claude")

      # Optional attachments (list of image / document content blocks, see
      # build_claude_attachments()) are sent in the SAME single user message,
      # in order, followed by the text prompt.
      user_content <- if (length(attachments) > 0) {
        c(attachments, list(list(type = "text", text = prompt)))
      } else prompt
      if (length(attachments) > 0) {
        self$log_debug(sprintf("[%s] Including %d attachment block(s)", call_id, length(attachments)), tag = "call_claude")
      }

      body <- list(
        model = use_model, max_tokens = tokens, stream = TRUE,   # 1.4.21 / 1.4.22
        messages = if (is.null(messages)) list(list(role = "user", content = user_content)) else messages
      )
      # Optional server tools (e.g. claude_web_search_tool()). The search runs on
      # Anthropic's side; we only receive the final text plus search metadata.
      if (length(tools) > 0) {
        body$tools <- tools
        self$log_debug(sprintf("[%s] Tools enabled: %s", call_id, paste(vapply(tools, function(t) t$name %||% t$type, ""), collapse = ", ")), tag = "call_claude")
      }
      if (nzchar(use_effort)) body$output_config <- list(effort = use_effort)   # 1.4.22
      body_json <- toJSON(body, auto_unbox = TRUE)

      h <- curl::new_handle()
      curl::handle_setopt(h, post = TRUE, postfields = body_json, timeout = self$claude_timeout)
      curl::handle_setheaders(h,
        "x-api-key" = self$claude_api_key,
        "anthropic-version" = "2023-06-01",
        "content-type" = "application/json"
      )

      xf <- if (exists("hub_req_begin", mode = "function")) hub_req_begin("Claude") else NULL   # 1.4.54: count + Stop
      if (is.function(xf)) curl::handle_setopt(h, noprogress = FALSE, xferinfofunction = xf)
      end_state <- "error"; on.exit(if (exists("hub_req_end", mode = "function")) hub_req_end(end_state), add = TRUE)
      st <- claude_stream_new_state()
      sse_buffer <- ""
      raw_buffer <- ""
      last_log_time <- start_time
      chunk_count <- 0
      byte_count <- 0
      stream_error_msg <- NULL
      final_usage <- NULL
      final_stop_reason <- NULL

      parse_sse_event <- function(event_block) {
        data_lines <- grep("^data: ", strsplit(event_block, "\n")[[1]], value = TRUE)
        if (length(data_lines) == 0) return(invisible(NULL))

        for (dl in data_lines) {
          json_str <- sub("^data: ", "", dl)
          if (trimws(json_str) == "[DONE]" || trimws(json_str) == "") next

          parsed <- tryCatch(jsonlite::fromJSON(json_str, simplifyVector = FALSE), error = function(e) NULL)
          if (is.null(parsed) || is.null(parsed$type)) next

          claude_stream_apply(st, parsed)
          if (!is.null(st$error)) stream_error_msg <<- st$error
        }
      }

      process_chunk <- function(raw_bytes) {
        chunk_count <<- chunk_count + 1
        byte_count <<- byte_count + length(raw_bytes)

        text_piece <- tryCatch(rawToChar(raw_bytes), error = function(e) "")
        sse_buffer <<- paste0(sse_buffer, text_piece)
        raw_buffer <<- paste0(raw_buffer, text_piece)

        now <- Sys.time()
        if (as.numeric(difftime(now, last_log_time, units = "secs")) >= 5) {
          self$log_debug(sprintf(
            "[%s] Streaming... %d chunk(s), %d bytes, %d chars accumulated so far (%.1fs elapsed)",
            call_id, chunk_count, byte_count, st$all_chars,
            as.numeric(difftime(now, start_time, units = "secs"))
          ), tag = "call_claude")
          if (!is.null(progress_callback)) {
            progress_callback(if (st$n_search > 0) sprintf("Researching... %d web search(es) so far, %d characters written", st$n_search, st$all_chars) else sprintf("Streaming response... %d characters received so far", st$all_chars))
          }
          last_log_time <<- now
        }

        while (grepl("\n\n", sse_buffer, fixed = TRUE)) {
          split_pos <- regexpr("\n\n", sse_buffer, fixed = TRUE)
          event_block <- substr(sse_buffer, 1, split_pos - 1)
          sse_buffer <<- substr(sse_buffer, split_pos + 2, nchar(sse_buffer))
          parse_sse_event(event_block)
        }
      }

      tryCatch({
        curl::curl_fetch_stream(url = CLAUDE_API_URL, fun = process_chunk, handle = h)

        elapsed <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
        if (nchar(trimws(sse_buffer)) > 0) parse_sse_event(sse_buffer)

        resp_meta <- tryCatch(curl::handle_data(h), error = function(e) NULL)
        status <- if (!is.null(resp_meta)) resp_meta$status_code else NA_integer_

        self$log_debug(sprintf("[%s] Stream finished | status=%s | elapsed=%.2fs | chunks=%d | bytes=%d",
                               call_id, status, elapsed, chunk_count, byte_count), tag = "call_claude")

        if (!is.na(status) && status != 200) {
          error_content <- tryCatch(jsonlite::fromJSON(raw_buffer, simplifyVector = FALSE), error = function(e) raw_buffer)
          self$log_debug(sprintf("[%s] Non-200 response body: %s", call_id,
                                 jsonlite::toJSON(error_content, auto_unbox = TRUE)), tag = "call_claude")

          error_msg <- if (is.list(error_content) && !is.null(error_content$error)) {
            paste0("API Error (", status, "): ", error_content$error$message)
          } else if (is.character(error_content)) paste0("API Error (", status, "): ", error_content)
          else paste0("API Error: HTTP ", status)

          if (status == 400 && tokens > 8000 && grepl("max_tokens", raw_buffer, ignore.case = TRUE)) {
            # the model allows fewer output tokens: use its own maximum (named in the error) or half, and ask again
            m <- regmatches(raw_buffer, regexpr("(maximum|max|up to|<=)\\D{0,40}?[0-9]{4,6}", raw_buffer, ignore.case = TRUE, perl = TRUE))
            allowed <- if (length(m)) as.integer(sub(".*?([0-9]{4,6})$", "\\1", m, perl = TRUE)) else NA_integer_
            self$claude_model_max <- if (!is.na(allowed) && allowed < tokens) allowed else tokens %/% 2L
            self$log_debug(sprintf("[%s] The model refused max_tokens=%d; asking again with %d", call_id, tokens, self$claude_model_max), tag = "call_claude")
            stop(structure(class = c("claude_retry_tokens", "error", "condition"), list(message = "retry with fewer tokens", call = NULL)))
          }
          if (status == 401) error_msg <- "Authentication failed: Invalid API key. Please check your credentials."
          else if (status == 429) error_msg <- "Rate limit exceeded: Too many requests. Please wait and try again."
          else if (status == 500) error_msg <- "Editing Tool API server error: Please try again in a few moments."
          else if (status == 529) error_msg <- "Editing Tool API is overloaded: Please try again in a few moments."

          stop(error_msg)
        }

        if (!is.null(stream_error_msg)) stop(paste0("Streaming error from Editing Tool API: ", stream_error_msg))

        final_usage <- st$usage; final_stop_reason <- st$stop_reason
        if (is.null(st$stop_reason)) { st$stop_reason <- "connection_lost"; final_stop_reason <- "connection_lost" }
        response_text <- claude_stream_text(st)
        if (nchar(response_text) == 0) {
          self$log_debug(sprintf("[%s] Stream completed but produced no text", call_id), tag = "call_claude")
          stop("Editing Tool API returned an empty response. Please try again.")
        }

        self$log_debug(sprintf(
          "[%s] SUCCESS | response_chars=%d | elapsed=%.2fs | stop_reason=%s | usage=%s",
          call_id, nchar(response_text), elapsed, final_stop_reason %||% "unknown",
          jsonlite::toJSON(final_usage %||% list(), auto_unbox = TRUE)
        ), tag = "call_claude")
        pm <- if (exists("HUB_MODELS")) HUB_MODELS[[use_model]] else NULL           # 1.4.22: what this call cost
        if (!is.null(pm) && is.list(final_usage)) self$log_debug(sprintf("[%s] COST | model=%s | about $%.3f (%s input, %s output tokens)", call_id, use_model,
          (as.numeric(final_usage$input_tokens %||% 0) * pm$inp + as.numeric(final_usage$output_tokens %||% 0) * pm$out) / 1e6,
          format(final_usage$input_tokens %||% 0, big.mark = ","), format(final_usage$output_tokens %||% 0, big.mark = ",")), tag = "call_claude")

        if (identical(final_stop_reason, "max_tokens")) {
          self$log_debug(sprintf("[%s] WARNING: response was CUT OFF by hitting the max_tokens limit - it is very likely incomplete.", call_id), tag = "call_claude")
        }

        if (!is.null(progress_callback)) progress_callback("Complete!")

        if (st$n_search > 0) self$log_debug(sprintf("[%s] web searches=%d | result urls=%d | errors=%s", call_id, st$n_search, length(st$search_urls), paste(st$search_errors, collapse = ",")), tag = "call_claude")
        end_state <- "done"
        return(claude_stream_attrs(response_text, st))

      }, error = function(e) {
        if (exists("hub_req_stopped", mode = "function") && hub_req_stopped()) { self$log_debug(sprintf("[%s] STOPPED by the Stop button", call_id), tag = "call_claude"); stop(HUB_STOPPED_MSG, call. = FALSE) }
        if (inherits(e, "claude_retry_tokens")) return(self$call_claude_raw(prompt, self$claude_model_max, progress_callback, attachments, tools, messages = messages, partial_ok = partial_ok))
        if (isTRUE(partial_ok) && chunk_count > 0 && nchar(claude_stream_text(st)) > 0 && !grepl("^(API Error|Authentication|Rate limit|Editing Tool API (server|is overloaded)|Streaming error)", app_err_text(e))) {
          self$log_debug(sprintf("[%s] Connection lost after %d characters (%s) - the text so far is kept and will be continued.", call_id, nchar(claude_stream_text(st)), app_err_text(e)), tag = "call_claude")
          st$stop_reason <- "connection_lost"
          return(claude_stream_attrs(claude_stream_text(st), st))
        }
        elapsed <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
        error_msg <- app_err_text(e)

        self$log_debug(sprintf("[%s] FAILED after %.2fs", call_id, elapsed), tag = "call_claude ERROR")
        self$log_debug(sprintf("[%s] Condition class: %s", call_id, paste(class(e), collapse = ", ")), tag = "call_claude ERROR")
        self$log_debug(sprintf("[%s] Raw message: %s", call_id, error_msg), tag = "call_claude ERROR")
        self$log_debug(sprintf(
          "[%s] Stream progress before failure: %d chunk(s), %d bytes, %d chars accumulated",
          call_id, chunk_count, byte_count, st$all_chars
        ), tag = "call_claude ERROR")
        self$log_debug(sprintf(
          "[%s] Request context: model=%s max_tokens=%d timeout=%ds prompt_chars=%d",
          call_id, self$claude_model, tokens, self$claude_timeout, nchar(prompt)
        ), tag = "call_claude ERROR")
        tryCatch({
          cv <- curl::curl_version()
          self$log_debug(sprintf("[%s] curl version: %s | ssl_version: %s", call_id, cv$version, cv$ssl_version), tag = "call_claude ERROR")
        }, error = function(e2) {
          self$log_debug(sprintf("[%s] Could not read curl::curl_version() (curl pkg not available?)", call_id), tag = "call_claude ERROR")
        })
        self$log_debug("---- end of diagnostic dump ----", tag = "call_claude ERROR")

        if (chunk_count > 0 && grepl("schannel|close_notify|peer", error_msg, ignore.case = TRUE)) {
          error_msg <- paste0(
            "Connection dropped mid-stream after ", round(elapsed, 1), "s, having already received ",
            chunk_count, " chunk(s) / ", byte_count, " bytes / ", st$all_chars,
            " characters. Since data WAS flowing, this looks like a firewall/proxy/VPN actively ",
            "terminating long HTTPS connections rather than a simple idle timeout. ",
            "Try: (1) a different network (e.g. mobile hotspot) to confirm, (2) ask IT to allow-list ",
            "api.anthropic.com for long-lived streaming connections, (3) temporarily disable VPN/antivirus ",
            "HTTPS inspection. [call_id: ", call_id, " - see R console for full diagnostic dump]"
          )
        } else if (grepl("Timeout", error_msg, ignore.case = TRUE)) {
          error_msg <- paste0(
            "Request timeout after ", self$claude_timeout, " seconds (elapsed ", round(elapsed, 1), "s). ",
            "Try: (1) Increase timeout in Editing Tool API Config, (2) narrow the request scope, or (3) try again later. ",
            "[call_id: ", call_id, " - see R console for full diagnostic dump]"
          )
        } else if (grepl("schannel|close_notify", error_msg, ignore.case = TRUE)) {
          error_msg <- paste0(
            "TLS connection closed abruptly after ", round(elapsed, 1), "s (schannel/close_notify), before any ",
            "data was received. This points to a firewall, antivirus HTTPS inspection, VPN, or proxy blocking ",
            "the connection outright - it is usually NOT a real loss of internet access. ",
            "Try: (1) Run Network Diagnostics in Editing Tool API Config, (2) temporarily disable VPN/antivirus ",
            "HTTPS scanning, (3) try a different network. [call_id: ", call_id, " - see R console for full diagnostic dump]"
          )
        } else if (grepl("peer|SSL|connection", error_msg, ignore.case = TRUE)) {
          error_msg <- paste0("Network connection error (elapsed ", round(elapsed, 1), "s): ", error_msg,
                              ". Please check your connection and try again. [call_id: ", call_id, " - see R console for full diagnostic dump]")
        } else if (grepl("curl", error_msg, ignore.case = TRUE)) {
          error_msg <- paste0("HTTP request error (elapsed ", round(elapsed, 1), "s): ", error_msg,
                              ". Please check your internet connection and try again. [call_id: ", call_id, " - see R console for full diagnostic dump]")
        } else {
          error_msg <- paste0(error_msg, " [call_id: ", call_id, " - see R console for full diagnostic dump]")
        }

        stop(error_msg)
      })
    },

    # ============================================================
    # BIGQUERY: SHARED AUTHENTICATION, PER-APP TABLES
    # ============================================================

    # No table_id param anymore - there are three FIXED table names
    # (bq_table_flex/bq_table_mindmap/bq_table_kg), only project/dataset
    # are user-configurable now that one connection serves all three apps.
    set_bigquery_credentials = function(project_id, dataset_id) {
      self$bq_project_id <- project_id
      self$bq_dataset_id <- dataset_id
      private$recompute_full_table_ids()
    },

    authenticate_bigquery = function(json_path = NULL, json_text = NULL, lazy = TRUE) {
      tryCatch({
        tryCatch({ bigrquery::bq_deauth() }, error = function(e) {})
        Sys.unsetenv("GOOGLE_APPLICATION_CREDENTIALS")
        Sys.unsetenv("GCE_METADATA_HOST")

        check_key <- function(json) {
          missing <- setdiff(c("type", "project_id", "private_key", "client_email"), names(fromJSON(json)))
          if (length(missing) > 0) stop("Missing JSON fields: ", paste(missing, collapse = ", "))
        }
        if (!is.null(json_path)) {
          check_key(json_path)
          bigrquery::bq_auth(path = json_path, cache = FALSE)   # 1.4.34: full name - another bq_auth in the R session cannot take over
          self$bq_key_path <- json_path
        } else if (!is.null(json_text)) {
          check_key(json_text)
          temp_file <- tempfile(fileext = ".json")
          writeLines(json_text, temp_file)
          self$bq_temp_file <- temp_file
          bigrquery::bq_auth(path = temp_file, cache = FALSE)
          self$bq_key_path <- temp_file
        } else {
          stop("Provide JSON file path or text")
        }

        bq_project_datasets(self$bq_project_id)   # one cheap call: fails here if the key cannot reach the project

        # ---- Tables: the statements are built in bq_ddl(). ----
        if (isTRUE(lazy)) {
          # LAZY (default): signed in and reachable; each suite's table is checked and its lists are loaded only
          # when its tab is first opened (see bq_open_group()). Nothing else is queried here.
          self$bq_reset_lazy_state()
          self$bq_connected <- TRUE
          self$bq_conn_tick(shiny::isolate(self$bq_conn_tick()) + 1)
          cat("[BigQuery] connected to", self$bq_project_id, "/", self$bq_dataset_id, "- tables are checked and loaded when each tab is opened\n")
          return(TRUE)
        }
        for (q in unlist(lapply(self$bq_ddl(), function(x) c(x$create, x$alter)), use.names = FALSE)) {
          tryCatch({ bq_project_query(self$bq_project_id, q) }, error = function(e) {})
        }
        self$bq_connected <- TRUE
        self$bq_groups_loaded <- self$bq_schema_done <- self$bq_groups_checked <- names(self$bq_ddl())
        self$bq_authenticated <- TRUE
        for (g in self$bq_group_names()) private$fire_trigger(g)
        return(TRUE)

      }, error = function(e) {
        self$bq_authenticated <- FALSE; self$bq_connected <- FALSE
        stop(paste("BigQuery authentication failed:", app_err_text(e)))
      })
    },

    # CREATE TABLE statements for every suite (built from the table ids; nothing is run here).
    bq_ddl = function() {
        # ---- Create ALL FOUR tables (one per sub-app) if missing ----
        books_create <- sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            id INTEGER, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            book_name STRING, author STRING, genre STRING, topic STRING,
            chapter STRING, section STRING, main_details STRING,
            formula STRING, formula_explanation STRING,
            reference_url STRING, reference_description STRING,
            numeric_data STRING, numeric_data_description STRING
          )", self$bq_full_table_books)

        flex_create <- sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            id INTEGER, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(), source STRING,
            category STRING, topic STRING, table_title STRING,
            row_dimension_label STRING, column_dimension_label STRING,
            row_index STRING, columns_data STRING, notes STRING
          )", self$bq_full_table_flex)

        mindmap_create <- sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            id INTEGER, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(), source STRING,
            change_type STRING, category STRING, domain STRING, topic STRING,
            map_id STRING, map_title STRING, node_id STRING, node_label STRING,
            node_content STRING, parent_node_id STRING, cross_links STRING, sort_order INTEGER
          )", self$bq_full_table_mindmap)

        kg_create <- sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            id INTEGER, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(), source STRING,
            change_type STRING, row_kind STRING, category STRING, domain STRING, topic STRING,
            graph_id STRING, graph_title STRING, entity_id STRING, entity_label STRING,
            entity_type STRING, entity_description STRING, relationship_id STRING,
            source_entity_id STRING, predicate STRING, target_entity_id STRING,
            relationship_description STRING, sort_order INTEGER
          )", self$bq_full_table_kg)

        # ---- Sankey Graph: sankey_graphs. One row = either a NODE (a
        #     labeled box at a specific left-right column) or a LINK (a
        #     weighted flow between two nodes, source_ref -> target_ref,
        #     any two columns as long as target's column > source's column -
        #     skip-ahead links are explicitly allowed, matching how real
        #     Sankeys work, e.g. an energy source flowing straight to
        #     "Losses" while bypassing intermediate conversion stages).
        #     row_kind distinguishes the two ("node"/"link"), exactly the
        #     same denormalization pattern Knowledge Graph uses for
        #     entity/relationship rows. num_columns/num_initial_rows are
        #     the slider values used to generate this specific sankey_id,
        #     repeated on every row for that id (no separate lookup table
        #     needed - matches the KG/Strategic Analysis convention of one
        #     flat, self-describing table per suite).
        #     Node sizing/vertical position is NEVER computed by Claude or
        #     R - the d3-sankey layout algorithm derives every node's
        #     height and every link's curve width directly from the raw
        #     value_numeric figures at render time, the same "let the
        #     library do the real math" principle used throughout this app.
        sankey_create <- sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            id INTEGER, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            sankey_id STRING, title STRING, category STRING, domain STRING, topic STRING,
            is_template BOOL, source_sankey_id STRING,
            num_columns INTEGER, num_initial_rows INTEGER,
            row_kind STRING,
            component_ref STRING, column_index INTEGER, sequence_order INTEGER,
            label_text STRING, sub_text STRING, items_packed STRING,
            source_ref STRING, target_ref STRING, value_numeric FLOAT64, unit_label STRING,
            color_hint STRING, created_by STRING
          )", self$bq_full_table_sankey)

        # ---- Strategic Analysis: strategy_diagrams. One row = one visual
        #     component (a grid cell, a quadrant, an axis, a chart series),
        #     denormalized (diagram_name/diagram_type/category/domain/topic
        #     repeated on every row belonging to the same diagram_id) so a
        #     whole diagram is one WHERE diagram_id = ... query, no joins.
        #     Classification mirrors Mind Map/Knowledge Graph's 3-level
        #     Category -> Domain -> Topic hierarchy exactly (same shared
        #     category_domain_topic_dropdown_ui()/setup_category_domain_topic_cascade()
        #     helpers): category = broad life domain (Business, Personal
        #     Life, Health, ...), domain = the analysis/framework family
        #     (Situational Analysis, Decision-Making Process, ...), topic =
        #     the specific subject. List-like content (bullets, series
        #     points) is packed into items_packed using DIAG_ITEM_SEP rather
        #     than exploded into one row per item - see R/utils_common.R.
        #     Append-only, same pattern as every other suite in this app. --
        diagram_create <- sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            id INTEGER, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            diagram_id STRING, diagram_name STRING, diagram_type STRING, diagram_group STRING,
            category STRING, domain STRING, topic STRING, title STRING, is_template BOOL,
            source_diagram_id STRING,
            component_type STRING, layout_role STRING,
            grid_row INTEGER, grid_col INTEGER, quadrant_position STRING,
            sequence_order INTEGER, z_index INTEGER,
            pos_x FLOAT64, pos_y FLOAT64, width FLOAT64, height FLOAT64,
            label_text STRING, sub_text STRING, items_packed STRING,
            value_numeric FLOAT64, value_axis STRING, series_name STRING, unit_label STRING,
            axis_type STRING, axis_min FLOAT64, axis_max FLOAT64, metric_name STRING,
            color_hint STRING, icon_name STRING,
            created_by STRING,
            node_id STRING, parent_id STRING, branch_label STRING,
            probability FLOAT64, cash_flow FLOAT64, expected_value FLOAT64,
            anim_spec STRING
          )", self$bq_full_table_diagram)

        # Schema evolution safety net: if strategy_diagrams already existed
        # from before the `domain`/`diagram_group` columns were introduced,
        # ADD COLUMN IF NOT EXISTS brings it up to date without touching any
        # existing rows (they simply get NULL for the new columns, same
        # non-destructive philosophy as every CREATE TABLE IF NOT EXISTS in
        # this app). diagram_group holds the strategy-framework family
        # (Situational Analysis / Competitive Positioning / etc.) - added
        # alongside the expanded ~27-framework catalog in R/utils_common.R,
        # exactly mirroring how six_sigma_diagrams already uses diagram_group
        # for its DMAIC phases.
        diagram_alter_add_domain <- sprintf(
          "ALTER TABLE `%s` ADD COLUMN IF NOT EXISTS domain STRING",
          self$bq_full_table_diagram
        )
        diagram_alter_add_group <- sprintf(
          "ALTER TABLE `%s` ADD COLUMN IF NOT EXISTS diagram_group STRING",
          self$bq_full_table_diagram
        )

        # ---- Six Sigma Analysis: six_sigma_diagrams. Same denormalized,
        #     one-row-per-visual-component design as strategy_diagrams,
        #     plus fields specific to Six Sigma tools that generic columns
        #     don't cover well:
        #       - diagram_group: the DMAIC phase this tool belongs to
        #         (Define/Measure/Analyse/Improve/Control) - a coarser
        #         grouping ABOVE diagram_type, since Six Sigma has many
        #         more distinct diagram types than Strategic Analysis and
        #         benefits from an extra filtering level.
        #       - severity/occurrence/detection: FMEA's three 1-10 scores.
        #         RPN (their product) is DELIBERATELY NOT stored - it is
        #         always computed at render time from these three columns
        #         (see render_sixsigma_html() in R/utils_common.R), so it
        #         can never drift out of sync with edited inputs and is
        #         never trusted as arithmetic Claude did itself.
        #       - component_ref/parent_ref: lightweight local identifiers
        #         (e.g. "N1", "C1", "C2") used ONLY by tree-shaped diagrams
        #         (ctq_tree) to record parent-child edges for the renderer
        #         to draw connecting lines - analogous in spirit to
        #         Knowledge Graph's entity_id/source_entity_id, but scoped
        #         to a single diagram_id rather than a whole graph table.
        #     Classification again mirrors Mind Map/Knowledge Graph/
        #     Strategic Analysis's Category -> Domain -> Topic hierarchy.
        #     Append-only, same pattern as every other suite in this app. -
        sixsigma_create <- sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            id INTEGER, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            diagram_id STRING, diagram_name STRING, diagram_type STRING, diagram_group STRING,
            category STRING, domain STRING, topic STRING, title STRING, is_template BOOL,
            source_diagram_id STRING,
            component_type STRING, layout_role STRING,
            grid_row INTEGER, grid_col INTEGER, quadrant_position STRING,
            sequence_order INTEGER, z_index INTEGER,
            pos_x FLOAT64, pos_y FLOAT64, width FLOAT64, height FLOAT64,
            label_text STRING, sub_text STRING, items_packed STRING,
            value_numeric FLOAT64, value_axis STRING, series_name STRING, unit_label STRING,
            axis_type STRING, axis_min FLOAT64, axis_max FLOAT64, metric_name STRING,
            severity INTEGER, occurrence INTEGER, detection INTEGER,
            component_ref STRING, parent_ref STRING,
            color_hint STRING, icon_name STRING,
            created_by STRING,
            anim_spec STRING
          )", self$bq_full_table_sixsigma)

        # ---- Technical Designs: technical_designs. ONE ROW PER DESIGN VERSION
        #     (unlike the component-per-row diagram tables). Plain columns for
        #     filtering plus JSON text columns holding the diagram data, so a
        #     new architecture or pattern needs no schema change. Append-only:
        #     the newest row per design_id is the current version.
        techdesign_create <- sprintf("
          CREATE TABLE IF NOT EXISTS `%s` (
            id INTEGER, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
            design_id STRING, design_group STRING, design_type STRING, genre STRING, topic STRING, category STRING, domain STRING,
            name STRING, variant STRING, title STRING, summary STRING,
            when_to_use STRING, when_not_to_use STRING,
            complexity_level STRING, tags STRING, diagram_kind STRING,
            components_json STRING, connections_json STRING, flow_steps_json STRING,
            tradeoffs_json STRING, references_json STRING, extras_json STRING,
            schema_version INTEGER, change_type STRING, created_by STRING
          )", self$bq_full_table_techdesign)
        list(
          books = list(create = books_create),
          flex = list(create = flex_create),
          mindmap = list(create = mindmap_create),
          kg = list(create = kg_create),
          sankey = list(create = sankey_create),
          diagram = list(create = diagram_create, alter = c(diagram_alter_add_domain, diagram_alter_add_group)),
          sixsigma = list(create = sixsigma_create),
          techdesign = list(create = techdesign_create)
        )
    },

    # ------------------------------------------------------------------
    # LAZY LOADING. Connecting only signs in. A suite's table is checked, and its lists are loaded,
    # the first time one of its tabs is opened (bq_open_group, called from app.R with a toast).
    # ------------------------------------------------------------------
    bq_group_names = function() c("books", "flex", "mindmap", "kg", "sankey", "diagram", "sixsigma", "techdesign"),

    bq_group_table = function(group) switch(group, books = self$bq_table_books, flex = self$bq_table_flex, mindmap = self$bq_table_mindmap, kg = self$bq_table_kg,
                                            sankey = self$bq_table_sankey, diagram = self$bq_table_diagram, sixsigma = self$bq_table_sixsigma, techdesign = self$bq_table_techdesign),

    # new browser session: connection kept, but nothing is considered loaded until a tab is opened again
    bq_reset_lazy_state = function() {
      self$bq_groups_loaded <- character(0); self$bq_groups_checked <- character(0); self$bq_schema_done <- character(0); self$bq_schema_cache <- NULL
      self$bq_authenticated <- FALSE
      for (f in c(private$cache_fields, "mindmap_ids_for_topic_cache", "kg_ids_for_topic_cache")) self[[f]] <- NULL
      invisible(TRUE)
    },
    bq_session_reset = function() { if (isTRUE(self$bq_connected)) self$bq_reset_lazy_state(); invisible(TRUE) },

    # Column list of ONE suite's table (a small, targeted query; cached per table)
    bq_schema_info = function(group, refresh = FALSE) {
      tbl <- self$bq_group_table(group)
      if (is.null(self$bq_schema_cache) || !is.list(self$bq_schema_cache)) self$bq_schema_cache <- list()
      if (!refresh && !is.null(self$bq_schema_cache[[tbl]])) return(self$bq_schema_cache[[tbl]])
      info <- tryCatch({
        job <- bq_project_query(self$bq_project_id, sprintf("SELECT column_name FROM `%s.%s.INFORMATION_SCHEMA.COLUMNS` WHERE table_name = '%s'", self$bq_project_id, self$bq_dataset_id, tbl))
        d <- bq_table_download(job); d$table_name <- rep(tbl, nrow(d)); d
      }, error = function(e) { cat("[BigQuery] schema check unavailable (", conditionMessage(e), ") - falling back to CREATE TABLE IF NOT EXISTS\n"); NULL })
      if (!is.null(info)) self$bq_schema_cache[[tbl]] <- info
      info
    },

    # Makes sure one suite's table exists with every column the app expects; runs CREATE / ALTER only when something is missing.
    bq_ensure_schema = function(group, retries = 1) {
      if (group %in% self$bq_schema_done) return(invisible(TRUE))
      if (!(isTRUE(self$bq_connected) || isTRUE(self$bq_authenticated))) stop("Not authenticated to BigQuery")
      ddl <- self$bq_ddl()[[group]]; tbl <- self$bq_group_table(group)
      # BigQuery allows only ~5 changes to one table per 10 seconds: retry with a pause when it says "rate limit"
      run <- function(q) {
        for (attempt in seq_len(retries + 1)) {
          ok <- tryCatch({ bq_project_query(self$bq_project_id, q); TRUE }, error = function(e) {
            msg <- app_err_text(e); cat("[BigQuery] setup statement failed (attempt", attempt, "):", msg, "\n")
            if (grepl("rate ?limit|rateLimitExceeded|too many table update", msg, ignore.case = TRUE)) "retry" else FALSE })
          if (isTRUE(ok)) return(TRUE)
          if (!identical(ok, "retry") || attempt > retries) return(FALSE)
          Sys.sleep(11)   # the limit is per 10-second window
        }
        FALSE
      }
      expected_cols <- function() {
        body <- sub("\\)\\s*$", "", sub("(?s)^.*?IF NOT EXISTS `[^`]+`\\s*\\(", "", ddl$create, perl = TRUE))
        cols <- trimws(strsplit(body, ",", fixed = TRUE)[[1]]); cols <- cols[nzchar(cols)]
        list(nm = sub("\\s.*$", "", cols), ty = vapply(strsplit(cols, "\\s+"), function(z) if (length(z) >= 2) z[2] else "STRING", ""))
      }
      info <- self$bq_schema_info(group)
      all_ok <- TRUE
      if (is.null(info)) {
        for (q in c(ddl$create, ddl$alter)) all_ok <- run(q) && all_ok
      } else {
        have <- info$column_name[info$table_name == tbl]
        if (length(have) == 0) {
          cat("[BigQuery] table", tbl, "not found - creating it\n"); all_ok <- run(ddl$create)
          self$bq_schema_cache[[tbl]] <- NULL
        } else {
          ec <- expected_cols(); miss <- which(!ec$nm %in% have)
          if (length(miss)) {
            # one ALTER statement for all missing columns = one table update (no rate limit)
            cat("[BigQuery] adding column(s)", paste(ec$nm[miss], collapse = ", "), "to", tbl, "\n")
            all_ok <- run(sprintf("ALTER TABLE `%s.%s.%s` %s", self$bq_project_id, self$bq_dataset_id, tbl,
                                  paste(sprintf("ADD COLUMN IF NOT EXISTS %s %s", ec$nm[miss], ec$ty[miss]), collapse = ", ")))
            self$bq_schema_cache[[tbl]] <- NULL
            if (all_ok) {
              now <- self$bq_schema_info(group, refresh = TRUE)
              still <- setdiff(ec$nm[miss], now$column_name[now$table_name == tbl])
              if (length(still)) { all_ok <- FALSE; cat("[BigQuery] still missing after ALTER:", paste(still, collapse = ", "), "\n") }
              else cat("[BigQuery]", tbl, "is up to date\n")
            }
          }
        }
      }
      # only remember success - a failed step is tried again next time (e.g. before the next save)
      if (all_ok) self$bq_schema_done <- unique(c(self$bq_schema_done, group))
      invisible(all_ok)
    },

    # Columns of a table as BigQuery has them now (NULL if unknown) - used to keep uploads matching the table.
    bq_table_columns = function(group, refresh = TRUE) {
      info <- tryCatch(self$bq_schema_info(group, refresh = refresh), error = function(e) NULL)
      if (is.null(info)) return(NULL)
      cols <- info$column_name[info$table_name == self$bq_group_table(group)]
      if (length(cols)) cols else NULL
    },

    # Opens one suite: schema check, then fires its trigger (its modules refresh) and primes its list cache.
    # Returns list(group, rows, seconds, first) - the app shows this in a toast.
    bq_open_group = function(group) {
      if (!isTRUE(self$bq_connected) && !isTRUE(self$bq_authenticated)) stop("Not connected to BigQuery")
      if (group %in% self$bq_groups_loaded) return(list(group = group, rows = NA_integer_, seconds = 0, first = FALSE))
      t0 <- Sys.time()
      self$bq_groups_checked <- union(self$bq_groups_checked, group)
      self$bq_ensure_schema(group)
      self$bq_authenticated <- TRUE
      private$fire_trigger(group)
      d <- tryCatch(self[[private$list_methods[[group]]]](), error = function(e) NULL)
      self$bq_groups_loaded <- union(self$bq_groups_loaded, group)
      list(group = group, rows = if (is.data.frame(d)) nrow(d) else NA_integer_, seconds = as.numeric(difftime(Sys.time(), t0, units = "secs")), first = TRUE)
    },

    # Generic query runner - table-agnostic. Times every call and logs
    # duration + a truncated preview of the query text, so slowness can
    # be diagnosed from hard evidence (which specific query, how long)
    # instead of guessing.
    bq_query = function(query) {
      if (!(isTRUE(self$bq_authenticated) || isTRUE(self$bq_connected))) stop("Not authenticated to BigQuery")

      start_time <- Sys.time()
      query_preview <- if (nchar(query) > 100) paste0(substr(query, 1, 100), "...") else query
      query_preview <- gsub("\\s+", " ", query_preview)

      result <- tryCatch({
        job <- bq_project_query(self$bq_project_id, query)
        bq_table_download(job)
      }, error = function(e) {
        elapsed <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
        self$log_debug(sprintf("FAILED after %.2fs | %s | error: %s", elapsed, query_preview, app_err_text(e)),
                       tag = "bq_query")
        stop(e)
      })

      elapsed <- as.numeric(difftime(Sys.time(), start_time, units = "secs"))
      self$log_debug(sprintf("%.2fs | %d row(s) | %s", elapsed, nrow(result), query_preview), tag = "bq_query")

      result
    },

    # ============================================================
    # BOOK SUMMARY - BigQuery methods
    # ============================================================
    bq_get_books_taxonomy = function() private$cached_list("books", "books_taxonomy_cache", self$empty_books_taxonomy, function() self$bq_query(sprintf(
      "SELECT DISTINCT genre, topic, book_name, author FROM `%s` ORDER BY genre, topic, book_name", self$bq_full_table_books))),

    # ---- 1.4.21: sources and formulas of each item, stored in BigQuery with the item -------------------------------
    # They used to live only in <save folder>/_hub_data/content_extras.json (newest 500, found by title), so another PC,
    # the phone app, a renamed item or a deleted file lost them. Now each upload of a suite also writes one row per
    # item to `hub_content_extras` (same dataset): item_id, suite, title, sources_json, formulas_json, opts_json. The
    # drawing looks them up by the item's id; the local file stays as a cache and a fallback.
    hub_extras_table = function() "hub_content_extras",
    hub_extras_ids = function(df) {
      idc <- intersect(c("diagram_id", "design_id", "graph_id", "map_id", "sankey_id", "book_name", "table_title"), names(df))[1]
      tic <- intersect(c("title", "graph_title", "map_title", "table_title", "book_name", "diagram_name"), names(df))[1]
      if (is.na(idc)) return(NULL)
      ids <- as.character(df[[idc]]); tis <- if (is.na(tic)) ids else as.character(df[[tic]])
      keep <- !is.na(ids) & nzchar(ids) & !duplicated(ids)
      data.frame(item_id = ids[keep], title = ifelse(is.na(tis[keep]), "", tis[keep]), stringsAsFactors = FALSE)
    },
    hub_extras_save = function(group, df) {
      if (!is.null(getOption("bos.bq_dry_run")) || !exists("hub_extras_find", mode = "function")) return(invisible(0L))
      it <- tryCatch(self$hub_extras_ids(df), error = function(e) NULL); if (is.null(it) || !nrow(it)) return(invisible(0L))
      rows <- list()
      for (i in seq_len(nrow(it))) {
        ex <- tryCatch(hub_extras_find(it$title[i]), error = function(e) NULL)
        if (is.null(ex)) next
        rows[[length(rows) + 1]] <- self$hub_extras_row(it$item_id[i], group, it$title[i], ex)
      }
      self$hub_extras_write(rows)
    },
    # 1.4.38: explanation, animation choice and whether sources were asked for are kept in opts_json (a column that was
    # already there), so no table change is needed and older app versions still read the row.
    hub_extras_row = function(item_id, suite, title, ex) data.frame(item_id = item_id, suite = suite, title = title, created_at = Sys.time(),
      sources_json = as.character(jsonlite::toJSON(ex$sources %||% data.frame(), dataframe = "rows", na = "null")),
      formulas_json = as.character(jsonlite::toJSON(ex$formulas %||% data.frame(), dataframe = "rows", na = "null")),
      opts_json = as.character(jsonlite::toJSON(list(explanation = ex$explanation %||% data.frame(), sources = isTRUE(as.logical(ex$opts$sources %||% FALSE)),
        anim = !identical(ex$opts$anim, FALSE), anim_speed = as.numeric(ex$opts$anim_speed %||% 1), tab = as.character(ex$opts$tab %||% ""), at = as.character(ex$at %||% Sys.Date())),
        dataframe = "rows", auto_unbox = TRUE, na = "null")), stringsAsFactors = FALSE),
    hub_extras_write = function(rows) {
      if (!length(rows)) return(invisible(0L))
      out <- do.call(rbind, rows)
      r <- tryCatch(bq_table_upload(bq_table(self$bq_project_id, self$bq_dataset_id, self$hub_extras_table()), out,
                                    create_disposition = "CREATE_IF_NEEDED", write_disposition = "WRITE_APPEND"), error = function(e) e)
      if (inherits(r, "error")) { cat("[hub extras] not saved to BigQuery:", app_err_text(r), "\n"); return(invisible(0L)) }
      for (i in seq_len(nrow(out))) self$hub_extras_cache[[out$item_id[i]]] <- list(sources = out$sources_json[i], formulas = out$formulas_json[i], opts = out$opts_json[i])
      invisible(nrow(out))
    },
    # list(sources = data.frame, formulas = data.frame) for one item id, or NULL (nothing stored / not connected)
    hub_extras_load = function(item_id) {
      id <- as.character(item_id %||% ""); if (!nzchar(id)) return(NULL)
      hit <- self$hub_extras_cache[[id]]
      if (is.null(hit)) {
        if (!isTRUE(self$bq_authenticated) || is.null(self$bq_dataset_id)) return(NULL)
        q <- sprintf("SELECT sources_json, formulas_json, opts_json FROM `%s.%s.%s` WHERE item_id = '%s' ORDER BY created_at DESC LIMIT 1",
                     self$bq_project_id, self$bq_dataset_id, self$hub_extras_table(), gsub("'", "\\\\'", id))
        r <- tryCatch(suppressMessages(as.data.frame(bq_table_download(bq_project_query(self$bq_project_id, q), quiet = TRUE))), error = function(e) NULL)
        hit <- if (is.data.frame(r) && nrow(r)) list(sources = r$sources_json[1], formulas = r$formulas_json[1], opts = r$opts_json[1]) else list(sources = "", formulas = "", opts = "")
        self$hub_extras_cache[[id]] <- hit   # also caches "nothing stored", so each item is asked for once per session
      }
      if (!nzchar(hit$sources %||% "") && !nzchar(hit$formulas %||% "") && !nzchar(hit$opts %||% "")) return(NULL)
      df <- function(j) tryCatch(as.data.frame(jsonlite::fromJSON(j %||% "[]"), stringsAsFactors = FALSE), error = function(e) data.frame())
      o <- tryCatch(jsonlite::fromJSON(if (nzchar(hit$opts %||% "")) hit$opts else "{}"), error = function(e) list())
      ex <- if (is.data.frame(o$explanation) && nrow(o$explanation)) o$explanation else hub_empty_explanation()
      out <- list(sources = df(hit$sources), formulas = df(hit$formulas), explanation = ex, opts = o[setdiff(names(o), "explanation")])
      if (nzchar(o$at %||% "")) out$at <- o$at
      out
    },

    bq_insert_books = function(data_frame, table_name = NULL) {
      required_cols <- c("id", "created_at", "book_name", "author", "genre", "topic",
                         "chapter", "section", "main_details",
                         "formula", "formula_explanation",
                         "reference_url", "reference_description",
                         "numeric_data", "numeric_data_description")
      data_frame <- private$prepare_rows("books", data_frame, required_cols, fill = "")
      private$upload_rows("books", data_frame, table_name)
    },

    # ============================================================
    # FLEX TABLE - BigQuery methods
    # ============================================================
    bq_get_flex_taxonomy = function() private$cached_list("flex", "flex_taxonomy_cache", self$empty_flex_taxonomy, function() self$bq_query(sprintf(
      "SELECT DISTINCT category, topic, table_title, row_dimension_label, column_dimension_label
         FROM `%s` ORDER BY category, topic", self$bq_full_table_flex))),

    bq_insert_flex = function(data_frame, table_name = NULL, source = "claude") {
      required_cols <- c("id", "created_at", "source", "category", "topic", "table_title",
                         "row_dimension_label", "column_dimension_label",
                         "row_index", "columns_data", "notes")
      data_frame <- private$prepare_rows("flex", data_frame, required_cols, fill = "", defaults = list(source = source))
      private$upload_rows("flex", data_frame, table_name)
    },

    # ============================================================
    # MIND MAP - BigQuery methods
    # ============================================================
    bq_get_mindmap_taxonomy = function() private$cached_list("mindmap", "mindmap_taxonomy_cache", self$empty_mindmap_taxonomy, function() self$bq_query(sprintf(
      "SELECT DISTINCT category, domain, topic, map_id, map_title
         FROM `%s` ORDER BY category, domain, topic, map_id", self$bq_full_table_mindmap))),

    # Scoped views of the SAME mind map table: the regular Mind Map
    # tabs never show the reserved "MessageHierarchy" category, and the
    # Message Hierarchy tab shows ONLY that category.
    bq_get_mindmap_taxonomy_regular = function() {
      tax <- self$bq_get_mindmap_taxonomy()
      tax[tolower(trimws(tax$category)) != tolower(MESSAGE_HIERARCHY_CATEGORY), , drop = FALSE]
    },

    bq_get_mindmap_taxonomy_messages = function() {
      tax <- self$bq_get_mindmap_taxonomy()
      tax[tolower(trimws(tax$category)) == tolower(MESSAGE_HIERARCHY_CATEGORY), , drop = FALSE]
    },

    bq_get_map_ids_for_topic = function(category, domain, topic) {
      if (!self$bq_authenticated) return(character(0))

      cache_key <- paste(category, domain, topic, sep = "|||")
      if (!is.null(self$mindmap_ids_for_topic_cache[[cache_key]])) {
        return(self$mindmap_ids_for_topic_cache[[cache_key]])
      }

      safe_category <- safe_sql_escape(category); safe_domain <- safe_sql_escape(domain); safe_topic <- safe_sql_escape(topic)
      query <- sprintf(
        "SELECT map_id, MAX(created_at) as last_touched, ANY_VALUE(map_title) as map_title
         FROM `%s` WHERE category = '%s' AND domain = '%s' AND topic = '%s'
         GROUP BY map_id ORDER BY last_touched DESC",
        self$bq_full_table_mindmap, safe_category, safe_domain, safe_topic
      )
      result <- tryCatch(self$bq_query(query), error = function(e) {
        cat("⚠️  [bq_get_map_ids_for_topic] Query failed:", app_err_text(e), "\n")
        data.frame(map_id = character(), last_touched = character(), map_title = character())
      })

      if (is.null(self$mindmap_ids_for_topic_cache)) self$mindmap_ids_for_topic_cache <- list()
      self$mindmap_ids_for_topic_cache[[cache_key]] <- result
      result
    },

    get_current_tree_state = function(map_id) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery")
      safe_map_id <- safe_sql_escape(map_id)
      query <- sprintf("SELECT * FROM `%s` WHERE map_id = '%s' ORDER BY id", self$bq_full_table_mindmap, safe_map_id)
      all_versions <- self$bq_query(query)

      if (nrow(all_versions) == 0) {
        return(list(category = "", domain = "", topic = "", map_title = "",
                    nodes = data.frame(node_id = character(), node_label = character(),
                                       node_content = character(), parent_node_id = character(),
                                       cross_links = character(), sort_order = integer(), stringsAsFactors = FALSE)))
      }

      latest_idx <- tapply(seq_len(nrow(all_versions)), all_versions$node_id, function(idx) idx[which.max(all_versions$id[idx])])
      latest <- all_versions[unlist(latest_idx), ]
      current <- latest[latest$change_type != "delete", ]
      current <- current[order(current$sort_order, current$node_id), ]

      list(category = all_versions$category[1], domain = all_versions$domain[1],
           topic = all_versions$topic[1], map_title = all_versions$map_title[1],
           # 1.4.38: the map's id, title and folders stay with its nodes - without them the drawing was called "mind_map",
           # was filed in no folder and could not find its sources and explanation
           nodes = current[, intersect(c("node_id", "node_label", "node_content", "parent_node_id", "cross_links", "sort_order", "map_id", "map_title", "category", "domain", "topic"), names(current))])
    },

    bq_insert_mindmap = function(data_frame, source = "claude") {
      required_cols <- c("id", "created_at", "source", "change_type", "category", "domain",
                         "topic", "map_id", "map_title", "node_id", "node_label",
                         "node_content", "parent_node_id", "cross_links", "sort_order")
      data_frame <- private$prepare_rows("mindmap", data_frame, required_cols, fill = "", defaults = list(source = source, sort_order = 0L))
      private$upload_rows("mindmap", data_frame)
    },

    # ============================================================
    # KNOWLEDGE GRAPH - BigQuery methods
    # ============================================================
    bq_get_kg_taxonomy = function() private$cached_list("kg", "kg_taxonomy_cache", self$empty_kg_taxonomy, function() self$bq_query(sprintf(
      "SELECT DISTINCT category, domain, topic, graph_id, graph_title
         FROM `%s` ORDER BY category, domain, topic, graph_id", self$bq_full_table_kg))),

    bq_get_graph_ids_for_topic = function(category, domain, topic) {
      if (!self$bq_authenticated) return(character(0))

      cache_key <- paste(category, domain, topic, sep = "|||")
      if (!is.null(self$kg_ids_for_topic_cache[[cache_key]])) {
        return(self$kg_ids_for_topic_cache[[cache_key]])
      }

      safe_category <- safe_sql_escape(category); safe_domain <- safe_sql_escape(domain); safe_topic <- safe_sql_escape(topic)
      query <- sprintf(
        "SELECT graph_id, MAX(created_at) as last_touched, ANY_VALUE(graph_title) as graph_title
         FROM `%s` WHERE category = '%s' AND domain = '%s' AND topic = '%s'
         GROUP BY graph_id ORDER BY last_touched DESC",
        self$bq_full_table_kg, safe_category, safe_domain, safe_topic
      )
      result <- tryCatch(self$bq_query(query), error = function(e) {
        cat("⚠️  [bq_get_graph_ids_for_topic] Query failed:", app_err_text(e), "\n")
        data.frame(graph_id = character(), last_touched = character(), graph_title = character())
      })

      if (is.null(self$kg_ids_for_topic_cache)) self$kg_ids_for_topic_cache <- list()
      self$kg_ids_for_topic_cache[[cache_key]] <- result
      result
    },

    get_current_graph_state = function(graph_id) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery")
      safe_graph_id <- safe_sql_escape(graph_id)
      query <- sprintf("SELECT * FROM `%s` WHERE graph_id = '%s' ORDER BY id", self$bq_full_table_kg, safe_graph_id)
      all_versions <- self$bq_query(query)

      empty_entities <- data.frame(entity_id = character(), entity_label = character(),
                                   entity_type = character(), entity_description = character(),
                                   sort_order = integer(), stringsAsFactors = FALSE)
      empty_relationships <- data.frame(relationship_id = character(), source_entity_id = character(),
                                        predicate = character(), target_entity_id = character(),
                                        relationship_description = character(), sort_order = integer(),
                                        stringsAsFactors = FALSE)

      if (nrow(all_versions) == 0) {
        return(list(category = "", domain = "", topic = "", graph_title = "",
                    entities = empty_entities, relationships = empty_relationships))
      }

      entity_versions <- all_versions[all_versions$row_kind == "entity", ]
      relationship_versions <- all_versions[all_versions$row_kind == "relationship", ]

      current_entities <- empty_entities
      if (nrow(entity_versions) > 0) {
        latest_idx <- tapply(seq_len(nrow(entity_versions)), entity_versions$entity_id, function(idx) idx[which.max(entity_versions$id[idx])])
        latest <- entity_versions[unlist(latest_idx), ]
        latest <- latest[latest$change_type != "delete", ]
        if (nrow(latest) > 0) {
          latest <- latest[order(latest$sort_order, latest$entity_id), ]
          current_entities <- latest[, c("entity_id", "entity_label", "entity_type", "entity_description", "sort_order")]
        }
      }

      current_relationships <- empty_relationships
      if (nrow(relationship_versions) > 0) {
        latest_idx <- tapply(seq_len(nrow(relationship_versions)), relationship_versions$relationship_id, function(idx) idx[which.max(relationship_versions$id[idx])])
        latest <- relationship_versions[unlist(latest_idx), ]
        latest <- latest[latest$change_type != "delete", ]
        if (nrow(latest) > 0) {
          latest <- latest[order(latest$sort_order, latest$relationship_id), ]
          current_relationships <- latest[, c("relationship_id", "source_entity_id", "predicate",
                                              "target_entity_id", "relationship_description", "sort_order")]
        }
      }

      # 20 Dec 2026: the entity rows carry the graph's Category / Domain / Topic / title, so the views can name and file the saved files
      if (nrow(current_entities) > 0) {
        current_entities$graph_id <- graph_id
        for (cl in c("category", "domain", "topic", "graph_title")) current_entities[[cl]] <- as.character(all_versions[[cl]][1] %||% "")
      }
      list(category = all_versions$category[1], domain = all_versions$domain[1],
           topic = all_versions$topic[1], graph_title = all_versions$graph_title[1],
           entities = current_entities, relationships = current_relationships)
    },

    bq_insert_kg = function(data_frame, source = "claude") {
      required_cols <- c("id", "created_at", "source", "change_type", "row_kind",
                         "category", "domain", "topic", "graph_id", "graph_title",
                         "entity_id", "entity_label", "entity_type", "entity_description",
                         "relationship_id", "source_entity_id", "predicate", "target_entity_id",
                         "relationship_description", "sort_order")
      data_frame <- private$prepare_rows("kg", data_frame, required_cols, fill = "", defaults = list(source = source, sort_order = 0L))
      private$upload_rows("kg", data_frame)
    },

    # ============================================================
    # STRATEGIC ANALYSIS (AI-generated strategy diagrams)
    # ============================================================
    bq_get_diagram_taxonomy = function() private$cached_list("diagram", "diagram_taxonomy_cache", self$empty_diagram_taxonomy, function() self$bq_query(sprintf("
          SELECT diagram_id, ANY_VALUE(diagram_name) AS diagram_name,
                 ANY_VALUE(diagram_type) AS diagram_type, ANY_VALUE(diagram_group) AS diagram_group,
                 ANY_VALUE(category) AS category, ANY_VALUE(domain) AS domain,
                 ANY_VALUE(topic) AS topic, ANY_VALUE(title) AS title,
                 ANY_VALUE(is_template) AS is_template, MIN(created_at) AS created_at
          FROM `%s`
          GROUP BY diagram_id
          ORDER BY topic, diagram_name, created_at DESC
        ", self$bq_full_table_diagram))),

    # Every component row for one diagram_id, in render order - the single
    # query the Visualizations tab needs to draw a diagram.
    bq_get_diagram_components = function(diagram_id) {
      if (!self$bq_authenticated) return(data.frame())
      cat(sprintf("🔎 [Strategic Analysis][DEBUG] Pulling components for diagram_id=%s from %s\n",
                  diagram_id, self$bq_full_table_diagram))

      result <- tryCatch({
        self$bq_query(sprintf("
          SELECT * FROM `%s`
          WHERE diagram_id = '%s'
          ORDER BY grid_row, grid_col, sequence_order, z_index
        ", self$bq_full_table_diagram, safe_sql_escape(diagram_id)))
      }, error = function(e) {
        cat("⚠️  [bq_get_diagram_components] Query failed:", app_err_text(e), "\n")
        data.frame()
      })

      cat(sprintf(
        "🔎 [Strategic Analysis][DEBUG] Pulled %d component row(s) | diagram_type=%s | component_types=%s\n",
        nrow(result),
        if (nrow(result) > 0) result$diagram_type[1] else "NA",
        if (nrow(result) > 0) paste(unique(result$component_type), collapse = ", ") else "NA"
      ))

      result
    },

    bq_insert_diagram = function(data_frame) {
      required_cols <- c("id", "created_at", "diagram_id", "diagram_name", "diagram_type", "diagram_group",
                         "category", "domain", "topic", "title", "is_template", "source_diagram_id",
                         "component_type", "layout_role",
                         "grid_row", "grid_col", "quadrant_position", "sequence_order", "z_index",
                         "pos_x", "pos_y", "width", "height",
                         "label_text", "sub_text", "items_packed",
                         "value_numeric", "value_axis", "series_name", "unit_label",
                         "axis_type", "axis_min", "axis_max", "metric_name",
                         "color_hint", "icon_name", "created_by",
                         # decision trees (R/utils_decision_tree.R); NULL for every other framework
                         "node_id", "parent_id", "branch_label", "probability", "cash_flow", "expected_value",
                         "anim_spec")   # 1.4.37: how the diagram animates (JSON, same on every row; NULL on diagrams saved before)
      data_frame <- private$prepare_rows("diagram", data_frame, required_cols)
      data_frame$anim_spec <- as.character(data_frame$anim_spec)
      # typed NULLs, so an all-empty column is uploaded as the column's real type (not BOOLEAN)
      for (col in c("node_id", "parent_id", "branch_label")) data_frame[[col]] <- as.character(data_frame[[col]])
      for (col in c("probability", "cash_flow", "expected_value")) data_frame[[col]] <- suppressWarnings(as.numeric(data_frame[[col]]))

      # ---- DEBUG: full detail on exactly what is about to be written,
      #     printed to the console every time a new diagram is persisted ---
      cat("========================================================\n")
      cat(sprintf("🧩 [Strategic Analysis][DEBUG] Inserting diagram components -> %s\n", self$bq_full_table_diagram))
      cat(sprintf("    diagram_id      : %s\n", data_frame$diagram_id[1]))
      cat(sprintf("    diagram_name    : %s\n", data_frame$diagram_name[1]))
      cat(sprintf("    diagram_type    : %s (framework group: %s)\n", data_frame$diagram_type[1], data_frame$diagram_group[1]))
      cat(sprintf("    category/domain/topic  : %s / %s / %s\n", data_frame$category[1], data_frame$domain[1], data_frame$topic[1]))
      cat(sprintf("    is_template     : %s\n", data_frame$is_template[1]))
      cat(sprintf("    row count       : %d\n", nrow(data_frame)))
      cat(sprintf("    component_types : %s\n", paste(unique(data_frame$component_type), collapse = ", ")))
      cat(sprintf("    id range        : %d - %d\n", min(data_frame$id), max(data_frame$id)))
      cat("========================================================\n")

      n <- private$upload_rows("diagram", data_frame, what = "the diagram")
      cat("✅ [BigQuery] Inserted", n, "row(s) ->", self$bq_full_table_diagram, "\n")
      self$trigger_state_update_diagram()
      n
    },

    # ============================================================
    # SIX SIGMA ANALYSIS (AI-generated Six Sigma diagrams)
    # ============================================================
    bq_get_sixsigma_taxonomy = function() private$cached_list("sixsigma", "sixsigma_taxonomy_cache", self$empty_sixsigma_taxonomy, function() self$bq_query(sprintf("
          SELECT diagram_id, ANY_VALUE(diagram_name) AS diagram_name,
                 ANY_VALUE(diagram_type) AS diagram_type, ANY_VALUE(diagram_group) AS diagram_group,
                 ANY_VALUE(category) AS category, ANY_VALUE(domain) AS domain,
                 ANY_VALUE(topic) AS topic, ANY_VALUE(title) AS title,
                 ANY_VALUE(is_template) AS is_template, MIN(created_at) AS created_at
          FROM `%s`
          GROUP BY diagram_id
          ORDER BY topic, diagram_name, created_at DESC
        ", self$bq_full_table_sixsigma))),

    # Every component row for one diagram_id, in render order - the single
    # query the Visualizations tab needs to draw a Six Sigma diagram.
    bq_get_sixsigma_components = function(diagram_id) {
      if (!self$bq_authenticated) return(data.frame())
      cat(sprintf("🔎 [Six Sigma Analysis][DEBUG] Pulling components for diagram_id=%s from %s\n",
                  diagram_id, self$bq_full_table_sixsigma))

      result <- tryCatch({
        self$bq_query(sprintf("
          SELECT * FROM `%s`
          WHERE diagram_id = '%s'
          ORDER BY grid_row, grid_col, sequence_order, z_index
        ", self$bq_full_table_sixsigma, safe_sql_escape(diagram_id)))
      }, error = function(e) {
        cat("⚠️  [bq_get_sixsigma_components] Query failed:", app_err_text(e), "\n")
        data.frame()
      })

      cat(sprintf(
        "🔎 [Six Sigma Analysis][DEBUG] Pulled %d component row(s) | diagram_type=%s | component_types=%s\n",
        nrow(result),
        if (nrow(result) > 0) result$diagram_type[1] else "NA",
        if (nrow(result) > 0) paste(unique(result$component_type), collapse = ", ") else "NA"
      ))

      result
    },

    bq_insert_sixsigma = function(data_frame) {
      required_cols <- c("id", "created_at", "diagram_id", "diagram_name", "diagram_type", "diagram_group",
                         "category", "domain", "topic", "title", "is_template", "source_diagram_id",
                         "component_type", "layout_role",
                         "grid_row", "grid_col", "quadrant_position", "sequence_order", "z_index",
                         "pos_x", "pos_y", "width", "height",
                         "label_text", "sub_text", "items_packed",
                         "value_numeric", "value_axis", "series_name", "unit_label",
                         "axis_type", "axis_min", "axis_max", "metric_name",
                         "severity", "occurrence", "detection",
                         "component_ref", "parent_ref",
                         "color_hint", "icon_name", "created_by", "anim_spec")
      data_frame <- private$prepare_rows("sixsigma", data_frame, required_cols)
      data_frame$anim_spec <- as.character(data_frame$anim_spec)

      # ---- DEBUG: full detail on exactly what is about to be written,
      #     printed to the console every time a new diagram is persisted ---
      cat("========================================================\n")
      cat(sprintf("🧩 [Six Sigma Analysis][DEBUG] Inserting diagram components -> %s\n", self$bq_full_table_sixsigma))
      cat(sprintf("    diagram_id      : %s\n", data_frame$diagram_id[1]))
      cat(sprintf("    diagram_name    : %s\n", data_frame$diagram_name[1]))
      cat(sprintf("    diagram_type    : %s (group: %s)\n", data_frame$diagram_type[1], data_frame$diagram_group[1]))
      cat(sprintf("    category/domain/topic  : %s / %s / %s\n", data_frame$category[1], data_frame$domain[1], data_frame$topic[1]))
      cat(sprintf("    is_template     : %s\n", data_frame$is_template[1]))
      cat(sprintf("    row count       : %d\n", nrow(data_frame)))
      cat(sprintf("    component_types : %s\n", paste(unique(data_frame$component_type), collapse = ", ")))
      if (any(!is.na(data_frame$severity))) {
        cat(sprintf("    FMEA rows with S/O/D set : %d (RPN computed at render time, never stored)\n", sum(!is.na(data_frame$severity))))
      }
      cat(sprintf("    id range        : %d - %d\n", min(data_frame$id), max(data_frame$id)))
      cat("========================================================\n")

      n <- private$upload_rows("sixsigma", data_frame, what = "the diagram")
      cat("✅ [BigQuery] Inserted", n, "row(s) ->", self$bq_full_table_sixsigma, "\n")
      self$trigger_state_update_sixsigma()
      n
    },

    # ============================================================
    # TECHNICAL DESIGNS (architectures and design patterns; one row per design version)
    # ============================================================
    # Latest, non-deleted version of every design in one group (or all groups).
    bq_get_techdesign_list = function(group = NULL) {
      # ONE query for every group (cached until the next save); each tab then filters its own group in R
      all <- private$cached_list("techdesign", "techdesign_list_cache", function() data.frame(), cache_failures = FALSE, function() self$bq_query(sprintf("
            SELECT * FROM (
              SELECT * EXCEPT (components_json, connections_json, flow_steps_json, tradeoffs_json, references_json,
                               extras_json, when_to_use, when_not_to_use)
              FROM `%s`
              QUALIFY ROW_NUMBER() OVER (PARTITION BY design_id ORDER BY id DESC) = 1
            ) WHERE change_type != 'delete'
            ORDER BY created_at DESC
          ", self$bq_full_table_techdesign)))
      if (!nrow(all) || !"design_group" %in% names(all)) return(data.frame())
      if (!is.null(group) && nzchar(group)) all[all$design_group %in% group, , drop = FALSE]
      else all[!all$design_group %in% c("market_matrix", "infographic") & !grepl("^lib_", all$design_group), , drop = FALSE]   # lib_*: Library items (R/utils_library.R)
    },

    bq_get_techdesign = function(design_id) {
      if (!self$bq_authenticated) return(data.frame())
      tryCatch({
        self$bq_query(sprintf("SELECT * FROM `%s` WHERE design_id = '%s' ORDER BY id DESC LIMIT 1",
                              self$bq_full_table_techdesign, safe_sql_escape(design_id)))
      }, error = function(e) {
        cat("⚠️  [bq_get_techdesign] Query failed:", app_err_text(e), "\n")
        data.frame()
      })
    },

    # Every stored version of one design, newest first (full rows).
    bq_get_techdesign_versions = function(design_id) {
      if (!self$bq_authenticated) return(data.frame())
      tryCatch({
        self$bq_query(sprintf("SELECT * FROM `%s` WHERE design_id = '%s' ORDER BY id DESC",
                              self$bq_full_table_techdesign, safe_sql_escape(design_id)))
      }, error = function(e) {
        cat("⚠️  [bq_get_techdesign_versions] Query failed:", app_err_text(e), "\n")
        data.frame()
      })
    },

    # One specific stored version by its row id.
    bq_get_techdesign_row = function(row_id) {
      if (!self$bq_authenticated) return(data.frame())
      tryCatch({
        self$bq_query(sprintf("SELECT * FROM `%s` WHERE id = %d LIMIT 1",
                              self$bq_full_table_techdesign, as.integer(row_id)))
      }, error = function(e) {
        cat("⚠️  [bq_get_techdesign_row] Query failed:", app_err_text(e), "\n")
        data.frame()
      })
    },

    bq_insert_techdesign = function(data_frame) {
      # genre / topic / category / domain were dropped here before 20 Dec 2026, so saved designs had no labels
      required_cols <- c("id", "created_at", "design_id", "design_group", "design_type", "category", "domain", "topic", "genre", "name", "variant", "title",
                         "summary", "when_to_use", "when_not_to_use", "complexity_level", "tags", "diagram_kind",
                         "components_json", "connections_json", "flow_steps_json", "tradeoffs_json",
                         "references_json", "extras_json", "schema_version", "change_type", "created_by")
      data_frame <- private$prepare_rows("techdesign", data_frame, required_cols)
      cat(sprintf("🧩 [Technical Designs][DEBUG] Inserting design %s (%s/%s, %s) -> %s\n",
                  data_frame$design_id[1], data_frame$design_group[1], data_frame$design_type[1],
                  data_frame$change_type[1], self$bq_full_table_techdesign))
      n <- private$upload_rows("techdesign", data_frame, what = "the design")
      self$trigger_state_update_techdesign()
      n
    },

    # ============================================================
    # SANKEY GRAPH (AI-generated Sankey flow diagrams)
    # ============================================================
    bq_get_sankey_taxonomy = function() private$cached_list("sankey", "sankey_taxonomy_cache", self$empty_sankey_taxonomy, function() self$bq_query(sprintf("
          SELECT sankey_id, ANY_VALUE(title) AS title,
                 ANY_VALUE(category) AS category, ANY_VALUE(domain) AS domain, ANY_VALUE(topic) AS topic,
                 ANY_VALUE(num_columns) AS num_columns, ANY_VALUE(num_initial_rows) AS num_initial_rows,
                 ANY_VALUE(is_template) AS is_template, MIN(created_at) AS created_at
          FROM `%s`
          GROUP BY sankey_id
          ORDER BY topic, title, created_at DESC
        ", self$bq_full_table_sankey))),

    # Every node/link row for one sankey_id, in a sensible render order -
    # the single query the Visualizations tab needs to draw a Sankey.
    bq_get_sankey_components = function(sankey_id) {
      if (!self$bq_authenticated) return(data.frame())
      cat(sprintf("🔎 [Sankey Graph][DEBUG] Pulling components for sankey_id=%s from %s\n",
                  sankey_id, self$bq_full_table_sankey))

      result <- tryCatch({
        self$bq_query(sprintf("
          SELECT * FROM `%s`
          WHERE sankey_id = '%s'
          ORDER BY row_kind DESC, column_index, sequence_order
        ", self$bq_full_table_sankey, safe_sql_escape(sankey_id)))
      }, error = function(e) {
        cat("⚠️  [bq_get_sankey_components] Query failed:", app_err_text(e), "\n")
        data.frame()
      })

      cat(sprintf(
        "🔎 [Sankey Graph][DEBUG] Pulled %d row(s) | nodes=%d | links=%d\n",
        nrow(result),
        if (nrow(result) > 0) sum(result$row_kind == "node") else 0,
        if (nrow(result) > 0) sum(result$row_kind == "link") else 0
      ))

      result
    },

    bq_insert_sankey = function(data_frame) {
      required_cols <- c("id", "created_at", "sankey_id", "title", "category", "domain", "topic",
                         "is_template", "source_sankey_id", "num_columns", "num_initial_rows",
                         "row_kind", "component_ref", "column_index", "sequence_order",
                         "label_text", "sub_text", "items_packed",
                         "source_ref", "target_ref", "value_numeric", "unit_label",
                         "color_hint", "created_by")
      data_frame <- private$prepare_rows("sankey", data_frame, required_cols)

      # ---- DEBUG: full detail on exactly what is about to be written ----
      node_rows <- sum(data_frame$row_kind == "node")
      link_rows <- sum(data_frame$row_kind == "link")
      cat("========================================================\n")
      cat(sprintf("🧩 [Sankey Graph][DEBUG] Inserting sankey rows -> %s\n", self$bq_full_table_sankey))
      cat(sprintf("    sankey_id       : %s\n", data_frame$sankey_id[1]))
      cat(sprintf("    title           : %s\n", data_frame$title[1]))
      cat(sprintf("    category/domain/topic  : %s / %s / %s\n", data_frame$category[1], data_frame$domain[1], data_frame$topic[1]))
      cat(sprintf("    num_columns / num_initial_rows : %s / %s\n", data_frame$num_columns[1], data_frame$num_initial_rows[1]))
      cat(sprintf("    node rows       : %d\n", node_rows))
      cat(sprintf("    link rows       : %d\n", link_rows))
      if (link_rows > 0) {
        total_flow <- sum(data_frame$value_numeric[data_frame$row_kind == "link"], na.rm = TRUE)
        cat(sprintf("    total flow value across all links : %.2f (informational only - not validated for conservation)\n", total_flow))
      }
      cat(sprintf("    id range        : %d - %d\n", min(data_frame$id), max(data_frame$id)))
      cat("========================================================\n")

      n <- private$upload_rows("sankey", data_frame, what = "the Sankey graph")
      cat("✅ [BigQuery] Inserted", n, "row(s) ->", self$bq_full_table_sankey, "\n")
      self$trigger_state_update_sankey()
      n
    }
  ),

  private = list(
    cache_fields = c(books = "books_taxonomy_cache", flex = "flex_taxonomy_cache", mindmap = "mindmap_taxonomy_cache", kg = "kg_taxonomy_cache",
                     sankey = "sankey_taxonomy_cache", diagram = "diagram_taxonomy_cache", sixsigma = "sixsigma_taxonomy_cache", techdesign = "techdesign_list_cache"),
    list_methods = c(books = "bq_get_books_taxonomy", flex = "bq_get_flex_taxonomy", mindmap = "bq_get_mindmap_taxonomy", kg = "bq_get_kg_taxonomy",
                     sankey = "bq_get_sankey_taxonomy", diagram = "bq_get_diagram_taxonomy", sixsigma = "bq_get_sixsigma_taxonomy", techdesign = "bq_get_techdesign_list"),

    recompute_full_table_ids = function() {
      for (g in self$bq_group_names())
        self[[paste0("bq_full_table_", g)]] <- paste(self$bq_project_id, self$bq_dataset_id, self$bq_group_table(g), sep = ".")
    },

    # A suite's data changed: drop its cached list(s) and bump its trigger so its modules re-read.
    fire_trigger = function(group) {
      trig <- self[[paste0("state_trigger_", group)]]
      n <- shiny::isolate(trig()) + 1
      self[[private$cache_fields[[group]]]] <- NULL
      if (group %in% c("mindmap", "kg")) self[[paste0(group, "_ids_for_topic_cache")]] <- NULL
      trig(n)
      cat(sprintf("🔔 [%s] State trigger fired: %s \n", APP_SUITE_LABELS[[group]], n))
      invisible(n)
    },

    # The list of one suite (its taxonomy), fetched once and then served from memory until the suite's trigger fires.
    # Before the suite's table check has started nothing is sent to BigQuery: the list is simply empty for now, and the
    # trigger fired by bq_open_group() makes every module read it again. A failed query is logged and gives the empty shape.
    cached_list = function(group, field, empty, fetch, cache_failures = TRUE) {
      if (!is.null(self[[field]])) return(self[[field]])
      if (!isTRUE(self$bq_authenticated) || !(group %in% self$bq_groups_checked)) return(empty())
      failed <- FALSE
      result <- tryCatch(fetch(), error = function(e) {
        cat(sprintf("⚠️  [%s] Query failed: %s\n", private$list_methods[[group]], app_err_text(e)))
        failed <<- TRUE
        empty()
      })
      if (!failed || cache_failures) self[[field]] <- result
      result
    },

    # id for the next row of a table. The table exists by now (bq_ensure_schema ran), so a failure here is a real problem:
    # the save stops instead of numbering from 1 again, which would duplicate ids and confuse "latest version" look-ups.
    next_id = function(full_table) {
      n <- tryCatch({
        job <- bq_project_query(self$bq_project_id, sprintf("SELECT COALESCE(MAX(id), 0) as max_id FROM `%s`", full_table))
        as.integer(bq_table_download(job)$max_id) + 1L
      }, error = function(e) {
        msg <- app_err_text(e)
        if (grepl("not found|no such table|does not exist", msg, ignore.case = TRUE)) return(1L)
        stop("Could not read the last row id of ", full_table, ", so nothing was saved (", msg, "). Please try again.", call. = FALSE)
      })
      if (length(n) != 1 || is.na(n)) 1L else n
    },

    # Rows ready for upload: table checked, ids and created_at set, missing columns added (defaults first, else `fill`),
    # columns in table order.
    prepare_rows = function(group, data_frame, required_cols, fill = NA, defaults = list()) {
      if (!self$bq_authenticated) stop("Not authenticated to BigQuery")
      self$bq_ensure_schema(group)   # creates the table first if it does not exist yet
      start_id <- private$next_id(self[[paste0("bq_full_table_", group)]])
      data_frame$id <- seq(start_id, length.out = nrow(data_frame))
      data_frame$created_at <- Sys.time()
      for (col in setdiff(required_cols, names(data_frame))) data_frame[[col]] <- if (!is.null(defaults[[col]])) defaults[[col]] else fill
      data_frame[, required_cols, drop = FALSE]
    },

    # Appends the rows to the suite's table (or to `table_name`). An upload that names a column the table lacks fails as a
    # whole in BigQuery, so when the known columns say one is missing the table is repaired first, else that column is left out.
    upload_rows = function(group, data_frame, table_name = NULL, what = "the rows") {
      own_table <- is.null(table_name) || identical(table_name, self$bq_group_table(group))
      have <- if (own_table) self$bq_table_columns(group, refresh = FALSE) else NULL
      if (!is.null(have) && length(setdiff(names(data_frame), have))) {
        self$bq_schema_done <- setdiff(self$bq_schema_done, group)
        self$bq_ensure_schema(group, retries = 0)
        have <- self$bq_table_columns(group, refresh = TRUE) %||% have
        drop <- setdiff(names(data_frame), have)
        if (length(drop)) {
          cat("[BigQuery] column(s) not in", self$bq_group_table(group), "yet, saved without them:", paste(drop, collapse = ", "), "\n")
          data_frame <- data_frame[, setdiff(names(data_frame), drop), drop = FALSE]
        }
      }
      table_ref <- bq_table(self$bq_project_id, self$bq_dataset_id, table_name %||% self$bq_group_table(group))
      tryCatch(bq_table_upload(table_ref, data_frame, create_disposition = "CREATE_IF_NEEDED", write_disposition = "WRITE_APPEND"),
               error = function(e) stop(paste0("BigQuery could not save ", what, ": ", app_err_text(e)), call. = FALSE))
      tryCatch(self$hub_extras_save(group, data_frame), error = function(e) NULL)   # 1.4.21: sources / formulas with the item
      nrow(data_frame)
    }
  )
)

# Full text of an error. bigrquery/rlang errors keep the reason (e.g. "Exceeded rate limits",
# "No such field: expected_value") in the body, which app_err_text(e) leaves out - so always show this instead.
app_err_text <- function(e) {
  msg <- tryCatch(if (inherits(e, "condition")) conditionMessage(e) else if (is.list(e) && !is.null(e$message)) e$message else as.character(e),
                  error = function(x) tryCatch(as.character(e$message), error = function(y) "unknown error"))
  msg <- paste(msg, collapse = " ")
  msg <- gsub("\033\\[[0-9;]*m", "", msg)                       # colour codes
  msg <- gsub("\\s*\n\\s*[\u2716\u2139\u2022\u2715!x*i]?\\s*", " | ", msg)  # rlang bullet lines -> one line
  msg <- gsub("(\\s*\\|\\s*)+$", "", gsub("(\\s*\\|\\s*){2,}", " | ", msg))
  trimws(msg)
}
