test_that("injuries page parser reads the datatable", {
  html <- paste0(
    "<html><body><table class='datatable'>",
    "<tr><th>Date</th><th>Team</th><th>Acquired</th>",
    "<th>Relinquished</th><th>Notes</th></tr>",
    "<tr><td>2026-12-01</td><td>Nuggets</td><td></td>",
    "<td>\u2022 Nikola Jokic</td>",
    "<td>placed on IL with sprained right ankle</td></tr>",
    "</table></body></html>")
  page <- .injuries_parse_page(html)
  expect_true(page$has_table)
  expect_equal(page$n_body_rows, 1L)
  expect_equal(page$rows$Team, "Nuggets")
})

test_that("injuries page parser spots the bot challenge", {
  page <- .injuries_parse_page(
    "<html><head><title>One moment, please...</title></head></html>")
  expect_true(page$challenge)
  expect_false(page$has_table)
})

test_that("official injury report parser reads the fixture", {
  path <- testthat::test_path(
    "fixtures", "injury-report-2026-11-08.txt")
  skip_if_not(file.exists(path))
  rows <- parse_nba_injury_report(readLines(path, warn = FALSE))
  expect_true(any(rows$player == "Luka Doncic" &
                    rows$status == "Out"))
  expect_true(any(rows$player == "Dominick Barlow"))
  # G League assignments are not injuries.
  expect_false(any(grepl("G League", rows$reason)))
  den <- parse_nba_injury_report(readLines(path, warn = FALSE),
                                 "Denver Nuggets")
  expect_true(is.null(den) || all(den$team_full == "Denver Nuggets"))
})

test_that("injury team filter resolves nickname/full/tricode", {
  expect_equal(.injury_resolve_team("DEN"), "Denver Nuggets")
  expect_equal(.injury_resolve_team("nuggets"), "Denver Nuggets")
  expect_equal(.injury_resolve_team("Denver Nuggets"),
               "Denver Nuggets")
  expect_null(.injury_resolve_team(""))
  expect_error(.injury_resolve_team("Sonics"))
})

test_that("injury spells collapse and split on gaps", {
  rows <- data.frame(
    team_full = "Denver Nuggets", player = "Nikola Jokic",
    status = c("Questionable", "Out", "Out"),
    reason = "Injury/Illness - Right Elbow Sprain",
    date = as.Date(c("2026-11-08", "2026-11-09", "2026-12-01")),
    stringsAsFactors = FALSE)
  spells <- collapse_injury_spells(rows)
  expect_equal(nrow(spells), 2L)
  expect_equal(spells$status[1], "Out")
  expect_equal(spells$first[1], as.Date("2026-11-08"))
  expect_equal(.injury_seasons_for_range("2019-01-01", "2020-12-01"),
               2018:2020)
})
