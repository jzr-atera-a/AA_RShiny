# R/utils_auth.R
# Optional sign-in. When auth is on, the console shows a sign-in panel and
# starts no module (so no data is sent to the browser) until a user from the
# list signs in. Passwords are stored only as SHA-256 hashes, in
# config/console_config.yml (auth.users) or $AERAGUARD_USERS ("name:hash,...").
# For use on the Atera network; put it behind HTTPS (e.g. a reverse proxy)
# if it is reachable from outside.

auth_users <- function(cfg) {
  u <- cfg$auth$users %||% list()
  env <- Sys.getenv("AERAGUARD_USERS", "")
  if (nzchar(env)) for (pair in strsplit(env, ",", fixed = TRUE)[[1]]) {
    kv <- strsplit(trimws(pair), ":", fixed = TRUE)[[1]]
    if (length(kv) == 2) u[[kv[1]]] <- kv[2]
  }
  u
}

auth_enabled <- function(cfg) {
  e <- Sys.getenv("AERAGUARD_AUTH", "")
  on <- if (nzchar(e)) tolower(e) %in% c("1", "true", "yes") else isTRUE(cfg$auth$enabled)
  on && length(auth_users(cfg)) > 0
}

password_hash <- function(p) digest::digest(p, algo = "sha256", serialize = FALSE)

auth_check <- function(cfg, user, password) {
  u <- auth_users(cfg)
  h <- u[[user %||% ""]]
  !is.null(h) && nzchar(password %||% "") && identical(tolower(h), password_hash(password))
}

auth_overlay_ui <- function() {
  div(id = "ag_login", style = "position:fixed;inset:0;z-index:5000;background:#F4F7F9;display:flex;align-items:center;justify-content:center;",
      div(style = "background:#fff;border:1px solid #E3E9EE;border-radius:12px;padding:28px 32px;width:340px;",
          h3("AeraGuard Console"), p(style = "color:#5B6B7A;", "Sign in to continue."),
          textInput("ag_user", "Name"), passwordInput("ag_pass", "Password"),
          actionButton("ag_login_btn", "Sign in", class = "btn-primary", width = "100%",
                       onclick = "var m=document.getElementById('ag_login_wait'); if (m) m.style.display='block';"),
          p(id = "ag_login_wait", style = "display:none;color:#5B6B7A;margin-top:8px;", "Checking, then opening the console (about 10 seconds)..."),
          uiOutput("ag_login_msg")))
}
