# R/utils_bq_backup.R
# API Settings > Google Data & Drive > Database Stats & Backup (same as the Android app's tab).
#
# Statistics: ONE metadata query per dataset on `project.dataset.__TABLES__` - it reads only BigQuery's table catalogue
# (no table data is scanned, nothing is billed for bytes) and answers in about 1-3 s, so all three datasets take well
# under 15 s. It gives, per table: type, row count, size, created and last-modified time.
#
# Backup: the tables' rows are read with the tabledata API (bq_table_download: free, no query is run) and written to
# one zip with any of:
#   csv/<dataset>/<table>.csv + postgres_load.sql + mysql_load.sql  (fastest to load: COPY / LOAD DATA)
#   mysql_dump.sql      (CREATE TABLE + INSERT statements, run with the mysql client)
#   postgres_dump.sql   (CREATE TABLE + INSERT statements, run with psql)
# Each BigQuery dataset becomes a PostgreSQL schema / a MySQL database of the same name.
# CSV rules (work for both databases): UTF-8, header row, comma separated, every text value in double quotes ("" inside),
# missing values written as the bare word NULL, true/false as 1/0, timestamps in UTC as YYYY-MM-DD HH:MM:SS.ffffff,
# nested records and repeated fields as JSON, BYTES as base64 text.
# Views and external tables hold no data of their own and are listed but not backed up.

BQB_DATASETS <- c(business_strategy = "Business tabs (Funding, Strategy, Plans, Health, Communications...)",
                  Wonderfulp_March = "Knowledge tools (Library, summaries, tables, maps, graphs, designs)",
                  EVs_Infrastructure = "AV Development (EV charge points, read only)")
BQB_FORMATS <- c(csv = "CSV files + load scripts for PostgreSQL and MySQL (fastest to load)",
                 mysql = "MySQL dump (.sql with CREATE TABLE + INSERT)",
                 postgres = "PostgreSQL dump (.sql with CREATE TABLE + INSERT)")
BQB_TYPES <- c("1" = "table", "2" = "view", "3" = "external")

bqb_size <- function(b) {
  b <- suppressWarnings(as.numeric(b)); if (is.na(b)) return("")
  u <- c("B", "KB", "MB", "GB", "TB"); i <- if (b <= 0) 1 else min(5, floor(log(b, 1024)) + 1)
  if (i == 1) sprintf("%d B", round(b)) else sprintf("%.1f %s", b / 1024^(i - 1), u[i])
}
bqb_ms_time <- function(ms) { v <- suppressWarnings(as.numeric(ms)); out <- format(as.POSIXct(v / 1000, origin = "1970-01-01", tz = "UTC"), "%Y-%m-%d %H:%M UTC"); out[is.na(v)] <- ""; out }

# ---------------------------------------------------------------- statistics
# list(tables = data.frame, datasets = data.frame, errors = named chr, seconds)
bqb_stats <- function(project, datasets, progress = NULL) {
  t0 <- Sys.time(); out <- list(); errs <- character(0); dsum <- list()
  for (d in datasets) {
    if (!is.null(progress)) progress(d)
    t1 <- Sys.time()
    sql <- sprintf("SELECT table_id, type, row_count, size_bytes, creation_time, last_modified_time FROM `%s.%s.__TABLES__` ORDER BY table_id", project, d)
    r <- tryCatch(as.data.frame(bigrquery::bq_table_download(bigrquery::bq_project_query(project, sql, quiet = TRUE), bigint = "character", quiet = TRUE)),
                  error = function(e) e)
    secs <- as.numeric(difftime(Sys.time(), t1, units = "secs"))
    if (inherits(r, "error")) { errs[d] <- conditionMessage(r); cat(sprintf("[DB Stats] %s: %s\n", d, conditionMessage(r))); next }
    cat(sprintf("[DB Stats] %s: %d table(s) in %.1f s\n", d, nrow(r), secs))
    if (nrow(r)) out[[d]] <- data.frame(dataset = d, table = r$table_id, type = unname(BQB_TYPES[as.character(r$type)]) %||% "table",
      rows = suppressWarnings(as.numeric(r$row_count)), size_bytes = suppressWarnings(as.numeric(r$size_bytes)),
      created = bqb_ms_time(r$creation_time), last_modified = bqb_ms_time(r$last_modified_time), stringsAsFactors = FALSE)
    lm <- suppressWarnings(max(as.numeric(r$last_modified_time), na.rm = TRUE))
    dsum[[d]] <- data.frame(dataset = d, tables = nrow(r), rows = sum(as.numeric(r$row_count), na.rm = TRUE),
                            size_bytes = sum(as.numeric(r$size_bytes), na.rm = TRUE), last_modified = if (is.finite(lm)) bqb_ms_time(lm) else "",
                            query_seconds = round(secs, 1), stringsAsFactors = FALSE)
  }
  tb <- if (length(out)) do.call(rbind, out) else NULL; if (!is.null(tb)) rownames(tb) <- NULL
  ds <- if (length(dsum)) do.call(rbind, dsum) else NULL; if (!is.null(ds)) rownames(ds) <- NULL
  list(tables = tb, datasets = ds, errors = errs, seconds = as.numeric(difftime(Sys.time(), t0, units = "secs")), at = format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
}

# ---------------------------------------------------------------- types
bqb_pg_type <- function(f) {
  if (identical(f$mode, "REPEATED") || f$type %in% c("RECORD", "STRUCT", "JSON")) return("JSONB")
  switch(f$type, STRING = "TEXT", BYTES = "TEXT", INTEGER = , INT64 = "BIGINT", FLOAT = , FLOAT64 = "DOUBLE PRECISION",
         NUMERIC = "NUMERIC(38,9)", BIGNUMERIC = "NUMERIC", BOOLEAN = , BOOL = "BOOLEAN", TIMESTAMP = "TIMESTAMPTZ", DATE = "DATE",
         TIME = "TIME", DATETIME = "TIMESTAMP", "TEXT")
}
bqb_my_type <- function(f) {
  if (identical(f$mode, "REPEATED") || f$type %in% c("RECORD", "STRUCT", "JSON")) return("JSON")
  switch(f$type, STRING = "LONGTEXT", BYTES = "LONGTEXT", INTEGER = , INT64 = "BIGINT", FLOAT = , FLOAT64 = "DOUBLE",
         NUMERIC = "DECIMAL(38,9)", BIGNUMERIC = "DECIMAL(65,30)", BOOLEAN = , BOOL = "TINYINT(1)", TIMESTAMP = "DATETIME(6)", DATE = "DATE",
         TIME = "TIME(6)", DATETIME = "DATETIME(6)", "LONGTEXT")
}
# text-like columns are written quoted in CSV and as string literals in SQL
bqb_is_text <- function(f) identical(f$mode, "REPEATED") || !(f$type %in% c("INTEGER", "INT64", "FLOAT", "FLOAT64", "NUMERIC", "BIGNUMERIC", "BOOLEAN", "BOOL"))
bqb_is_bool <- function(f) !identical(f$mode, "REPEATED") && f$type %in% c("BOOLEAN", "BOOL")

# one column of R values -> character (NA = NULL), canonical text for every database
bqb_text <- function(x, f) {
  if (is.data.frame(x)) x <- lapply(seq_len(nrow(x)), function(i) as.list(x[i, , drop = FALSE]))   # a RECORD read as a nested data frame
  n <- length(x)
  if (identical(f$mode, "REPEATED") || f$type %in% c("RECORD", "STRUCT")) {
    return(vapply(seq_len(n), function(i) { v <- if (is.list(x)) x[[i]] else x[i]
      if (is.null(v) || (length(v) == 1 && !is.list(v) && is.na(v))) NA_character_ else as.character(jsonlite::toJSON(v, auto_unbox = TRUE, null = "null", na = "null", digits = NA, POSIXt = "ISO8601", UTC = TRUE)) }, ""))
  }
  if (is.list(x)) {   # BYTES (blob) and other list columns
    return(vapply(x, function(v) if (is.null(v) || length(v) == 0) NA_character_ else if (is.raw(v)) base64enc::base64encode(v) else paste(as.character(v), collapse = ""), ""))
  }
  if (inherits(x, "POSIXt")) { s <- format(x, "%Y-%m-%d %H:%M:%OS6", tz = "UTC"); s[is.na(x)] <- NA; return(s) }
  if (inherits(x, "Date")) { s <- format(x, "%Y-%m-%d"); s[is.na(x)] <- NA; return(s) }
  if (inherits(x, "hms") || inherits(x, "difftime")) { s <- format(x); s[is.na(x)] <- NA; return(s) }
  if (is.logical(x)) return(ifelse(is.na(x), NA_character_, ifelse(x, "1", "0")))
  if (is.double(x)) { s <- formatC(x, digits = 15, format = "fg", width = 1); s[!is.finite(x)] <- NA; return(s) }
  s <- as.character(x); s[is.na(x)] <- NA
  if (bqb_is_bool(f)) s <- ifelse(is.na(s), NA, ifelse(tolower(s) %in% c("true", "1"), "1", "0"))
  s
}

bqb_csv_quote <- function(s) paste0('"', gsub('"', '""', s, fixed = TRUE), '"')
bqb_pg_lit <- function(s) paste0("'", gsub("'", "''", s, fixed = TRUE), "'")
bqb_my_lit <- function(s) { s <- gsub("\\", "\\\\", s, fixed = TRUE); s <- gsub("'", "\\'", s, fixed = TRUE); s <- gsub("\r", "\\r", s, fixed = TRUE)
                            s <- gsub("\n", "\\n", s, fixed = TRUE); paste0("'", gsub("\032", "\\Z", s, fixed = TRUE), "'") }
bqb_pg_id <- function(x) paste0('"', gsub('"', '""', x, fixed = TRUE), '"')
bqb_my_id <- function(x) paste0("`", gsub("`", "``", x, fixed = TRUE), "`")

bqb_ddl <- function(dialect, d, t, fields) {
  if (dialect == "pg") paste0("CREATE TABLE IF NOT EXISTS ", bqb_pg_id(d), ".", bqb_pg_id(t), " (\n",
    paste0("  ", vapply(fields, function(f) paste(bqb_pg_id(f$name), bqb_pg_type(f)), ""), collapse = ",\n"), "\n);")
  else paste0("CREATE TABLE IF NOT EXISTS ", bqb_my_id(d), ".", bqb_my_id(t), " (\n",
    paste0("  ", vapply(fields, function(f) paste(bqb_my_id(f$name), bqb_my_type(f)), ""), collapse = ",\n"), "\n) DEFAULT CHARSET = utf8mb4;")
}

# rows of SQL value tuples for one dialect ("pg" / "my")
bqb_tuples <- function(cols, fields, dialect) {
  vals <- lapply(seq_along(fields), function(i) {
    s <- cols[[i]]; f <- fields[[i]]
    v <- if (bqb_is_text(f)) (if (dialect == "pg") bqb_pg_lit(s) else bqb_my_lit(s))
         else if (bqb_is_bool(f) && dialect == "pg") ifelse(s == "1", "TRUE", "FALSE") else s
    v[is.na(s)] <- "NULL"; v })
  paste0("(", do.call(paste, c(vals, sep = ", ")), ")")
}

# ---------------------------------------------------------------- backup
# tables: data.frame(dataset, table). formats: subset of names(BQB_FORMATS). Writes the zip to `file`. Returns a summary.
bqb_backup_zip <- function(project, tables, formats, file, progress = NULL, batch = 500L) {
  dir <- tempfile("bq_backup_"); dir.create(dir)
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  stamp <- format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")
  head_pg <- c(sprintf("-- BigQuery backup of project %s, made %s by Atera Operations Hub", project, stamp),
               "SET client_encoding = 'UTF8';", "SET TIME ZONE 'UTC';", "")
  head_my <- c(sprintf("-- BigQuery backup of project %s, made %s by Atera Operations Hub", project, stamp),
               "SET NAMES utf8mb4;", "SET time_zone = '+00:00';", "")
  files <- list(pg_load = file.path(dir, "postgres_load.sql"), my_load = file.path(dir, "mysql_load.sql"),
                pg_dump = file.path(dir, "postgres_dump.sql"), my_dump = file.path(dir, "mysql_dump.sql"))
  w <- function(key, lines) cat(lines, file = files[[key]], sep = "\n", append = TRUE)
  if ("csv" %in% formats) { writeLines(head_pg, files$pg_load); writeLines(head_my, files$my_load) }
  if ("postgres" %in% formats) writeLines(head_pg, files$pg_dump)
  if ("mysql" %in% formats) writeLines(head_my, files$my_dump)
  done_schema <- character(0); summary <- list()
  for (k in seq_len(nrow(tables))) {
    d <- tables$dataset[k]; t <- tables$table[k]
    if (!is.null(progress)) progress(k, nrow(tables), d, t)
    t1 <- Sys.time()
    res <- tryCatch({
      tb <- bigrquery::bq_table(project, d, t)
      fields <- lapply(bigrquery::bq_table_fields(tb), function(f) list(name = f$name, type = toupper(f$type), mode = toupper(f$mode %||% "NULLABLE")))
      df <- as.data.frame(bigrquery::bq_table_download(tb, bigint = "character", quiet = TRUE))
      list(fields = fields, df = df)
    }, error = function(e) e)
    if (inherits(res, "error")) { summary[[length(summary) + 1]] <- data.frame(dataset = d, table = t, rows = NA, seconds = NA, result = paste("Error:", conditionMessage(res)))
                                  cat(sprintf("[DB Backup] %s.%s: %s\n", d, t, conditionMessage(res))); next }
    fields <- res$fields; df <- res$df
    cols <- lapply(seq_along(fields), function(i) { nm <- fields[[i]]$name; bqb_text(if (nm %in% names(df)) df[[nm]] else rep(NA, nrow(df)), fields[[i]]) })
    if (!(d %in% done_schema)) {
      done_schema <- c(done_schema, d)
      if ("csv" %in% formats) { w("pg_load", sprintf("CREATE SCHEMA IF NOT EXISTS %s;", bqb_pg_id(d))); w("my_load", sprintf("CREATE DATABASE IF NOT EXISTS %s CHARACTER SET utf8mb4;", bqb_my_id(d))) }
      if ("postgres" %in% formats) w("pg_dump", sprintf("CREATE SCHEMA IF NOT EXISTS %s;", bqb_pg_id(d)))
      if ("mysql" %in% formats) w("my_dump", sprintf("CREATE DATABASE IF NOT EXISTS %s CHARACTER SET utf8mb4;", bqb_my_id(d)))
    }
    if ("csv" %in% formats) {
      rel <- file.path("csv", d, paste0(t, ".csv")); dir.create(file.path(dir, "csv", d), recursive = TRUE, showWarnings = FALSE)
      q <- lapply(seq_along(fields), function(i) { s <- cols[[i]]; v <- if (bqb_is_text(fields[[i]])) bqb_csv_quote(s) else s; v[is.na(s)] <- "NULL"; v })
      body <- if (nrow(df)) do.call(paste, c(q, sep = ",")) else character(0)
      con <- file(file.path(dir, rel), open = "wb")
      writeLines(enc2utf8(c(paste(bqb_csv_quote(vapply(fields, `[[`, "", "name")), collapse = ","), body)), con, sep = "\n", useBytes = TRUE); close(con)
      w("pg_load", c("", bqb_ddl("pg", d, t, fields),
        sprintf("\\copy %s.%s FROM '%s' WITH (FORMAT csv, HEADER true, NULL 'NULL', ENCODING 'UTF8')", bqb_pg_id(d), bqb_pg_id(t), rel)))
      w("my_load", c("", bqb_ddl("my", d, t, fields),
        sprintf("LOAD DATA LOCAL INFILE '%s' INTO TABLE %s.%s CHARACTER SET utf8mb4 FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '\"' ESCAPED BY '' LINES TERMINATED BY '\\n' IGNORE 1 LINES;",
                rel, bqb_my_id(d), bqb_my_id(t))))
    }
    for (dl in intersect(c("postgres", "mysql"), formats)) {
      key <- if (dl == "postgres") "pg_dump" else "my_dump"; di <- if (dl == "postgres") "pg" else "my"
      id <- if (di == "pg") paste0(bqb_pg_id(d), ".", bqb_pg_id(t)) else paste0(bqb_my_id(d), ".", bqb_my_id(t))
      colnames <- paste(vapply(fields, function(f) if (di == "pg") bqb_pg_id(f$name) else bqb_my_id(f$name), ""), collapse = ", ")
      w(key, c("", bqb_ddl(di, d, t, fields)))
      if (nrow(df)) {
        tup <- bqb_tuples(cols, fields, di)
        for (s in seq(1, length(tup), by = batch)) w(key, paste0("INSERT INTO ", id, " (", colnames, ") VALUES\n", paste(tup[s:min(length(tup), s + batch - 1)], collapse = ",\n"), ";"))
      }
    }
    secs <- round(as.numeric(difftime(Sys.time(), t1, units = "secs")), 1)
    cat(sprintf("[DB Backup] %s.%s: %d row(s), %d column(s) in %.1f s\n", d, t, nrow(df), length(fields), secs))
    summary[[length(summary) + 1]] <- data.frame(dataset = d, table = t, rows = nrow(df), seconds = secs, result = "OK")
  }
  sm <- do.call(rbind, summary)
  writeLines(c(sprintf("BigQuery backup of project %s - %s", project, stamp), "",
    "Each BigQuery dataset becomes a PostgreSQL schema / a MySQL database of the same name. Run the commands from this unzipped folder.", "",
    if ("csv" %in% formats) c("CSV + load scripts (fastest):",
      "  PostgreSQL:  createdb atera   then   psql -d atera -f postgres_load.sql",
      "  MySQL:       mysql --local-infile=1 -u root -p < mysql_load.sql      (the server needs local_infile=ON:  SET GLOBAL local_infile = 1;)",
      "  CSV rules: UTF-8, header row, text in double quotes, missing values = NULL (bare word), true/false = 1/0, times in UTC.", ""),
    if ("postgres" %in% formats) c("PostgreSQL dump:  psql -d atera -f postgres_dump.sql", ""),
    if ("mysql" %in% formats) c("MySQL dump:  mysql -u root -p < mysql_dump.sql", ""),
    "Types: INT64 -> BIGINT, FLOAT64 -> DOUBLE, NUMERIC -> NUMERIC/DECIMAL(38,9), BOOL -> BOOLEAN/TINYINT(1), TIMESTAMP -> TIMESTAMPTZ/DATETIME(6) (UTC),",
    "       DATETIME -> TIMESTAMP/DATETIME(6), RECORD / REPEATED / JSON -> JSONB/JSON, BYTES -> base64 TEXT, GEOGRAPHY -> WKT TEXT.",
    "Views and external tables are not included (they hold no data of their own).", "",
    "Tables:", sprintf("  %s.%s: %s", sm$dataset, sm$table, ifelse(sm$result == "OK", paste(sm$rows, "row(s)"), sm$result))),
    file.path(dir, "README.txt"))
  utils::write.csv(sm, file.path(dir, "backup_summary.csv"), row.names = FALSE)
  keep <- c("README.txt", "backup_summary.csv",
            if ("csv" %in% formats) c("postgres_load.sql", "mysql_load.sql", list.files(dir, recursive = TRUE, pattern = "\\.csv$")[startsWith(list.files(dir, recursive = TRUE, pattern = "\\.csv$"), "csv/")]),
            if ("postgres" %in% formats) "postgres_dump.sql", if ("mysql" %in% formats) "mysql_dump.sql")
  zip::zip(file, files = keep, root = dir)
  sm
}
