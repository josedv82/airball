#' NBA Travel & Schedule related Metrics
#'
#' Returns per-team travel and schedule metrics. Data sources (approved
#' 2026-12-11, replacing nbastatR and the Basketball-Reference scrape):
#' the current season comes from hoopR by default
#' ([fetch_current_schedule()]: hoopR primary since the NBA CDN
#' denied programmatic access on live verification 2026-12-22;
#' CDN opt-in via `schedule_source`); historical seasons come from hoopR
#' loaders in Suggests ([load_schedule_history()]). Both game ids are
#' preserved. See [compute_travel_features()] for definitions.
#'
#' @param start_season First season start year (e.g. 2018 for 2018-19).
#' @param end_season Last season start year. Defaults to the current
#'   season.
#' @param team Team name(s) or tricode(s); `NULL` (default) = all teams.
#' @param return_home Rest-day gap after which an away-to-away leg is
#'   modelled via home. Default 20.
#' @param phase Season phases to keep: any of "RS", "PO", "PI",
#'   "CF" (NBA Cup final), "PS", "AS". The default keeps every
#'   game that counts for rest/travel load, including the Cup
#'   final (marked "CF", not regular season) and play-in games;
#'   All-Star weekend and preseason are excluded. Rest and travel
#'   always count the games in between, whatever you keep: with
#'   `phase = "PO"`, the first playoff game has its days off since
#'   the last regular-season or play-in game.
#' @param flight_speed Assumed cruising speed, mph. Default 550
#'   everywhere (legacy player travel used 450).
#' @param cache_dir CDN cache directory; see [fetch_nba_schedule_cdn()].
#' @param crosswalk Optional ESPN<->NBA game-id crosswalk.
#' @param schedule_source Current-season source: `"hoopr"` (default),
#'   `"auto"` (CDN, then hoopR fallback with warning), or `"cdn"`. The source
#'   actually used is in `attr(result, "schedule_provenance")`.
#' @return Data frame, one row per team-game, ascending by team/tip-off.
#'   `Rest` is calendar days off (B2B = 0, opener = `NA`); unplayed
#'   games have `W/L = NA`. No sentinel values.
#' @export
#' @examples
#' \dontrun{
#' nba_travel(team = "Los Angeles Lakers")
#' nba_travel(start_season = 2018, end_season = 2020, phase = "RS")
#' }
nba_travel <- function(start_season = NULL,
                       end_season = NULL,
                       team = NULL,
                       return_home = 20,
                       phase = c("RS", "PO", "PI", "CF"),
                       flight_speed = 550,
                       cache_dir = NULL,
                       crosswalk = NULL,
                       schedule_source = c("hoopr", "auto", "cdn")) {
  schedule_source <- match.arg(schedule_source)
  current <- current_season_start_year()
  if (is.null(end_season)) end_season <- current
  if (is.null(start_season)) start_season <- end_season
  if (start_season > end_season) {
    stop("`start_season` must be <= `end_season`.", call. = FALSE)
  }

  schedules <- list()
  provenance <- list()
  if (start_season < current) {
    hist_years <- start_season:min(end_season, current - 1L)
    schedules$history <- load_schedule_history(hist_years,
                                               crosswalk = crosswalk)
    provenance$history <- attr(schedules$history, "provenance")
  }
  if (end_season >= current) {
    fetched <- fetch_current_schedule(source = schedule_source,
                                      cache_dir = cache_dir,
                                      crosswalk = crosswalk)
    schedules$current <- fetched$schedule
    provenance$current <- fetched$provenance
  }
  games <- do.call(rbind, schedules)
  labels <- phase_label(games$season_phase)
  if (!any(labels %in% phase)) {
    stop("No games for the requested seasons/phases.", call. = FALSE)
  }
  # Every game that counts goes into the sums, also when the caller
  # keeps fewer phases; otherwise the rest around the Cup final, the
  # play-in and the first playoff game is wrong.
  games <- games[labels %in% c("RS", "PO", "PI", "CF", phase), ]

  out <- with_airball_progress(
    paste0("computing travel features for ", nrow(games), " games"),
    compute_travel_features(games, flight_speed = flight_speed,
                            return_home = return_home))
  out <- out[out$Phase %in% phase, ]
  if (!is.null(team)) {
    out <- out[out$Team %in% team | out$team_tricode %in% team, ]
    if (!nrow(out)) {
      stop("No rows for team(s): ", paste(team, collapse = ", "),
           ". Use full names (\"Los Angeles Lakers\") or tricodes (\"LAL\").",
           call. = FALSE)
    }
  }
  rownames(out) <- NULL
  attr(out, "venue_table_version") <-
    attr(nba_venues(), "venue_table_version")
  attr(out, "schedule_provenance") <- provenance
  out
}

current_season_start_year <- function(today = Sys.Date()) {
  y <- as.integer(format(today, "%Y"))
  m <- as.integer(format(today, "%m"))
  if (m >= 10L) y else y - 1L
}
