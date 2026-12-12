fixture_path <- testthat::test_path("fixtures",
                                    "scheduleLeagueV2_fixture.json")

test_that("parser preserves ids, tip-off, arena; unplayed scores are NA", {
  sched <- parse_schedule_cdn(fixture_path)
  expect_equal(nrow(sched), 6L)
  expect_true(all(grepl("^[0-9]{10}$", sched$game_id_nba)))
  expect_true(all(is.na(sched$game_id_espn)))
  expect_equal(attr(sched$tipoff_utc, "tzone"), "UTC")
  expect_equal(sched$season_phase[sched$game_id_nba == "0042600101"],
               "playoffs")
  played <- sched[sched$game_id_nba == "0022600001", ]
  expect_equal(played$home_score, 110L)
  unplayed <- sched[sched$game_status == 1L, ]
  expect_true(all(is.na(unplayed$home_score)))
  expect_true(any(sched$is_neutral_site))
})

test_that("denial HTML and schema drift fail loudly", {
  expect_error(airball:::parse_schedule_cdn_text(
    "<HTML><HEAD><TITLE>Access Denied</TITLE></HEAD></HTML>"),
    "not JSON")
  expect_error(parse_schedule_cdn(list(leagueSchedule = list())),
               "schema drift")
  drifted <- jsonlite::fromJSON(fixture_path, simplifyVector = FALSE)
  drifted$leagueSchedule$gameDates[[1]]$games[[1]]$gameId <- NULL
  expect_error(parse_schedule_cdn(drifted), "schema drift")
})

test_that("crosswalk fills both directions and never overwrites", {
  sched <- parse_schedule_cdn(fixture_path)
  sched$game_id_espn[1] <- "401000001"
  cw <- data.frame(game_id_espn = c("401000001", "401000002"),
                   game_id_nba = c("9999999999", sched$game_id_nba[2]))
  out <- apply_game_id_crosswalk(sched, cw)
  expect_equal(out$game_id_nba[1], sched$game_id_nba[1])  # not overwritten
  expect_equal(out$game_id_espn[2], "401000002")
  expect_true(is.na(out$game_id_espn[3]))  # unmatched stays NA
})
