#' NBA CDN schedule: thin fetcher + parser (canonical current/future source)
#'
#' Approved stack, 2026-12-11: airball owns a thin fetcher for the NBA
#' CDN whole-season schedule JSON instead of depending on nbastatR
#' (unmaintained) or scraping Basketball-Reference at runtime.
#'
#' The endpoint is unofficial and can drift or deny access. The fetcher
#' therefore: caches the raw payload with a provenance sidecar, validates
#' the schema on ingest, and fails loudly (never silently substituting
#' another source or an older season) on denial or drift.
#'
#' NOTE (live-verified 2026-12-22): this endpoint denied
#' programmatic access (Akamai 403 / HTTP/2 stream resets) from both
#' the development environment and a normal residential network,
#' including with browser-style headers. It is therefore opt-in
#' only; [fetch_current_schedule()] defaults to hoopR. The parser
#' remains tested against a frozen fixture derived from the
#' documented schema, for networks where the CDN is reachable.
#' This function itself never substitutes another source.

cdn_schedule_url <- function() {
  "https://cdn.nba.com/static/json/staticData/scheduleLeagueV2_1.json"
}

#' Fetch (and cache) the raw NBA CDN schedule payload
#'
#' @param cache_dir Directory for the raw payload + provenance sidecar.
#'   Defaults to a per-user cache directory.
#' @param url Schedule JSON URL (overridable for tests/mirrors).
#' @param refresh If `FALSE` and a cached payload exists, reuse it.
#' @return Invisibly, a list with `path`, `provenance_path` and
#'   `provenance`. Errors loudly on HTTP failure, an HTML/denial page,
#'   or schema drift; the raw response is still cached for inspection
#'   when one was received.
#' @export
fetch_nba_schedule_cdn <- function(cache_dir = NULL,
                                   url = cdn_schedule_url(),
                                   refresh = TRUE) {
  if (is.null(cache_dir)) {
    cache_dir <- file.path(tools::R_user_dir("airball", "cache"), "cdn")
  }
  dir.create(cache_dir, showWarnings = FALSE, recursive = TRUE)
  raw_path <- file.path(cache_dir, "scheduleLeagueV2_1.json")
  prov_path <- file.path(cache_dir, "scheduleLeagueV2_1.provenance.json")

  if (!refresh && file.exists(raw_path)) {
    payload <- parse_schedule_cdn(raw_path)
    return(invisible(list(path = raw_path, provenance_path = prov_path,
                          provenance = attr(payload, "provenance"),
                          schedule = payload, from_cache = TRUE)))
  }

  fetched_at <- format(Sys.time(), tz = "UTC", format = "%Y-%m-%dT%H:%M:%SZ")
  airball_progress("fetching schedule from the NBA CDN ...")
  resp <- httr2::request(url) |>
    httr2::req_user_agent("airball R package (schedule fetch)") |>
    httr2::req_error(is_error = function(resp) FALSE) |>
    httr2::req_perform()
  status <- httr2::resp_status(resp)
  body <- httr2::resp_body_string(resp)

  provenance <- list(
    source = "nba_cdn_scheduleLeagueV2",
    url = url,
    fetched_at_utc = fetched_at,
    http_status = status,
    bytes = nchar(body, type = "bytes")
  )

  fail <- function(reason) {
    # Cache whatever came back, with provenance, before failing: a
    # denial page is evidence, and silently dropping it helps nobody.
    # It goes to a side file, never over the last good payload.
    writeLines(body, paste0(raw_path, ".denied"), useBytes = TRUE)
    jsonlite::write_json(c(provenance, list(error = reason)), prov_path,
                         auto_unbox = TRUE, pretty = TRUE)
    stop("NBA CDN schedule fetch failed: ", reason,
         "\n  url: ", url, "\n  http_status: ", status,
         "\n  fetched_at_utc: ", fetched_at,
         "\n  raw response cached at: ", paste0(raw_path, ".denied"),
         "\n  provenance: ", prov_path,
         "\nNo fallback source was substituted by this function ",
         "(fetch_current_schedule() defaults to hoopR). If ",
         "this is an access denial, retry from another network; if ",
         "the schema drifted, update parse_schedule_cdn() against ",
         "the cached payload.",
         call. = FALSE)
  }

  if (status != 200L) fail(paste0("HTTP ", status))
  if (!grepl("^\\s*\\{", body)) {
    fail("response is not JSON (HTML/denial page?)")
  }
  payload <- tryCatch(
    parse_schedule_cdn_text(body),
    error = function(e) fail(paste0("schema validation: ",
                                    conditionMessage(e)))
  )
  writeLines(body, raw_path, useBytes = TRUE)
  jsonlite::write_json(provenance, prov_path, auto_unbox = TRUE,
                       pretty = TRUE)
  attr(payload, "provenance") <- provenance
  invisible(list(path = raw_path, provenance_path = prov_path,
                 provenance = provenance, schedule = payload,
                 from_cache = FALSE))
}

#' Parse + schema-validate an NBA CDN schedule payload
#'
#' Pure function: no network. Accepts a file path or an already-parsed
#' list. This is the unit under test against the frozen fixture.
#'
#' @param x Path to a scheduleLeagueV2 JSON file, or a parsed list.
#' @return Data frame, one row per game, with `game_id_nba` preserved
#'   (character), `game_id_espn = NA` (filled later via crosswalk),
#'   UTC tip-off, arena name/city/state, scores (`NA` until played).
#' @export
parse_schedule_cdn <- function(x) {
  if (is.character(x) && length(x) == 1L && file.exists(x)) {
    parse_schedule_cdn_text(paste(readLines(x, warn = FALSE),
                                  collapse = "\n"))
  } else if (is.list(x)) {
    parse_schedule_cdn_list(x)
  } else {
    stop("`x` must be a path to a CDN schedule JSON file or a parsed list.",
         call. = FALSE)
  }
}

parse_schedule_cdn_text <- function(text) {
  if (!grepl("^\\s*\\{", text)) {
    stop("payload is not JSON (starts with: ",
         substr(gsub("\\s+", " ", text), 1, 80), ")", call. = FALSE)
  }
  parsed <- tryCatch(jsonlite::fromJSON(text, simplifyVector = FALSE),
                     error = function(e) {
                       stop("payload is not valid JSON: ",
                            conditionMessage(e), call. = FALSE)
                     })
  parse_schedule_cdn_list(parsed)
}

# First non-NULL field among aliases; schema drift shows up as all NULL.
field <- function(x, aliases) {
  for (a in aliases) if (!is.null(x[[a]])) return(x[[a]])
  NULL
}

parse_schedule_cdn_list <- function(parsed) {
  sched <- parsed$leagueSchedule
  if (is.null(sched) || is.null(sched$gameDates)) {
    stop("schema drift: expected leagueSchedule$gameDates, found top-level ",
         "keys: ", paste(names(parsed), collapse = ", "), call. = FALSE)
  }
  season_year <- sched$seasonYear %||% NA_character_

  rows <- list()
  for (gd in sched$gameDates) {
    for (g in gd$games %||% list()) {
      home <- g$homeTeam; away <- g$awayTeam
      game_id <- field(g, c("gameId", "game_id"))
      tipoff <- field(g, c("gameDateTimeUTC", "gameDateTimeUtc",
                           "game_date_time_utc"))
      if (is.null(game_id) || is.null(tipoff) ||
          is.null(home$teamTricode) || is.null(away$teamTricode)) {
        stop("schema drift: a game is missing gameId / gameDateTimeUTC / ",
             "team tricodes. Keys seen: ",
             paste(names(g), collapse = ", "), call. = FALSE)
      }
      status <- field(g, c("gameStatus", "game_status")) %||% NA_integer_
      rows[[length(rows) + 1L]] <- data.frame(
        game_id_nba = as.character(game_id),
        game_id_espn = NA_character_,
        season = season_year,
        season_phase = phase_from_game_id(as.character(game_id)),
        tipoff_utc = as.POSIXct(sub("Z$", "", tipoff),
                                format = "%Y-%m-%dT%H:%M:%S", tz = "UTC"),
        game_status = as.integer(status),
        postponed = identical(field(g, c("postponedStatus")), "Y"),
        is_neutral_site = isTRUE(field(g, c("isNeutral",
                                            "is_neutral_site"))),
        arena_name = field(g, c("arenaName", "arena_name")) %||% NA_character_,
        arena_city = field(g, c("arenaCity", "arena_city")) %||% NA_character_,
        arena_state = field(g, c("arenaState", "arena_state")) %||% NA_character_,
        home_team = home$teamTricode,
        away_team = away$teamTricode,
        home_team_name = paste(home$teamCity, home$teamName),
        away_team_name = paste(away$teamCity, away$teamName),
        # CDN reports 0-0 for unplayed games; that is a sentinel, not a
        # score. Unplayed (status 1) -> NA.
        home_score = if (identical(as.integer(status), 1L)) NA_integer_
                     else as.integer(home$score %||% NA_integer_),
        away_score = if (identical(as.integer(status), 1L)) NA_integer_
                     else as.integer(away$score %||% NA_integer_),
        stringsAsFactors = FALSE
      )
    }
  }
  if (!length(rows)) stop("schema drift: zero games parsed.", call. = FALSE)
  out <- do.call(rbind, rows)
  # Shared canonical validation: identical contract to hoopR path.
  out <- validate_canonical_schedule(out, source = "nba_cdn")
  attr(out, "provenance") <- list(source = "nba_cdn_scheduleLeagueV2",
                                  season = season_year,
                                  games = nrow(out))
  out
}

# Official game_id prefix encodes season type: 001 preseason,
# 002 regular, 003 all-star, 004 playoffs, 005 play-in, 006 cup final.
phase_from_game_id <- function(game_id) {
  prefix <- substr(game_id, 1, 3)
  unname(c("001" = "preseason", "002" = "regular", "003" = "all_star",
           "004" = "playoffs", "005" = "play_in",
           "006" = "cup_final")[prefix] %||% NA_character_)
}

`%||%` <- function(a, b) if (is.null(a)) b else a
