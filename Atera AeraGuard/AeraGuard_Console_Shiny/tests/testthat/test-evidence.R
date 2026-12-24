# Evidence chain: R and the phone produce the same hashes.

test_that("a pack exported by the phone verifies here", {
  it <- read_evidence_pack(paste(readLines("fixtures_phone_pack.json", warn = FALSE), collapse = "\n"))
  expect_length(it, 3)
  expect_true(verify_chain(it)$ok)
  # Re-chaining the same fields here gives the phone's hashes exactly.
  prev <- GENESIS_HASH
  for (x in it) {
    y <- chain_evidence(prev, x$id, x$time, x$track, x$sensor, x$cls, x$confidence, x$lat, x$lon)
    expect_identical(y$hash, x$hash); prev <- y$hash
  }
})

test_that("an edit, a removal or a reorder breaks the chain", {
  it <- read_evidence_pack(paste(readLines("fixtures_phone_pack.json", warn = FALSE), collapse = "\n"))
  e <- it; e[[2]]$track <- "T9"; c1 <- verify_chain(e); expect_false(c1$ok); expect_equal(c1$first_bad, 2)
  expect_false(verify_chain(it[-2])$ok)
  expect_false(verify_chain(it[c(1, 3, 2)])$ok)
})

test_that("a pack exported here reads back and verifies", {
  prev <- GENESIS_HASH; items <- list()
  for (i in 1:5) { x <- chain_evidence(prev, paste0("E", i), as.POSIXct("2027-03-01 10:00:00", tz = "UTC") + i, "T1", "cam1", "multirotor", 0.9, 50.8, -1.83); items[[i]] <- x; prev <- x$hash }
  back <- read_evidence_pack(as.character(evidence_pack_json("Hurn", items, TRUE)))
  expect_true(verify_chain(back)$ok)
})

test_that("Dart number format", {
  expect_equal(dart_num(52), "52.0"); expect_equal(dart_num(0.9), "0.9"); expect_equal(dart_num(-1.8319416), "-1.8319416"); expect_equal(dart_num(1e-7), "1e-7")
})
