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

test_that("neutral site uses its own venue, not the home arena", {
  b <- bos()
  neutral <- b[b$is_neutral_site, ]
  expect_equal(neutral$City, "Mexico City")
  # Arena CDMX coordinates from the neutral-venue table.
  expect_equal(neutral$Latitude, 19.4956)
  expect_false(is.na(neutral$Distance))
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

test_that("Contract B: density, opponent advantage and altitude are emitted", {
  feats <- compute_travel_features(parse_schedule_cdn(fixture_path))
  b <- feats[feats$team_tricode == "BOS" & feats$Phase == "RS", ]
  # Density windows include this game (feature dictionary 5.6).
  expect_true(all(b$games_in_prev_7d_incl >= 1L))
  expect_true(all(b$games_in_prev_14d_incl >= b$games_in_prev_7d_incl))
  expect_equal(b$is_back_to_back, !is.na(b$Rest) & b$Rest == 0)
  # Opponent rows are exact negatives where both sides have history.
  key <- paste(feats$game_id_nba, feats$team_tricode)
  opp <- feats[match(paste(feats$game_id_nba, feats$opponent_tricode), key), ]
  both <- !is.na(feats$rest_advantage_days) & !is.na(opp$rest_advantage_days)
  expect_true(any(both))
  expect_equal(feats$rest_advantage_days[both],
               -opp$rest_advantage_days[both])
  expect_true(all(is.na(feats$rest_advantage_reason[both])))
  # Altitude: Denver is the only home venue >= 1500 m; SLC is below;
  # Mexico City neutral site is 2240 m and flags high altitude.
  venues <- nba_venues()
  expect_equal(venues$team_tricode[venues$venue_elevation_m >= 1500], "DEN")
  expect_lt(venues$venue_elevation_m[venues$team_tricode == "UTA"], 1500)
  neutral <- b[b$is_neutral_site, ]
  expect_equal(neutral$venue_elevation_m, 2240)
  expect_true(neutral$is_high_altitude_venue)
  den <- feats[feats$City == "Denver" & !feats$is_neutral_site, ]
  expect_true(all(den$is_high_altitude_venue))
  # Cumulative travel is NA, never a partial sum, while the opener's
  # missing leg is inside the window.
  expect_true(is.na(b$cumulative_travel_km_7d[1]))
})

test_that("played games carry score_for/against, margin and result", {
  sched <- parse_schedule_cdn(testthat::test_path(
    "fixtures", "scheduleLeagueV2_fixture.json"))
  feats <- compute_travel_features(sched)
  played <- feats[!is.na(feats$`W/L`), ]
  expect_true(nrow(played) > 0)
  expect_true(all(!is.na(played$score_for)))
  expect_true(all(played$margin ==
                    played$score_for - played$score_against))
  expect_true(all(grepl("^[WL] [0-9]+-[0-9]+$", played$result)))
  expect_true(all((played$margin > 0) == (played$`W/L` == "W")))
  unplayed <- feats[is.na(feats$`W/L`), ]
  if (nrow(unplayed)) {
    expect_true(all(is.na(unplayed$score_for)))
    expect_true(all(is.na(unplayed$result)))
  }
})
