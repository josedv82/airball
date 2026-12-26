# Checks from the audit of 26 December 2026, on every season from 2002-03.

raw_games <- function(...) {
  g <- data.frame(..., stringsAsFactors = FALSE)
  n <- nrow(g)
  default <- list(game_id = 500000000L + seq_len(n), season = 2024L,
                  season_type = 2L, venue_address_state = NA_character_,
                  neutral_site = FALSE, home_score = 100L, away_score = 90L,
                  status_type_state = "post", status_type_completed = TRUE)
  for (k in setdiff(names(default), names(g))) g[[k]] <- default[[k]]
  g$home_display_name <- g$home_abbreviation
  g$away_display_name <- g$away_abbreviation
  g
}

test_that("a Clippers home game in Los Angeles is not a Cup final", {
  # 11 December 2023, 19:30 in Los Angeles: already the 12th in UTC.
  s <- map_hoopr_schedule(raw_games(
    game_date_time = c("2023-12-10T01:30:00Z", "2023-12-12T00:00:00Z",
                       "2023-12-12T03:30:00Z"),
    venue_full_name = c("T-Mobile Arena", "United Center",
                        "crypto.com Arena"),
    venue_address_city = c("Las Vegas", "Chicago", "Los Angeles"),
    home_abbreviation = c("LAL", "CHI", "LAC"),
    away_abbreviation = c("IND", "MIL", "POR"),
    neutral_site = c(TRUE, FALSE, FALSE)))
  expect_equal(s$season_phase, c("cup_final", "regular", "regular"))
})

test_that("New Jersey and Seattle are NBA teams, at home in their arena", {
  s <- map_hoopr_schedule(raw_games(
    season = c(2007L, 2007L, 2007L, 2012L),
    game_date_time = c("2006-11-02T00:30:00Z", "2006-11-04T03:00:00Z",
                       "2006-11-06T01:00:00Z", "2012-01-05T00:30:00Z"),
    venue_full_name = c("IZOD Center", "KeyArena", "Paycom Center",
                        "Prudential Center"),
    venue_address_city = c("East Rutherford", "Seattle", "Oklahoma City",
                           "Newark"),
    home_abbreviation = c("NJ", "SEA", "NO", "NJ"),
    away_abbreviation = c("SEA", "NJ", "SEA", "BOS")))
  expect_equal(unique(s$season_phase), "regular")
  f <- compute_travel_features(s)
  expect_setequal(unique(f$team_tricode), c("NJN", "SEA", "NOP", "BOS"))
  expect_false(anyNA(f$Latitude))
  expect_false(any(f$is_neutral_site))
  expect_equal(nrow(nba_venues()), 30)  # still the teams of today
})

test_that("a game in progress has no result yet", {
  s <- map_hoopr_schedule(raw_games(
    game_date_time = "2023-11-12T00:30:00Z", venue_full_name = "TD Garden",
    venue_address_city = "Boston", home_abbreviation = "BOS",
    away_abbreviation = "MIA", home_score = 55L, away_score = 48L,
    status_type_state = "in", status_type_completed = FALSE))
  expect_equal(s$game_status, 2L)
  expect_true(is.na(s$home_score))
  expect_true(all(is.na(compute_travel_features(s)$`W/L`)))
})

# Boston: regular season, Cup final, regular season, play-in, playoffs.
season_games <- function() {
  s <- map_hoopr_schedule(raw_games(
    game_date_time = c("2023-12-07T00:30:00Z", "2023-12-10T01:30:00Z",
                       "2023-12-12T00:30:00Z", "2023-12-13T00:30:00Z",
                       "2024-04-14T17:00:00Z", "2024-04-17T00:00:00Z",
                       "2024-04-21T17:00:00Z"),
    venue_full_name = "TD Garden", venue_address_city = "Boston",
    home_abbreviation = "BOS",
    away_abbreviation = c("MIA", "NYK", "CHI", "ORL", "WSH", "PHI", "CLE"),
    season_type = c(2L, 2L, 2L, 2L, 2L, 5L, 3L)))
  s$season_phase[2] <- "cup_final"
  s
}
travel <- function(...) {
  local_mocked_bindings(load_schedule_history = function(...) season_games())
  suppressMessages(nba_travel(2023, 2023, team = "BOS", ...))
}

test_that("the phases you keep do not change the rest", {
  all <- travel()
  rs <- travel(phase = "RS")
  po <- travel(phase = "PO")
  expect_equal(all$Rest, c(NA, 2, 1, 0, 123, 1, 4))
  expect_equal(rs$Rest, all$Rest[all$Phase == "RS"])
  expect_equal(po$Rest, 4)
  expect_equal(unique(rs$Phase), "RS")
  expect_error(travel(phase = "PS"), "No games")
})

test_that("density counts across the Cup final", {
  d <- nba_density(travel())
  expect_equal(d$`3in4`[d$Date == as.Date("2023-12-12")], "Yes")
  expect_equal(d$`B2B-2nd`[d$Date == as.Date("2023-12-12")], "Yes")
  expect_equal(sum(d$`3in4` == "Yes"), 1)
})

test_that("player logs use the codes and the season of the schedule", {
  expect_equal(normalize_log_tricode(c("NOH", "NOK", "NOP", "NJN", NA)),
               c("NOP", "NOP", "NOP", "NJN", NA))
})
