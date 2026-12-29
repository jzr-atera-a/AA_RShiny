# ============================================================================
# ATERA GITHUB WORKSPACE - BigQuery connection (REST API, service-account key)
#
# - The key stays in your keys folder (default C:/111_SecA/_q_api). The app stores only its PATH,
#   never copies it, never shows its contents, and refuses a key that sits inside the code workspace
#   (it could be committed and pushed by mistake).
# - Read-only by default: anything other than SELECT needs the "Allow changes" tick.
# - Every query is estimated first (free dry run) and capped with maximumBytesBilled.
# - Table previews use tabledata.list, which BigQuery does not charge for.
# ============================================================================

BQ_SCOPE <- "https://www.googleapis.com/auth/bigquery"
BQ_BASE <- "https://bigquery.googleapis.com/bigquery/v2"
.bq <- new.env(); .bq$token <- NULL; .bq$key <- NULL

default_keys_dir <- function() if (IS_WINDOWS) "C:/111_SecA/_q_api" else file.path(user_home(), "SecA")

# Service-account key files in a folder: only safe fields are read and returned
list_key_files <- function(dir) {
  if (!nzchar(dir) || !dir.exists(dir)) return(data.frame(file = character(), email = character(), project = character()))
  f <- list.files(dir, pattern = "\\.json$", full.names = TRUE, ignore.case = TRUE)
  rows <- lapply(f, function(p) {
    j <- tryCatch(jsonlite::fromJSON(p, simplifyVector = TRUE), error = function(e) NULL)
    if (is.null(j) || !identical(j$type, "service_account")) return(NULL)
    data.frame(file = normalizePath(p, winslash = "/"), email = j$client_email %||% "", project = j$project_id %||% "",
               stringsAsFactors = FALSE)
  })
  rows <- Filter(Negate(is.null), rows)
  if (!length(rows)) return(data.frame(file = character(), email = character(), project = character()))
  do.call(rbind, rows)
}

key_problems <- function(path, workspace) {
  p <- character()
  if (!nzchar(path %||% "")) return("No key file chosen.")
  if (!file.exists(path)) return(paste("Key file not found:", path))
  if (nzchar(workspace %||% "") && inside_workspace(path, workspace))
    p <- c(p, "The key file is inside your code workspace, where it could be committed and pushed. Move it to your keys folder (e.g. C:/111_SecA/_q_api).")
  j <- tryCatch(jsonlite::fromJSON(path), error = function(e) NULL)
  if (is.null(j) || !identical(j$type, "service_account")) p <- c(p, "This file is not a Google service-account key.")
  p
}

bq_connect <- function(path) {
  .bq$token <- NULL; .bq$key <- NULL
  if (is.function(getOption("atera.bq_mock"))) { .bq$key <- path; return(list(ok = TRUE, msg = "Signed in (test mode).")) }
  if (!requireNamespace("gargle", quietly = TRUE))
    return(list(ok = FALSE, msg = "The R package 'gargle' is missing. Run CREATE_DESKTOP_SHORTCUT.bat again and let it install the packages."))
  tk <- tryCatch(gargle::credentials_service_account(scopes = BQ_SCOPE, path = path), error = function(e) e)
  if (inherits(tk, "error") || is.null(tk)) return(list(ok = FALSE, msg = paste("Could not sign in with this key:", if (inherits(tk, "error")) conditionMessage(tk) else "no token")))
  .bq$token <- tk; .bq$key <- path
  list(ok = TRUE, msg = "Signed in with the service account.")
}
bq_disconnect <- function() { .bq$token <- NULL; .bq$key <- NULL; invisible(TRUE) }
bq_connected <- function() !is.null(.bq$token) || is.function(getOption("atera.bq_mock"))

# One HTTP call. Tests set options(atera.bq_mock = function(method, url, body, query) list(status, data)).
bq_call <- function(method, path, body = NULL, query = list()) {
  url <- paste0(BQ_BASE, path)
  mock <- getOption("atera.bq_mock")
  if (is.function(mock)) return(mock(method, url, body, query))
  if (is.null(.bq$token)) return(list(status = 401L, data = list(error = list(message = "Not connected"))))
  cfg <- httr::config(token = .bq$token)
  r <- tryCatch(switch(method,
    GET = httr::GET(url, cfg, query = query, httr::timeout(120)),
    POST = httr::POST(url, cfg, query = query, body = body, encode = "json", httr::timeout(180))),
    error = function(e) NULL)
  if (is.null(r)) return(list(status = 0L, data = list(error = list(message = "BigQuery could not be reached (network)."))))
  list(status = httr::status_code(r), data = tryCatch(httr::content(r, as = "parsed", simplifyVector = FALSE), error = function(e) list()))
}
bq_error <- function(r) r$data$error$message %||% paste("BigQuery answered", r$status)

bq_datasets <- function(project) {
  r <- bq_call("GET", sprintf("/projects/%s/datasets", project), query = list(all = "true", maxResults = 1000))
  if (r$status != 200) return(list(ok = FALSE, msg = bq_error(r), datasets = character()))
  ds <- vapply(r$data$datasets %||% list(), function(d) d$datasetReference$datasetId %||% "", "")
  list(ok = TRUE, datasets = sort(ds), msg = sprintf("%d dataset(s) in %s", length(ds), project))
}

bq_tables <- function(project, dataset, with_meta = TRUE, max_meta = 60) {
  r <- bq_call("GET", sprintf("/projects/%s/datasets/%s/tables", project, dataset), query = list(maxResults = 1000))
  if (r$status != 200) return(list(ok = FALSE, msg = bq_error(r), tables = data.frame()))
  tb <- r$data$tables %||% list()
  df <- data.frame(Table = vapply(tb, function(t) t$tableReference$tableId %||% "", ""),
                   Type = vapply(tb, function(t) t$type %||% "", ""), stringsAsFactors = FALSE)
  df$Rows <- NA_real_; df$`Size (MB)` <- NA_real_; df$Modified <- ""
  if (with_meta) for (i in seq_len(min(nrow(df), max_meta))) {
    m <- bq_call("GET", sprintf("/projects/%s/datasets/%s/tables/%s", project, dataset, df$Table[i]))
    if (m$status == 200) {
      df$Rows[i] <- suppressWarnings(as.numeric(m$data$numRows %||% NA))
      df$`Size (MB)`[i] <- round(suppressWarnings(as.numeric(m$data$numBytes %||% NA)) / 1024^2, 2)
      ms <- suppressWarnings(as.numeric(m$data$lastModifiedTime %||% NA))
      df$Modified[i] <- if (is.na(ms)) "" else format(as.POSIXct(ms / 1000, origin = "1970-01-01", tz = "UTC"), "%Y-%m-%d %H:%M")
    }
  }
  list(ok = TRUE, tables = df[order(df$Table), , drop = FALSE])
}

bq_schema <- function(project, dataset, table) {
  m <- bq_call("GET", sprintf("/projects/%s/datasets/%s/tables/%s", project, dataset, table))
  if (m$status != 200) return(list(ok = FALSE, msg = bq_error(m)))
  f <- m$data$schema$fields %||% list()
  list(ok = TRUE, fields = f, schema = data.frame(Column = vapply(f, function(x) x$name %||% "", ""),
       Type = vapply(f, function(x) x$type %||% "", ""), Mode = vapply(f, function(x) x$mode %||% "NULLABLE", ""),
       Description = vapply(f, function(x) x$description %||% "", ""), stringsAsFactors = FALSE))
}

# Converts BigQuery's {f:[{v:..}]} rows into a data.frame using the schema
bq_rows_df <- function(fields, rows) {
  if (!length(fields)) return(data.frame())
  nm <- vapply(fields, function(x) x$name, ""); ty <- vapply(fields, function(x) x$type %||% "STRING", "")
  md <- vapply(fields, function(x) x$mode %||% "NULLABLE", "")
  cols <- lapply(seq_along(nm), function(j) vapply(rows, function(r) {
    v <- r$f[[j]]$v
    if (is.null(v)) NA_character_ else if (is.list(v)) as.character(jsonlite::toJSON(v, auto_unbox = TRUE)) else as.character(v)
  }, ""))
  names(cols) <- nm
  df <- as.data.frame(cols, stringsAsFactors = FALSE, check.names = FALSE)
  for (j in seq_along(nm)) if (md[j] != "REPEATED") {
    x <- df[[j]]
    df[[j]] <- switch(ty[j],
      INTEGER = , INT64 = suppressWarnings(as.numeric(x)),
      FLOAT = , FLOAT64 = , NUMERIC = , BIGNUMERIC = suppressWarnings(as.numeric(x)),
      BOOLEAN = , BOOL = ifelse(is.na(x), NA, x == "true"),
      TIMESTAMP = format(as.POSIXct(suppressWarnings(as.numeric(x)), origin = "1970-01-01", tz = "UTC"), "%Y-%m-%d %H:%M:%S"),
      x)
  }
  df
}

bq_preview <- function(project, dataset, table, n = 100) {
  s <- bq_schema(project, dataset, table); if (!s$ok) return(s)
  r <- bq_call("GET", sprintf("/projects/%s/datasets/%s/tables/%s/data", project, dataset, table), query = list(maxResults = n))
  if (r$status != 200) return(list(ok = FALSE, msg = bq_error(r)))
  list(ok = TRUE, schema = s$schema, data = bq_rows_df(s$fields, r$data$rows %||% list()),
       msg = sprintf("First %d row(s) of %s.%s (table preview: no query cost).", min(n, length(r$data$rows %||% list())), dataset, table))
}

fmt_bytes <- function(b) {
  b <- suppressWarnings(as.numeric(b)); if (is.na(b)) return("unknown")
  u <- c("B", "KB", "MB", "GB", "TB"); i <- if (b <= 0) 1 else min(5, floor(log(b, 1024)) + 1)
  sprintf("%.2f %s", b / 1024^(i - 1), u[i])
}

bq_query_body <- function(sql, dry_run, max_bytes, location, max_rows = 1000) {
  b <- list(query = sql, useLegacySql = FALSE, dryRun = dry_run, maxResults = max_rows, timeoutMs = 60000)
  if (!dry_run) b$maximumBytesBilled <- format(max_bytes, scientific = FALSE)
  if (nzchar(location %||% "")) b$location <- location
  b
}

bq_estimate <- function(project, sql, location = "") {
  r <- bq_call("POST", sprintf("/projects/%s/queries", project), body = bq_query_body(sql, TRUE, 0, location))
  if (r$status != 200) return(list(ok = FALSE, msg = bq_error(r)))
  bytes <- suppressWarnings(as.numeric(r$data$totalBytesProcessed %||% 0))
  stmt <- r$data$statementType %||% (r$data$jobReference$statementType %||% "")
  if (!nzchar(stmt)) stmt <- toupper(sub("^\\s*(--[^\\n]*\\n\\s*)*([A-Za-z]+).*$", "\\2", sql, perl = TRUE))
  list(ok = TRUE, bytes = bytes, statement = stmt,
       msg = sprintf("This query will read about %s (%s).", fmt_bytes(bytes), stmt))
}

bq_run <- function(project, sql, max_gb = 1, location = "", allow_changes = FALSE) {
  est <- bq_estimate(project, sql, location)
  if (!est$ok) return(est)
  if (!toupper(est$statement) %in% c("SELECT", "") && !allow_changes)
    return(list(ok = FALSE, msg = sprintf("This is a %s statement, which changes data. Tick 'Allow changes' to run it.", est$statement)))
  max_bytes <- max_gb * 1024^3
  if (est$bytes > max_bytes)
    return(list(ok = FALSE, msg = sprintf("Stopped: the query would read %s, above your limit of %s GB. Raise the limit or narrow the query.", fmt_bytes(est$bytes), max_gb)))
  r <- bq_call("POST", sprintf("/projects/%s/queries", project), body = bq_query_body(sql, FALSE, max_bytes, location))
  if (r$status != 200) return(list(ok = FALSE, msg = bq_error(r)))
  d <- r$data; tries <- 0
  while (!isTRUE(d$jobComplete) && tries < 60) {
    Sys.sleep(1); tries <- tries + 1
    q <- list(timeoutMs = 10000, maxResults = 1000); if (!is.null(d$jobReference$location)) q$location <- d$jobReference$location
    g <- bq_call("GET", sprintf("/projects/%s/queries/%s", project, d$jobReference$jobId), query = q)
    if (g$status != 200) return(list(ok = FALSE, msg = bq_error(g)))
    d <- g$data
  }
  if (!isTRUE(d$jobComplete)) return(list(ok = FALSE, msg = "The query is still running after a minute. Check it in the BigQuery console."))
  df <- bq_rows_df(d$schema$fields %||% list(), d$rows %||% list())
  total <- suppressWarnings(as.numeric(d$totalRows %||% nrow(df)))
  list(ok = TRUE, data = df, bytes = est$bytes, statement = est$statement,
       msg = sprintf("%s row(s)%s. Read about %s%s.", format(total, big.mark = ","),
                     if (!is.na(total) && total > nrow(df)) sprintf(" (showing the first %d)", nrow(df)) else "",
                     fmt_bytes(d$totalBytesProcessed %||% est$bytes), if (isTRUE(d$cacheHit)) ", answered from cache (free)" else ""))
}
