# =============================================================================
# R/utils_auto_keys.R - Titan, OpenAI and Slack connect by themselves, when the
# tab group that needs them is opened (18 Dec 2026, rewritten 18 Dec evening)
#
# WHAT CHANGED AND WHY
# --------------------
# The first version of this file tried to sign in to Titan at start-up and
# called api$titan_state() on the MAIN APIManager (R/api_manager.R). Titan does
# not live there: it lives on the DaysPlanningExerciseTravel manager, reached
# as api$dpet / dpet_manager(api) (R/dpet/utils_api.R, R/suite_dpet.R). So the
# very first line threw "attempt to apply non-function", the per-step tryCatch
# swallowed it, and Titan stayed signed out with nothing useful on screen.
# Fixed here: every service is reached through the manager that actually owns
# it, and every failure is reported where the owner can see it.
#
# The owner also asked for the connections to be made WHEN THEY ARE NEEDED:
# only BigQuery and Claude connect at start-up (cred_startup() in
# R/utils_local_creds.R). Titan, OpenAI and Slack connect the first time their
# main tab group is opened, and stay connected for the rest of the session -
# the same idea as the on-demand table loading in R/utils_tables.R.
#
# WHERE THE KEYS COME FROM
# ------------------------
# The same keys folder as every other key: C:/111_SecA/_q_api on Windows, or
# the folder saved in API Settings > Keys Folder, or LAT_CRED_DIR. File names
# are matched whatever their capitalisation (Windows ignores case, Linux does
# not).
#
#   authenticateT.R      Titan calendar AND Titan email - the mailbox sign-in:
#                          e:name@domain.com
#                          p:the-mailbox-password
#                        Signing in also sets the SMTP host that matches the
#                        calendar server, so Send Email is ready as well: the
#                        mailbox password is the only secret Titan needs.
#   ap_openai_1_line.txt OpenAI (Whisper + ChatGPT): the first non-empty line.
#   slack_token.txt      Slack bot token: the first non-empty line.
#   authenticateT2.R     name / token / secret. Read and reported only: nothing
#                        in this app signs in with a token and secret, so there
#                        is nothing to connect it to. auto_keys_extra() hands
#                        it over once we know which service it belongs to.
#
# Already automatic elsewhere, left alone here:
#   ap_claude_1_line.txt and any service-account .json  (cred_startup)
#   gd_cred.txt / google_drive.json                     (R/utils_gdrive.R)
#   linkedin_cred.txt                                   (R/utils_linkedin.R)
#   bos_config.json  SMTP, Trello and Jira settings     (R/utils_gdrive.R)
#
# Keys are only read. They are never copied, written back, uploaded or printed:
# the log names the file and shows a masked key at most, and no value is ever
# put into api$cred_status (which is shown on screen).
#
# Everything this file does is written to the console with app_log(), so it all
# appears in API Settings > Debug Console and in the session log file.
# =============================================================================

# The names each key file may have. The owner's folder holds "athenticateT.R" (no "u" after the first "a"),
# while the Titan tab has always said "authenticateT.R" - the Browse button never cared, because the file is
# picked by hand, so the two spellings drifted apart unnoticed. Both are accepted, and so is anything else that
# is clearly the same file (AUTO_KEY_PATTERNS), because a key that is sitting right there should just be found.
AUTO_KEY_FILES <- list(
  titan  = c("authenticateT.R", "athenticateT.R"),
  titan2 = c("authenticateT2.R", "athenticateT2.R"),
  # The owner's ChatGPT / OpenAI key is in cg_api_jul2025.txt, so any file whose name starts with "cg_api"
  # counts too; the date in the name changes when the key is rotated (owner, 19 Dec 2026).
  openai = c("ap_openai_1_line.txt", "cg_api.txt"),
  slack  = c("slack_token.txt"),
  linkedin = c("linkedin_cred.txt")
)
# Last resort, matched against the lower-case file name when none of the names above is there.
AUTO_KEY_PATTERNS <- list(
  titan  = "^a[a-z]*thenticat[a-z]*t\\.r$",
  titan2 = "^a[a-z]*thenticat[a-z]*t2\\.r$",
  openai = "^(ap[_-]?openai|cg[_-]?api).*\\.(txt|key)$",
  slack  = "^slack[_-]?token.*\\.txt$",
  linkedin = "^(linkedin|li)[_-]?cred.*\\.txt$"
)
# The first spelling is the one used in messages.
auto_key_name <- function(which) AUTO_KEY_FILES[[which]][1]

AUTO_KEY_LABELS <- c(titan = "Titan", openai = "OpenAI", slack = "Slack", linkedin = "LinkedIn")

# Which main tab group needs which service. Worked out from what the modules of
# each group actually call, not from their names:
#   api_settings       the Titan / OpenAI / Slack settings tabs themselves
#   plans_calendar     Events Scheduling: Events to Calendar, Send Invites
#   communications_web Send Email (Titan mailbox), the Slack tabs, LinkedIn Post (company page)
#   funding_projects   Project Application (Claude / OpenAI drafting)
#   media_processing   Audio Transcription and Visual Media (Whisper, ChatGPT)
# API Settings is deliberately NOT here (owner, 18 Dec 2026): it is where connections are configured and
# checked, not where they are needed, and opening it used to light up all three at once.
AUTO_KEY_GROUPS <- list(
  plans_calendar     = c("titan"),            # Events to Calendar, Send Invites
  communications_web = c("titan", "slack", "linkedin"),  # Titan mailbox, the Slack tabs, LinkedIn Post
  funding_projects   = c("openai"),           # Project Application
  media_processing   = c("openai")            # Audio Transcription, Visual Media
)
# Named for the message that says when a service will connect.
AUTO_KEY_GROUP_LABELS <- c(plans_calendar = "Plans & Calendar", communications_web = "Communications & Web",
                           funding_projects = "Funding & Projects", media_processing = "Media Processing")
auto_keys_needed_in <- function(which) {
  g <- names(AUTO_KEY_GROUPS)[vapply(AUTO_KEY_GROUPS, function(v) which %in% v, TRUE)]
  paste(unname(AUTO_KEY_GROUP_LABELS[g]), collapse = " or ")
}

# ---------------------------------------------------------------- reading the files

# The key file of `which` in the keys folder, whatever its capitalisation or spelling ("" if there is none).
auto_key_path <- function(which, dir = cred_dir()) {
  if (!nzchar(dir %||% "") || !dir.exists(dir)) return("")
  f <- list.files(dir, all.files = FALSE, no.. = TRUE)
  if (!length(f)) return("")
  low <- tolower(f)
  for (n in AUTO_KEY_FILES[[which]]) {
    hit <- f[low == tolower(n)]
    if (length(hit)) return(file.path(dir, hit[1]))
  }
  rx <- AUTO_KEY_PATTERNS[[which]]
  if (!is.null(rx)) {
    hit <- f[grepl(rx, low)]
    if (length(hit)) return(file.path(dir, hit[1]))
  }
  ""
}

auto_key_lines <- function(which, dir = cred_dir()) {
  p <- auto_key_path(which, dir)
  if (!nzchar(p)) return(NULL)
  tryCatch(readLines(p, warn = FALSE, encoding = "UTF-8"), error = function(e) NULL)
}

# First line that is neither empty nor a comment ("" if there is none).
auto_key_first <- function(which, dir = cred_dir()) {
  l <- auto_key_lines(which, dir)
  if (is.null(l)) return("")
  l <- trimws(sub("\ufeff", "", l))
  l <- l[nzchar(l) & !startsWith(l, "#")]
  if (length(l)) l[1] else ""
}

# name=value / name: value, with optional quotes and # comments (authenticateT2.R).
# Read as PLAIN TEXT: a .R key file is never source()d, exactly like authenticateT.R.
auto_kv_read <- function(which, dir = cred_dir()) {
  l <- auto_key_lines(which, dir)
  if (is.null(l)) return(NULL)
  out <- list()
  for (x in trimws(sub("\ufeff", "", l))) {
    if (!nzchar(x) || startsWith(x, "#")) next
    m <- regmatches(x, regexec("^([A-Za-z_][A-Za-z0-9_ ]*)\\s*[=:]\\s*(.*)$", x))[[1]]
    if (length(m) < 3) next
    v <- trimws(sub("\\s*#.*$", "", m[3]))
    v <- sub("[,;]$", "", v)
    if (nchar(v) >= 2 && substr(v, 1, 1) %in% c("'", "\"") && substr(v, nchar(v), nchar(v)) == substr(v, 1, 1))
      v <- substr(v, 2, nchar(v) - 1)
    if (nzchar(v)) out[[gsub(" ", "_", tolower(trimws(m[2])))]] <- v
  }
  out
}

# For whatever ends up needing authenticateT2.R: read on demand, never cached.
auto_keys_extra <- function(dir = cred_dir()) auto_kv_read("titan2", dir)

# ---------------------------------------------------------------- status shown in the sidebar
# state: "idle" (not needed yet), "connecting", "ok", "none" (no key file), "failed".
auto_keys_set <- function(api, which, state, detail) {
  st <- api$cred_status
  st[[which]] <- detail
  st[[paste0(which, "_state")]] <- state
  api$cred_status <- st
  invisible(st)
}
auto_keys_state <- function(api, which) api$cred_status[[paste0(which, "_state")]] %||% "idle"
auto_keys_detail <- function(api, which) api$cred_status[[which]] %||% ""

# ---------------------------------------------------------------- Titan (calendar + email)
# Titan belongs to the DaysPlanningExerciseTravel manager (api$dpet), NOT to the main one.
auto_keys_titan <- function(api, dir = cred_dir()) {
  dp <- tryCatch(dpet_manager(api), error = function(e) NULL)
  if (is.null(dp)) {
    app_log("Titan: the Plans & Calendar manager is not available in this session.", tag = "Keys", level = "error")
    auto_keys_set(api, "titan", "failed", "The Plans & Calendar manager is not available.")
    return(invisible(FALSE))
  }
  if (isTRUE(tryCatch(dp$titan_state()$ok, error = function(e) FALSE))) return(invisible(TRUE))

  file <- auto_key_path("titan", dir)
  lines <- auto_key_lines("titan", dir)
  if (is.null(lines)) {
    app_log(sprintf("Titan: no key file in %s - looked for %s. It stays signed out.", dir,
                    paste(AUTO_KEY_FILES$titan, collapse = " or ")), tag = "Keys", level = "warn")
    auto_keys_set(api, "titan", "none", sprintf("No key file in %s (looked for %s).", dir, paste(AUTO_KEY_FILES$titan, collapse = " or ")))
    return(invisible(FALSE))
  }
  # These four live in DPET_ENV, not here - see dpet_fn() in R/suite_dpet.R.
  p <- tryCatch(dpet_fn("titan_parse_auth_file")(lines), error = function(e) list(ok = FALSE, msg = conditionMessage(e)))
  if (!isTRUE(p$ok)) {
    app_log(sprintf("Titan: %s could not be used - %s", basename(file), p$msg), tag = "Keys", level = "error")
    auto_keys_set(api, "titan", "failed", paste0(basename(file), ": ", p$msg))
    return(invisible(FALSE))
  }

  app_log(sprintf("Titan: signing in as %s, from %s ...", p$email, file), tag = "Keys")
  res <- NULL; errs <- character()
  servers <- dpet_val("TITAN_SERVER_URLS", character(0))
  if (!length(servers)) {
    app_log("Titan: the list of calendar servers is not loaded (R/dpet/utils_titan.R missing).", tag = "Keys", level = "error")
    auto_keys_set(api, "titan", "failed", "The Plans & Calendar suite is not loaded.")
    return(invisible(FALSE))
  }
  discover <- tryCatch(dpet_fn("titan_discover_calendars"), error = function(e) e)
  if (inherits(discover, "error")) {
    app_log(paste0("Titan: ", conditionMessage(discover)), tag = "Keys", level = "error")
    auto_keys_set(api, "titan", "failed", conditionMessage(discover))
    return(invisible(FALSE))
  }
  for (s in servers) {
    r <- tryCatch(discover(s, p$email, p$pass), error = function(e) e)
    tr <- if (inherits(r, "error")) NULL else r$trace
    if (!is.null(tr) && nrow(tr)) app_log(paste0("Titan: ", sub("^https://", "", s), " ->\n",
      paste(sprintf("    %-14s %-10s %s %s", tr$step, tr$status, tr$url, tr$note), collapse = "\n")), tag = "Keys")
    if (!inherits(r, "error")) { res <- r; res$server <- s; break }
    errs <- c(errs, paste0(sub("^https://", "", s), ": ", conditionMessage(r)))
    app_log(sprintf("Titan: %s refused the sign-in - %s", sub("^https://", "", s), conditionMessage(r)), tag = "Keys", level = "warn")
  }
  if (is.null(res)) {
    app_log(sprintf("Titan: sign-in failed for %s. %s", p$email, paste(errs, collapse = " | ")), tag = "Keys", level = "error")
    auto_keys_set(api, "titan", "failed", paste0("Sign-in failed: ", paste(errs, collapse = " | ")))
    tryCatch(dp$titan_log_add(paste0("Automatic sign-in failed.\n", paste(errs, collapse = "\n"))), error = function(e) NULL)
    return(invisible(FALSE))
  }

  dp$titan_set_session(p$email, p$pass, res$server, res$calendars)
  # Email uses the same mailbox sign-in: point SMTP at the server matching the calendar host, unless one is chosen.
  tryCatch({
    old <- dp$titan_smtp()
    if (!nzchar(old$host %||% "")) dp$titan_smtp(list(host = dpet_fn("titan_smtp_default_host")(res$server), port = 465L))
  }, error = function(e) NULL)
  app_log(sprintf("Titan: signed in as %s on %s - %d calendar(s): %s. Email will send through %s. (password not printed)",
                  p$email, res$server, nrow(res$calendars), paste(res$calendars$name, collapse = ", "),
                  tryCatch(dp$titan_smtp()$host, error = function(e) "?")), tag = "Keys")
  auto_keys_set(api, "titan", "ok", sprintf("Signed in as %s on %s, %d calendar(s).",
                                            p$email, sub("^https://", "", res$server), nrow(res$calendars)))
  tryCatch(dp$titan_log_add(paste0("Signed in automatically as ", p$email, " on ", res$server,
                                   "; calendars: ", paste(res$calendars$name, collapse = ", "))), error = function(e) NULL)
  invisible(TRUE)
}

# ---------------------------------------------------------------- OpenAI (Whisper + ChatGPT)
# ap_openai_1_line.txt is one bare line, but cg_api_jul2025.txt may well not be, and guessing its shape is how
# a key that is sitting right there ends up "not found". Take an sk-... token from anywhere in the file; failing
# that, the first value of a "name = value" line; failing that, the first line as before.
auto_key_openai_value <- function(dir = cred_dir()) {
  l <- auto_key_lines("openai", dir)
  if (is.null(l)) return("")
  l <- trimws(sub("\ufeff", "", l))
  l <- l[nzchar(l) & !startsWith(l, "#")]
  if (!length(l)) return("")
  hit <- unlist(regmatches(l, regexpr("sk-[A-Za-z0-9_-]{16,}", l)))
  if (length(hit)) return(hit[1])
  v <- sub("^[A-Za-z0-9_ .-]+\\s*[=:]\\s*", "", l[1])
  trimws(gsub("^[\"']|[\"']$", "", v))
}

auto_keys_openai <- function(api, dir = cred_dir()) {
  if (isTRUE(api$openai_authenticated)) return(invisible(TRUE))
  k <- auto_key_openai_value(dir)
  where <- auto_key_path("openai", dir)
  if (!nzchar(k)) { k <- Sys.getenv("OPENAI_API_KEY", ""); if (nzchar(k)) where <- "OPENAI_API_KEY" }
  if (!nzchar(k)) {
    app_log(sprintf("OpenAI: no key file in %s - looked for %s.", dir, paste(AUTO_KEY_FILES$openai, collapse = " or ")), tag = "Keys", level = "warn")
    auto_keys_set(api, "openai", "none", sprintf("No key file in %s (looked for %s).", dir, paste(AUTO_KEY_FILES$openai, collapse = " or ")))
    return(invisible(FALSE))
  }
  ok <- tryCatch({ api$save_openai_config(k); TRUE },
                 error = function(e) { app_log(paste("OpenAI: the key could not be used -", conditionMessage(e)), tag = "Keys", level = "error"); FALSE })
  if (ok) {
    app_log(sprintf("OpenAI: key loaded from %s (%s). (key not printed)", where, cred_mask(k)), tag = "Keys")
    auto_keys_set(api, "openai", "ok", sprintf("Key loaded from %s (%s).", basename(where), cred_mask(k)))
  } else {
    auto_keys_set(api, "openai", "failed", "The key was found but could not be used: see the Debug Console.")
  }
  invisible(ok)
}

# ---------------------------------------------------------------- Slack
auto_keys_slack <- function(api, dir = cred_dir()) {
  if (isTRUE(tryCatch(api$slack_state()$ok, error = function(e) FALSE))) return(invisible(TRUE))
  t <- auto_key_first("slack", dir)
  where <- auto_key_path("slack", dir)
  if (!nzchar(t)) { t <- Sys.getenv("SLACK_BOT_TOKEN", ""); if (nzchar(t)) where <- "SLACK_BOT_TOKEN" }
  if (!nzchar(t)) {
    app_log(sprintf("Slack: no key file in %s - looked for %s.", dir, paste(AUTO_KEY_FILES$slack, collapse = " or ")), tag = "Keys", level = "warn")
    auto_keys_set(api, "slack", "none", sprintf("No key file in %s (looked for %s).", dir, paste(AUTO_KEY_FILES$slack, collapse = " or ")))
    return(invisible(FALSE))
  }
  app_log(sprintf("Slack: checking the token from %s ...", where), tag = "Keys")
  r <- tryCatch(slack_test(t), error = function(e) list(ok = FALSE, error = conditionMessage(e)))
  if (isTRUE(r$ok)) {
    api$slack_set_session(t, r$info)
    app_log(sprintf("Slack: signed in from %s - team %s. (token not printed)", where, r$info$team %||% ""), tag = "Keys")
    auto_keys_set(api, "slack", "ok", sprintf("Signed in from %s (%s).", basename(where), r$info$team %||% "Slack"))
    tryCatch(api$slack_log_add("auth.test", "signed in automatically from the keys folder"), error = function(e) NULL)
    invisible(TRUE)
  } else {
    app_log(sprintf("Slack: the token in %s was refused - %s", where, r$error %||% ""), tag = "Keys", level = "error")
    auto_keys_set(api, "slack", "failed", sprintf("Slack refused the token: %s", r$error %||% "see the Slack tab"))
    invisible(FALSE)
  }
}

# ---------------------------------------------------------------- one service, once
# NOTE (the bug fixed on 18 Dec 2026, evening): this used to start with
#     if (auto_keys_state(api, which) %in% c("ok", "connecting")) return()
# while auto_keys_wire() set the state to "connecting" immediately BEFORE calling it. So it always saw its own
# "connecting" and returned without doing anything: nothing ever signed in and the sidebar said "connecting..."
# for ever. There is no state guard here any more - auto_keys_wire() decides what needs connecting, and each
# connector below returns early if its service is already signed in.
# ---------------------------------------------------------------- LinkedIn (posting as the company page)
# The credential was only ever read when the LinkedIn Post tab was opened, with a fixed file name, and it showed
# nowhere else - so a missing or differently named file looked like the tab was broken. It now reports like the
# others and the tab shares the same lookup (owner, 19 Dec 2026).
# There is nothing to "sign in" to: LinkedIn uses a bearer token. "ok" means the file holds a token and an
# organization id, and - when client_id and client_secret are there too - that LinkedIn accepted the token.
auto_keys_linkedin <- function(api, dir = cred_dir()) {
  file <- auto_key_path("linkedin", dir)
  if (!nzchar(file) || !file.exists(file)) {
    app_log(sprintf("LinkedIn: no credential file in %s - looked for %s. Posting to the company page stays off.",
                    dir, paste(AUTO_KEY_FILES$linkedin, collapse = " or ")), tag = "Keys", level = "warn")
    auto_keys_set(api, "linkedin", "none", sprintf("No %s in %s.", auto_key_name("linkedin"), dir))
    return(invisible(FALSE))
  }
  cred <- tryCatch(li_cred_read(), error = function(e) NULL)
  if (is.null(cred) || !li_ready(cred)) {
    miss <- c(if (!nzchar(cred$access_token %||% "")) "access_token",
              if (!nzchar(cred$organization_id %||% "")) "organization_id")
    app_log(sprintf("LinkedIn: %s is missing %s, so posting is off. See the \"How to set up\" panel in Communications > LinkedIn Post.",
                    basename(file), paste(miss, collapse = " and ")), tag = "Keys", level = "warn")
    auto_keys_set(api, "linkedin", "failed", sprintf("%s is missing %s.", basename(file), paste(miss, collapse = " and ")))
    return(invisible(FALSE))
  }
  page <- cred$page_name %||% ""
  who  <- if (nzchar(page)) sprintf("%s (%s)", page, li_author(cred)) else li_author(cred)
  msg <- tryCatch(li_check(cred), error = function(e) e)
  if (inherits(msg, "error")) {
    app_log(sprintf("LinkedIn: the token in %s was refused - %s", basename(file), conditionMessage(msg)),
            tag = "Keys", level = "error")
    auto_keys_set(api, "linkedin", "failed", sprintf("Token refused: %s", conditionMessage(msg)))
    return(invisible(FALSE))
  }
  app_log(sprintf("LinkedIn: ready to post as %s, from %s. %s (token not printed)", who, basename(file), msg), tag = "Keys")
  auto_keys_set(api, "linkedin", "ok", sprintf("Posts as %s.", who))
  invisible(TRUE)
}

auto_keys_connect <- function(api, which, dir = cred_dir()) {
  if (!nzchar(dir %||% "") || !dir.exists(dir)) {
    auto_keys_set(api, which, "none", sprintf("No keys folder to read (%s).", if (nzchar(dir %||% "")) dir else "none set"))
    return(invisible(NULL))
  }
  f <- switch(which, titan = auto_keys_titan, openai = auto_keys_openai, slack = auto_keys_slack,
              linkedin = auto_keys_linkedin, NULL)
  if (is.null(f)) return(invisible(NULL))
  tryCatch(f(api, dir), error = function(e) {
    app_log(sprintf("%s: the automatic sign-in stopped with an error - %s", AUTO_KEY_LABELS[[which]] %||% which, conditionMessage(e)),
            tag = "Keys", level = "error")
    auto_keys_set(api, which, "failed", conditionMessage(e))
  })
  invisible(NULL)
}

# ---------------------------------------------------------------- start-up: read only, connect nothing
# BigQuery and Claude are connected by cred_startup(). Everything else waits for its tab group (owner, 18 Dec).
auto_keys_startup <- function(api) {
  dir <- tryCatch(cred_dir(), error = function(e) "")
  if (!nzchar(dir) || !dir.exists(dir)) {
    app_log(sprintf("No keys folder to read: %s", if (nzchar(dir)) dir else "(none set)"), tag = "Keys", level = "warn")
    for (w in names(AUTO_KEY_LABELS)) auto_keys_set(api, w, "none", "No keys folder.")
    return(invisible(NULL))
  }
  for (w in names(AUTO_KEY_LABELS)) {
    p <- auto_key_path(w, dir)
    if (nzchar(p)) {
      auto_keys_set(api, w, "idle", sprintf("%s found. Connects when you open %s.", basename(p), auto_keys_needed_in(w)))
      app_log(sprintf("%s: using %s. It signs in when you open %s.", AUTO_KEY_LABELS[[w]], p, auto_keys_needed_in(w)), tag = "Keys")
    } else {
      auto_keys_set(api, w, "none", sprintf("No key file in %s (looked for %s).", dir, paste(AUTO_KEY_FILES[[w]], collapse = " or ")))
      app_log(sprintf("%s: no key file in %s - looked for %s. It stays signed out.",
                      AUTO_KEY_LABELS[[w]], dir, paste(AUTO_KEY_FILES[[w]], collapse = " or ")), tag = "Keys", level = "warn")
    }
  }
  kv <- tryCatch(auto_keys_extra(dir), error = function(e) NULL)
  if (length(kv))
    app_log(sprintf("%s found with: %s - no part of this app signs in with a token and secret, so it is read but not used. (values not printed)",
                    auto_key_name("titan2"), paste(names(kv), collapse = ", ")), tag = "Keys")
  invisible(NULL)
}

# ---------------------------------------------------------------- connect when a tab group is opened
# Mirrors the on-demand table loading in R/utils_tables.R: the status is shown first, the page is flushed, and only
# then does the blocking sign-in run - so the sidebar says "connecting..." instead of the app appearing to freeze.
auto_keys_wire <- function(api, session, layout) {
  sec_group <- list()
  for (g in layout$groups) for (s in g$sections) sec_group[[s$id]] <- g$id

  shiny::observeEvent(session$input$sidebar_menu, {
    gid <- sec_group[[session$input$sidebar_menu]]
    if (is.null(gid)) return()
    want <- AUTO_KEY_GROUPS[[gid]]
    if (is.null(want)) return()
    # Already connected, or connecting right now: nothing to do. One that FAILED is tried again the next time the
    # group is opened, so fixing the file in the keys folder and coming back is enough - no restart needed.
    want <- want[vapply(want, function(w) !auto_keys_state(api, w) %in% c("ok", "connecting"), TRUE)]
    # No key file for it: say so and stop. It must never sit on "connecting" when there is nothing to connect
    # with (owner, 18 Dec 2026). A file put there later is picked up the next time this group is opened.
    gone <- want[vapply(want, function(w) !nzchar(auto_key_path(w, cred_dir())), TRUE)]
    for (w in gone) {
      auto_keys_set(api, w, "none", sprintf("No key file in %s (looked for %s).", cred_dir(), paste(AUTO_KEY_FILES[[w]], collapse = " or ")))
      app_log(sprintf("%s: nothing to connect with - no key file in %s (looked for %s).", AUTO_KEY_LABELS[[w]],
                      cred_dir(), paste(AUTO_KEY_FILES[[w]], collapse = " or ")), tag = "Keys", level = "warn")
    }
    want <- setdiff(want, gone)
    if (!length(want)) return()
    for (w in want) auto_keys_set(api, w, "connecting", "connecting...")
    app_log(sprintf("Tab group '%s' opened: connecting %s.", gid, paste(unname(AUTO_KEY_LABELS[want]), collapse = ", ")), tag = "Keys")
    session$onFlushed(function() {
      shiny::withReactiveDomain(session, shiny::isolate({
        for (w in want) auto_keys_connect(api, w)
      }))
    }, once = TRUE)
  }, ignoreNULL = TRUE, ignoreInit = FALSE)
  invisible(NULL)
}
