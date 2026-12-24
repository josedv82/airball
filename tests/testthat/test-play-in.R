# Play-in games: ESPN scoreboard parsing and merging. Fixture is a
# real ESPN payload (2025-04-15, links trimmed): Atlanta at Orlando
# and Memphis at Golden State, both season.type 5.

play_in_fixture <- function() {
  jsonlite::fromJSON(
    testthat::test_path("fixtures",
                        "espn_scoreboard_play_in_2025-04-15.json"),
    simplifyVector = FALSE)
}

canonical_row <- function(id, phase, tipoff, home = "DEN",
                          away = "MIN", season = "2024-25") {
  data.frame(
    game_id_nba = NA_character_, game_id_espn = id, season = season,
    season_phase = phase,
    tipoff_utc = as.POSIXct(tipoff, tz = "UTC"),
    game_status = 3L, postponed = FALSE, is_neutral_site = FALSE,
    arena_name = "Ball Arena", arena_city = "Denver",
    arena_state = "CO", home_team = home, away_team = away,
    home_team_name = home, away_team_name = away,
    home_score = 100L, away_score = 90L,
    stringsAsFactors = FALSE)
}

test_that("ESPN play-in payload parses to canonical play_in rows", {
  rows <- parse_espn_play_in(play_in_fixture(), "2024-25")
  expect_equal(nrow(rows), 2L)
  expect_true(all(rows$season_phase == "play_in"))
  expect_equal(rows$home_team, c("ORL", "GSW"))
  expect_equal(rows$away_team, c("ATL", "MEM"))
  expect_equal(rows$arena_city, c("Orlando", "San Francisco"))
  expect_true(all(rows$game_status == 3L))
  expect_true(all(!is.na(rows$home_score)))
  expect_silent(validate_canonical_schedule(rows, source = "test"))
})

test_that("non play-in events on the date are ignored", {
  payload <- play_in_fixture()
  payload$events[[1]]$season$type <- 3L
  rows <- parse_espn_play_in(payload, "2024-25")
  expect_equal(nrow(rows), 1L)
  expect_equal(rows$home_team, "GSW")
})

test_that("window sits between regular season and playoffs", {
  sched <- rbind(
    canonical_row("1", "regular", "2025-04-13 19:00:00"),
    canonical_row("2", "playoffs", "2025-04-19 17:00:00"))
  expect_equal(
    play_in_window(sched, "2024-25", today = as.Date("2025-05-01")),
    seq(as.Date("2025-04-14"), as.Date("2025-04-18"), by = "day"))
  # Regular season not finished: nothing announced yet.
  expect_null(play_in_window(sched, "2024-25",
                             today = as.Date("2025-04-10")))
  # Before the play-in existed.
  expect_null(play_in_window(sched, "2018-19",
                             today = as.Date("2025-05-01")))
})

test_that("merge adds play-in rows and re-marks carried rows", {
  sched <- rbind(
    canonical_row("1", "regular", "2025-04-13 19:00:00"),
    canonical_row("401766458", "playoffs", "2025-04-15 23:30:00",
                  home = "ORL", away = "ATL"),
    canonical_row("2", "playoffs", "2025-04-19 17:00:00"))
  out <- add_play_in_games(
    sched,
    fetcher = function(date) play_in_fixture(),
    today = as.Date("2025-05-01"))
  pi <- out[out$season_phase == "play_in", ]
  expect_equal(nrow(pi), 2L)               # one re-marked, one added
  expect_equal(anyDuplicated(out$game_id_espn), 0L)
  expect_equal(attr(out, "provenance")$play_in_games[["2024-25"]], 2L)
})

test_that("fetch failure warns and keeps the schedule", {
  sched <- rbind(
    canonical_row("1", "regular", "2025-04-13 19:00:00"),
    canonical_row("2", "playoffs", "2025-04-19 17:00:00"))
  expect_warning(
    out <- add_play_in_games(
      sched, fetcher = function(date) stop("boom"),
      today = as.Date("2025-05-01")),
    "play-in fetch failed")
  expect_equal(nrow(out), 2L)
})

test_that("ESPN season_type 5 maps to play_in", {
  expect_equal(phase_from_espn_season_type(c(1, 2, 3, 5)),
               c("preseason", "regular", "playoffs", "play_in"))
})
