#' NBA Player Travel & Schedule related Metrics
#'
#' Player-level travel: team travel features from [nba_travel()] joined
#' to player game logs from hoopR (Suggests; the nbastatR replacement
#' for player-travel history). `Player Rest` is calendar days off
#' between the player's appearances (opener = `NA`, no sentinel).
#'
#' @inheritParams nba_travel
#' @param player Player name(s); `NULL` = all players.
#' @return One row per player-game with team travel features and both
#'   game ids where available.
#' @export
nba_player_travel <- function(start_season = NULL,
                              end_season = NULL,
                              team = NULL,
                              player = NULL,
                              return_home = 20,
                              phase = c("RS", "PO"),
                              flight_speed = 550,
                              cache_dir = NULL,
                              crosswalk = NULL) {
  current <- current_season_start_year()
  if (is.null(end_season)) end_season <- current
  if (is.null(start_season)) start_season <- end_season

  airball_progress("building player travel for season(s) ",
                   paste(start_season:end_season, collapse = ", "),
                   " ...")
  logs <- load_player_game_logs_history(start_season:end_season)
  travel <- nba_travel(start_season = start_season, end_season = end_season,
                       team = team, return_home = return_home,
                       phase = phase, flight_speed = flight_speed,
                       cache_dir = cache_dir, crosswalk = crosswalk)

  # Join on NBA game id when both sides have it; otherwise fall back to
  # date + team tricode (documented, never a silent fuzzy join).
  travel_key <- ifelse(!is.na(travel$game_id_nba),
                       paste0("id:", travel$game_id_nba, ":", travel$team_tricode),
                       paste0("dt:", travel$Date, ":", travel$team_tricode))
  logs_key <- ifelse(!is.na(logs$game_id_nba),
                     paste0("id:", logs$game_id_nba, ":", logs$team),
                     paste0("dt:", logs$game_date, ":", logs$team))
  idx <- match(logs_key, travel_key)
  if (all(is.na(idx))) {
    stop("Player logs did not join to team travel on game id or ",
         "date+team. Check seasons/phases and hoopR schema.",
         call. = FALSE)
  }
  rownames(logs) <- NULL; rownames(travel) <- NULL
  out <- cbind(logs, travel[idx, setdiff(names(travel),
                                         c("game_id_nba", "game_id_espn"))])
  out <- out[!is.na(idx), ]
  if (!is.null(player)) out <- out[out$player %in% player, ]
  if (!is.null(team)) {
    out <- out[out$Team %in% team | out$team_tricode %in% team, ]
  }

  out$season[is.na(out$season)] <- "unknown"
  out <- out[order(out$player, out$game_date), ]
  out$`Player Rest` <- NA_real_
  for (idx in split(seq_len(nrow(out)), list(out$player, out$season),
                    drop = TRUE)) {
    if (length(idx) > 1L) {
      out$`Player Rest`[idx[-1]] <-
        as.numeric(diff(out$game_date[idx])) - 1
    }
  }
  out$`Team Rest` <- out$Rest
  rownames(out) <- NULL
  out
}
