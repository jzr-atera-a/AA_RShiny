# R/google_sheets.R - Google Sheets through the REST API with a service account
# Same approach as the VentureDeals app: a signed JWT (openssl) swapped for an access token,
# then plain httr calls. No googlesheets4 / googledrive needed.

.gs <- new.env(parent = emptyenv())
.gs$token <- NULL
.gs$token_exp <- NULL

b64url <- function(x) {
  if (is.character(x)) x <- charToRaw(x)
  b <- base64enc::base64encode(x)
  b <- gsub("+", "-", b, fixed = TRUE)
  b <- gsub("/", "_", b, fixed = TRUE)
  sub("=+$", "", b)
}

sa_key_available <- function() file.exists(cfg$sa_key_path)

sa_client_email <- function() {
  if (!sa_key_available()) return("")
  tryCatch(jsonlite::fromJSON(cfg$sa_key_path)$client_email, error = function(e) "")
}

google_token <- function(scopes = c("https://www.googleapis.com/auth/spreadsheets")) {
  if (!is.null(.gs$token) && !is.null(.gs$token_exp) && Sys.time() < .gs$token_exp - 60) return(.gs$token)
  if (!sa_key_available()) stop("Service account key not found at ", cfg$sa_key_path)
  sa  <- jsonlite::fromJSON(cfg$sa_key_path)
  now <- as.integer(Sys.time())
  header <- '{"alg":"RS256","typ":"JWT"}'
  claim  <- jsonlite::toJSON(list(iss = sa$client_email, scope = paste(scopes, collapse = " "),
                                  aud = "https://oauth2.googleapis.com/token", iat = now, exp = now + 3600L),
                             auto_unbox = TRUE)
  signing_input <- paste0(b64url(header), ".", b64url(as.character(claim)))
  sig <- b64url(openssl::signature_create(charToRaw(signing_input), hash = openssl::sha256,
                                          key = openssl::read_key(sa$private_key)))
  resp <- httr::POST("https://oauth2.googleapis.com/token",
                     body = list(grant_type = "urn:ietf:params:oauth:grant-type:jwt-bearer",
                                 assertion = paste0(signing_input, ".", sig)),
                     encode = "form", httr::timeout(20))
  httr::stop_for_status(resp, "get a Google access token")
  tok <- httr::content(resp, as = "parsed")
  .gs$token <- tok$access_token
  .gs$token_exp <- Sys.time() + as.numeric(tok$expires_in %||% 3600)
  .gs$token
}

gs_url <- function(path) sprintf("https://sheets.googleapis.com/v4/spreadsheets/%s%s", cfg$sheet_id, path)
gs_auth <- function() httr::add_headers(Authorization = paste("Bearer", google_token()))
gs_range <- function(x) utils::URLencode(x, reserved = TRUE)

gs_list_tabs <- function() {
  resp <- httr::GET(gs_url("?fields=sheets.properties.title"), gs_auth(), httr::timeout(20))
  httr::stop_for_status(resp, "list the Sheet's tabs")
  vapply(httr::content(resp, as = "parsed")$sheets, function(s) s$properties$title, "")
}

gs_add_tab <- function(tab) {
  body <- list(requests = list(list(addSheet = list(properties = list(title = tab)))))
  resp <- httr::POST(gs_url(":batchUpdate"), gs_auth(), body = body, encode = "json", httr::timeout(20))
  httr::stop_for_status(resp, paste("add tab", tab))
  invisible(TRUE)
}

# Read a whole tab into a data frame (first row = header). Ragged rows are padded.
gs_read <- function(tab) {
  resp <- httr::GET(gs_url(paste0("/values/", gs_range(paste0(tab, "!A:AZ")))), gs_auth(), httr::timeout(20))
  httr::stop_for_status(resp, paste("read tab", tab))
  vals <- httr::content(resp, as = "parsed")$values
  if (length(vals) < 1) return(empty_table(tab))
  header <- tolower(trimws(unlist(vals[[1]])))
  rows <- vals[-1]
  if (!length(rows)) return(conform(NULL, tab))
  m <- t(vapply(rows, function(r) { r <- as.character(unlist(r)); length(r) <- length(header); r[is.na(r)] <- ""; r },
                character(length(header))))
  if (length(header) == 1) m <- matrix(m, ncol = 1)
  df <- as.data.frame(m, stringsAsFactors = FALSE)
  names(df) <- header
  conform(df, tab)
}

gs_append <- function(tab, df) {
  if (!nrow(df)) return(invisible(0))
  values <- unname(lapply(seq_len(nrow(df)), function(i) unname(as.list(df[i, , drop = TRUE]))))
  url <- gs_url(paste0("/values/", gs_range(paste0(tab, "!A1")), ":append?valueInputOption=RAW&insertDataOption=INSERT_ROWS"))
  resp <- httr::POST(url, gs_auth(), body = list(values = values), encode = "json", httr::timeout(30))
  httr::stop_for_status(resp, paste("append to tab", tab))
  invisible(nrow(df))
}

gs_write_all <- function(tab, df) {
  resp <- httr::POST(gs_url(paste0("/values/", gs_range(paste0(tab, "!A:AZ")), ":clear")), gs_auth(),
                     body = list(), encode = "json", httr::timeout(30))
  httr::stop_for_status(resp, paste("clear tab", tab))
  values <- c(list(as.list(names(df))),
              unname(lapply(seq_len(nrow(df)), function(i) unname(as.list(df[i, , drop = TRUE])))))
  url <- gs_url(paste0("/values/", gs_range(paste0(tab, "!A1")), "?valueInputOption=RAW"))
  resp <- httr::PUT(url, gs_auth(), body = list(values = values), encode = "json", httr::timeout(30))
  httr::stop_for_status(resp, paste("write tab", tab))
  invisible(nrow(df))
}

.gs$checked <- character(0)

gs_header <- function(tab) {
  resp <- httr::GET(gs_url(paste0("/values/", gs_range(paste0(tab, "!1:1")))), gs_auth(), httr::timeout(20))
  httr::stop_for_status(resp, paste("read header of", tab))
  vals <- httr::content(resp, as = "parsed")$values
  if (!length(vals)) character(0) else tolower(trimws(unlist(vals[[1]])))
}

gs_write_header <- function(tab) {
  url <- gs_url(paste0("/values/", gs_range(paste0(tab, "!A1")), "?valueInputOption=RAW"))
  resp <- httr::PUT(url, gs_auth(), body = list(values = list(as.list(SCHEMAS[[tab]]))), encode = "json", httr::timeout(20))
  httr::stop_for_status(resp, paste("write header of", tab))
}

# Create the tab with its header row if it is missing. For an existing tab, add any new
# schema columns to the END of its header (new columns are only ever added at the end).
gs_ensure_tab <- function(tab, existing = NULL) {
  if (tab %in% .gs$checked) return(invisible(FALSE))
  existing <- existing %||% gs_list_tabs()
  if (!(tab %in% existing)) {
    gs_add_tab(tab)
    gs_write_all(tab, empty_table(tab))
    log_debug("[Sheets] created tab ", tab)
  } else {
    h <- gs_header(tab); want <- SCHEMAS[[tab]]
    if (!length(h)) gs_write_header(tab)
    else if (length(h) < length(want) && identical(h, want[seq_along(h)])) {
      gs_write_header(tab)
      log_debug("[Sheets] added columns to ", tab, ": ", paste(setdiff(want, h), collapse = ", "))
    } else if (!identical(h, want)) log_debug("[Sheets] warning: header of ", tab, " differs from the schema; rows are matched by column name")
  }
  .gs$checked <- unique(c(.gs$checked, tab))
  invisible(TRUE)
}
