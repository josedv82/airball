#' Historical schedule + player game logs via hoopR (Suggests only)
#'
#' Approved stack, 2026-12-11: hoopR loaders supply history and player
#' game logs (the nbastatR replacement for player-travel history), but
#' hoopR stays in Suggests, never Imports: its dependency weight is the
#' nbastatR failure mode. Core current-season features run without it.
#' Both ID namespaces are preserved: ESPN ids from hoopR, NBA ids via
#' the SportsDataverse crosswalk; neither is ever discarded.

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
#' @param seasons Season start years, e.g. `2018:2020`.
#' @param crosswalk Optional data frame mapping ESPN to NBA game ids
#'   (columns `game_id_espn`, `game_id_nba`; SportsDataverse
#'   `nba_crosswalk` release). When supplied, both ids are carried.
#' @export
load_schedule_history <- function(seasons, crosswalk = NULL) {
  require_hoopr("Historical schedule")
  raw <- hoopR::load_nba_schedule(seasons = seasons)
  out <- data.frame(
    game_id_nba = NA_character_,
    game_id_espn = as.character(pick_col(raw, c("game_id", "id"))),
    season = as.character(pick_col(raw, c("season", "season_year"),
                                   required = FALSE)),
    season_phase = normalize_phase(pick_col(raw, c("season_type",
                                                   "season_phase"),
                                            required = FALSE)),
    tipoff_utc = as.POSIXct(pick_col(raw, c("game_date_time",
                                            "game_date_time_utc",
                                            "start_date")), tz = "UTC"),
    game_status = NA_integer_,
    postponed = FALSE,
    is_neutral_site = as.logical(pick_col(raw, c("neutral_site",
                                                 "is_neutral_site"),
                                          required = FALSE)) %in% TRUE,
    arena_name = as.character(pick_col(raw, c("venue_full_name",
                                              "venue_name"),
                                       required = FALSE)),
    arena_city = as.character(pick_col(raw, c("venue_city", "city"),
                                       required = FALSE)),
    arena_state = as.character(pick_col(raw, c("venue_state", "state"),
                                        required = FALSE)),
    home_team = as.character(pick_col(raw, c("home_abbreviation",
                                             "home_team_abbreviation"))),
    away_team = as.character(pick_col(raw, c("away_abbreviation",
                                             "away_team_abbreviation"))),
    home_team_name = as.character(pick_col(raw, c("home_display_name",
                                                  "home_team_name"),
                                           required = FALSE)),
    away_team_name = as.character(pick_col(raw, c("away_display_name",
                                                  "away_team_name"),
                                           required = FALSE)),
    home_score = as.integer(pick_col(raw, c("home_score"),
                                     required = FALSE)),
    away_score = as.integer(pick_col(raw, c("away_score"),
                                     required = FALSE)),
    stringsAsFactors = FALSE
  )
  out <- out[order(out$tipoff_utc), ]
  rownames(out) <- NULL
  if (!is.null(crosswalk)) out <- apply_game_id_crosswalk(out, crosswalk)
  attr(out, "provenance") <- list(source = "hoopR::load_nba_schedule",
                                  seasons = seasons, games = nrow(out))
  out
}

#' Fill `game_id_nba` from `game_id_espn` (or vice versa) via crosswalk
#'
#' Never overwrites an id that is already present; unmatched rows keep
#' `NA` in the other namespace rather than a fabricated join key.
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

#' Player game logs from hoopR (nbastatR::game_logs replacement)
#'
#' Returns one row per player-game with both game ids preserved where
#' available. Column mapping is defensive and fails loudly on drift.
#' @param seasons Season start years.
#' @export
load_player_game_logs_history <- function(seasons) {
  require_hoopr("Player game logs")
  raw <- hoopR::load_nba_stats_player_game_logs(seasons = seasons)
  out <- data.frame(
    game_id_nba = as.character(pick_col(raw, c("game_id", "GAME_ID"))),
    game_id_espn = NA_character_,
    season = as.character(pick_col(raw, c("season", "season_year"),
                                   required = FALSE)),
    game_date = as.Date(pick_col(raw, c("game_date", "GAME_DATE"))),
    team = as.character(pick_col(raw, c("team_abbreviation",
                                        "TEAM_ABBREVIATION"))),
    player_id = as.character(pick_col(raw, c("player_id", "PLAYER_ID",
                                             "athlete_id"),
                                      required = FALSE)),
    player = as.character(pick_col(raw, c("player_name", "PLAYER_NAME",
                                          "athlete_display_name"))),
    minutes = as.numeric(pick_col(raw, c("minutes", "MIN"),
                                  required = FALSE)),
    points = as.numeric(pick_col(raw, c("points", "PTS"),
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

# hoopR season_type labels -> canonical phases; unknown stays NA
# (filtered out downstream, never guessed).
normalize_phase <- function(x) {
  x <- tolower(as.character(x))
  out <- rep(NA_character_, length(x))
  out[grepl("regular", x)] <- "regular"
  out[grepl("playoff|post", x)] <- "playoffs"
  out[grepl("play.?in", x)] <- "play_in"
  out[grepl("pre", x)] <- "preseason"
  out[x %in% c("regular", "playoffs", "play_in", "preseason",
               "all_star", "cup_final")] <- x[x %in% c(
                 "regular", "playoffs", "play_in", "preseason",
                 "all_star", "cup_final")]
  out
}
