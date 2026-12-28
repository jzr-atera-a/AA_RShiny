# global.R — AgentForge Academy 2027
# AI agents and machine-learning systems, from fundamentals to a shipped capstone.
# Loads packages, the engines in R/, the content in content/, and pins the functions the app relies on.

if (!grepl("UTF-8", Sys.getlocale("LC_CTYPE"), ignore.case = TRUE))
  invisible(suppressWarnings(Sys.setlocale("LC_CTYPE", if (.Platform$OS.type == "windows") "English_United Kingdom.utf8" else "C.UTF-8")))

local({
  need <- c("shiny", "shinydashboard", "plotly", "jsonlite", "httr", "later")
  miss <- need[!vapply(need, requireNamespace, logical(1), quietly = TRUE)]
  if (length(miss)) stop("Please install the missing packages first:\n  install.packages(c(",
                         paste(sprintf('"%s"', miss), collapse = ", "), "))", call. = FALSE)
})
suppressPackageStartupMessages({ library(shiny); library(shinydashboard); library(plotly) })

# If other apps ran first in this R session, their packages may mask shiny/plotly functions (validate, layout, ...).
# Copy the exports we use into this app's environment so the app behaves the same whatever is attached.
.af_env <- environment()
for (.p in c("shiny", "shinydashboard", "plotly")) for (.n in getNamespaceExports(.p)) {
  .v <- tryCatch(getExportedValue(.p, .n), error = function(e) NULL)
  if (is.function(.v)) assign(.n, .v, envir = .af_env)
}
rm(.p, .n, .v)

APP_NAME    <- "AgentForge Academy"
APP_VERSION <- "1.1.0"
APP_DIR     <- normalizePath(".", mustWork = TRUE)
`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a

# Engines first (order matters: helpers, then things that use them), then content, then pages.
for (f in c("ui_kit.R", "refs.R", "flow.R", "runner.R", "store.R", "claude.R", "feedback.R",
            "viz_g1.R", "viz_g2.R", "viz_g3.R", "viz_g4.R", "viz_g5.R", "viz_g6.R", "viz_g7.R",
            "topic.R", "intro.R", "studio.R", "api_pages.R", "usecases.R", "viz_g10.R", "viz_g11.R", "viz_g12.R", "viz_g13.R", "viz_g14.R", "viz_aieng.R", "interview.R", "ml_engine.R", "mlcases.R", "nb_page.R", "progress_page.R"))
  source(file.path("R", f), local = .af_env, encoding = "UTF-8")

CONTENT <- list()
# Shiny/bslib draw tab-pane and tab-link ids from a small random range (e.g. 1000-9999). With ~60 tabsets in one UI,
# collisions become likely and a click on one subtab shows another page's pane. Replace the generator with a counter.
local({
  ctr <- 0L
  uniq <- function(min, max = NULL) { if (is.null(max)) { max <- min; min <- 0L }; ctr <<- ctr + 1L; as.integer(min + (ctr %% max(1L, as.integer(max - min)))) }
  for (pkg in c("shiny", "bslib")) { ns <- asNamespace(pkg)
    if (exists("p_randomInt", envir = ns, inherits = FALSE)) { unlockBinding("p_randomInt", ns); assign("p_randomInt", uniq, envir = ns); lockBinding("p_randomInt", ns) } }
})

.cfiles <- list.files("content", pattern = "^g[0-9].*\\.R$", full.names = TRUE)
.cfiles <- .cfiles[order(as.integer(sub("^g([0-9]+).*$", "\\1", basename(.cfiles))), basename(.cfiles))]   # g1..g10 in numeric order
for (f in .cfiles)
  source(f, local = .af_env, encoding = "UTF-8")

# The sidebar: six collapsible AI-agent families (each holding one or more main groups), then the machine-learning
# systems groups. Groups keep their ids, so progress, labs and saved data are unaffected by the regrouping.
SUPERS <- list(
  list(id = "s_models", title = "Model Foundations", fa = "microchip", groups = c("g1", "g4"),
       blurb = "The AI engineering stack, how LLMs work, and how to adapt, tune, distil and serve your own."),
  list(id = "s_agents", title = "Agent Design & Frameworks", fa = "robot", groups = c("g2", "g10"),
       blurb = "Agent loops, workflow patterns, planning, multi-agent systems and the frameworks that implement them."),
  list(id = "s_tools", title = "Tools, MCP & Memory", fa = "screwdriver-wrench", groups = c("g3"),
       blurb = "Tool contracts, MCP and A2A, retrieval and memory: what an agent can reach and remember."),
  list(id = "s_quality", title = "Evaluate, Ship & Secure", fa = "shield-halved", groups = c("g5", "g6"),
       blurb = "Evaluation and research judgment, observability, inference, reliability, cost, threat modelling and governance."),
  list(id = "s_apps", title = "Top 16 AI Use Cases", fa = "globe", groups = c("g9"),
       blurb = "The most adopted AI use cases worldwide and the data architectures they run on."),
  list(id = "s_build", title = "Studio & Capstone", fa = "flag-checkered", groups = c("g8", "g7"),
       blurb = "Connect Claude and BigQuery, generate designs, run the Notebook Builder, ship the capstone and rehearse interviews."))
ML_GROUPS <- c("g11", "g12", "g13", "g14")
TRACKS <- list(list(label = "AI AGENTS", supers = vapply(SUPERS, `[[`, "", "id")),
               list(label = "MACHINE LEARNING SYSTEMS", groups = ML_GROUPS))
names(SUPERS) <- vapply(SUPERS, `[[`, "", "id")
local({ placed <- c(unlist(lapply(SUPERS, `[[`, "groups")), ML_GROUPS)
  miss <- setdiff(names(CONTENT), placed); if (length(miss)) stop("Groups missing from the sidebar: ", paste(miss, collapse = ", "))
  extra <- setdiff(placed, names(CONTENT)); if (length(extra)) stop("Sidebar lists unknown groups: ", paste(extra, collapse = ", ")) })

# Flat look-ups used by the progress and feedback engines
ALL_TOPICS <- unlist(lapply(CONTENT, function(g) g$topics), recursive = FALSE)
names(ALL_TOPICS) <- vapply(ALL_TOPICS, function(t) t$id, "")
TOPIC_GROUP <- unlist(lapply(unname(CONTENT), function(g) setNames(rep(g$id, length(g$topics)), vapply(g$topics, function(t) t$id, ""))))
