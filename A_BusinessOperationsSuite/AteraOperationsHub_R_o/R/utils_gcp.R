# R/utils_gcp.R
# Cloud & Data (same as the Android app's lib/core/gcp.dart, cloud_costs.dart, ask_data.dart, lib/state/cloud_state.dart):
# one view of the whole Google Cloud project with the BigQuery service-account key (scope cloud-platform). Read-only
# calls, except "Switch off" an API.
#   Resources        Cloud Asset Inventory searchAllResources   (role: Cloud Asset Viewer)
#   Public / owners  Cloud Asset Inventory searchAllIamPolicies (role: Cloud Asset Viewer)
#   Key age          IAM serviceAccounts + keys                 (role: Security Reviewer)
#   Enabled APIs     Service Usage                              (role: Service Usage Viewer; Admin to switch off)
#   Savings          Recommender, global + every region / zone that holds a resource
#   Costs            the Cloud Billing export table in BigQuery (ONE query, 6 months)
#   Ask Your Data    Claude writes one read-only SELECT, dry run, run under a byte limit, short answer
# Settings and the last snapshot: <home>/AteraHub/cloud.json. Hosts can be pointed at a test server with
# options(bos.gcp.base = function(host) "http://127.0.0.1:PORT", bos.gcp.token = function() "test").

gcp_base <- function(host) { f <- getOption("bos.gcp.base"); if (is.function(f)) f(host) else paste0("https://", host) }
GCP_SCOPE <- "https://www.googleapis.com/auth/cloud-platform"

GCP_APIS <- c("cloudasset.googleapis.com" = "Cloud Asset Inventory (resources, access)", "recommender.googleapis.com" = "Recommender (savings)",
              "serviceusage.googleapis.com" = "Service Usage (enabled APIs)", "iam.googleapis.com" = "IAM (service-account keys)",
              "cloudresourcemanager.googleapis.com" = "Resource Manager (project details)")
GCP_RECOMMENDERS <- data.frame(stringsAsFactors = FALSE,
  id = c("google.iam.policy.Recommender", "google.resourcemanager.projectUtilization.Recommender", "google.compute.instance.IdleResourceRecommender",
         "google.compute.instance.MachineTypeRecommender", "google.compute.disk.IdleResourceRecommender", "google.compute.address.IdleResourceRecommender",
         "google.compute.image.IdleResourceRecommender", "google.cloudsql.instance.IdleRecommender", "google.cloudsql.instance.OverprovisionedRecommender",
         "google.run.service.IdentityRecommender"),
  where = c("global", "global", "zone", "zone", "zone", "region", "global", "region", "region", "region"),
  what = c("Permissions broader than needed", "Unattended project", "Idle VM", "Oversized VM", "Unattached disk", "Unused IP address", "Unused image",
           "Idle Cloud SQL", "Oversized Cloud SQL", "Cloud Run identity"))

# ------------------------------------------------------------------ settings + snapshot

cloud_file <- function() file.path(path.expand("~"), "AteraHub", "cloud.json")
cloud_settings <- function() {
  d <- list(project = "", billing_table = "", budget = 0, key_days = 90, snapshot = list(),
            auto = list(backup = FALSE, cloud = FALSE, summary = FALSE), auto_last = list(), auto_result = list(),
            auto_email = "", auto_keep = 7, auto_datasets = c("business_strategy", "Wonderfulp_March"), auto_drive = FALSE)
  j <- tryCatch(jsonlite::fromJSON(cloud_file(), simplifyVector = FALSE), error = function(e) list())
  for (k in names(j)) d[[k]] <- j[[k]]
  d$auto_datasets <- unlist(d$auto_datasets)
  d
}
cloud_save <- function(...) {
  s <- cloud_settings(); v <- list(...)
  for (k in names(v)) s[[k]] <- v[[k]]
  dir.create(dirname(cloud_file()), recursive = TRUE, showWarnings = FALSE)
  writeLines(jsonlite::toJSON(s, auto_unbox = TRUE, null = "null", digits = NA, pretty = TRUE), cloud_file())
  invisible(s)
}
cloud_project <- function(api_manager = NULL) {
  p <- cloud_settings()$project
  if (is.null(p) || !nzchar(p)) p <- tryCatch(api_manager$bq_project_id, error = function(e) NULL)
  if (is.null(p) || !nzchar(p)) "atera-2" else p
}

cloud_money <- function(v, cur = "") {
  if (is.null(v) || length(v) == 0 || is.na(v)) return("-")
  sym <- switch(cur, GBP = "£", USD = "$", EUR = "€", if (nzchar(cur)) paste0(cur, " ") else "")
  paste0(sym, formatC(v, format = "f", digits = if (abs(v) >= 100) 0 else 2, big.mark = ","))
}

# ------------------------------------------------------------------ token + REST

.gcp_tok <- new.env()
gcp_sa_path <- function() {
  p <- tryCatch(cred_local()$json_path, error = function(e) NA)
  if (is.na(p) || !nzchar(p)) stop("No Google key: API Settings > Keys Folder (the BigQuery service-account .json is used).")
  p
}
gcp_token <- function() {
  if (is.function(getOption("bos.gcp.token"))) return(getOption("bos.gcp.token")())   # tests: a fixed token for a test server
  p <- gcp_sa_path(); key <- paste(p, file.mtime(p))
  if (!identical(.gcp_tok$key, key) || is.null(.gcp_tok$expires) || Sys.time() > .gcp_tok$expires) {
    tk <- gargle::credentials_service_account(scopes = GCP_SCOPE, path = p)
    if (is.null(tk)) stop("Google login with the service-account key failed.")
    .gcp_tok$token <- tk$credentials$access_token; .gcp_tok$key <- key
    .gcp_tok$expires <- Sys.time() + as.numeric(tk$credentials$expires_in %||% 3600) - 300
  }
  .gcp_tok$token
}

# A Google API error: message, status and (when the API is switched off) the console link to switch it on.
gcp_error <- function(status, body) {
  msg <- substr(body, 1, 400); enable <- NA_character_
  j <- tryCatch(jsonlite::fromJSON(body, simplifyVector = FALSE), error = function(e) NULL)
  if (!is.null(j$error)) {
    msg <- j$error$message %||% msg
    for (d in j$error$details %||% list()) for (l in d$links %||% list()) if (grepl("console\\.(developers|cloud)\\.google\\.com", l$url %||% "")) enable <- l$url
  }
  if (is.na(enable)) { m <- regmatches(msg, regexpr("https://console\\.(developers|cloud)\\.google\\.com/[^\\s\"]+", msg, perl = TRUE)); if (length(m)) enable <- m }
  structure(class = c("gcp_error", "error", "condition"), list(message = sprintf("%d: %s", status, msg), call = NULL, status = status, enable_url = enable))
}

gcp_request <- function(method, url, query = list(), body = NULL, project = NULL, timeout = 60) {
  req <- httr2::request(url)
  req <- httr2::req_url_query(req, !!!query)
  req <- httr2::req_headers(req, Authorization = paste("Bearer", gcp_token()))
  if (!is.null(project)) req <- httr2::req_headers(req, `x-goog-user-project` = project)
  req <- httr2::req_method(req, method)
  if (!is.null(body)) req <- httr2::req_body_json(req, body, auto_unbox = TRUE)
  req <- httr2::req_timeout(req, timeout)
  req <- httr2::req_error(req, is_error = function(resp) FALSE)
  resp <- httr2::req_perform(req)
  st <- httr2::resp_status(resp); txt <- httr2::resp_body_string(resp)
  if (st >= 300) stop(gcp_error(st, txt))
  if (!nzchar(trimws(txt))) list() else jsonlite::fromJSON(txt, simplifyVector = FALSE)
}
gcp_get <- function(url, query = list(), project = NULL) gcp_request("GET", url, query, project = project)

gcp_paged <- function(url, field, query = list(), project = NULL, max = 5000) {
  out <- list(); page <- NULL
  repeat {
    j <- gcp_get(url, c(query, if (!is.null(page)) list(pageToken = page)), project)
    out <- c(out, j[[field]] %||% list())
    page <- j$nextPageToken
    if (is.null(page) || !nzchar(page) || length(out) >= max) break
  }
  out
}

# ------------------------------------------------------------------ the parts

gcp_resources <- function(project) {
  r <- gcp_paged(sprintf("%s/v1/projects/%s:searchAllResources", gcp_base("cloudasset.googleapis.com"), project), "results", list(pageSize = 500), project)
  if (!length(r)) return(data.frame(name = character(0), type = character(0), service = character(0), kind = character(0), location = character(0),
                                    state = character(0), labels = character(0), created = character(0), updated = character(0), stringsAsFactors = FALSE))
  g <- function(x, k) vapply(x, function(e) as.character(e[[k]] %||% ""), "")
  type <- g(r, "assetType"); nm <- g(r, "name"); dn <- g(r, "displayName")
  data.frame(name = ifelse(nzchar(dn), dn, sub("^.*/", "", nm)), type = type, service = sub("\\.googleapis\\.com.*$", "", type),
             kind = ifelse(grepl("/", type), sub("^.*/", "", type), type), location = g(r, "location"), state = g(r, "state"),
             labels = vapply(r, function(e) paste(names(e$labels), unlist(e$labels), sep = "=", collapse = ";"), ""),
             created = g(r, "createTime"), updated = g(r, "updateTime"), stringsAsFactors = FALSE)
}

gcp_iam_policies <- function(project, query) {
  r <- gcp_paged(sprintf("%s/v1/projects/%s:searchAllIamPolicies", gcp_base("cloudasset.googleapis.com"), project), "results", list(pageSize = 500, query = query), project)
  rows <- list()
  for (x in r) for (b in x$policy$bindings %||% list())
    rows[[length(rows) + 1]] <- data.frame(resource = x$resource %||% "", role = b$role %||% "", members = paste(unlist(b$members), collapse = ", "), stringsAsFactors = FALSE)
  if (length(rows)) do.call(rbind, rows) else data.frame(resource = character(0), role = character(0), members = character(0))
}

gcp_sa_keys <- function(project) {
  acc <- gcp_paged(sprintf("%s/v1/projects/%s/serviceAccounts", gcp_base("iam.googleapis.com"), project), "accounts", list(pageSize = 100))
  rows <- list()
  for (a in acc) {
    j <- gcp_get(sprintf("%s/v1/projects/%s/serviceAccounts/%s/keys", gcp_base("iam.googleapis.com"), project, a$email), list(keyTypes = "USER_MANAGED"))
    for (k in j$keys %||% list()) {
      created <- as.POSIXct(sub("Z$", "", k$validAfterTime %||% NA), format = "%Y-%m-%dT%H:%M:%S", tz = "UTC")
      rows[[length(rows) + 1]] <- data.frame(account = a$email, key_id = sub("^.*/", "", k$name), created = format(created, "%Y-%m-%d"),
                                             age_days = as.integer(floor(as.numeric(difftime(Sys.time(), created, units = "days")))), stringsAsFactors = FALSE)
    }
  }
  if (!length(rows)) return(data.frame(account = character(0), key_id = character(0), created = character(0), age_days = integer(0)))
  d <- do.call(rbind, rows); d[order(-d$age_days), , drop = FALSE]
}

gcp_services <- function(project) {
  s <- gcp_paged(sprintf("%s/v1/projects/%s/services", gcp_base("serviceusage.googleapis.com"), project), "services", list(filter = "state:ENABLED", pageSize = 200), project)
  if (!length(s)) return(data.frame(name = character(0), title = character(0)))
  d <- data.frame(name = vapply(s, function(x) sub("^.*/", "", x$config$name %||% x$name %||% ""), ""), title = vapply(s, function(x) x$config$title %||% "", ""), stringsAsFactors = FALSE)
  d[order(d$name), , drop = FALSE]
}

gcp_disable_service <- function(project, service) {
  gcp_request("POST", sprintf("%s/v1/projects/%s/services/%s:disable", gcp_base("serviceusage.googleapis.com"), project, service),
              body = list(disableDependentServices = FALSE, checkIfServiceHasUsage = "CHECK"), project = project)
  cat(sprintf("[Audit] Disabled API %s in %s\n", service, project))
}

gcp_recommender_targets <- function(locations) {
  l <- unique(locations[nzchar(locations) & locations != "global"])
  zones <- l[grepl("^[a-z]+-[a-z]+[0-9]+-[a-z]$", l)]
  regions <- unique(c(l[grepl("^[a-z]+-[a-z]+[0-9]+$", l)], substr(zones, 1, nchar(zones) - 2)))
  out <- list()
  for (i in seq_len(nrow(GCP_RECOMMENDERS))) {
    w <- GCP_RECOMMENDERS$where[i]; id <- GCP_RECOMMENDERS$id[i]
    locs <- switch(w, global = "global", region = regions, zones)
    for (x in locs) out[[length(out) + 1]] <- c(x, id)
  }
  out
}

gcp_savings <- function(project, locations) {
  rows <- list(); errs <- character(0)
  for (t in gcp_recommender_targets(locations)) {
    j <- tryCatch(gcp_get(sprintf("%s/v1/projects/%s/locations/%s/recommenders/%s/recommendations", gcp_base("recommender.googleapis.com"), project, t[1], t[2]),
                          list(pageSize = 100, filter = "stateInfo.state=ACTIVE"), project), error = function(e) e)
    if (inherits(j, "error")) { if (!identical(j$status, 404L) && !identical(j$status, 404)) errs <- c(errs, paste0(sub("^google\\.", "", t[2]), ": ", conditionMessage(j))); next }
    for (r in j$recommendations %||% list()) {
      cp <- r$primaryImpact$costProjection; cost <- cp$cost
      v <- if (is.null(cost)) 0 else as.numeric(cost$units %||% 0) + as.numeric(cost$nanos %||% 0) / 1e9
      secs <- as.numeric(sub("s$", "", cp$duration %||% "2592000s")); per_month <- if (is.na(secs) || secs <= 0) v else v * 2592000 / secs
      rows[[length(rows) + 1]] <- data.frame(recommendation = r$description %||% "", type = GCP_RECOMMENDERS$what[GCP_RECOMMENDERS$id == t[2]][1],
        location = t[1], priority = r$priority %||% "", category = r$primaryImpact$category %||% "", saving = -per_month, currency = cost$currencyCode %||% "", stringsAsFactors = FALSE)
    }
  }
  d <- if (length(rows)) do.call(rbind, rows) else data.frame(recommendation = character(0), type = character(0), location = character(0), priority = character(0),
                                                              category = character(0), saving = numeric(0), currency = character(0))
  list(recs = d[order(-d$saving), , drop = FALSE], errors = sort(unique(errs)))
}

gcp_check <- function(project, api) tryCatch({
  switch(api,
    "cloudasset.googleapis.com" = gcp_get(sprintf("%s/v1/projects/%s:searchAllResources", gcp_base(api), project), list(pageSize = 1), project),
    "recommender.googleapis.com" = gcp_get(sprintf("%s/v1/projects/%s/locations/global/recommenders/google.iam.policy.Recommender/recommendations", gcp_base(api), project), list(pageSize = 1), project),
    "serviceusage.googleapis.com" = gcp_get(sprintf("%s/v1/projects/%s/services", gcp_base(api), project), list(pageSize = 1, filter = "state:ENABLED"), project),
    "iam.googleapis.com" = gcp_get(sprintf("%s/v1/projects/%s/serviceAccounts", gcp_base(api), project), list(pageSize = 1)),
    gcp_get(sprintf("%s/v3/projects/%s", gcp_base("cloudresourcemanager.googleapis.com"), project)))
  NULL
}, error = function(e) list(message = conditionMessage(e), enable_url = e$enable_url %||% NA))

# ------------------------------------------------------------------ BigQuery (REST, same key): queries with a byte limit + dry runs

gcp_bq_query <- function(project, sql, max_bytes = NULL, dry_run = FALSE, timeout_ms = 90000) {
  body <- list(query = sql, useLegacySql = FALSE, timeoutMs = timeout_ms, maxResults = 10000)
  if (dry_run) body$dryRun <- TRUE
  if (!is.null(max_bytes)) body$maximumBytesBilled <- as.character(max_bytes)
  j <- gcp_request("POST", sprintf("%s/bigquery/v2/projects/%s/queries", gcp_base("bigquery.googleapis.com"), project), body = body, timeout = timeout_ms / 1000 + 30)
  if (dry_run) return(as.numeric(j$totalBytesProcessed %||% 0))
  while (!isTRUE(j$jobComplete)) {
    Sys.sleep(1)
    j <- gcp_get(sprintf("%s/bigquery/v2/projects/%s/queries/%s", gcp_base("bigquery.googleapis.com"), project, j$jobReference$jobId),
                 list(location = j$jobReference$location %||% "", maxResults = 10000))
  }
  cols <- vapply(j$schema$fields %||% list(), function(f) f$name, "")
  rows <- j$rows %||% list(); page <- j$pageToken
  while (!is.null(page) && nzchar(page)) {
    k <- gcp_get(sprintf("%s/bigquery/v2/projects/%s/queries/%s", gcp_base("bigquery.googleapis.com"), project, j$jobReference$jobId),
                 list(location = j$jobReference$location %||% "", pageToken = page, maxResults = 10000))
    rows <- c(rows, k$rows %||% list()); page <- k$pageToken
  }
  val <- function(v) if (is.null(v) || is.list(v)) (if (is.null(v)) NA_character_ else as.character(jsonlite::toJSON(v, auto_unbox = TRUE))) else as.character(v)
  m <- if (length(rows)) do.call(rbind, lapply(rows, function(r) vapply(r$f, function(c) val(c$v), ""))) else matrix(character(0), 0, length(cols))
  if (is.null(dim(m))) m <- matrix(m, nrow = 1)
  d <- as.data.frame(m, stringsAsFactors = FALSE); names(d) <- cols
  attr(d, "bytes") <- as.numeric(j$totalBytesProcessed %||% 0)
  d
}

# ------------------------------------------------------------------ costs (Billing export)

gcp_cost_sql <- function(table, partition = TRUE) paste0(
  "SELECT invoice.month AS month, CAST(DATE(usage_start_time) AS STRING) AS day, service.description AS service,\n",
  "  IFNULL(project.id, '') AS project, sku.description AS sku, currency,\n",
  "  SUM(cost) + SUM(IFNULL((SELECT SUM(c.amount) FROM UNNEST(credits) c), 0)) AS net, SUM(cost) AS gross\n",
  "FROM `", table, "`\nWHERE usage_start_time >= TIMESTAMP(DATE_SUB(DATE_TRUNC(CURRENT_DATE(), MONTH), INTERVAL 5 MONTH))\n",
  if (partition) "  AND _PARTITIONTIME >= TIMESTAMP(DATE_SUB(DATE_TRUNC(CURRENT_DATE(), MONTH), INTERVAL 6 MONTH))\n" else "",
  "GROUP BY 1, 2, 3, 4, 5, 6\nHAVING ABS(SUM(cost)) > 0.000001 OR ABS(SUM(IFNULL((SELECT SUM(c.amount) FROM UNNEST(credits) c), 0))) > 0.000001")

gcp_find_billing_tables <- function(project) {
  ds <- tryCatch(gcp_paged(sprintf("%s/bigquery/v2/projects/%s/datasets", gcp_base("bigquery.googleapis.com"), project), "datasets", list(maxResults = 1000)), error = function(e) list())
  found <- character(0)
  for (d in ds) {
    id <- d$datasetReference$datasetId
    r <- tryCatch(gcp_bq_query(project, sprintf("SELECT table_id FROM `%s.%s.__TABLES__` WHERE STARTS_WITH(table_id, 'gcp_billing_export')", project, id)), error = function(e) NULL)
    if (!is.null(r) && nrow(r)) found <- c(found, sprintf("%s.%s.%s", project, id, r$table_id))
  }
  rank <- ifelse(grepl("gcp_billing_export_resource_v1", found), 0, ifelse(grepl("gcp_billing_export_v1", found), 1, 2))
  found[order(rank, found)]
}

gcp_costs <- function(project, table) {
  if (!grepl("^[A-Za-z0-9_.-]+$", table)) stop("The billing table name is not valid: ", table)
  r <- tryCatch(gcp_bq_query(project, gcp_cost_sql(table, TRUE)), error = function(e) {
    if (!grepl("_PARTITIONTIME", conditionMessage(e))) stop(e)
    gcp_bq_query(project, gcp_cost_sql(table, FALSE))
  })
  r$net <- as.numeric(r$net); r$gross <- as.numeric(r$gross)
  cat(sprintf("[Cloud] %d cost line(s) from %s\n", nrow(r), table))
  r
}

gcp_cost_summary <- function(rows) {
  if (is.null(rows) || !nrow(rows)) return(NULL)
  now <- Sys.Date(); this <- format(now, "%Y%m"); last <- format(seq(as.Date(format(now, "%Y-%m-01")), by = "-1 month", length.out = 2)[2], "%Y%m")
  tot <- function(m) sum(rows$net[rows$month == m])
  days_in <- as.integer(format(seq(as.Date(format(now, "%Y-%m-01")), by = "1 month", length.out = 2)[2] - 1, "%d"))
  mtd <- tot(this)
  by <- function(k, m = this) { x <- tapply(rows$net[rows$month == m], k[rows$month == m], sum); if (!length(x)) return(c()); sort(x, decreasing = TRUE) }
  daily_keys <- format(now - (29:0), "%Y-%m-%d")
  daily <- setNames(vapply(daily_keys, function(d) sum(rows$net[rows$day == d]), 0), daily_keys)
  bm <- tapply(rows$net, rows$month, sum)
  list(currency = rows$currency[1] %||% "", month_to_date = mtd, forecast = mtd / as.integer(format(now, "%d")) * days_in, last_month = tot(last),
       by_month = bm[order(names(bm))], by_service = by(rows$service), by_project = by(ifelse(nzchar(rows$project), rows$project, "(no project)")),
       by_sku = head(by(paste0(rows$service, ": ", rows$sku)), 10), daily = daily)
}

# ------------------------------------------------------------------ Ask Your Data

ASK_FORBIDDEN <- "\\b(INSERT|UPDATE|DELETE|MERGE|CREATE|DROP|ALTER|TRUNCATE|GRANT|REVOKE|CALL|EXECUTE|EXPORT|LOAD|DECLARE|SET|BEGIN|COMMIT)\\b"

ask_extract_sql <- function(answer) {
  m <- regmatches(answer, regexec("(?is)```(?:sql|googlesql)?\\s*(.*?)```", answer, perl = TRUE))[[1]]
  sql <- trimws(if (length(m)) m[2] else answer)
  sql <- trimws(gsub("(?s)/\\*.*?\\*/", "", gsub("--[^\n]*", "", sql, perl = TRUE), perl = TRUE))
  sql <- trimws(sub(";\\s*$", "", sql))
  if (!nzchar(sql)) stop("Claude did not return a query.")
  ns <- gsub("\"(?:[^\"\\\\]|\\\\.)*\"", "\"\"", gsub("'(?:[^'\\\\]|\\\\.)*'", "''", sql, perl = TRUE), perl = TRUE)
  if (grepl(";", ns, fixed = TRUE)) stop("The query has more than one statement; only one SELECT is allowed.")
  if (!grepl("(?i)^(SELECT|WITH)\\b", ns, perl = TRUE)) stop("Only SELECT queries are allowed.")
  bad <- regmatches(ns, regexpr(paste0("(?i)", ASK_FORBIDDEN), ns, perl = TRUE))
  if (length(bad)) stop(sprintf('The query contains "%s"; only reading is allowed.', bad))
  sql
}

ask_schema <- function(project, datasets) {
  out <- list()
  for (d in datasets) {
    r <- tryCatch(gcp_bq_query(project, sprintf("SELECT table_name, column_name, data_type FROM `%s.%s.INFORMATION_SCHEMA.COLUMNS` ORDER BY table_name, ordinal_position", project, d)),
                  error = function(e) { cat("[Ask Data] schema of", d, "not read:", conditionMessage(e), "\n"); NULL })
    if (!is.null(r) && nrow(r)) for (t in unique(r$table_name)) out[[paste0(d, ".", t)]] <- paste(r$column_name[r$table_name == t], r$data_type[r$table_name == t])
  }
  out[order(names(out))]
}

ask_data <- function(api_manager, project, schema, question, max_bytes = 1e9, progress = function(m) NULL) {
  if (!length(schema)) stop("No table columns could be read: check the BigQuery key and the datasets.")
  gb <- function(b) if (b < 1e8) sprintf("%.1f MB", b / 1e6) else sprintf("%.2f GB", b / 1e9)
  txt <- paste(sprintf("%s.%s(%s)", project, names(schema), vapply(schema, paste, "", collapse = ", ")), collapse = "\n")
  progress("Claude is writing the query...")
  r1 <- api_manager$call_claude(paste0("Tables (project.dataset.table(column TYPE, ...)):\n", txt, "\n\nToday is ", Sys.Date(), ".\nQuestion: ", question,
    "\n\nWrite ONE BigQuery GoogleSQL SELECT that answers it. Use fully qualified table names in backticks, only the tables and columns listed, ",
    "and LIMIT 1000 or fewer rows. Return only the query in a ```sql block."), max_tokens = 1500, system = "You write correct, efficient, read-only BigQuery GoogleSQL. Never modify data.")
  sql <- ask_extract_sql(r1$text)
  progress("Checking how much the query would read...")
  bytes <- gcp_bq_query(project, sql, dry_run = TRUE)
  if (bytes > max_bytes) stop(sprintf("The query would read %s, above your limit of %s. Raise the limit or ask a narrower question.\n\n%s", gb(bytes), gb(max_bytes), sql))
  progress(sprintf("Running the query (%s)...", gb(bytes)))
  res <- gcp_bq_query(project, sql, max_bytes = max(10485760, max_bytes))
  progress("Claude is reading the answer...")
  sample <- head(res, 60)
  r2 <- api_manager$call_claude(paste0("Question: ", question, "\nQuery:\n", sql, "\nResult (", nrow(res), " rows, first ", nrow(sample), " shown as JSON):\n",
    jsonlite::toJSON(sample, dataframe = "rows"), "\n\nAnswer the question in 2-5 plain sentences using only these results. Mention if the result looks empty or incomplete."), max_tokens = 600)
  cat(sprintf("[Ask Data] \"%s\" -> %d row(s), %s read\n", question, nrow(res), gb(bytes)))
  list(question = question, sql = sql, bytes = bytes, rows = res, answer = trimws(r2$text))
}

# ------------------------------------------------------------------ the shared state of the Cloud tabs (one per browser session)

cloud_state <- function(session) {
  if (is.null(session$userData$cloud)) session$userData$cloud <- reactiveValues(resources = NULL, services = NULL, public = NULL, owners = NULL, keys = NULL,
    recs = NULL, rec_errors = character(0), costs = NULL, checks = NULL, parts = list(), tick = 0)
  session$userData$cloud
}

cloud_run <- function(cs, part, body) {
  t0 <- Sys.time()
  res <- tryCatch({ body(); NULL }, error = function(e) e)
  p <- cs$parts; p[[part]] <- list(at = if (is.null(res)) format(Sys.time(), "%Y-%m-%d %H:%M") else (p[[part]]$at %||% ""),
                                   error = if (is.null(res)) "" else conditionMessage(res), enable_url = if (is.null(res)) NA else (res$enable_url %||% NA),
                                   seconds = round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1))
  cs$parts <- p
  if (!is.null(res)) cat(sprintf("[Cloud] %s: %s\n", part, conditionMessage(res)))
  else cloud_snapshot_update(cs)          # the summary tiles change only with what was actually read
  invisible(is.null(res))
}

cloud_snapshot_update <- function(cs) {
  s <- cloud_settings(); old <- s$snapshot %||% list()
  sm <- if (!is.null(cs$costs)) gcp_cost_summary(cs$costs) else NULL
  keys_old <- if (is.null(cs$keys)) old$old_keys %||% 0 else sum(cs$keys$age_days > (s$key_days %||% 90))
  snap <- list(at = format(Sys.time(), "%Y-%m-%d %H:%M"),
               resources = if (is.null(cs$resources)) old$resources %||% 0 else nrow(cs$resources),
               unlabelled = if (is.null(cs$resources)) old$unlabelled %||% 0 else sum(!nzchar(cs$resources$labels)),
               apis = if (is.null(cs$services)) old$apis %||% 0 else nrow(cs$services),
               public = if (is.null(cs$public)) old$public %||% 0 else nrow(cs$public),
               owners = if (is.null(cs$owners)) old$owners %||% 0 else length(unique(trimws(unlist(strsplit(cs$owners$members, ","))))),
               old_keys = keys_old,
               recs = if (is.null(cs$recs)) old$recs %||% 0 else nrow(cs$recs),
               savings = if (is.null(cs$recs)) old$savings %||% 0 else sum(cs$recs$saving),
               currency = sm$currency %||% old$currency %||% "",
               month = sm$month_to_date %||% old$month, forecast = sm$forecast %||% old$forecast, last_month = sm$last_month %||% old$last_month)
  snap$findings <- (snap$public %||% 0) + (snap$old_keys %||% 0) + if ((snap$owners %||% 0) > 2) 1 else 0
  cloud_save(snapshot = snap)
  invisible(snap)
}

# ------------------------------------------------------------------ audit: every change the app wrote, from the session logs

audit_rows <- function(max_files = 20) {
  files <- tryCatch(head(session_log_files(), max_files), error = function(e) character(0))
  pat <- "[Audit]"
  out <- list()
  for (f in files) {
    l <- tryCatch(readLines(f, warn = FALSE, encoding = "UTF-8"), error = function(e) character(0))
    hit <- grep(pat, l, fixed = TRUE)
    if (length(hit)) out[[length(out) + 1]] <- data.frame(log = basename(f), line = hit, text = substr(l[hit], 1, 300), stringsAsFactors = FALSE)
  }
  if (!length(out)) return(data.frame(log = character(0), line = integer(0), text = character(0)))
  d <- do.call(rbind, out); d[order(d$log, d$line, decreasing = TRUE), , drop = FALSE]
}

# BigQuery statements that change data (logged with [Audit] by APIManager$bq_query / bq_execute)
BQ_WRITE_RE <- "(?i)^\\s*(INSERT|UPDATE|DELETE|MERGE|CREATE|ALTER|DROP|TRUNCATE)\\b"

# Every part of the app (the hub, the Knowledge Suite, DPET, CollaborationPlanning) writes through bigrquery, so the
# audit lines are added there once: data-changing statements and table uploads. Reads are not logged.
audit_trace_bigquery <- function() {
  if (!requireNamespace("bigrquery", quietly = TRUE)) return(invisible(FALSE))
  ns <- asNamespace("bigrquery")
  if (!exists("bq_perform_query", envir = ns, inherits = FALSE) || !exists("bq_table_upload", envir = ns, inherits = FALSE)) return(invisible(FALSE))
  tryCatch(suppressMessages({
    # Parse & Preview (R/utils_upload_gate.R): while a preview runs, a data-changing statement or a table upload is
    # collected instead of sent, and the upload code is stopped right there (nothing reaches BigQuery).
    # Traced twice: in the namespace (bigrquery::x and bigrquery's own calls) and in the attached package (plain x()).
    pe <- if ("package:bigrquery" %in% search()) as.environment("package:bigrquery") else NULL
    for (w in c(list(ns), if (!is.null(pe)) list(pe))) {
      trace("bq_perform_query", where = w, print = FALSE, tracer = quote({
        if (exists("bq_dry_intercept_sql", mode = "function")) bq_dry_intercept_sql(query)
        tryCatch(
        if (is.character(query) && grepl("(?i)^\\s*(INSERT|UPDATE|DELETE|MERGE|CREATE|ALTER|DROP|TRUNCATE)\\b", query, perl = TRUE))
          cat(sprintf("[Audit] BigQuery write <- %s\n", substr(gsub("\\s+", " ", trimws(query)), 1, 160))), error = function(e) NULL)}))
      trace("bq_table_upload", where = w, print = FALSE,
        tracer = quote(if (exists("bq_dry_intercept_upload", mode = "function")) bq_dry_intercept_upload(x, values)),
        exit = quote(tryCatch(   # 1.4.22: the check run of "Save, draw & export" stores nothing - say so (was logged as a second insert)
        cat(sprintf(if (is.null(getOption("bos.bq_dry_run"))) "[Audit] %d row(s) added to %s.%s\n" else "[Audit] check run: %d row(s) would be added to %s.%s (nothing stored)\n",
                    NROW(values), x$dataset, x$table)), error = function(e) NULL)))
    }
  }), error = function(e) cat("[Audit] BigQuery writes are not logged:", conditionMessage(e), "\n"))
  invisible(TRUE)
}
audit_trace_bigquery()

# ------------------------------------------------------------------ offline answers for BigQuery reads

bq_cache_dir <- function() file.path(path.expand("~"), "AteraHub", ".cache", "bigquery")
bq_cache_key <- function(project, sql) as.character(openssl::sha1(paste(project, sql)))
bq_cache_put <- function(project, sql, df) tryCatch({
  if (!grepl("(?i)^\\s*(SELECT|WITH)\\b", sql, perl = TRUE) || !is.data.frame(df)) return(invisible())
  dir.create(bq_cache_dir(), recursive = TRUE, showWarnings = FALSE)
  saveRDS(head(df, 5000), file.path(bq_cache_dir(), paste0(bq_cache_key(project, sql), ".rds")))
  f <- list.files(bq_cache_dir(), full.names = TRUE)
  if (length(f) > 400) unlink(head(f[order(file.mtime(f))], length(f) - 400))
}, error = function(e) NULL)
bq_cache_get <- function(project, sql) {
  f <- file.path(bq_cache_dir(), paste0(bq_cache_key(project, sql), ".rds"))
  if (file.exists(f)) structure(readRDS(f), cached_at = format(file.mtime(f), "%Y-%m-%d %H:%M")) else NULL
}
bq_is_network_error <- function(e) grepl("(?i)(could not resolve|timed? ?out|connection|network|internet|curl|SSL|Failed to connect|offline|recv failure)", conditionMessage(e), perl = TRUE)
