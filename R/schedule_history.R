#' Historical schedule + player game logs via hoopR (Suggests only)
#'
#' Approved stack, 2026-12-11: hoopR loaders supply history and player
#' game logs (the nbastatR replacement for player-travel history), but
#' hoopR stays in Suggests, never Imports: its dependency weight is the
#' nbastatR failure mode. Core current-season features run without it.
#' Both ID namespaces are preserved: ESPN ids from hoopR, NBA ids via
#' the SportsDataverse crosswalk; neither is ever discarded.
#' @noRd

require_hoopr <- function(what) {
  if (!requireNamespace("hoopR", quietly = TRUE)) {
    stop(what, " needs the hoopR package (Suggests only, by design). ",
         "Install it with install.packages(\"hoopR\"), or use the ",
         "current-season CDN schedule via fetch_nba_schedule_cdn().",
         call. = FALSE)
  }
}

# Defensive column pick: hoopR schemas evolve; fail with the actual
# column names rather than silently producing NA columns.
pick_col <- function(df, aliases, required = TRUE) {
  hit <- intersect(aliases, names(df))
  if (length(hit)) return(df[[hit[1]]])
  if (required) {
    stop("hoopR schema drift: none of {", paste(aliases, collapse = ", "),
         "} found. Columns present: ", paste(names(df), collapse = ", "),
         call. = FALSE)
  }
  rep(NA, nrow(df))
}

#' Historical team schedule from hoopR, in airball's canonical shape
#'
#' @param seasons Season *start* years, e.g. `2018:2020` (airball
#'   convention); converted to hoopR's end-year convention internally
#'   (hoopR names 2018-19 as 2019). Mapping is shared with the
#'   current-season fallback reader, so history and fallback rows are
#'   schema-identical. hoopR omits play-in games; they are fetched
#'   from ESPN's scoreboard and merged as `"play_in"` (see play_in.R).
#' @param crosswalk Optional data frame mapping ESPN to NBA game ids
#'   (columns `game_id_espn`, `game_id_nba`; SportsDataverse
#'   `nba_crosswalk` release). When supplied, both ids are carried.
#' @export
load_schedule_history <- function(seasons, crosswalk = NULL) {
  require_hoopr("Historical schedule")
  out <- load_schedule_hoopr(seasons = seasons, crosswalk = crosswalk)
  prov <- attr(out, "provenance")
  prov$source <- "hoopR::load_nba_schedule (history)"
  attr(out, "provenance") <- prov
  out
}

#' Fill `game_id_nba` from `game_id_espn` (or vice versa) via crosswalk
#'
#' Never overwrites an id that is already present; unmatched rows keep
#' `NA` in the other namespace rather than a fabricated join key.
#' @param schedule Canonical schedule data frame.
#' @param crosswalk Data frame with `game_id_espn` and `game_id_nba`
#'   columns mapping between the two id namespaces.
#' @return The schedule with missing ids filled where the crosswalk
#'   matches; existing ids are never overwritten.
#' @export
apply_game_id_crosswalk <- function(schedule, crosswalk) {
  need <- c("game_id_espn", "game_id_nba")
  if (!all(need %in% names(crosswalk))) {
    stop("`crosswalk` must have columns game_id_espn and game_id_nba; ",
         "found: ", paste(names(crosswalk), collapse = ", "),
         call. = FALSE)
  }
  cw <- unique(data.frame(
    game_id_espn = as.character(crosswalk$game_id_espn),
    game_id_nba = as.character(crosswalk$game_id_nba),
    stringsAsFactors = FALSE))
  fill_from <- function(target, key, from, to) {
    idx <- match(key, cw[[from]])
    fill <- is.na(target) & !is.na(idx)
    target[fill] <- cw[[to]][idx[fill]]
    target
  }
  schedule$game_id_nba <- fill_from(schedule$game_id_nba,
                                    schedule$game_id_espn,
                                    "game_id_espn", "game_id_nba")
  schedule$game_id_espn <- fill_from(schedule$game_id_espn,
                                     schedule$game_id_nba,
                                     "game_id_nba", "game_id_espn")
  schedule
}

# The logs name New Orleans by the code of the time (NOH, NOK); the
# schedule has NOP for every season.
normalize_log_tricode <- function(x) {
  x[x %in% c("NOH", "NOK")] <- "NOP"
  x
}

#' Player game logs from hoopR (nbastatR::game_logs replacement)
#'
#' Returns one row per player-game with both game ids preserved where
#' available. `season` is a label like `"2026-27"`. Column mapping is defensive and fails loudly on drift.
#' @param seasons Season start years.
#' @export
load_player_game_logs_history <- function(seasons) {
  require_hoopr("Player game logs")
  raw <- with_airball_progress(
    paste0("downloading player game logs via hoopR for season(s) ",
           paste(seasons, collapse = ", ")),
    hoopR::load_nba_stats_player_game_logs(seasons = seasons))
  out <- data.frame(
    game_id_nba = as.character(pick_col(raw, c("game_id", "GAME_ID"))),
    game_id_espn = NA_character_,
    season = season_label_from_end_year(
      pick_col(raw, c("season", "season_year"), required = FALSE)),
    game_date = as.Date(pick_col(raw, c("game_date", "GAME_DATE"))),
    team = normalize_log_tricode(as.character(
      pick_col(raw, c("team_abbreviation", "TEAM_ABBREVIATION")))),
    player_id = as.character(pick_col(raw, c("player_id", "PLAYER_ID",
                                             "athlete_id"),
                                      required = FALSE)),
    player = as.character(pick_col(raw, c("player_name", "PLAYER_NAME",
                                          "athlete_display_name"))),
    minutes = as.numeric(pick_col(raw, c("min", "minutes", "MIN"),
                                  required = FALSE)),
    points = as.numeric(pick_col(raw, c("pts", "points", "PTS"),
                                 required = FALSE)),
    stringsAsFactors = FALSE
  )
  out <- out[order(out$game_date, out$team, out$player), ]
  rownames(out) <- NULL
  attr(out, "provenance") <-
    list(source = "hoopR::load_nba_stats_player_game_logs",
         seasons = seasons, rows = nrow(out))
  out
}
