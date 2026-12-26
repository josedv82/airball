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

test_that("injury team filter resolves nickname/full/tricode", {
  expect_equal(.injury_resolve_team("DEN"), "Denver Nuggets")
  expect_equal(.injury_resolve_team("nuggets"), "Denver Nuggets")
  expect_equal(.injury_resolve_team("Denver Nuggets"),
               "Denver Nuggets")
  expect_null(.injury_resolve_team(""))
  expect_error(.injury_resolve_team("Sonics"))
})
