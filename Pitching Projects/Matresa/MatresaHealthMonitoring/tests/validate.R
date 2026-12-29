# tests/validate.R — run from the app folder: Rscript tests/validate.R
# Checks every animated diagram, quiz, reference key and interactive tool in the v2 content groups,
# then builds the whole UI to catch rendering errors. Exits with status 1 on any problem.
suppressPackageStartupMessages({ library(shiny); library(shinydashboard); library(plotly); library(jsonlite); library(dplyr) })
`%||%` <- function(x, y) if (is.null(x)) y else x
for (f in c("R/utils_common.R", "R/utils_readiness.R", "R/utils_redaction.R", "R/utils_datascience.R", "R/utils_theme.R", "R/utils_measures.R",
            "R/utils_power.R", "R/utils_cohort.R", "R/utils_gantt.R", "R/utils_redaction_lab.R", "R/utils_model_lab.R",
            "R/flow.R", "R/mx_kit.R", "R/mx_refs.R", "R/mx_engine.R", "R/flows_app.R", "R/hm_flows.R", "R/utils_dataproc.R")) source(f)
for (f in sort(list.files("R", pattern = "^viz_mx_.*\\.R$", full.names = TRUE))) source(f)
for (f in sort(list.files("content", pattern = "\\.R$", full.names = TRUE))) source(f)

P <- character(0); add <- function(...) P <<- c(P, sprintf(...))
n_diag <- 0; n_steps <- 0; n_q <- 0; n_viz <- 0; ids <- character(0)
chk_flow <- function(spec, where) { n_diag <<- n_diag + 1; n_steps <<- n_steps + length(spec$steps); for (p in flow_check(spec)) add("%s: %s", where, p)
  if (!length(spec$steps)) add("%s: diagram has no steps", where) }
for (g in MX_GROUPS) {
  chk_flow(g$overview, paste(g$id, "overview"))
  for (k in g$refs %||% character(0)) if (is.na(mx_ref_text(k))) add("%s: unknown reference %s", g$id, k)
  for (t in g$topics) {
    ids <- c(ids, t$id); w <- paste(g$id, t$id)
    chk_flow(t$diagram, w); for (x in t$extra_diagrams %||% list()) chk_flow(x, paste(w, "extra"))
    if (!is.null(t$learn$visual)) chk_flow(t$learn$visual, paste(w, "learn visual"))
    for (i in seq_along(t$quiz)) { q <- t$quiz[[i]]; n_q <- n_q + 1
      if (!(q$answer %in% seq_along(q$options))) add("%s quiz %d: answer %s out of range", w, i, q$answer)
      if (!nzchar(q$why %||% "")) add("%s quiz %d: no explanation", w, i) }
    if (length(t$quiz) < 4) add("%s: fewer than 4 quiz questions", w)
    for (v in t$viz %||% character(0)) { n_viz <- n_viz + 1; if (is.null(MX_VIZ[[v]])) add("%s: missing tool %s", w, v) }
    for (k in t$refs %||% character(0)) if (is.na(mx_ref_text(k))) add("%s: unknown reference %s", w, k)
    if (!length(t$refs)) add("%s: no references", w)
  }
}
for (nm in names(HM_FLOWS)) chk_flow(HM_FLOWS[[nm]], paste("health monitor", nm))
for (nm in names(APP_FLOWS)) chk_flow(APP_FLOWS[[nm]], paste("module diagram", nm))
# every app_flow_block() key used in a module exists
for (f in list.files("modules", pattern = "ui\\.R$", recursive = TRUE, full.names = TRUE)) {
  k <- regmatches(readLines(f, warn = FALSE), gregexpr('app_flow_block\\("([a-z_0-9]+)"', readLines(f, warn = FALSE)))
  for (x in unlist(k)) { key <- sub('app_flow_block\\("([a-z_0-9]+)"', "\\1", x); if (is.null(APP_FLOWS[[key]])) add("%s uses unknown diagram %s", f, key) } }
# Data Processing Lab: the synthetic extract must reproduce D1's linkage figures, and the fixes must clear them
r0 <- dp_run(dp_make_extract()); r1 <- dp_run(dp_make_extract(names(DP_FIXES)))
lk0 <- setNames(r0$linkage$`Orphaned %`, r0$linkage$Relationship)
for (k in c("Tracked symptoms", "Ticked symptoms", "Pregnancy Questionnaire answers")) {
  want <- as.numeric(sub("%", "", DS_D1_LINKAGE$pct[DS_D1_LINKAGE$table == k])); if (abs(lk0[[k]] - want) > 1.5) add("lab: %s orphaned %.1f%%, D1 says %s%%", k, lk0[[k]], want) }
if (r0$followup$consented != 0) add("lab: consent should be absent before HC-06 is fixed")
if (any(r1$linkage$Orphaned > 0)) add("lab: LK-07 fix left orphaned rows")
if (sum(r1$profile$`Placeholder dates`) != 0) add("lab: FD-17 fix left placeholder dates")
if (nrow(dp_scan(dp_make_extract(plant_identifier = TRUE))) == 0) add("lab: planted identifier was not detected")
if (nrow(dp_scan(dp_make_extract())) != 0) add("lab: clean synthetic extract should have no identifier hits")
if (!identical(dp_mask(c(0, 1, 4, 5, 12)), c("0", "<5", "<5", "5", "12"))) add("lab: small-count masking is wrong")
sc <- dp_score_phq4('{"having_little_interest_or_pleasure_in_doing_things":"a","feeling_down_depressed_or_hopeless":"x","feeling_nervous_anxious_or_on_edge":"a","not_being_able_to_stop_or_control_worrying":"a"}',
                    '[{"Value":"a","Label":"Not at all"},{"Value":"b","Label":"Several days"},{"Value":"c","Label":"More than half the days"},{"Value":"d","Label":"Nearly every day"}]')
if (isTRUE(sc$ok)) add("lab: PHQ-4 scoring must fail closed on an unknown code")
# no stale pre-D1 wearable figure anywhere in the app's own text
for (f in c(list.files("R", full.names = TRUE), list.files("content", full.names = TRUE), list.files("modules", pattern = "\\.R$", recursive = TRUE, full.names = TRUE)))
  if (any(grepl("83% of|roughly 83%|83% from one", readLines(f, warn = FALSE)))) add("%s still quotes the pre-D1 '83%%' wearable figure", f)
if (any(duplicated(ids))) add("duplicate topic ids: %s", paste(ids[duplicated(ids)], collapse = ", "))
used <- unlist(lapply(MX_GROUPS, function(g) lapply(g$topics, `[[`, "viz")))
for (v in setdiff(names(MX_VIZ), used)) add("tool %s is defined but not used", v)

# Build every page's UI
for (g in MX_GROUPS) { tryCatch(invisible(as.character(mx_intro_ui(g))), error = function(e) add("%s intro UI: %s", g$id, conditionMessage(e)))
  for (t in g$topics) tryCatch(invisible(as.character(mx_topic_ui(t, g))), error = function(e) add("%s UI: %s", t$id, conditionMessage(e))) }

cat(sprintf("Module diagrams: %d | ", length(APP_FLOWS) + length(HM_FLOWS))); cat(sprintf("Groups: %d | topics: %d | diagrams: %d | animated steps: %d | quiz questions: %d | tools used: %d (defined %d) | references: %d\n",
            length(MX_GROUPS), length(ids), n_diag, n_steps, n_q, n_viz, length(MX_VIZ), length(MX_REFS)))
if (length(P)) { cat("PROBLEMS:\n", paste0(" - ", P, collapse = "\n"), "\n"); quit(status = 1) } else cat("All checks passed.\n")
