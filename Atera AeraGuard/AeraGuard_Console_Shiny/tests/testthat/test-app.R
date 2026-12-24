# Registry, UI and module servers (skipped without the UI packages).

test_that("registry: every module has a file with _ui and _server", {
  ml <- ModuleLoader$new(file.path(root, "modules/_module_registry.yml"))
  mods <- ml$get_enabled_modules()
  expect_equal(unique(vapply(mods, function(m) m$manifest$group, "")), c("overview", "jetson", "plan", "m1", "ai", "lab", "m2", "m3", "m4", "project", "connections", "quest"))
  expect_equal(length(mods), 68)
  for (m in mods) {
    f <- file.path(root, "modules", paste0(m$manifest$id, ".R"))
    expect_true(file.exists(f), info = m$manifest$id)
    src <- paste(readLines(f), collapse = "\n")
    expect_match(src, paste0(m$manifest$id, "_ui <- function"), info = m$manifest$id)
    expect_match(src, paste0(m$manifest$id, "_server <- function"), info = m$manifest$id)
  }
})

test_that("the whole app builds and every module server runs", {
  skip_if_not(have_ui, "UI packages not installed")
  old <- setwd(root); on.exit(setwd(old))
  Sys.setenv(AERAGUARD_DATA_DIR = tempfile("agtest"))
  suppressMessages(source("global.R"))
  ml <- ModuleLoader$new("modules/_module_registry.yml"); ml$source_modules(verbose = FALSE)
  expect_gt(nchar(as.character(create_ui(ml))), 50000)
  for (i in 1:4) { HUB$demo$t0 <- HUB$demo$t0 - 30; HUB$pump() }
  for (m in ml$get_enabled_modules()) {
    id <- m$manifest$id
    outs <- unique(gsub("^.*output\\$([A-Za-z0-9_]+).*$", "\\1", grep("output\\$[A-Za-z0-9_]+ <-", readLines(file.path("modules", paste0(id, ".R"))), value = TRUE)))
    shiny::testServer(get(paste0(id, "_server")), args = list(api_manager = create_api_manager(HUB, CONSOLE_CONFIG)), {
      session$flushReact()
      for (o in outs) expect_error(tryCatch(output[[o]], shiny.silent.error = function(e) NULL), NA, info = paste(id, o))
    })
  }
})

test_that("interactions: plan, answers, brief, checklist, alerts", {
  skip_if_not(have_ui, "UI packages not installed")
  old <- setwd(root); on.exit(setwd(old))
  if (!exists("HUB")) { Sys.setenv(AERAGUARD_DATA_DIR = tempfile("agtest")); suppressMessages(source("global.R")) }
  for (f in c("equipment", "qinetiq_answers", "brief_check", "gate", "alerts")) source(file.path("modules", paste0(f, ".R")))
  am <- create_api_manager(HUB, CONSOLE_CONFIG)
  shiny::testServer(equipment_server, args = list(api_manager = am), {
    session$setInputs(non_rf = "acoustic"); session$setInputs(non_rf = "radar"); expect_equal(length(kit_summary(am$plan$items)$rf_emitters), 1)
    session$setInputs(non_rf = "acoustic"); expect_equal(length(kit_summary(am$plan$items)$rf_emitters), 0)
  })
  shiny::testServer(qinetiq_answers_server, args = list(api_manager = am), {
    session$setInputs(personnel = 3, extra = FALSE, install = 6, packdown = 2, days = 4, mains = TRUE, internet = FALSE, gnss = TRUE, own = FALSE,
                      sw = 3, sd = 3, mast = 2, smin = 30, smax = 150, standoff = 50, access = 50, window = "March 2027", save_cfg = 1)
    expect_match(plan_answers(am$plan)[["11"]], "^3 Atera Analytics staff on site\\. ")
    expect_match(plan_answers(am$plan)[["9"]], "about 6 hours")
  })
  shiny::testServer(brief_check_server, args = list(api_manager = am), {
    session$setInputs(set = list(row = 1, action = "evidenced", nonce = 1))
    expect_equal(am$plan$brief[["sapient"]], "evidenced")
  })
  shiny::testServer(gate_server, args = list(api_manager = am), {
    session$setInputs(cl_table_rows_selected = 1:2, cl_pass = 1)
    expect_equal(am$checklists$gate[[1]]$result, "pass"); expect_equal(am$checklists$gate[[3]]$result, "open")
  })
  for (i in 1:10) { HUB$demo$t0 <- HUB$demo$t0 - 30; HUB$pump() }
  skip_if(nrow(HUB$alerts) == 0, "no demo alert yet")
  shiny::testServer(alerts_server, args = list(api_manager = am), {
    session$setInputs(ack_all = 1)
    expect_equal(HUB$unacknowledged(), 0)
  })
})
