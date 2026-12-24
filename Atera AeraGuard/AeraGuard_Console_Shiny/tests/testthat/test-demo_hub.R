# The demo hub on both sites: tracks, alerts after crossings, intact evidence chain, ground truth.

run_demo <- function(site, minutes = 10, seed = 3) {
  msgs <- list()
  d <- DemoHub$new(site, seed = seed, on_message = function(m) msgs[[length(msgs) + 1]] <<- m)
  for (i in seq_len(minutes * 600)) d$tick(0.1)
  list(hub = d, msgs = msgs)
}

for (s in list(site_demo, site_hurn)) local({
  site <- s
  test_that(paste("ten simulated minutes on", site$name), {
    r <- run_demo(site)
    types <- vapply(r$msgs, `[[`, "", "type")
    snaps <- r$msgs[types == "snapshot"]
    expect_true(any(vapply(snaps, function(m) nrow(m$tracks) > 0, TRUE)))
    alerts <- r$msgs[types == "alert"]
    expect_gt(length(alerts), 0)
    for (a in alerts) expect_gte(as.numeric(a$alert$sent_at) - as.numeric(a$alert$crossed_at), 0)
    ev <- lapply(r$msgs[types == "evidence"], `[[`, "item")
    expect_true(verify_chain(ev)$ok)
    expect_gt(nrow(r$hub$flush_truth()), 0)
  })
})

test_that("HubState keeps alerts, acks and history from the demo hub", {
  h <- HubState$new(list(demo_mode = TRUE, site_id = "demo_range_a", fixed_level = NULL))
  h$site <- site_demo; h$start()
  for (i in 1:6000) h$demo$tick(0.1)
  expect_gt(nrow(h$alerts), 0); expect_gt(nrow(h$history), 0)
  h$acknowledge(h$alerts$id[1], "tester")
  expect_equal(h$alerts$ack_by[1], "tester"); expect_lt(h$unacknowledged(), nrow(h$alerts))
  m <- compute_metrics(h$site, h$history, h$truth(), h$alerts)
  expect_true(m$has_truth); expect_gt(m$pd_overall, 0)
})
