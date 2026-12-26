# The default schedule has ESPN game ids only and the player logs have NBA
# ids only, so the two can share no id at all.
fake_logs <- function(ids) {
  data.frame(game_id_nba = ids, game_id_espn = NA_character_,
             season = "2026-27",
             game_date = as.Date(c("2026-12-21", "2026-12-23", "2026-12-23")),
             team = c("DEN", "DEN", "LAL"), player_id = c("1", "1", "2"),
             player = c("A", "A", "B"), minutes = c(30, 34, 20),
             points = c(10, 12, 4), stringsAsFactors = FALSE)
}
fake_travel <- function(ids) {
  data.frame(game_id_nba = ids, game_id_espn = c("e1", "e2", "e2", "e3"),
             Date = as.Date(c("2026-12-21", "2026-12-23", "2026-12-23",
                              "2026-12-25")),
             Team = c("Denver Nuggets", "Denver Nuggets",
                      "Los Angeles Lakers", "Denver Nuggets"),
             team_tricode = c("DEN", "DEN", "LAL", "DEN"),
             Rest = c(1, 1, 0, 1), Distance_km = c(1349, 13, 0, 556),
             stringsAsFactors = FALSE)
}
player_travel <- function(log_ids, travel_ids, ...) {
  local_mocked_bindings(
    load_player_game_logs_history = function(...) fake_logs(log_ids),
    nba_travel = function(...) fake_travel(travel_ids))
  suppressMessages(nba_player_travel(start_season = 2026, end_season = 2026, ...))
}

test_that("player logs join by date and team when the ids differ in kind", {
  out <- player_travel(c("n1", "n2", "n2"), NA_character_)
  expect_equal(nrow(out), 3)
  expect_equal(out$Distance_km, c(1349, 13, 0))
  expect_equal(out$`Player Rest`, c(NA, 1, NA))
  expect_equal(out$`Team Rest`, c(1, 1, 0))
  expect_equal(out$game_id_nba, c("n1", "n2", "n2"))
  expect_equal(out$game_id_espn, c("e1", "e2", "e2"))
})

test_that("the NBA id is used when both sides have it", {
  # The second log has another date than the schedule: the id decides.
  out <- player_travel(c("n1", "n3", "n2"), c("n1", "n2", "n2", "n3"))
  expect_equal(out$Distance_km, c(1349, 556, 0))
})

test_that("player and team filters still work", {
  out <- player_travel(c("n1", "n2", "n2"), NA_character_, player = "A")
  expect_equal(unique(out$player), "A")
  out <- player_travel(c("n1", "n2", "n2"), NA_character_, team = "LAL")
  expect_equal(out$player, "B")
})

test_that("nothing in common is an error, not an empty table", {
  local_mocked_bindings(
    load_player_game_logs_history = function(...) {
      transform(fake_logs(NA_character_), team = "XXX")
    },
    nba_travel = function(...) fake_travel(NA_character_))
  expect_error(suppressMessages(nba_player_travel(2026, 2026)), "did not join")
})

test_that("days off count his last game, also for another team", {
  logs <- data.frame(
    game_id_nba = c("a", "b", "c", "d"), game_id_espn = NA_character_,
    season = "2026-27",
    game_date = as.Date(c("2026-12-19", "2026-12-23", "2026-12-20",
                          "2026-12-23")),
    team = c("LAL", "DEN", "LAL", "DEN"), player_id = c("1", "1", "9", "9"),
    # Two players with the same name (it happens: Chris Johnson, 2012-13).
    player = "Same Name", minutes = 20, points = 5, stringsAsFactors = FALSE)
  local_mocked_bindings(
    load_player_game_logs_history = function(...) logs,
    nba_travel = function(...) {
      x <- fake_travel(NA_character_)
      x[x$team_tricode == "DEN", ]
    })
  out <- suppressMessages(nba_player_travel(2026, 2026, team = "DEN"))
  expect_equal(nrow(out), 2)
  expect_equal(out$`Player Rest`[match(c("1", "9"), out$player_id)], c(3, 2))
})

test_that("a travel table you already have gives the same answer", {
  local_mocked_bindings(
    load_player_game_logs_history = function(...) fake_logs(c("n1", "n2", "n2")),
    nba_travel = function(...) fake_travel(NA_character_))
  a <- suppressMessages(nba_player_travel(2026, 2026))
  x <- fake_travel(NA_character_)
  x$Phase <- c("RS", "RS", "RS", "CF")
  b <- suppressMessages(nba_player_travel(2026, 2026, travel = x))
  b$Phase <- NULL
  expect_equal(b, a)
})
