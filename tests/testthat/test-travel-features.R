fixture_path <- testthat::test_path("fixtures",
                                    "scheduleLeagueV2_fixture.json")

bos <- function() {
  feats <- compute_travel_features(parse_schedule_cdn(fixture_path))
  feats[feats$team_tricode == "BOS" & feats$Phase == "RS", ]
}

test_that("sentinels are gone: opener Rest NA, B2B Rest 0, unplayed W/L NA", {
  b <- bos()
  expect_true(is.na(b$Rest[1]))
  expect_equal(b$rest_reason[1], "no_previous_game")
  expect_equal(b$Rest[2], 0)             # Oct 20 -> Oct 21 venue dates*
  expect_false(any(b$Rest == 15, na.rm = TRUE))
  expect_equal(b$`W/L`[1], "L")
  expect_true(all(is.na(b$`W/L`[-1])))
  expect_false(any(b$`W/L` == "-", na.rm = TRUE))
})

test_that("venue-to-venue distance and DST-aware tz shift", {
  b <- bos()
  # New York -> Boston leg is short; Boston -> Denver is long.
  expect_lt(b$Distance[2], 300)
  expect_gt(b$Distance[3], 1500)
  # Denver (MDT, UTC-6 in late Oct) -> Phoenix (MST, UTC-7): -1.
  expect_equal(b$`Shift (hrs)`[4], -1)
  expect_equal(b$`Direction (E/W)`[4], "West")
})

test_that("neutral site does not borrow the home arena", {
  b <- bos()
  neutral <- b[b$is_neutral_site, ]
  expect_equal(neutral$City, "Mexico City")
  expect_true(is.na(neutral$Latitude))
  expect_true(is.na(neutral$Distance))
})

test_that("utc_offset_hours honours DST; Phoenix does not observe it", {
  jan <- as.POSIXct("2027-01-15 12:00:00", tz = "UTC")
  jul <- as.POSIXct("2027-07-15 12:00:00", tz = "UTC")
  expect_equal(utc_offset_hours("America/Denver", jan), -7)
  expect_equal(utc_offset_hours("America/Denver", jul), -6)
  expect_equal(utc_offset_hours("America/Phoenix", jan), -7)
  expect_equal(utc_offset_hours("America/Phoenix", jul), -7)
  expect_error(utc_offset_hours("US/Pacific-New", jan), "Unknown IANA")
})

test_that("density flags agree with the schedule and keep NA W/L", {
  feats <- compute_travel_features(parse_schedule_cdn(fixture_path))
  dens <- nba_density(feats)
  b <- dens[dens$Team == "Boston Celtics" & dens$Phase == "RS", ]
  expect_equal(b$`B2B-1st`[1], "Yes")
  expect_equal(b$`B2B-2nd`[2], "Yes")
  expect_true(all(is.na(b$`W/L`[-1])))
  expect_true("game_id_nba" %in% names(dens))
})

test_that("hoopR absence is an informative error, not a silent fallback", {
  skip_if(requireNamespace("hoopR", quietly = TRUE),
          "hoopR installed; absence path not testable")
  expect_error(load_schedule_history(2020), "hoopR")
  expect_error(load_player_game_logs_history(2020), "hoopR")
})
