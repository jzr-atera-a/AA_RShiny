# tests/test_app.R - run from the app folder: Rscript tests/test_app.R
# Checks the plan, every study tab, every diagram and chart, the importer engine, search and the server.
suppressMessages(source("global.R"))
ok <- function(cond, msg) if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE)

# 1. the plan matches the official IMT04 table (hours and credits per semester)
pf <- plan_frame()
ok(nrow(pf) == 67, "67 course entries")
exp <- list(`0` = c(40, 0, 80, 30), `1` = c(22, 0, 50, 18.8), `2` = c(17, 3, 48, 18), `3` = c(18, 1, 48, 18), `4` = c(19, 2, 52, 19.5),
            `5` = c(16, 7, 52, 19.5), `6` = c(16, 5, 48, 18), `7` = c(17, 2, 48, 18), `8` = c(16, 9, 52, 19.5), `9` = c(17, 3, 48, 18))
for (s in names(exp)) { x <- pf[pf$sem == as.integer(s), ]; got <- c(sum(x$cl), sum(x$l), sum(x$u), sum(x$ca))
  ok(all(abs(got - exp[[s]]) < 1e-6), paste("totals of semester", s)) }
for (c0 in PLAN$courses) { ok(nzchar(c0$descripcion), paste("description of", c0$id)); ok(length(c0$temario) > 0, paste("syllabus of", c0$id))
  ok(all(c0$req_ids %in% names(PLAN$courses)), paste("prerequisites of", c0$id)) }

# 2. every course has study tabs; every visual renders
ok(all(names(PLAN$courses) %in% names(UNITS)), "every course has a units file")
nvis <- 0; ndg <- 0
for (cid in names(UNITS)) {
  u <- UNITS[[cid]]
  for (v in c(u$overview$visuals, unlist(lapply(u$tabs, function(t) t$visuals), recursive = FALSE))) {
    nvis <- nvis + 1
    if (v$type %in% DIAGRAM_TYPES) { r <- diagram_render(v); ok(r$ok, paste("diagram", v$title, "in", cid)); ndg <- ndg + 1 }
    else if (v$type %in% PLOTLY_TYPES) ok(inherits(build_chart(v), "plotly"), paste("chart", v$title, "in", cid))
    else ok(inherits(html_block(v), "shiny.tag"), paste("block", v$title, "in", cid))
  }
  for (t in u$tabs) ok(inherits(unit_page_ui(course(cid), t), "shiny.tag"), paste("tab", t$uid))
  ok(inherits(course_page_ui(course(cid)), "shiny.tag"), paste("course page", cid))
}
for (id in names(PLAN$courses)) ok(grepl("^<svg", seriation_svg(focus = id, depth = 3)), paste("seriation", id))
ok(grepl("^<svg", seriation_svg(all = TRUE, W = 1500)), "full seriation map")

# 3. importer: scan, assign by code and by name, extract, load
tmp <- file.path(tempdir(), "material_test"); dir.create(file.path(tmp, "MR00021 control"), recursive = TRUE); dir.create(file.path(tmp, "Ecuaciones diferenciales"))
writeLines(c("# PID", "Sintonia de controladores PID y lugar de las raices"), file.path(tmp, "MR00021 control", "notas.md"))
writeLines("Transformada de Laplace", file.path(tmp, "Ecuaciones diferenciales", "resumen.txt"))
old_dir <- MAT_DIR; MAT_DIR <- file.path(tempdir(), "material_out")
df <- mat_scan(tmp); ok(setequal(df$course, c("MR00021", "MA00841")), "files assigned by code and by name")
done <- mat_import(tmp, df); ok(setequal(done, c("MR00021", "MA00841")), "material written")
m <- load_material(MAT_DIR); ok(m$MR00021$topics[[which(vapply(m$MR00021$topics, function(t) grepl("PID", t$topic), TRUE))]]$hits > 0, "topic coverage")
MAT_DIR <- old_dir

# 4. search and server
s <- search_index(); ok(nrow(s) > 1000, "search index")
shiny::testServer(create_server(), { session$setInputs(nav_go = "MR00021"); session$setInputs(search_q = "laplace") })
ui <- create_ui(); ok(inherits(ui, "shiny.tag"), "UI builds")

cat(sprintf("All checks passed: %d courses, %d study tabs, %d visuals (%d diagrams), plan totals match IMT04, importer and search OK\n",
            length(PLAN$courses), sum(vapply(UNITS, function(u) length(u$tabs), 0L)), nvis, ndg))
