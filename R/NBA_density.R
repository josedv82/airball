#' NBA Schedule Density
#'
#' Accepts the result of [nba_travel()] (or any frame with Season, Phase,
#' Date, Team, Opponent, `W/L`, Location) and returns density flags.
#' Missing values stay `NA`; the legacy `"-"` sentinel is gone. The days
#' are counted over the whole season of a team, also from the regular
#' season to the Cup final, the play-in and the playoffs.
#'
#' @param df Result of [nba_travel()].
#' @return One row per team-game with `B2B`, `B2B-1st`, `B2B-2nd`,
#'   `3in4`, `4in5`, `5in7` as Yes/No, plus game ids when present.
#' @export
nba_density <- function(df) {
  need <- c("Season", "Phase", "Date", "Team", "Opponent", "W/L", "Location")
  missing_cols <- setdiff(need, names(df))
  if (length(missing_cols)) {
    stop("`df` is missing columns: ", paste(missing_cols, collapse = ", "),
         call. = FALSE)
  }
  keep <- intersect(c("game_id_nba", "game_id_espn", need), names(df))
  df <- df[order(df$Season, df$Team, df$Date), keep]
  df$Date <- as.Date(df$Date)

  pieces <- lapply(split(df, list(df$Season, df$Team),
                         drop = TRUE), function(d) {
    days <- seq(min(d$Date), max(d$Date), by = "day")
    game <- as.integer(days %in% d$Date)
    roll <- function(k) {
      vapply(seq_along(game),
             function(i) sum(game[max(1L, i - k + 1L):i]), numeric(1))
    }
    flags <- data.frame(
      Date = days,
      `B2B-2nd` = ifelse(game == 1L & c(0L, head(game, -1)) == 1L,
                         "Yes", "No"),
      `B2B-1st` = ifelse(game == 1L & c(tail(game, -1), 0L) == 1L,
                         "Yes", "No"),
      `3in4` = ifelse(roll(4) >= 3, "Yes", "No"),
      `4in5` = ifelse(roll(5) >= 4, "Yes", "No"),
      `5in7` = ifelse(roll(7) >= 5, "Yes", "No"),
      check.names = FALSE, stringsAsFactors = FALSE
    )
    flags$B2B <- ifelse(flags$`B2B-1st` == "Yes" |
                        flags$`B2B-2nd` == "Yes", "Yes", "No")
    merge(d, flags, by = "Date", sort = FALSE)
  })
  out <- do.call(rbind, pieces)
  out <- out[order(out$Season, out$Team, out$Date),
             c(keep, "B2B", "B2B-1st", "B2B-2nd", "3in4", "4in5", "5in7")]
  rownames(out) <- NULL
  out
}
