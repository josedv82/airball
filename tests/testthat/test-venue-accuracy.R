# Venue/date accuracy: neutral sites, relocated/historic home
# arenas, the bubble, the NBA Cup final and All-Star weekend.
# Regression tests for the 2026-12-24 audit of 2018-19..2026-27,
# where 281 games had no coordinates/time zone and a UTC-fallback
# Date that was a day late for evening tip-offs.

canonical_game <- function(home, away, tipoff, city, arena,
                           season = "2026-27", phase = "regular",
                           neutral = FALSE, home_score = NA_integer_,
                           away_score = NA_integer_,
                           postponed = FALSE, espn_id = "401999999") {
  data.frame(
    game_id_nba = NA_character_, game_id_espn = espn_id,
    season = season, season_phase = phase,
    tipoff_utc = as.POSIXct(tipoff, tz = "UTC"),
    game_status = if (is.na(home_score)) 1L else 3L,
    postponed = postponed, is_neutral_site = neutral,
    arena_name = arena, arena_city = city, arena_state = NA_character_,
    home_team = home, away_team = away,
    home_team_name = home, away_team_name = away,
    home_score = home_score, away_score = away_score,
    stringsAsFactors = FALSE)
}

test_that("Austin showcase games have a location and the local date", {
  # Spurs-Houston, Moody Center, 23 Oct 2026 20:30 CDT = 24 Oct
  # 01:30 UTC. Date must be 23 Oct, not the UTC date.
  g <- canonical_game("SAS", "HOU", "2026-10-24 01:30:00",
                      "Austin", "Moody Center", neutral = TRUE)
  f <- compute_travel_features(g)
  expect_true(all(f$is_neutral_site))
  expect_equal(unique(f$City), "Austin")
  expect_equal(unique(f$TZ), "America/Chicago")
  expect_false(anyNA(f$Latitude))
  expect_equal(unique(f$Date), as.Date("2026-10-23"))
  # Spurs-Memphis, Austin, 26 Feb 2027 19:00 CST = 27 Feb 01:00 UTC.
  g2 <- canonical_game("SAS", "MEM", "2027-02-27 01:00:00",
                       "Austin", "Moody Center", neutral = TRUE)
  expect_equal(unique(compute_travel_features(g2)$Date),
               as.Date("2027-02-26"))
})

test_that("Manchester game has a location and Europe/London time", {
  # Pelicans-Spurs, Co-op Live, 17 Jan 2027 15:30 GMT.
  g <- canonical_game("NOP", "SAS", "2027-01-17 15:30:00",
                      "Manchester", "Co-op Live", neutral = TRUE)
  f <- compute_travel_features(g)
  expect_true(all(f$is_neutral_site))
  expect_equal(unique(f$City), "Manchester")
  expect_equal(unique(f$TZ), "Europe/London")
  expect_false(anyNA(f$Latitude))
  expect_equal(unique(f$Date), as.Date("2027-01-17"))
})

test_that("bubble, Tampa and Oakland reflect reality", {
  bubble <- canonical_game(
    "LAL", "MIA", "2020-10-01 01:00:00", "Lake Buena Vista",
    "ESPN Wide World of Sports Complex", season = "2019-20",
    phase = "playoffs", neutral = TRUE)
  f <- compute_travel_features(bubble)
  expect_true(all(f$is_neutral_site))
  expect_equal(unique(f$TZ), "America/New_York")
  expect_equal(unique(f$Date), as.Date("2020-09-30"))
  expect_false(anyNA(f$Latitude))

  # Toronto's 2020-21 home arena was Amalie Arena, Tampa: a home
  # game, not a neutral site, with an Eastern local date.
  tampa <- canonical_game("TOR", "CHI", "2021-04-08 23:30:00",
                          "Tampa", "Amalie Arena", season = "2020-21")
  f <- compute_travel_features(tampa)
  expect_false(any(f$is_neutral_site))
  expect_equal(unique(f$City), "Tampa")
  expect_equal(unique(f$Date), as.Date("2021-04-08"))

  # Golden State's home arena in 2018-19 was ORACLE Arena, Oakland.
  oakland <- canonical_game("GSW", "OKC", "2018-10-17 02:30:00",
                            "Oakland", "ORACLE Arena",
                            season = "2018-19")
  f <- compute_travel_features(oakland)
  expect_false(any(f$is_neutral_site))
  expect_equal(unique(f$TZ), "America/Los_Angeles")
  expect_equal(unique(f$Date), as.Date("2018-10-16"))

  # LA Clippers at home in Los Angeles before Intuit Dome.
  la <- canonical_game("LAC", "LAL", "2023-11-02 02:00:00",
                       "Los Angeles", "crypto.com Arena",
                       season = "2023-24")
  f <- compute_travel_features(la)
  expect_false(any(f$is_neutral_site))
  expect_false(anyNA(f$Latitude))
})

test_that("Hinkle Fieldhouse does not inherit Gainbridge coordinates", {
  g <- canonical_game("BOS", "SAS", "2026-12-12 01:00:00",
                      "Indianapolis", "Hinkle Fieldhouse",
                      phase = "cup_final", neutral = TRUE)
  f <- compute_travel_features(g)
  expect_equal(unique(f$Latitude), 39.8436)
  expect_equal(unique(f$Phase), "CF")
  expect_equal(unique(f$Date), as.Date("2026-12-11"))
})

test_that("postponed ghost games do not count", {
  played <- canonical_game("BOS", "MIA", "2026-10-22 23:30:00",
                           "Boston", "TD Garden",
                           home_score = 110L, away_score = 100L,
                           espn_id = "401999998")
  ghost <- canonical_game("BOS", "MIA", "2026-10-21 23:30:00",
                          "Boston", "TD Garden", postponed = TRUE)
  f <- compute_travel_features(rbind(ghost, played))
  expect_equal(nrow(f), 2L)  # one game, two team rows
  expect_true(all(!is.na(f$`W/L`)))
})

hoopr_row <- function(game_id, season_end, tipoff, home, away,
                      city, arena, neutral = FALSE,
                      season_type = 2L) {
  data.frame(
    game_id = game_id, season = season_end,
    season_type = season_type,
    game_date_time = as.POSIXct(tipoff, tz = "UTC"),
    venue_full_name = arena, venue_address_city = city,
    venue_address_state = NA_character_, neutral_site = neutral,
    home_abbreviation = home, away_abbreviation = away,
    home_display_name = home, away_display_name = away,
    home_score = 0L, away_score = 0L,
    status_type_state = "pre", status_type_completed = FALSE,
    stringsAsFactors = FALSE)
}

test_that("hoopR path marks the Cup final and All-Star games", {
  raw <- rbind(
    # Cup semi-finals share a date in Las Vegas: regular season.
    hoopr_row(401000101L, 2026L, "2025-12-13 22:30:00", "ORL",
              "NY", "Las Vegas", "T-Mobile Arena", neutral = TRUE),
    hoopr_row(401000102L, 2026L, "2025-12-14 02:00:00", "OKC",
              "SA", "Las Vegas", "T-Mobile Arena", neutral = TRUE),
    # Championship game stands alone two days later: cup_final,
    # not regular season (it does not count in the standings).
    hoopr_row(401000103L, 2026L, "2025-12-17 01:30:00", "NY",
              "SA", "Las Vegas", "T-Mobile Arena", neutral = TRUE),
    # All-Star weekend: non-NBA tricodes.
    hoopr_row(401000104L, 2026L, "2026-02-15 22:00:00", "STARS",
              "WORLD", "Inglewood", "Intuit Dome", neutral = TRUE),
    # Ordinary home game stays regular.
    hoopr_row(401000105L, 2026L, "2025-12-19 00:30:00", "NY",
              "BOS", "New York", "Madison Square Garden"))
  sched <- map_hoopr_schedule(raw)
  phase <- sched$season_phase[match(
    c("401000101", "401000103", "401000104", "401000105"),
    sched$game_id_espn)]
  expect_identical(phase,
                   c("regular", "cup_final", "all_star", "regular"))
  expect_true(sched$is_neutral_site[sched$game_id_espn == "401000103"])
})

test_that("known wrong-venue source rows are corrected by game id", {
  # Hawks-Trail Blazers, 29 Feb 2020 in Atlanta; the feed says
  # Oklahoma City with a tip-off the next morning UTC.
  raw <- hoopr_row(401161530L, 2020L, "2020-03-01 11:00:00",
                   "ATL", "POR", "Oklahoma City", "Paycom Center",
                   neutral = TRUE)
  sched <- map_hoopr_schedule(raw)
  expect_equal(sched$arena_city, "Atlanta")
  expect_false(sched$is_neutral_site)
  expect_equal(format(sched$tipoff_utc, "%Y-%m-%dT%H:%M:%SZ",
                      tz = "UTC"),
               "2020-03-01T00:30:00Z")
})
