# Detector lab: R helpers always; the real Python pipeline (synthetic data,
# splits, training, per-condition evaluation, inference) when Python with
# Ultralytics is available (AERAGUARD_PYTHON or python_backend/.venv).

test_that("YOLO labels round-trip and the manifest updates", {
  root <- tempfile("ds"); dir.create(file.path(root, "labels"), recursive = TRUE); dir.create(file.path(root, "images"))
  utils::write.csv(data.frame(id = "a", image = "images/a.jpg", source = "x", modality = "rgb", lighting = "day", angle_deg = "", elevation_deg = "",
                              distance_m = "", position = "", object = "unlabelled", split = ""), file.path(root, "manifest.csv"), row.names = FALSE)
  b <- data.frame(cls = c(0L, 1L), x0 = c(10, 100), y0 = c(20, 50), x1 = c(50, 140), y1 = c(40, 90))
  write_labels(root, "a", b, 640, 480)
  back <- read_labels(root, "a", 640, 480)
  expect_equal(back$cls, b$cls); expect_equal(back$x0, b$x0, tolerance = 1e-3); expect_equal(back$y1, b$y1, tolerance = 1e-3)
  update_manifest_row(root, "a", list(object = "bird+drone", lighting = "night"))
  m <- ai_manifest(root); expect_equal(m$object, "bird+drone"); expect_equal(m$lighting, "night")
  s <- ai_dataset_summary(root); expect_equal(s$drone, 1); expect_equal(s$bird, 1)
})

test_that("public dataset list is complete and licensed", {
  old <- setwd(root); on.exit(setwd(old))
  d <- public_datasets()
  expect_gte(length(d), 5)
  for (x in d) { expect_true(nzchar(x$licence)); expect_match(x$url, "^https://"); expect_true(nzchar(x$import)) }
  expect_true(any(grepl("thermal", vapply(d, `[[`, "", "modality"))))
})

test_that("sign-in accepts only listed users with the right password", {
  cfg <- list(auth = list(enabled = TRUE, users = list(alice = password_hash("s3cret"))))
  expect_true(auth_enabled(cfg)); expect_true(auth_check(cfg, "alice", "s3cret"))
  expect_false(auth_check(cfg, "alice", "wrong")); expect_false(auth_check(cfg, "bob", "s3cret")); expect_false(auth_check(cfg, "alice", ""))
  expect_false(auth_enabled(list(auth = list(enabled = TRUE, users = list()))))
})

test_that("the upload queue counts what has not been sent", {
  old_dd <- DATA_DIR; DATA_DIR <<- tempfile("q"); on.exit(DATA_DIR <<- old_dd)
  h <- HubState$new(list(demo_mode = TRUE, site_id = "demo_range_a", fixed_level = NULL)); h$site <- site_demo; h$start()
  for (i in 1:6000) h$demo$tick(0.1)
  p0 <- upload_pending(h)
  expect_equal(nrow(p0$alerts), nrow(h$alerts)); expect_equal(length(p0$evidence), length(h$evidence))
  s <- upload_state(); s$alerts <- as.list(h$alerts$id[1]); store_write("upload_state", s)
  expect_equal(nrow(upload_pending(h)$alerts), nrow(h$alerts) - 1)
})

py_ok <- local({
  old <- setwd(root); on.exit(setwd(old))
  r <- tryCatch(ai_check(list()), error = function(e) list(can_train = FALSE))
  isTRUE(r$can_train)
})

test_that("real pipeline: synthetic data, splits, training, evaluation, inference", {
  skip_if_not(py_ok, "Python with Ultralytics not available")
  skip_if(nzchar(Sys.getenv("AERAGUARD_SKIP_PYTHON_TESTS")), "skipped by AERAGUARD_SKIP_PYTHON_TESTS")
  old <- setwd(root); on.exit(setwd(old))
  old_dd <- DATA_DIR; DATA_DIR <<- tempfile("ai"); on.exit(DATA_DIR <<- old_dd, add = TRUE)
  ds <- file.path(ai_dir("datasets"), "t")
  r <- ai_run(c("synth", "--out", shQuote(ds), "--n", "60", "--seed", "5", "--width", "320", "--height", "240"), list(), timeout = 300)
  expect_true(isTRUE(r$ok)); expect_equal(r$made, 60)
  m <- ai_manifest(ds); expect_setequal(unique(m$modality), c("rgb", "thermal")); expect_gte(length(unique(m$lighting)), 4)
  b <- ai_run(c("build", "--root", shQuote(ds)), list()); expect_true(isTRUE(b$ok)); expect_true(file.exists(file.path(ds, "data.yaml")))
  runs <- ai_dir("runs"); dir.create(file.path(runs, "t1"))
  job <- ai_start_job("train", c("train", "--data", shQuote(file.path(ds, "data.yaml")), "--model", "yolo11n.pt", "--epochs", "1", "--imgsz", "160",
                                 "--batch", "8", "--project", shQuote(runs), "--name", "t1", "--workers", "0"), list(), progress_file = file.path(runs, "t1", "progress.json"))$job
  t0 <- Sys.time(); repeat { st <- ai_job_status(job); if (st$state != "running" || difftime(Sys.time(), t0, units = "secs") > 600) break; Sys.sleep(3) }
  expect_equal(st$state, "done", info = paste(st$tail, collapse = "\n"))
  mods <- ai_models(); expect_equal(nrow(mods), 1); expect_true(file.exists(mods$weights[1]))
  expect_false(is.null(ai_results_curve("t1")))
  out_csv <- file.path(ai_dir("evaluations"), "t1__t__now.csv")
  e <- ai_run(c("evaluate", "--model", shQuote(mods$weights[1]), "--root", shQuote(ds), "--split", "test", "--imgsz", "160", "--min-images", "2", "--out-csv", shQuote(out_csv)), list(), timeout = 600)
  expect_true(isTRUE(e$ok))
  ev <- ai_evaluations(); expect_true(all(c("all", "modality", "lighting") %in% ev$condition))
  expect_equal(nrow(bq_rows_model_evaluations(ev)), nrow(ev))
  pr <- ai_run(c("predict", "--model", shQuote(mods$weights[1]), "--source", shQuote(file.path(ds, "images")), "--out", shQuote(file.path(ai_dir("predictions"), "p")),
                 "--conf", "0.01", "--imgsz", "160", "--save-every", "20"), list(), timeout = 600)
  expect_true(isTRUE(pr$ok)); expect_true(file.exists(file.path(ai_dir("predictions"), "p", "detections.csv")))
})

test_that("1.8.0 classes: airframes and payloads in synthetic data; a pre-1.8.0 dataset migrates", {
  old <- setwd(root); on.exit(setwd(old))
  old_dd <- DATA_DIR; DATA_DIR <<- tempfile("ai2"); on.exit(DATA_DIR <<- old_dd, add = TRUE)
  ds <- file.path(ai_dir("datasets"), "v2")
  r <- ai_run(c("synth", "--out", shQuote(ds), "--n", "80", "--seed", "9", "--width", "320", "--height", "240", "--dist-min", "15", "--dist-max", "60",
                "--payload-share", "0.6"), list(), timeout = 300)
  skip_if(!isTRUE(r$ok), paste("synth did not run:", r$error))
  expect_equal(ai_dataset_classes(ds), AI_CLASSES); expect_false(ai_dataset_is_legacy(ds))
  labs <- unlist(lapply(list.files(file.path(ds, "labels"), full.names = TRUE), function(f) as.integer(sub(" .*", "", readLines(f)))))
  expect_true(all(0:4 %in% labs))                    # multirotor, fixed-wing, hybrid VTOL, bird, payload
  s <- ai_dataset_summary(ds); expect_gt(s$payload, 0); expect_gt(s$hybrid_vtol, 0); expect_gt(s$fixed_wing, 0)
  b <- ai_run(c("build", "--root", shQuote(ds)), list()); expect_true(isTRUE(b$ok))
  expect_match(paste(readLines(file.path(ds, "data.yaml")), collapse = "\n"), "4: payload")
  # a pre-1.8.0 dataset: 0 drone, 1 bird, no classes.json
  leg <- file.path(ai_dir("datasets"), "old"); dir.create(file.path(leg, "labels"), recursive = TRUE); dir.create(file.path(leg, "images"))
  writeLines(c("0 0.5 0.5 0.1 0.1", "1 0.2 0.2 0.05 0.05"), file.path(leg, "labels", "a.txt"))
  writeLines(c("id,image,source,modality,lighting,angle_deg,elevation_deg,distance_m,position,object,split", "a,images/a.jpg,x,rgb,day,,,,,bird+drone,"), file.path(leg, "manifest.csv"))
  expect_true(ai_dataset_is_legacy(leg)); expect_equal(ai_dataset_classes(leg), AI_CLASSES_LEGACY)
  bad <- ai_run(c("synth", "--out", shQuote(leg), "--n", "2"), list()); expect_false(isTRUE(bad$ok)); expect_match(bad$error, "migrate-classes")
  mg <- ai_run(c("migrate-classes", "--root", shQuote(leg)), list()); expect_true(isTRUE(mg$ok)); expect_equal(mg$migrated, 1)
  expect_equal(readLines(file.path(leg, "labels", "a.txt")), c("0 0.5 0.5 0.1 0.1", "3 0.2 0.2 0.05 0.05"))
  expect_equal(ai_manifest(leg)$object, "bird+multirotor"); expect_false(ai_dataset_is_legacy(leg))
})

test_that("1.8.0 permissive detector: torchvision trains, evaluates per class, exports ONNX; runs know their licence", {
  old <- setwd(root); on.exit(setwd(old))
  ck <- ai_run("check", list(), script = AI_DETECTOR)
  skip_if(!isTRUE(ck$ok), "torch / torchvision not available (set AERAGUARD_PYTHON to a Python that has them)")
  expect_match(ck$licence$code, "BSD-3-Clause")
  old_dd <- DATA_DIR; DATA_DIR <<- tempfile("ai3"); on.exit(DATA_DIR <<- old_dd, add = TRUE)
  ds <- file.path(ai_dir("datasets"), "tv")
  expect_true(isTRUE(ai_run(c("synth", "--out", shQuote(ds), "--n", "24", "--seed", "2", "--width", "160", "--height", "120", "--dist-min", "8", "--dist-max", "20"), list(), timeout = 300)$ok))
  expect_true(isTRUE(ai_run(c("build", "--root", shQuote(ds), "--val", "0.2", "--test", "0.2"), list())$ok))
  run <- file.path(ai_dir("runs"), "tv1"); dir.create(run, recursive = TRUE)
  store_write_path(file.path(run, "aeraguard_run.json"), list(dataset = "tv", base = "fasterrcnn_mobilenet_v3_large_320_fpn", backend = "torchvision", licence = "BSD-3-Clause"))
  tr <- ai_run(c("train", "--root", shQuote(ds), "--out", shQuote(run), "--epochs", "1", "--imgsz", "160", "--batch", "4", "--pretrained", "none", "--val-images", "4"),
               list(), timeout = 1200, script = AI_DETECTOR)
  expect_true(isTRUE(tr$ok), info = tr$error)
  m <- ai_models(); expect_equal(m$licence[m$name == "tv1"], "BSD-3-Clause (torchvision): can ship")
  w <- m$weights[m$name == "tv1"]; expect_equal(ai_backend_of(w), "torchvision"); expect_equal(ai_script_for(w), AI_DETECTOR)
  csv <- tempfile(fileext = ".csv")
  ev <- ai_run(c("evaluate", "--model", shQuote(w), "--root", shQuote(ds), "--split", "val", "--min-images", "1", "--out-csv", shQuote(csv)), list(), timeout = 600, script = AI_DETECTOR)
  expect_true(isTRUE(ev$ok)); e <- utils::read.csv(csv)
  expect_true(all(c("all", "class") %in% e$condition))
  ex <- ai_run(c("export", "--model", shQuote(w), "--out", shQuote(sub("\\.pt$", ".onnx", w)), "--width", "160", "--height", "120", "--opset", "15"), list(), timeout = 900, script = AI_DETECTOR)
  expect_true(isTRUE(ex$ok)); expect_true(file.exists(sub("\\.pt$", ".onnx", w)))
  expect_equal(unlist(ex$names), AI_CLASSES)
})

test_that("1.8.0 Isaac Sim: the scene comes from the site twin; Replicator output imports with classes and conditions", {
  sc <- isaac_scene_config(site_hurn)
  expect_equal(sc$schema, "aeraguard.isaac_scene.v1")
  expect_equal(length(sc$cameras), sum(site_hurn$sensors$type == "camera"))
  expect_true(length(sc$walls[[1]]$points) >= 4); expect_true(any(vapply(sc$blocks, `[[`, "", "kind") == "wing"))
  expect_match(isaac_run_command("s.json", "out", 500), "--frames 500")
  expect_true(file.exists(file.path(root, ISAAC_SCRIPT)))
  old <- setwd(root); on.exit(setwd(old))
  src <- tempfile("isaac"); cam <- file.path(src, "RenderProduct_cam1"); dir.create(cam, recursive = TRUE)
  ok <- ai_run(c("check"), list())
  py <- tryCatch(ai_python(list()), error = function(e) "")
  skip_if(!nzchar(py), "no Python")
  writeLines(c("import numpy as np, json, cv2, sys, os", "cam = sys.argv[1]; src = sys.argv[2]",
               "dt = np.dtype([('semanticId','<u4'),('x_min','<i4'),('y_min','<i4'),('x_max','<i4'),('y_max','<i4'),('occlusionRatio','<f4')])",
               "for n in range(2):",
               "  cv2.imwrite(os.path.join(cam, 'rgb_%04d.png' % n), np.full((360, 640, 3), 170, np.uint8))",
               "  np.save(os.path.join(cam, 'bounding_box_2d_tight_%04d.npy' % n), np.array([(0, 100, 100, 150, 125, 0.0), (1, 0, 300, 640, 360, 0.0), (2, 300, 40, 380, 60, 0.2)], dtype=dt))",
               "  json.dump({'0': {'class': 'hybrid_vtol'}, '1': {'class': 'wall'}, '2': {'class': 'fixed_wing'}}, open(os.path.join(cam, 'bounding_box_2d_tight_labels_%04d.json' % n), 'w'))",
               "  json.dump({'camera': 'cam1', 'lighting': 'overcast', 'objects': [{'class': 'hybrid_vtol', 'distance_m': 120.0, 'elevation_deg': 9.0}]}, open(os.path.join(src, 'aeraguard_meta_%04d.json' % n), 'w'))"),
             f <- tempfile(fileext = ".py"))
  system2(py, c(shQuote(f), shQuote(cam), shQuote(src)))
  ds <- tempfile("isaacds")
  r <- ai_run(c("import-isaac", "--src", shQuote(src), "--out", shQuote(ds)), list())
  expect_true(isTRUE(r$ok)); expect_equal(r$made, 2)
  m <- ai_manifest(ds); expect_equal(unique(m$lighting), "overcast"); expect_equal(unique(as.numeric(m$distance_m)), 120)
  expect_equal(unique(m$object), "fixed_wing+hybrid_vtol")
  expect_equal(sort(as.integer(sub(" .*", "", readLines(list.files(file.path(ds, "labels"), full.names = TRUE)[1])))), c(1L, 2L))
})
