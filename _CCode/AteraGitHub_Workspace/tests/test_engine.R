# End-to-end test of the isolation engine against a local SSH server that imitates GitHub.
# Needs (set by the test harness): ATERA_TEST_SSH_HOST/PORT, ATERA_TEST_KNOWN_HOSTS, HOME = fake home,
# ATERA_TEST_AUTH = authorized_keys file of the fake server, ATERA_TEST_BARE = bare repo path on the server.
source("R/engine.R")
ok <- 0; fail <- 0
check <- function(label, cond) { if (isTRUE(cond)) { ok <<- ok + 1; cat("PASS", label, "\n") } else { fail <<- fail + 1; cat("FAIL", label, "\n") } }
register <- function(pub, user) cat(sprintf('command="/srv/gh/wrap.sh %s",no-pty %s\n', user, readLines(pub)), file = Sys.getenv("ATERA_TEST_AUTH"), append = TRUE)

home <- user_home()
before <- fingerprint_files()
check("fake other-account files exist", all(file.exists(file.path(home, c(".gitconfig", ".ssh/config", ".ssh/id_ed25519")))))

s <- default_settings(); s$name <- "Atera Bot"; s$email <- "new@atera.test"; s$gh_user <- "atera-new"
check("settings valid", length(settings_problems(s)) == 0)
check("bad email rejected", length(settings_problems(modifyList(s, list(email = "x")))) == 1)
save_settings(s)
check("ssh_config written in app folder only", file.exists(state_file("ssh_config")) && grepl("IdentitiesOnly yes", paste(readLines(state_file("ssh_config")), collapse = "\n")))

create_key(s)
check("new key created", key_status(s)$private && key_status(s)$public)
check("refuses to overwrite existing key", inherits(try(create_key(s), silent = TRUE), "try-error"))
check("refuses standard key name", inherits(try(create_key(modifyList(s, list(key_path = file.path(home, ".ssh", "id_ed25519")))), silent = TRUE), "try-error"))

t0 <- test_identity(s)
check("unregistered key -> not ok, permission hint", !t0$ok && grepl("does not recognise", t0$msg))
register(paste0(s$key_path, ".pub"), "atera-new")
register(file.path(home, ".ssh", "id_ed25519.pub"), "old-user")
t1 <- test_identity(s)
check("identity = atera-new", t1$ok && t1$user == "atera-new")
t2 <- test_identity(modifyList(s, list(key_path = file.path(home, ".ssh", "id_ed25519"))))
check("old key detected as other account (DANGER)", !t2$ok && t2$user == "old-user" && grepl("DANGER", t2$msg))

# remotes
check("owner/repo -> ssh", normalize_remote("atera-analytics/website") == "git@github.com:atera-analytics/website.git")
check("https -> ssh", normalize_remote("https://github.com/a-b/c.d.git") == "git@github.com:a-b/c.d.git")
check("alias -> ssh", normalize_remote("git@github-atera:org/x") == "git@github.com:org/x.git")
check("gitlab rejected", is.na(normalize_remote("https://gitlab.com/a/b")))
check("https remote not safe", !is_safe_remote("https://github.com/a/b.git"))

# clone / commit / push
ws <- file.path(home, "atera-build"); dir.create(ws)
url <- paste0("git@github.com:", Sys.getenv("ATERA_TEST_BARE"))
r <- git(c("clone", url, file.path(ws, "demo")), wd = ws)
check("clone over isolated ssh", r$ok)
repo <- file.path(ws, "demo")
apply_repo_settings(repo, s)
i <- repo_info(repo, s)
check("repo identity ok", i$identity_ok)
check("repo listed", repo %in% list_repos(ws))
check("inside workspace", inside_workspace(repo, ws) && !inside_workspace(home, ws))
writeLines("hello", file.path(repo, "a.txt"))
invisible(git(c("add", "-A"), wd = repo)); r <- git(c("commit", "-m", "first"), wd = repo)
check("commit", r$ok)
check("no push blockers when verified", length(push_blockers(repo_info(repo, s), s, "atera-new")) == 0)
check("push blocked when not verified", length(push_blockers(repo_info(repo, s), s, NULL)) == 1)
check("push blocked when verified as other user", length(push_blockers(repo_info(repo, s), s, "old-user")) == 1)
r <- git(c("push", "-u", "origin", "HEAD"), wd = repo)
check("push", r$ok)
srv <- system2("git", c("--git-dir", Sys.getenv("ATERA_TEST_BARE"), "log", shQuote("--format=%an <%ae>"), "-1"), stdout = TRUE)
check("server sees NEW identity", identical(srv, "Atera Bot <new@atera.test>"))

# commit by the other identity waiting to push -> blocked
invisible(git(c("-c", "user.email=old@other.test", "commit", "--allow-empty", "-m", "oops"), wd = repo))
check("foreign-email commit blocks push", any(grepl("another email", push_blockers(repo_info(repo, s), s, "atera-new"))))

# a service-account key committed by mistake -> push blocked
writeLines('{"type": "service_account", "private_key": "-----BEGIN PRIVATE KEY-----\\nMIIE\\n"}', file.path(repo, "sa.json"))
invisible(git(c("add", "-A"), wd = repo)); invisible(git(c("commit", "-m", "oops key"), wd = repo))
check("committed key blocks push", any(grepl("private key or token", push_blockers(repo_info(repo, s), s, "atera-new"))))
invisible(git(c("reset", "-q", "--hard", "HEAD~1"), wd = repo))
check("after removing it, no secret warning", !any(grepl("private key or token", push_blockers(repo_info(repo, s), s, "atera-new"))))

# repo also works OUTSIDE the app (plain git, normal env, e.g. a terminal)
writeLines("b", file.path(repo, "b.txt"))
out <- system(sprintf("cd '%s' && git reset -q --hard HEAD~1 && git add -A && git commit -qm terminal && git push -q 2>&1; echo EXIT=$?", repo), intern = TRUE)
check("plain git in that repo still pushes as new account", any(grepl("EXIT=0", out)))
srv <- system2("git", c("--git-dir", Sys.getenv("ATERA_TEST_BARE"), "log", "--format=%ae", "-1"), stdout = TRUE)
check("terminal commit used new email", identical(srv, "new@atera.test"))

after <- fingerprint_files(before$file)
check("OTHER account files unchanged (gitconfig, ssh config, keys, known_hosts)", identical(before$md5, after$md5) && identical(before$exists, after$exists))
check("global email still the other one", other_account_identity() == "old@other.test")

b <- backup_global_files(); check("backup copies files", b$n >= 2)
cat(sprintf("\n%d passed, %d failed\n", ok, fail)); quit(status = fail > 0)
