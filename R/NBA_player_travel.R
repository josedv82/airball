#' NBA Player Travel & Schedule related Metrics
#'
#' Player-level travel: team travel features from [nba_travel()] joined
#' to player game logs from hoopR (Suggests; the nbastatR replacement
#' for player-travel history). `Player Rest` is calendar days off
#' since his last appearance that season, also for another team
#' (opener = `NA`, no sentinel). Only games he played in are here.
#'
#' @inheritParams nba_travel
#' @param player Player name(s); `NULL` = all players.
#' @param travel Optional result of [nba_travel()] for the same seasons and
#'   all teams you need. Working it out again is the slow part.
#' @return One row per player-game with team travel features and both
#'   game ids where available.
#' @export
nba_player_travel <- function(start_season = NULL,
                              end_season = NULL,
                              team = NULL,
                              player = NULL,
                              return_home = 20,
                              phase = c("RS", "PO", "PI", "CF"),
                              flight_speed = 550,
                              cache_dir = NULL,
                              crosswalk = NULL,
                              travel = NULL) {
  current <- current_season_start_year()
  if (is.null(end_season)) end_season <- current
  if (is.null(start_season)) start_season <- end_season

  airball_progress("building player travel for season(s) ",
                   paste(start_season:end_season, collapse = ", "),
                   " ...")
  logs <- load_player_game_logs_history(start_season:end_season)
  if (is.null(travel)) {
    travel <- nba_travel(start_season = start_season,
                         end_season = end_season, team = team,
                         return_home = return_home, phase = phase,
                         flight_speed = flight_speed, cache_dir = cache_dir,
                         crosswalk = crosswalk)
  } else {
    travel <- as.data.frame(travel)
    travel <- travel[travel$Phase %in% phase, ]
  }

  # Days off since his last game, for any team and in any phase, so it is
  # worked out before the rows are filtered. By id: names repeat.
  who <- ifelse(is.na(logs$player_id), logs$player, logs$player_id)
  logs <- logs[order(who, logs$game_date), ]
  who <- ifelse(is.na(logs$player_id), logs$player, logs$player_id)
  first <- !duplicated(paste(who, logs$season))
  logs$`Player Rest` <- c(NA_real_, as.numeric(diff(logs$game_date)) - 1)
  logs$`Player Rest`[first] <- NA_real_

  # Join on NBA game id when both sides have it, otherwise on date and
  # team. By default the schedule has ESPN ids only and the logs have NBA
  # ids only, so this is decided game by game.
  by_id <- match(paste(logs$game_id_nba, logs$team),
                 paste(travel$game_id_nba, travel$team_tricode))
  by_id[is.na(logs$game_id_nba)] <- NA
  by_date <- match(paste(logs$game_date, logs$team),
                   paste(travel$Date, travel$team_tricode))
  idx <- ifelse(is.na(by_id), by_date, by_id)
  if (all(is.na(idx))) {
    stop("Player logs did not join to team travel on game id or ",
         "date+team. Check seasons/phases and hoopR schema.",
         call. = FALSE)
  }
  logs$game_id_espn <- ifelse(is.na(logs$game_id_espn),
                              travel$game_id_espn[idx], logs$game_id_espn)
  rownames(logs) <- NULL; rownames(travel) <- NULL
  out <- cbind(logs, travel[idx, setdiff(names(travel),
                                         c("game_id_nba", "game_id_espn"))])
  out <- out[!is.na(idx), ]
  if (!is.null(player)) out <- out[out$player %in% player, ]
  if (!is.null(team)) {
    out <- out[out$Team %in% team | out$team_tricode %in% team, ]
  }

  out <- out[order(out$player, out$game_date), ]
  # The two rest columns side by side, at the end.
  player_rest <- out$`Player Rest`
  out$`Player Rest` <- NULL
  out$`Player Rest` <- player_rest
  out$`Team Rest` <- out$Rest
  rownames(out) <- NULL
  out
}
