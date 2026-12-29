# Atera GitHub Workspace (v2.0.0)

A desktop app for working with the **new** GitHub account on a laptop that already has another Git account. It opens from a desktop icon, so RStudio isn't needed. It never changes the other account.

## Layout

The layout is the same as Atera Operations Hub: **main groups** in the sidebar, **sections** under each group, and **tabs** inside each page. Connection lights sit at the bottom of the sidebar.

| Group | Section | Tabs |
|---|---|---|
| **Start Here** | Start Here | A checklist of what is set up, plus tiles to every section |
| **Connections (API)** | GitHub account | Account & key (identity, SSH key, connection test), Other account (protected) |
| | BigQuery | Connection (key from your keys folder, project, limit), Explore & query (datasets, tables, free previews, SQL editor) |
| | Claude Code | Sign-in & usage (Claude Code on the web; optional Claude Code on this computer) |
| **Code** | Workspace | Repositories (folder and status table), Get or create (clone, new repository) |
| | Commit & push | Status, fetch, pull, commit, push, history, fix remote |
| | Editor & Claude Code | File list, code editor (syntax highlighting, Ctrl+S, search), Ask Claude Code |
| **Skills & Plugins** | Skills & Plugins | Find, Assessment, Approved list, Link to a project, Sources & settings |
| **System** | Activity & about | Activity log, What's new |

## Claude Code with your Claude account, not an API key

- **On the web (default, nothing to install).** "Ask Claude Code" opens `claude.ai/code` with your request and the repository already filled in. The session uses your Claude plan.
  - Before it opens, the app warns you if changes aren't committed or pushed, because the cloud session works on what is on GitHub.
  - A very long request goes on your clipboard.
- **On this computer (optional).** If Claude Code is installed and signed in with your Claude account, the app runs it in the repository and shows its progress live. You choose "Plan only" or "Edit files".
  - The app removes `ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN` and the cloud-provider switches from Claude Code's environment, because they would override the account sign-in.
  - It never uses bare mode.
  - Git inside the session uses the new account's isolated settings.
  - If Claude Code reports that it is using an API key, the output shows a warning.
- **Signing in.** Connections > Claude Code shows the sign-in status (`claude auth status`) and has a "Sign in with my Claude account" button that opens the browser sign-in.

## BigQuery

- **Keys.** The key stays in your keys folder (default `C:/111_SecA/_q_api`).
  - The app stores only its path. It never copies the key or shows its contents.
  - It refuses a key inside the code workspace.
- **Read-only by default.** Statements that change data need the "Allow changes" tick.
- **Cost control.** Each query is estimated first with a free dry run. It's stopped if it would read more than your limit (default 1 GB) and is sent with `maximumBytesBilled`.
- **Previews.** Table previews use `tabledata.list`, which BigQuery doesn't charge for.
- **Results.** Up to 1,000 rows show on screen, with a CSV download.

## Push safety (new in 2.0)

A push is blocked if the commits being pushed contain a private key, a Google service-account key, an Anthropic or GitHub token, or an AWS or Slack key. This adds to the existing checks for identity, remote and commit email.

## How it keeps the two accounts apart

The app follows Option 3 (folder-based separation), but it does **not edit** `~/.gitconfig` or `~/.ssh/config`. Instead:

- **Its own files.** The app keeps everything in `C:\Users\<you>\.atera-github\`:
  - `settings.json`
  - `ssh_config`, used with `ssh -F`, so your `~/.ssh/config` is not read
  - `known_hosts`, which pins GitHub's published Ed25519 host key
  - `gitconfig`, used as `GIT_CONFIG_GLOBAL`, so your `~/.gitconfig` is not read or written
  - `app.log` and `backups\`
- **Environment for every git command:**
  - `GIT_CONFIG_GLOBAL` points to the app's own config.
  - `GIT_SSH_COMMAND` runs Git's own ssh with `-F <app ssh_config>`. That config uses only the new key (`IdentitiesOnly yes`, `IdentityAgent none`), so keys in the ssh-agent are never offered.
  - `GIT_CONFIG_NOSYSTEM=1` and `GIT_CONFIG_COUNT=0` mean system-wide settings and settings injected through environment variables are ignored. That includes the Git Credential Manager and URL rewrites.
  - `GIT_TERMINAL_PROMPT=0` and `GCM_INTERACTIVE=never` mean no login window can pop up with the other account's saved password.
- **SSH only.** HTTPS addresses are converted to `git@github.com:owner/repo.git`, and HTTPS remotes are refused for fetch, pull and push.
- **Push is blocked unless all of these hold:**
  1. "Test connection" confirmed the key logs in as the new username.
  2. The remote is a GitHub SSH address.
  3. The repository is set to the new account.
  4. No commits waiting to be pushed were made with another email.
- **Settings stay with the repository.** Repositories the app clones or creates get settings in `.git/config` only: `user.name`, `user.email` and `core.sshCommand` pointing at the app's `ssh_config`. If you later open them in a terminal or VS Code, they still use the new account. Folders outside the workspace use your other account exactly as before.
- **New key file only.** The key is created as a new file, `~/.ssh/id_ed25519_atera`. The app refuses to overwrite any existing key or to use the standard names (`id_ed25519`, `id_rsa`, `id_ecdsa`).
- **Token not stored.** The optional GitHub token is never saved. The app checks it belongs to the new username before creating anything.

## Skills & plugins recommender (new in 1.1)

### Where candidates come from
- **Anthropic's official repositories:**
  - `anthropics/claude-plugins-official`, the official plugin directory. It holds Anthropic's own plugins and third-party plugins pinned to an exact commit.
  - `anthropics/skills`.
- **Your team's approved list.** Kept in the `claude-config` repository under `registry/approved.json` and `APPROVED.md`, if that repository is in your workspace.
- **Extra trusted marketplaces.** Add them under Sources & settings.
- **skills.sh discovery (optional).** These candidates are always marked "unvetted".

### Evidence used (all free, no GitHub API, no GitHub token)
| Evidence | Source |
|---|---|
| The code itself | Downloaded from `codeload.github.com` at the exact commit and scanned on your computer. Snapshots are kept per commit. |
| Stars, forks, open issues, licence, OpenSSF Scorecard | `api.deps.dev` (Google Open Source Insights) |
| Security practices (OpenSSF checks) | `api.scorecard.dev`, used when deps.dev has no scorecard |
| Created, last change, archived, fork, committers, owner type | `repos.ecosyste.ms` (free; about 5,000 requests per hour per IP) |
| Install counts and partner audits | `skills.sh` public API, when it answers without a login |
| Real feedback | Your team's 1-5 ratings and notes, saved next to the approved list |

Answers are cached for 7 days (you can change this) to stay well inside every free limit.

### Safety scan (runs locally on the downloaded code)
- **Blocked (critical):**
  - downloading and running code in one step (`curl … | bash`, `iwr | iex`);
  - encoded or hidden commands;
  - throw-away hosting and exfiltration channels (surge.sh, pastebin, ngrok, Discord or Telegram webhooks, raw IP addresses);
  - start-up persistence;
  - reading password stores, browser data, wallets or keys **and** sending data over the network in the same file.
- **High:**
  - hooks that run commands automatically;
  - binaries;
  - obfuscated or minified code;
  - collecting all environment variables;
  - deleting files broadly;
  - mentions of secret files.
- **Medium:**
  - network calls;
  - base64 decoding;
  - remote or unpinned MCP servers;
  - skills that pre-approve unrestricted shell;
  - instructions that try to hide actions from the user;
  - bundled `node_modules`.
- **Fewer false alarms.** Comment lines are ignored. In human-facing docs (README) and in tests, a critical pattern is reported as high rather than blocked.

### Anti-manipulation checks
These were added because of the December 2026 skills.sh incident, in which thousands of fake skills reached its top lists, many with passing audits.
- **Possible impersonation:** a skill with the same or a very similar name to a trusted one, but from a different repository.
- **Young repository:** younger than 30 days (high) or 90 days (medium).
- **Inflated installs:** thousands of installs on a repository only days old, or with almost no stars.
- **Low weight on popularity:** installs and stars count for only 3% of the score. skills.sh audits are shown but never used to approve.
- **Changed since approval:** a new commit must be reviewed again. The app lists exactly which files changed.

### Scores and verdict
- **Overall score weights:** safety 30%, trust 20%, fit 17%, activity 13%, security practices 12%, team rating 5%, popularity 3%.
- **Every point is explained** in "Why these scores".
- **Verdicts:**
  - *Blocked*: any critical finding. It can't be approved.
  - *Needs review*.
  - *Approved*: same commit as approved.
  - *Changed since approval*.
  - *Rejected*.
- **Fit** is offline keyword matching (BM25) with your chosen areas.
- **Optional Claude re-rank:** Claude can judge fit for the top 15. This is off by default, uses your API key held in memory only, and costs a few cents per search.

### Linking to Claude Code
- **Approved skills** are copied, at the reviewed commit, into `<repo>/.claude/skills/<name>/`.
- **Approved plugins** are added to `<repo>/.claude/settings.json`:
  - `enabledPlugins` gets `"name@marketplace": true`;
  - `extraKnownMarketplaces` gets an entry, except for the official marketplace, which doesn't need one.
  - Your other settings are kept.
- **Record of links:** `.claude/atera-skills.lock.json` records what was linked, from which commit, and who approved it.
- **Commit and push:** the change is committed with the new account. Push it from "3. Work on a repository".
- **Unlink** removes exactly what the app added.
- **Plugins follow their marketplace.** Use "Check for updates" to see changes since approval.

## Install (Windows)

See `INSTRUCTIONS_WINDOWS.txt`. In short:

1. Install R and Git for Windows.
2. Unzip this folder.
3. Double-click `CREATE_DESKTOP_SHORTCUT.bat` once.
4. Use the **Atera GitHub** icon from then on.

## First use

1. **1. Account:** enter your name, the new account's email and its GitHub username, then press **Save**.
   - For the email, use the new account's `...@users.noreply.github.com` address, from GitHub > Settings > Emails.
2. Press **Create a new key**, then **Copy public key**.
3. Press **Open GitHub > New SSH key**. Make sure the browser is signed in as the **new** account, paste the key and save.
4. Press **Test connection**. It must say "Connected as <new username>".
   - If it names the other account, pushing stays blocked.
5. **2. Workspace:** choose the folder for the new account's code.
6. **4. Get or create:** clone or create repositories, then use **3. Work on a repository** day to day.

## Undo

- Delete `C:\Users\<you>\.atera-github\` and `~/.ssh/id_ed25519_atera` (and its `.pub` file).
- Remove the key from the new GitHub account.
- Nothing else on the laptop was changed.

## Files

```
app.R                       the Shiny app (UI + server)
R/engine.R                  isolated git/ssh engine (all safety rules live here)
start_app.R                 hidden start used by the icon (port 7731, 127.0.0.1 only)
Open Atera GitHub.bat       open without the icon
CREATE_DESKTOP_SHORTCUT.bat one-time setup
launcher/*.ps1, *.ico       Windows launcher (same pattern as the thesis app)
install_packages.R          installs shiny, bslib, processx, jsonlite, httr, shinyFiles, fs
R/shell.R                   sidebar groups, section pages, connection lights
R/bigquery.R, bigquery_ui.R BigQuery engine (REST API) and screens
R/claude_code.R             Claude Code (web link, local run with the Claude account)
R/editor_ui.R               code editor and Claude Code screens
www/                        theme (css), scripts (js), Ace editor (BSD licence), logo
R/skills.R                  recommender engine (catalogue, evidence, scan, scores, register, linking)
R/skills_ui.R               "5. Skills & plugins" tab
tests/test_engine.R         end-to-end test against a local SSH server that imitates GitHub
tests/test_bigquery_claude.R BigQuery and Claude Code tests (recorded answers, stand-in claude program)
tests/test_skills.R         recommender tests with recorded data (no network needed)
```

## Testing that was done

- **Version 2.0 tests.**
  - BigQuery and Claude Code: 35 passed, using recorded BigQuery answers and a stand-in `claude` program. They cover:
    - key handling, with no contents exposed;
    - previews, estimates, the cost cap and read-only blocking;
    - checking that an API key never reaches Claude Code;
    - the web link format.
  - Engine: 33 passed, including the secret check before a push.
  - Click-through of every new screen in a browser, with no errors.
- **Engine tests (31 passed in 1.0).** These ran against a local SSH server that answers like GitHub, plus a fake "other account" with its own `~/.gitconfig`, `~/.ssh/config`, key and credential helper. They cover:
  - creating the key and refusing to overwrite one;
  - telling the new account from the other one when testing the connection;
  - converting addresses;
  - clone, commit and push, with the commit arriving under the new identity;
  - the push blockers;
  - plain `git push` from a terminal in a managed repository still using the new account;
  - the other account's files byte-for-byte unchanged afterwards;
  - the global email still being the other account's.
- **Recommender tests (50 passed),** using a fake official directory, a genuine third-party plugin and a malicious look-alike skill with 48,000 fake installs, plus recorded answers from the services. They cover:
  - catalogue parsing and commit pinning;
  - fit ranking and the skills.sh login wall;
  - the malicious skill being blocked for five separate reasons;
  - the genuine plugin passing, with its hook reported;
  - approving, rejecting and rating;
  - linking and unlinking a skill and plugins without damaging existing settings;
  - commits made by the new identity;
  - detecting a change since approval, down to the exact file.
- **Calibration on the real repositories.** The scanner ran on the real `anthropics/skills` and `anthropics/claude-plugins-official` (77 Anthropic items): no false "Blocked" verdicts.
- **UI click-through in a browser.** Ran Test connection, workspace table, commit, push, clone validation, creating a local repository and the Activity log, with no browser errors.
- **Not tested here.** These need a Windows machine: the `.ps1` launcher, the Windows paths and a real GitHub connection. The live deps.dev, scorecard.dev, ecosyste.ms and skills.sh services were blocked from the build environment, so their answers were tested from their published formats. They will be called for real on your laptop.
