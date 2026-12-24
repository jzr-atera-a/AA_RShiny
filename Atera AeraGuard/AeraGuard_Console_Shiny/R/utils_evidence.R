# R/utils_evidence.R
# Hash-chained evidence log, compatible with the Flutter app: each hash is
# SHA-256 over "<prev_hash>|<item JSON>" where the JSON is written exactly as
# Dart's jsonEncode writes the item body (field order, no spaces, doubles
# with ".0", shortest round-trip digits). Packs exported by the phone verify
# here and packs exported here verify on the phone.

GENESIS_HASH <- strrep("0", 64)

# Dart-style number: shortest digits that round-trip, whole numbers as "x.0".
dart_num <- function(x) {
  if (is.null(x) || is.na(x)) return("null")
  if (x == round(x) && abs(x) < 1e15) return(paste0(format(x, scientific = FALSE, nsmall = 0), ".0"))
  sci <- x != 0 && (abs(x) < 1e-6 || abs(x) >= 1e21) # Dart switches to exponent form here
  for (d in 1:17) {
    s <- trimws(if (sci) formatC(x, digits = d - 1, format = "e") else formatC(x, digits = d, format = "fg", flag = ""))
    if (as.numeric(s) == x) break
  }
  if (sci) {
    mant <- sub("e.*$", "", s); ex <- as.integer(sub("^.*e", "", s))
    mant <- sub("\\.?0+$", "", mant)
    s <- paste0(mant, "e", ex)
  }
  s
}

dart_str <- function(s) {
  if (is.null(s) || is.na(s)) return("null")
  as.character(jsonlite::toJSON(as.character(s), auto_unbox = TRUE))
}

evidence_body_json <- function(it) {
  paste0("{",
    '"id":', dart_str(it$id),
    ',"time":', dart_str(it$time),
    ',"track":', dart_str(it$track),
    ',"sensor":', dart_str(it$sensor),
    ',"class":', dart_str(it$cls),
    ',"confidence":', dart_num(round(it$confidence, 4)),
    ',"lat":', dart_num(round(it$lat, 7)),
    ',"lon":', dart_num(round(it$lon, 7)),
    ',"image_url":', dart_str(it$image_url %||% NA),
    "}")
}

evidence_hash <- function(prev_hash, it) digest::digest(paste0(prev_hash, "|", evidence_body_json(it)), algo = "sha256", serialize = FALSE)

# Builds the next item. time is POSIXct or an ISO string.
chain_evidence <- function(prev_hash, id, time, track, sensor, cls, confidence, lat, lon, image_url = NA) {
  it <- list(id = id, time = if (is.character(time)) time else iso_ms(time), track = track, sensor = sensor, cls = cls,
             confidence = confidence, lat = lat, lon = lon, image_url = image_url, prev_hash = prev_hash)
  it$hash <- evidence_hash(prev_hash, it)
  it
}

evidence_from_json <- function(j) list(
  id = .chr(j$id), time = .chr(j$time), track = .chr(j$track), sensor = .chr(j$sensor), cls = .chr(j$class),
  confidence = .num(j$confidence, 0), lat = .num(j$lat), lon = .num(j$lon), image_url = .chr(j$image_url),
  prev_hash = .chr(j$prev_hash, ""), hash = .chr(j$hash, ""))

verify_chain <- function(items, start = GENESIS_HASH) {
  prev <- start
  for (i in seq_along(items)) {
    it <- items[[i]]
    if (!identical(it$prev_hash, prev)) {
      return(list(ok = FALSE, checked = i - 1, first_bad = i, message = sprintf("Item %s does not follow the item before it (missing or reordered item).", it$id)))
    }
    if (!identical(evidence_hash(prev, it), it$hash)) {
      return(list(ok = FALSE, checked = i - 1, first_bad = i, message = sprintf("Item %s was changed after it was logged.", it$id)))
    }
    prev <- it$hash
  }
  list(ok = TRUE, checked = length(items), first_bad = NA, message = sprintf("All %d items verified.", length(items)))
}

evidence_df <- function(items) {
  if (length(items) == 0) return(data.frame(id = character(), time = character(), track = character(), sensor = character(),
    class = character(), confidence = numeric(), lat = numeric(), lon = numeric(), hash = character()))
  data.frame(id = vapply(items, `[[`, "", "id"), time = vapply(items, `[[`, "", "time"),
             track = vapply(items, `[[`, "", "track"), sensor = vapply(items, `[[`, "", "sensor"),
             class = vapply(items, `[[`, "", "cls"), confidence = vapply(items, function(i) i$confidence, 0),
             lat = vapply(items, function(i) i$lat, 0), lon = vapply(items, function(i) i$lon, 0),
             hash = vapply(items, function(i) substr(i$hash, 1, 12), ""), stringsAsFactors = FALSE)
}

# Evidence pack in the phone's format (aeraguard.evidence_pack.v1).
evidence_pack_json <- function(site_name, items, demo) {
  chk <- verify_chain(items)
  pack <- list(schema = "aeraguard.evidence_pack.v1", site = site_name, demo_data = isTRUE(demo),
               exported_at = iso_ms(utc_now()),
               hash_algorithm = 'SHA-256 over "<prev_hash>|<item JSON without hashes>"',
               chain_verified = chk$ok, chain_message = chk$message,
               items = lapply(items, function(i) list(id = i$id, time = i$time, track = i$track, sensor = i$sensor, class = i$cls,
                 confidence = i$confidence, lat = i$lat, lon = i$lon, image_url = if (is.na(i$image_url %||% NA)) NULL else i$image_url,
                 prev_hash = i$prev_hash, hash = i$hash)))
  jsonlite::toJSON(pack, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = NA)
}

read_evidence_pack <- function(text) {
  j <- jsonlite::fromJSON(text, simplifyVector = FALSE)
  lapply(j$items %||% list(), evidence_from_json)
}

# Items received live: a console that connects to a running hub (the Jetson) joins its chain part-way, so the first
# item received follows an item logged earlier on the hub. Verify from there and say so; a changed or missing item
# after that point still fails.
verify_received_chain <- function(items) {
  if (!length(items) || identical(items[[1]]$prev_hash, GENESIS_HASH)) return(verify_chain(items))
  chk <- verify_chain(items, start = items[[1]]$prev_hash)
  if (chk$ok) chk$message <- sprintf("All %d items received here verified. The chain started on the hub before this console connected (it follows hash %s...).",
                                     chk$checked, substr(items[[1]]$prev_hash, 1, 12))
  chk$joined <- TRUE
  chk
}
