plot_data <- function() {
  data.frame(Season = c("2025-26", "2026-27", "2026-27", "2026-27"),
             Team = c("Miami Heat", "Miami Heat", "Miami Heat",
                      "Denver Nuggets"),
             team_tricode = c("MIA", "MIA", "MIA", "DEN"),
             Distance = c(500, 900, 0, 700),
             Latitude = c(40, 42, 42, 34), Longitude = c(-74, -71, -71, -118),
             d.Latitude = c(26, 26, 42, 40), d.Longitude = c(-80, -80, -71, -105),
             stringsAsFactors = FALSE)
}

test_that("season is the year the season starts, the newest by default", {
  skip_if_not_installed("maps")
  expect_equal(unique(nba_travel_plot(plot_data(), season = 2025)$data$Season),
               "2025-26")
  p <- nba_travel_plot(plot_data())
  expect_equal(unique(p$data$Season), "2026-27")
  expect_equal(nrow(p$data), 2)  # nights without a trip are left out
  expect_error(nba_travel_plot(plot_data(), season = 2030), "2025-26, 2026-27")
})

test_that("team takes names and codes", {
  skip_if_not_installed("maps")
  expect_equal(nba_travel_plot(plot_data(), team = "DEN")$data$Team,
               "Denver Nuggets")
  expect_equal(nba_travel_plot(plot_data(), team = "Miami Heat")$data$Team,
               "Miami Heat")
  expect_error(nba_travel_plot(plot_data(), team = "XYZ"), "No games for team")
})

test_that("the path arguments reach the plot, without warnings", {
  skip_if_not_installed("maps")
  p <- nba_travel_plot(plot_data(), path_color = "blue", path_size = 2,
                       path_curvature = 0.3)
  layer <- p$layers[[2]]
  expect_equal(layer$aes_params$colour, "blue")
  expect_equal(layer$aes_params$linewidth, 2)
  expect_equal(layer$geom_params$curvature, 0.3)
  expect_silent(ggplot2::ggplotGrob(p))
})
