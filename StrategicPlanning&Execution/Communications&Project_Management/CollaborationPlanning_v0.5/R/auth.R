# R/auth.R - sign-in (VentureDeals style) and the Admin code lock
#
# Sign-in: the email must be in the "allowed_emails" tab of the Google Sheet (local CSV when the
# Sheet is not set up) and active. Five wrong attempts lock the form for five minutes.
# Every attempt, good or bad, is written to "login_log".
# People whose expires_on date has passed can no longer sign in.
# Optional second step (setting otp_mode): a 6-digit code emailed to the person, valid 10 minutes.
# Note: without the code this is an approved-email list, not a password. On shinyapps.io you can
# also turn on the host's own authentication for stronger protection.
#
# Admin lock: admins see the Admin group, but opening it asks for the admin code (CP_ADMIN_CODE,
# default 7818) unless the app is running on Windows (your own computer).

login_ui <- function(error = NULL, locked = FALSE, attempts_left = cfg$max_attempts, step = "email", email = "", info = NULL) {
  div(class = "gate",
    div(class = "gate-card",
      tags$img(src = "mark.png", class = "gate-logo", alt = ""),
      div(class = "eyebrow", "Restricted access"),
      h2(class = "gate-title", APP_NAME),
      if (identical(step, "code")) tagList(
        p(class = "muted", "We sent a 6-digit sign-in code to ", tags$b(email), ". It works for 10 minutes."),
        textInput("login_code", NULL, placeholder = "6-digit code", width = "100%"),
        div(class = "btn-row",
            actionButton("login_verify", "Continue", class = "btn-brand", icon = icon("right-to-bracket")),
            actionLink("login_restart", "Use another email")),
        if (!is.null(info)) note("info", info),
        tags$script(HTML("$(document).on('keyup', '#login_code', function(e){ if(e.key === 'Enter'){ $('#login_verify').click(); } });")))
      else tagList(
        p(class = "muted", APP_TAGLINE, tags$br(), "Enter your approved email address to continue."),
        textInput("login_email", NULL, placeholder = "you@company.com", width = "100%"),
        actionButton("login_submit", "Sign in", class = "btn-brand", icon = icon("right-to-bracket")),
        tags$script(HTML("$(document).on('keyup', '#login_email', function(e){ if(e.key === 'Enter'){ $('#login_submit').click(); } });"))),
      if (locked) note("bad", icon("lock"), " Too many attempts. Try again in 5 minutes.")
      else if (!is.null(error)) note("bad", error,
                                     if (attempts_left < cfg$max_attempts) span(class = "small muted", sprintf(" (%d attempt(s) left)", attempts_left))),
      p(class = "small muted mt", "Not on the list? Ask an administrator to add your email.")))
}

# One-time codes are kept in server memory only (never stored), keyed by session
.otp <- new.env(parent = emptyenv())

otp_required_for <- function(role) {
  mode <- get_settings()$otp_mode %||% "off"
  identical(mode, "everyone") || (identical(mode, "partners") && identical(role, "partner"))
}

auth_server <- function(input, output, session) {
  st <- reactiveValues(authed = FALSE, email = NULL, name = NULL, role = NULL, attempts = 0,
                       locked_until = NULL, error = NULL, step = "email", pending = NULL, info = NULL,
                       session_id = paste0("s_", format(Sys.time(), "%Y%m%d%H%M%S"), "_", sample(1000:9999, 1)))

  log_login <- function(email, success, detail = "") {
    tryCatch(store_append("login_log", data.frame(timestamp = now_ts(), email = email, success = as.character(success),
                                                  session_id = st$session_id, detail = detail, stringsAsFactors = FALSE),
                          user = email, log = FALSE),
             error = function(e) log_debug("[Auth] could not log sign-in: ", safe_error_text(e)))
  }

  fail <- function(msg, email, detail) {
    st$attempts <- st$attempts + 1
    st$error <- msg
    log_login(email, FALSE, detail)
    log_debug("[Auth] denied: ", email, " - ", detail, " (", st$attempts, "/", cfg$max_attempts, ")")
    if (st$attempts >= cfg$max_attempts) st$locked_until <- Sys.time() + cfg$lockout_secs
  }

  finish <- function(p) {
    st$authed <- TRUE; st$email <- p$email; st$name <- p$name; st$role <- p$role
    st$error <- NULL; st$step <- "email"; st$pending <- NULL; st$info <- NULL; st$attempts <- 0
    log_login(p$email, TRUE, paste(p$role, if (isTRUE(p$otp)) "with code" else ""))
    log_debug("[Auth] signed in: ", p$email, " (", p$role, ")")
  }

  locked_now <- function() {
    if (!is.null(st$locked_until) && Sys.time() < st$locked_until) {
      st$error <- paste("Locked until", format(st$locked_until, "%H:%M:%S")); return(TRUE)
    }
    if (!is.null(st$locked_until)) { st$locked_until <- NULL; st$attempts <- 0 }
    FALSE
  }

  observeEvent(input$login_submit, {
    if (locked_now()) return()
    email <- tolower(trimws(input$login_email %||% ""))
    if (!nzchar(email) || !grepl("@", email)) { st$error <- "Please enter a valid email address."; return() }
    rec <- user_record(email)
    if (is.null(rec) && !(email %in% cfg$admin_emails)) return(fail("This email is not on the approved list, or its access has ended.", email, "not approved"))
    p <- list(email = email,
              name = if (!is.null(rec) && nzchar(rec$name)) rec$name else sub("@.*", "", email),
              role = if (is_admin_email(email)) "admin" else (if (!is.null(rec) && nzchar(rec$role)) rec$role else "member"))
    if (!otp_required_for(p$role)) return(finish(p))
    code <- sprintf("%06d", sample(0:999999, 1))
    assign(st$session_id, list(code = code, email = email, until = Sys.time() + 600, tries = 0), envir = .otp)
    if (mail_ready()) {
      sent <- tryCatch({ send_email(email, paste(APP_NAME, "sign-in code"),
                                    paste0("Your sign-in code is ", code, ". It works for 10 minutes.\n\n",
                                           "If you did not try to sign in, you can ignore this email.")); TRUE },
                       error = function(e) { log_debug("[Auth] could not send code: ", safe_error_text(e)); FALSE })
      if (!sent) { st$error <- "We could not send the sign-in code. Ask an admin to check the email settings."; return() }
      st$info <- NULL
    } else if (store_mode_csv()) {
      log_debug("[Auth] TESTING MODE (no email set up): sign-in code for ", email, " is ", code)
      st$info <- "Testing mode: email is not set up, so the code is in Admin > Activity > Debug log."
    } else {
      # codes are switched on but email is not set up: don't lock everyone out, but record it
      log_debug("[Auth] warning: one-time codes are on but SMTP is not set up; signing in without a code")
      return(finish(p))
    }
    p$otp <- TRUE
    st$pending <- p; st$step <- "code"; st$error <- NULL
  })

  observeEvent(input$login_verify, {
    if (locked_now()) return()
    p <- st$pending; req(p)
    o <- if (exists(st$session_id, envir = .otp)) get(st$session_id, envir = .otp) else NULL
    if (is.null(o) || Sys.time() > o$until) {
      st$step <- "email"; st$pending <- NULL; st$error <- "The code has expired. Sign in again to get a new one."; return()
    }
    if (identical(trimws(input$login_code %||% ""), o$code)) {
      rm(list = st$session_id, envir = .otp); finish(p)
    } else {
      o$tries <- o$tries + 1; assign(st$session_id, o, envir = .otp)
      if (o$tries >= 5) { rm(list = st$session_id, envir = .otp); st$step <- "email"; st$pending <- NULL }
      fail("That code is not right.", p$email, "wrong one-time code")
    }
  })

  # ---- sign-in link from an email (?login=<token>&go=group/sub) ----
  observeEvent(session$clientData$url_search, {
    q <- parseQueryString(session$clientData$url_search %||% "")
    if (!nzchar(q$login %||% "") || isTRUE(st$authed)) return()
    if (locked_now()) return()
    r <- check_login_token(q$login)
    updateQueryString("?", mode = "replace", session = session)          # take the token out of the address bar
    if (!isTRUE(r$ok)) return(fail(r$msg, "link", "sign-in link refused"))
    email <- r$email; rec <- r$rec
    p <- list(email = email, name = if (!is.null(rec) && nzchar(rec$name)) rec$name else sub("@.*", "", email),
              role = if (is_admin_email(email)) "admin" else (if (!is.null(rec) && nzchar(rec$role)) rec$role else "member"))
    finish(p)
    st$go <- if (VALID_GO(q$go %||% r$go)) (q$go %||% r$go) else ""
  }, once = TRUE)

  observeEvent(input$login_restart, { st$step <- "email"; st$pending <- NULL; st$error <- NULL; st$info <- NULL })

  sign_out <- function() {
    st$authed <- FALSE; st$email <- NULL; st$role <- NULL; st$name <- NULL; st$step <- "email"
  }

  list(
    state = st,
    authed = reactive(isTRUE(st$authed)),
    email = reactive(st$email %||% ""),
    name = reactive(st$name %||% ""),
    role = reactive(st$role %||% "member"),
    is_admin = reactive(isTRUE(st$authed) && identical(st$role, "admin")),
    is_partner = reactive(isTRUE(st$authed) && identical(st$role, "partner")),
    locked = reactive(!is.null(st$locked_until) && Sys.time() < st$locked_until),
    attempts_left = reactive(max(0, cfg$max_attempts - st$attempts)),
    error = reactive(st$error),
    step = reactive(st$step),
    pending_email = reactive(st$pending$email %||% ""),
    info = reactive(st$info),
    sign_out = sign_out,
    go = reactive(st$go %||% ""), clear_go = function() st$go <- ""
  )
}

# ---- Admin code lock -----------------------------------------------------------------------
admin_code_needed <- function() !IS_WINDOWS

admin_lock_ui <- function(error = NULL, locked = FALSE) {
  div(class = "wrap",
    div(class = "lock-card",
      div(class = "eyebrow", "Admin"),
      h3(icon("lock"), " Enter the admin code"),
      p(class = "muted", "The settings hold API keys and storage details, so they need the admin code on the hosted app. ",
        "On a Windows computer running the app locally, no code is asked for."),
      passwordInput("admin_code", NULL, placeholder = "Admin code", width = "260px"),
      actionButton("admin_unlock", "Unlock settings", class = "btn-brand", icon = icon("unlock")),
      if (locked) note("bad", "Too many wrong codes. Try again in 5 minutes.")
      else if (!is.null(error)) note("bad", error),
      tags$script(HTML("$(document).on('keyup', '#admin_code', function(e){ if(e.key === 'Enter'){ $('#admin_unlock').click(); } });"))))
}

admin_lock_server <- function(input, auth) {
  st <- reactiveValues(unlocked = !admin_code_needed(), attempts = 0, locked_until = NULL, error = NULL)
  observeEvent(input$admin_unlock, {
    req(auth$is_admin())
    if (!is.null(st$locked_until) && Sys.time() < st$locked_until) {
      st$error <- paste("Locked until", format(st$locked_until, "%H:%M:%S")); return()
    }
    if (!is.null(st$locked_until)) { st$locked_until <- NULL; st$attempts <- 0 }
    if (identical(trimws(input$admin_code %||% ""), cfg$admin_code)) {
      st$unlocked <- TRUE; st$error <- NULL
      log_change(auth$email(), "unlock", "admin", "admin settings unlocked with code")
    } else {
      st$attempts <- st$attempts + 1
      st$error <- sprintf("Wrong code (%d of %d attempts).", st$attempts, cfg$max_attempts)
      log_change(auth$email(), "unlock-failed", "admin", "wrong admin code")
      if (st$attempts >= cfg$max_attempts) st$locked_until <- Sys.time() + cfg$lockout_secs
    }
  })
  # signing out locks the settings again
  observeEvent(auth$authed(), { if (!auth$authed()) st$unlocked <- !admin_code_needed() }, ignoreInit = TRUE)
  list(
    unlocked = reactive(isTRUE(auth$is_admin()) && isTRUE(st$unlocked)),
    locked = reactive(!is.null(st$locked_until) && Sys.time() < st$locked_until),
    error = reactive(st$error),
    lock = function() st$unlocked <- !admin_code_needed()
  )
}
