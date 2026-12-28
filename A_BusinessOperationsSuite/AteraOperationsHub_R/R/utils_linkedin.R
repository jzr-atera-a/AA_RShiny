# R/utils_linkedin.R - LinkedIn company page posts (Posts, Images and Documents APIs; LinkedIn "Community Management").
# Same file and rules as the phone app (lib/core/linkedin.dart). The sign-in is read from linkedin_cred.txt in the keys
# folder: access_token=..., organization_id=..., page_name=..., optional client_id / client_secret / refresh_token /
# api_version (YYYYMM). Every call sends LinkedIn-Version and X-Restli-Protocol-Version: 2.0.0.

LI_CRED_FILE <- "linkedin_cred.txt"
LI_CRED_KEYS <- c("access_token", "organization_id", "page_name", "client_id", "client_secret", "refresh_token", "api_version", "expires_at")
LI_CRED_TEMPLATE <- c(
  "# LinkedIn company page posting for Atera Operations Hub. One value per line: name=value.",
  "# access_token: LinkedIn Developer Portal > your app > Auth > OAuth 2.0 tools > Create token, with the scopes",
  "#   w_organization_social and r_organization_social (needs the \"Community Management API\" product on the app).",
  "# organization_id: the number in your company page's admin address (linkedin.com/company/12345678/admin/).",
  "access_token=", "organization_id=", "page_name=Atera Analytics Ltd",
  "# Optional - renew the token by itself (refresh tokens are given to apps LinkedIn approved for them):",
  "client_id=", "client_secret=", "refresh_token=",
  "# Optional - LinkedIn-Version header (YYYYMM); empty = two months ago",
  "api_version=")

`%|li|%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && (is.na(a) || !nzchar(a)))) b else a

# The file the app will READ: whatever the keys folder actually holds (linkedin_cred.txt, li_cred_2026.txt, ...),
# through the same lookup the other keys use. Falls back to the standard name so "Create linkedin_cred.txt" still
# knows where to write. Before this, one differently named file meant the tab said "not set up" and nothing else.
li_cred_path <- function() {
  d <- tryCatch(cred_dir(), error = function(e) "")
  if (!nzchar(d %|li|% "")) return("")
  found <- tryCatch(auto_key_path("linkedin", d), error = function(e) "")
  if (nzchar(found %|li|% "") && file.exists(found)) return(found)
  file.path(d, LI_CRED_FILE)
}
li_cred_read <- function() {
  p <- li_cred_path(); if (!nzchar(p) || !file.exists(p)) return(NULL)
  out <- list()
  for (l in trimws(readLines(p, warn = FALSE, encoding = "UTF-8"))) {
    if (!nzchar(l) || startsWith(l, "#")) next
    m <- regmatches(l, regexec("^([A-Za-z_ ]+?)\\s*[=:]\\s*(.*)$", l))[[1]]
    if (length(m) < 3) next
    k <- gsub(" ", "_", tolower(trimws(m[2]))); v <- trimws(m[3])
    if (k %in% LI_CRED_KEYS && nzchar(v)) out[[k]] <- v
  }
  if (!is.null(out$organization_id)) out$organization_id <- gsub("[^0-9]", "", out$organization_id)
  out
}
li_cred_write <- function(values) {
  p <- li_cred_path(); if (!nzchar(p)) stop("No keys folder set.")
  lines <- if (file.exists(p)) readLines(p, warn = FALSE, encoding = "UTF-8") else LI_CRED_TEMPLATE
  for (k in names(values)) { i <- grep(sprintf("^\\s*%s\\s*[=:]", k), lines, ignore.case = TRUE)
    if (length(i)) lines[i[1]] <- paste0(k, "=", values[[k]]) else lines <- c(lines, paste0(k, "=", values[[k]])) }
  writeLines(lines, p, useBytes = TRUE); invisible(p)
}

li_version <- function(cred) {
  v <- gsub("[^0-9]", "", cred$api_version %|li|% "")
  if (nchar(v) == 6) return(v)
  d <- seq(Sys.Date(), length.out = 2, by = "-2 months")[2]; format(d, "%Y%m")
}
li_ready <- function(cred) nzchar(cred$access_token %|li|% "") && nzchar(cred$organization_id %|li|% "")
li_author <- function(cred) paste0("urn:li:organization:", cred$organization_id)
li_headers <- function(cred) httr::add_headers(Authorization = paste("Bearer", cred$access_token), `LinkedIn-Version` = li_version(cred), `X-Restli-Protocol-Version` = "2.0.0")

li_stop <- function(r, what) {
  st <- httr::status_code(r); txt <- httr::content(r, "text", encoding = "UTF-8")
  msg <- tryCatch({ j <- jsonlite::fromJSON(txt, simplifyVector = FALSE); j$message %|li|% j$error_description %|li|% txt }, error = function(e) txt)
  hint <- if (st == 401) paste0(" - the access token is missing, wrong or expired (60 days): make a new one and put it in ", LI_CRED_FILE, ".")
          else if (st == 403) " - the token needs the w_organization_social scope and you must be an admin (or content admin) of the company page."
          else if (st == 426 || grepl("version", msg, ignore.case = TRUE)) paste0(" - set api_version=YYYYMM in ", LI_CRED_FILE, " to a LinkedIn version that is still active.") else ""
  stop(sprintf("%s failed (HTTP %d): %s%s", what, st, substr(msg, 1, 300), hint), call. = FALSE)
}

# Escapes LinkedIn's reserved characters; #hashtags become hashtag templates so they stay clickable.
li_escape <- function(s) {
  s <- gsub("([\\\\|{}@\\[\\]()<>#*_~])", "\\\\\\1", s, perl = TRUE)
  gsub("(^|[\\s(])\\\\#([A-Za-z0-9](?:[A-Za-z0-9]|\\\\_)*)", "\\1{hashtag|\\\\#|\\2}", s, perl = TRUE)
}

li_refresh <- function(cred) {
  r <- httr::POST("https://www.linkedin.com/oauth/v2/accessToken", encode = "form",
                  body = list(grant_type = "refresh_token", refresh_token = cred$refresh_token, client_id = cred$client_id, client_secret = cred$client_secret))
  if (httr::status_code(r) != 200) li_stop(r, "Renewing the LinkedIn token")
  j <- httr::content(r, "parsed")
  out <- list(access_token = j$access_token, expires_at = format(Sys.Date() + round((j$expires_in %|li|% 0) / 86400)))
  if (!is.null(j$refresh_token)) out$refresh_token <- j$refresh_token
  out
}

li_check <- function(cred) {
  if (!li_ready(cred)) stop(LI_CRED_FILE, " needs access_token and organization_id.", call. = FALSE)
  if (!nzchar(cred$client_id %|li|% "") || !nzchar(cred$client_secret %|li|% ""))
    return(sprintf("Values found (token not checked: add client_id and client_secret to check it). Page: %s.", li_author(cred)))
  r <- httr::POST("https://www.linkedin.com/oauth/v2/introspectToken", encode = "form", body = list(token = cred$access_token, client_id = cred$client_id, client_secret = cred$client_secret))
  if (httr::status_code(r) != 200) li_stop(r, "Checking the token")
  j <- httr::content(r, "parsed")
  if (!isTRUE(j$active)) stop("The access token is not active any more - make a new one (or add a refresh token).", call. = FALSE)
  sprintf("Token active%s; scopes: %s. Page: %s.", if (!is.null(j$expires_at)) paste(" until", format(as.POSIXct(j$expires_at, origin = "1970-01-01"), "%Y-%m-%d")) else "", j$scope %|li|% "?", li_author(cred))
}

li_upload <- function(cred, kind, bytes) {   # kind: "images" or "documents"; returns the urn
  r <- httr::POST(paste0("https://api.linkedin.com/rest/", kind, "?action=initializeUpload"), li_headers(cred), encode = "json",
                  body = list(initializeUploadRequest = list(owner = li_author(cred))))
  if (httr::status_code(r) != 200) li_stop(r, paste("Starting the", kind, "upload"))
  v <- httr::content(r, "parsed")$value
  up <- httr::PUT(v$uploadUrl, httr::add_headers(Authorization = paste("Bearer", cred$access_token)), body = bytes, httr::timeout(600))
  if (httr::status_code(up) >= 300) li_stop(up, "Uploading the file")
  if (kind == "images") v$image else v$document
}

li_post <- function(cred, text, images = character(0), alt = character(0), document = NULL, document_title = "") {
  body <- list(author = li_author(cred), commentary = li_escape(text), visibility = "PUBLIC",
               distribution = list(feedDistribution = "MAIN_FEED", targetEntities = list(), thirdPartyDistributionChannels = list()),
               lifecycleState = "PUBLISHED", isReshareDisabledByAuthor = FALSE)
  if (!is.null(document)) body$content <- list(media = list(title = document_title %|li|% "Document", id = document))
  else if (length(images) == 1) body$content <- list(media = list(id = images[1], altText = alt[1] %|li|% ""))
  else if (length(images) > 1) body$content <- list(multiImage = list(images = lapply(seq_along(images), function(i) list(id = images[i], altText = alt[i] %|li|% ""))))
  r <- httr::POST("https://api.linkedin.com/rest/posts", li_headers(cred), httr::content_type_json(),
                  body = jsonlite::toJSON(body, auto_unbox = TRUE))
  if (!httr::status_code(r) %in% c(200, 201)) li_stop(r, "Publishing the post")
  httr::headers(r)[["x-restli-id"]] %|li|% ""
}
