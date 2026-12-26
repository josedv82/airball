#' NBA Flight Paths
#'
#' Plots the estimated flight paths for the selected season and team(s). It returns a ggplot object that can be further customized by the user.
#' It needs the `maps` package for the outline of the country.
#'
#' @param data A data frame. The result of nba_travel()
#' @param season Numeric. The year the season starts, as in [nba_travel()]: 2018 is 2018-19. If not indicated it defaults to the most recent season in the dataset.
#' @param team A character string. The name or code of a team (or a vector of them) to display, such as "Miami Heat" or "MIA". If not indicated it will default to all teams.
#' @param land_color A character string. Color of the land.
#' @param land_alpha Numeric. The alpha value of the land between 0-1. Used to set the transparency.
#' @param city_color A character String. The color of the points representing the cities.
#' @param city_size Numeric. The size of the point representing the cities.
#' @param path_curvature Numeric. The level of curvature for the path representing the flight. Defaults to 0.05.
#' @param path_color A character String. The color of the lines representing the flight path.
#' @param path_size Numeric. The thickness of the lines representing the flight paths. Defaults to 0.5.
#' @param title A character string. The plot title.
#' @param title_color A character string. The color of the title text.
#' @param title_size Numeric. The size of the title text. Defaults to 20.
#' @param caption A character string. The plot caption.
#' @param caption_color A character string. The color of the caption text.
#' @param caption_size Numeric. The size of the caption text. Defaults to 8.
#' @param caption_face A character string. The face of the caption text. Defaults to "italic".
#' @param major_grid_color A character string. The color of the major gridlines. Defaults to "transparent".
#' @param minor_grid_color A character string. The color of the minor gridlines. Defaults to "transparent".
#' @param strip_text_size Numeric. The size of the strip text. Defaults to 8.
#' @param strip_text_color A character string. The color of the strip text.
#' @param strip_fill A character string. The color of the strip. Defaults to "transparent".
#' @param plot_background_fill A character string. The color of the plot background.
#' @param panel_background_fill A character string. The color of the panel background.
#' @param ncolumns Numeric. The number of columns for facetted plots.
#'
#' @return A ggplot object
#'
#'
#' @export
#' @examples
#' \dontrun{
#' datos <- nba_travel(start_season = 2015, end_season = 2018)
#' nba_travel_plot(data = datos,
#'                 season = 2017,
#'                 team = c("Chicago Bulls", "Miami Heat"),
#'                 city_color = "white",
#'                 plot_background_fill = "black",
#'                 land_color = "gray",
#'                 caption_color = "lightblue",
#'                 ncolumns = 1)
#' }
#'


nba_travel_plot <- function(
  data,
  season = NULL,
  team = NULL,
  land_color = "#17202a",
  land_alpha = 0.6,
  city_color = "cyan4",
  city_size = 0.8,
  path_curvature = 0.05,
  path_color = "#e8175d",
  path_size = 0.5,
  title = "NBA Flight Paths",
  title_color = "white",
  title_size = 20,
  caption = "",
  caption_color = "gray",
  caption_size = 8,
  caption_face = "italic",
  major_grid_color = "transparent",
  minor_grid_color = "transparent",
  strip_text_size = 8,
  strip_text_color = "white",
  strip_fill = "transparent",
  plot_background_fill = "#343e48",
  panel_background_fill = "transparent",
  ncolumns = 6){

  if (!requireNamespace("maps", quietly = TRUE)) {
    stop("nba_travel_plot() needs the maps package for the outline of the ",
         "country. Install it with install.packages(\"maps\").", call. = FALSE)
  }
  # Season start year, as in nba_travel(): "2026-27" is 2026.
  start_year <- as.integer(substr(data$Season, 1, 4))
  if (is.null(season)) season <- max(start_year, na.rm = TRUE)
  df <- data[start_year %in% as.integer(season), ]
  if (!nrow(df)) {
    stop("No games in `data` for season ", paste(season, collapse = ", "),
         ". It is the year the season starts; the data has ",
         paste(sort(unique(data$Season)), collapse = ", "), ".",
         call. = FALSE)
  }
  if (!is.null(team)) {
    code <- if ("team_tricode" %in% names(df)) df$team_tricode else NA
    df <- df[df$Team %in% team | code %in% team, ]
    if (!nrow(df)) {
      stop("No games for team(s): ", paste(team, collapse = ", "),
           ". Use full names (\"Miami Heat\") or codes (\"MIA\").",
           call. = FALSE)
    }
  }
  # Only the nights with a trip.
  df <- df[!is.na(df$Distance) & df$Distance > 0, ]

  ggplot2::ggplot(df) +
    ggplot2::geom_polygon(
      data = ggplot2::map_data("usa"),
      ggplot2::aes(x = long, y = lat, group = group),
      fill = land_color, alpha = land_alpha) +
    ggplot2::geom_curve(
      ggplot2::aes(x = d.Longitude, y = d.Latitude,
                   xend = Longitude, yend = Latitude),
      curvature = path_curvature, color = path_color,
      linewidth = path_size) +
    ggplot2::geom_point(
      ggplot2::aes(x = Longitude, y = Latitude),
      color = city_color, size = city_size) +
    ggplot2::facet_wrap(~Team, ncol = ncolumns) +
    ggplot2::labs(title = title, caption = caption) +
    ggthemes::theme_solarized_2(light = FALSE) +
    ggplot2::theme(
      panel.grid.major = ggplot2::element_line(color = major_grid_color),
      panel.grid.minor = ggplot2::element_line(color = minor_grid_color),
      axis.text = ggplot2::element_blank(),
      axis.ticks = ggplot2::element_blank(),
      axis.title.y = ggplot2::element_blank(),
      axis.title.x = ggplot2::element_blank(),
      strip.text = ggplot2::element_text(size = strip_text_size,
                                         color = strip_text_color),
      strip.background = ggplot2::element_rect(fill = strip_fill),
      plot.title = ggplot2::element_text(size = title_size,
                                         color = title_color),
      plot.caption = ggplot2::element_text(size = caption_size,
                                           face = caption_face,
                                           color = caption_color),
      plot.background = ggplot2::element_rect(linewidth = 0,
                                              fill = plot_background_fill),
      panel.background = ggplot2::element_rect(fill = panel_background_fill))
}
