#' Play-in tournament games from the ESPN scoreboard
#'
#' hoopR's schedule loader omits play-in games entirely (verified in
#' the 2018-19..2026-27 cache audit, 2026-12-24), so rest before
#' playoff openers was overstated for play-in teams. ESPN's public
#' scoreboard marks them explicitly: `season.type = 5`,
#' `season.slug = "play-in-season"`, with notes such as
#' "NBA Play-In - East - 7th Place vs 8th Place" (verified live
#' 2026-12-24 for 2020-08-15 and 2025-04-15..18).
#'
#' Games are fetched only for the window between a season's last
#' regular-season game and its first playoff game (US Eastern dates,
#' which is how the ESPN `dates` parameter buckets games), merged
#' into the canonical schedule with `season_phase = "play_in"`, and
#' from there count for rest/travel/density exactly like the Cup
#' final: kept in [nba_travel()]'s default phases, never regular
#' season. A season whose regular season has not finished yet is
#' skipped -- play-in match-ups are not announced until then, and
#' the daily cache rebuild picks them up once they exist.

`%or%` <- function(a, b) if (is.null(a)) b else a

# ESPN scoreboard URL for one US Eastern date (YYYYMMDD).
espn_scoreboard_url <- function(date) {
  sprintf(paste0("https://site.api.espn.com/apis/site/v2/sports/",
                 "basketball/nba/scoreboard?dates=%s&limit=50"),
          format(as.Date(date), "%Y%m%d"))
}

# Eastern-date window in which a season's play-in games can fall,
# derived from the schedule itself. NULL when the regular season
# has not finished (nothing announced yet) or the season predates
# the play-in (first held 2019-20).
play_in_window <- function(schedule, season_label, today = Sys.Date()) {
  if (season_label < "2019-20") return(NULL)
  rows <- schedule[schedule$season == season_label, ]
  regular <- rows$tipoff_utc[rows$season_phase %in% "regular"]
  if (!length(regular)) return(NULL)
  eastern <- function(x) as.Date(x, tz = "America/New_York")
  last_regular <- max(eastern(regular))
  if (last_regular >= today) return(NULL)  # not finished / announced
  playoffs <- rows$tipoff_utc[rows$season_phase %in% "playoffs"]
  end <- if (length(playoffs)) {
    min(eastern(playoffs)) - 1L
  } else {
    last_regular + 7L  # playoffs not in the feed yet
  }
  start <- last_regular + 1L
  if (end < start) return(NULL)
  # Play-in spans at most five days; cap the scan defensively.
  seq(start, min(end, start + 9L), by = "day")
}

# Parse one ESPN scoreboard payload (simplifyVector = FALSE) into
# canonical rows. Only season.type 5 events are kept; anything else
# on that date (regular season, playoffs) is ignored, never guessed.
parse_espn_play_in <- function(parsed, season_label) {
  events <- parsed$events %or% list()
  keep <- vapply(events, function(e) {
    isTRUE(as.integer(e$season$type %or% 0L) == 5L)
  }, logical(1))
  events <- events[keep]
  if (!length(events)) return(NULL)
  rows <- lapply(events, function(e) {
    comp <- e$competitions[[1]]
    competitors <- comp$competitors
    home <- competitors[[which(vapply(
      competitors, function(c) identical(c$homeAway, "home"),
      logical(1)))[1]]]
    away <- competitors[[which(vapply(
      competitors, function(c) identical(c$homeAway, "away"),
      logical(1)))[1]]]
    status <- status_from_espn(e$status$type$state,
                               e$status$type$completed)
    score <- function(c) {
      s <- suppressWarnings(as.integer(c$score %or% NA))
      if (isTRUE(status == 1L) || isTRUE(s == 0L)) NA_integer_ else s
    }
    data.frame(
      game_id_nba = NA_character_,
      game_id_espn = as.character(e$id),
      season = season_label,
      season_phase = "play_in",
      tipoff_utc = as_utc_posixct(e$date),
      game_status = status,
      postponed = grepl("postpon", e$status$type$name %or% "",
                        ignore.case = TRUE),
      is_neutral_site = isTRUE(comp$neutralSite),
      arena_name = as.character(comp$venue$fullName %or% NA),
      arena_city = as.character(comp$venue$address$city %or% NA),
      arena_state = as.character(comp$venue$address$state %or% NA),
      home_team = normalize_espn_tricode(
        as.character(home$team$abbreviation)),
      away_team = normalize_espn_tricode(
        as.character(away$team$abbreviation)),
      home_team_name = as.character(home$team$displayName %or% NA),
      away_team_name = as.character(away$team$displayName %or% NA),
      home_score = score(home),
      away_score = score(away),
      stringsAsFactors = FALSE)
  })
  do.call(rbind, rows)
}

fetch_espn_scoreboard <- function(date) {
  resp <- httr2::request(espn_scoreboard_url(date)) |>
    httr2::req_user_agent("airball R package (play-in fetch)") |>
    httr2::req_timeout(30) |>
    httr2::req_error(is_error = function(resp) FALSE) |>
    httr2::req_perform()
  if (httr2::resp_status(resp) != 200L) {
    stop("ESPN scoreboard HTTP ", httr2::resp_status(resp),
         " for ", format(as.Date(date), "%Y-%m-%d"), call. = FALSE)
  }
  jsonlite::fromJSON(httr2::resp_body_string(resp),
                     simplifyVector = FALSE)
}

#' Merge play-in games into a canonical schedule
#'
#' @param schedule Canonical schedule (see
#'   [validate_canonical_schedule()]).
#' @param fetcher Injectable scoreboard fetcher for tests; takes an
#'   Eastern `Date`, returns the parsed ESPN payload.
#' @param today Injectable for tests.
#' @return The schedule with play-in rows added (or re-marked
#'   `"play_in"` if the source already carried them), sorted by
#'   tip-off. A fetch failure warns loudly and returns the schedule
#'   unchanged rather than failing the whole read; provenance
#'   records how many play-in games were added per season.
add_play_in_games <- function(schedule,
                              fetcher = fetch_espn_scoreboard,
                              today = Sys.Date()) {
  added <- list()
  for (season_label in sort(unique(schedule$season))) {
    if (any(schedule$season == season_label &
            schedule$season_phase %in% "play_in")) next
    window <- play_in_window(schedule, season_label, today = today)
    if (is.null(window)) next
    found <- tryCatch({
      rows <- lapply(window, function(d) {
        parse_espn_play_in(fetcher(d), season_label)
      })
      rows <- rows[!vapply(rows, is.null, logical(1))]
      if (length(rows)) do.call(rbind, rows) else NULL
    }, error = function(e) e)
    if (inherits(found, "error")) {
      warning("airball: play-in fetch failed for ", season_label,
              " (", conditionMessage(found),
              "); schedule returned without play-in games, so rest ",
              "before playoff openers may be overstated.",
              call. = FALSE)
      next
    }
    if (is.null(found) || !nrow(found)) next
    found <- found[!duplicated(found$game_id_espn), ]
    # Re-mark rows the source already carried (e.g. as playoffs);
    # append the rest. Ids are never duplicated.
    idx <- match(found$game_id_espn, schedule$game_id_espn)
    remark <- !is.na(idx)
    if (any(remark)) {
      schedule$season_phase[idx[remark]] <- "play_in"
    }
    if (any(!remark)) {
      schedule <- rbind(schedule, found[!remark, ])
    }
    added[[season_label]] <- nrow(found)
  }
  prov <- attr(schedule, "provenance") %or% list()
  schedule <- validate_canonical_schedule(
    schedule, source = "schedule + ESPN play-in")
  prov$play_in_games <- added
  attr(schedule, "provenance") <- prov
  schedule
}
