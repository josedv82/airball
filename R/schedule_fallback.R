#' Current-season schedule: hoopR primary, NBA CDN opt-in
#'
#' Live verification 2026-12-22: the NBA CDN schedule endpoint
#' returned Akamai 403 "Access Denied" (and HTTP/2 stream resets)
#' from both the development environment and a normal residential
#' network, including with browser-style headers. hoopR is therefore
#' the default primary current-season source; the thin CDN fetcher
#' remains available opt-in (`source = "cdn"`, or `"auto"` for
#' CDN-first with hoopR fallback) for networks where it is reachable.
#' Both paths map to the *identical* canonical schema, any switch
#' warns loudly, and provenance always names the source actually used.
#'
#' hoopR stays in Suggests, never Imports (its dependency weight is
#' the nbastatR failure mode). Without hoopR installed, a CDN failure
#' is a loud error that says so.
#'
#' Known granularity loss on the fallback path \[VERIFY on first live
#' run\]: ESPN `season_type` distinguishes preseason / regular /
#' postseason only, so play-in games arrive as `"playoffs"`, not
#' `"play_in"`, and the NBA Cup final is not distinguished either.
#' `game_id_nba` is `NA` unless a crosswalk is supplied;
#' `game_id_espn` is always preserved. Neither id is ever overwritten.

# Canonical schedule schema: the contract both readers must satisfy.
canonical_schedule_columns <- function() {
  c("game_id_nba", "game_id_espn", "season", "season_phase",
    "tipoff_utc", "game_status", "postponed", "is_neutral_site",
    "arena_name", "arena_city", "arena_state", "home_team",
    "away_team", "home_team_name", "away_team_name", "home_score",
    "away_score")
}

#' Validate a canonical schedule table (shared by CDN + hoopR paths)
#'
#' Fails loudly on schema drift. Returns the table sorted by tip-off,
#' invisibly unchanged otherwise.
#' @param schedule Data frame to validate.
#' @param source Label used in error messages / provenance.
#' @export
validate_canonical_schedule <- function(schedule, source = "schedule") {
  missing_cols <- setdiff(canonical_schedule_columns(), names(schedule))
  if (length(missing_cols)) {
    stop("schema drift (", source, "): missing canonical columns: ",
         paste(missing_cols, collapse = ", "), call. = FALSE)
  }
  if (!nrow(schedule)) {
    stop("schema drift (", source, "): zero games.", call. = FALSE)
  }
  if (!inherits(schedule$tipoff_utc, "POSIXct") ||
      !identical(attr(schedule$tipoff_utc, "tzone"), "UTC")) {
    stop("schema drift (", source, "): tipoff_utc must be POSIXct in UTC.",
         call. = FALSE)
  }
  if (anyNA(schedule$tipoff_utc)) {
    stop("schema drift (", source, "): ", sum(is.na(schedule$tipoff_utc)),
         " game(s) have no tip-off instant; refusing to guess one.",
         call. = FALSE)
  }
  no_id <- is.na(schedule$game_id_nba) & is.na(schedule$game_id_espn)
  if (any(no_id)) {
    stop("schema drift (", source, "): ", sum(no_id),
         " game(s) have neither game_id_nba nor game_id_espn.",
         call. = FALSE)
  }
  for (id_col in c("game_id_nba", "game_id_espn")) {
    ids <- schedule[[id_col]][!is.na(schedule[[id_col]])]
    if (anyDuplicated(ids)) {
      stop("schema drift (", source, "): duplicated ", id_col, " values.",
           call. = FALSE)
    }
  }
  if (anyNA(schedule$home_team) || anyNA(schedule$away_team) ||
      any(schedule$home_team == schedule$away_team)) {
    stop("schema drift (", source,
         "): home/away tricodes missing or identical.", call. = FALSE)
  }
  phases <- c("preseason", "regular", "all_star", "playoffs",
              "play_in", "cup_final")
  bad_phase <- setdiff(unique(schedule$season_phase[!is.na(
    schedule$season_phase)]), phases)
  if (length(bad_phase)) {
    stop("schema drift (", source, "): unknown season_phase: ",
         paste(bad_phase, collapse = ", "), call. = FALSE)
  }
  # Unplayed games must carry NA scores, never the 0-0 sentinel.
  unplayed <- !is.na(schedule$game_status) & schedule$game_status == 1L
  if (any(unplayed & (!is.na(schedule$home_score) |
                      !is.na(schedule$away_score)))) {
    stop("schema drift (", source,
         "): unplayed games carry scores; expected NA.", call. = FALSE)
  }
  schedule <- schedule[order(schedule$tipoff_utc), ]
  rownames(schedule) <- NULL
  schedule
}

# ESPN abbreviations -> NBA tricodes used by the venue table.
# Verified against ESPN's documented team abbreviations; historical
# codes (SEA, VAN, NJN, ...) are left untouched rather than guessed.
normalize_espn_tricode <- function(x) {
  map <- c(GS = "GSW", NO = "NOP", NY = "NYK", SA = "SAS",
           UTAH = "UTA", WSH = "WAS", PHO = "PHX")
  hit <- x %in% names(map)
  x[hit] <- unname(map[x[hit]])
  x
}

# hoopR/ESPN season is the END year (2027 = 2026-27); airball's
# canonical season label matches the CDN's seasonYear ("2026-27").
season_label_from_end_year <- function(end_year) {
  end_year <- as.integer(end_year)
  ifelse(is.na(end_year), NA_character_,
         sprintf("%d-%02d", end_year - 1L, end_year %% 100L))
}

# ESPN season_type: 1 preseason, 2 regular, 3 postseason, 4 offseason
# (SportsDataverse documentation). Play-in / cup final are inside
# postseason on this path \[VERIFY\]; unknown stays NA, never guessed.
phase_from_espn_season_type <- function(x) {
  unname(c("1" = "preseason", "2" = "regular",
           "3" = "playoffs")[as.character(x)] %||% NA_character_)
}

# ESPN status_type_state: "pre" / "in" / "post" -> CDN game_status
# 1 scheduled / 2 live / 3 final. Completed flag wins over state.
status_from_espn <- function(state, completed) {
  out <- unname(c(pre = 1L, `in` = 2L, post = 3L)[
    tolower(as.character(state))] %||% NA_integer_)
  out[!is.na(completed) & completed] <- 3L
  as.integer(out)
}

as_utc_posixct <- function(x) {
  if (inherits(x, "POSIXct")) {
    # Same instant, UTC label: hoopR documents game_date_time as
    # POSIXct; its display tz is not trusted, the instant is.
    return(.POSIXct(as.numeric(x), tz = "UTC"))
  }
  x <- as.character(x)
  out <- as.POSIXct(sub("Z$", "", x),
                    format = "%Y-%m-%dT%H:%M:%S", tz = "UTC")
  retry <- is.na(out) & !is.na(x)
  if (any(retry)) {
    out[retry] <- as.POSIXct(x[retry], tz = "UTC",
                             tryFormats = c("%Y-%m-%d %H:%M:%S",
                                            "%Y-%m-%dT%H:%M:%S%z",
                                            "%Y-%m-%d"))
  }
  out
}

#' Map raw hoopR schedule output to the canonical schema (pure)
#'
#' Column names are those documented for `hoopR::load_nba_schedule()`
#' (CRAN reference, checked 2026-12-13): `game_id` (ESPN id),
#' `season` (end year), `season_type`, `game_date_time`,
#' `venue_full_name`, `venue_address_city`, `venue_address_state`,
#' `neutral_site`, `home_abbreviation`, `away_abbreviation`,
#' `home_display_name`, `away_display_name`, `home_score`,
#' `away_score`, `status_type_state`, `status_type_completed`.
#' Aliases are accepted defensively; a missing required column fails
#' with the actual column names. \[VERIFY\] on first live run:
#' `game_date_time` instant/tz handling, unplayed-score convention,
#' and play-in phase granularity (see file header).
#'
#' @param raw Data frame as returned by `hoopR::load_nba_schedule()`.
#' @param crosswalk Optional ESPN<->NBA id crosswalk; fills
#'   `game_id_nba` without ever overwriting an existing id.
#' @export
map_hoopr_schedule <- function(raw, crosswalk = NULL) {
  if (!is.data.frame(raw) || !nrow(raw)) {
    stop("hoopR schedule is empty; refusing to substitute another ",
         "season or source silently.", call. = FALSE)
  }
  opt <- function(aliases) pick_col(raw, aliases, required = FALSE)
  status <- status_from_espn(
    opt(c("status_type_state", "status_state")),
    opt(c("status_type_completed", "completed")))
  home_score <- as.integer(opt(c("home_score")))
  away_score <- as.integer(opt(c("away_score")))
  # Unplayed: NA, never ESPN's 0-0 placeholder. A 0-0 "final" is a
  # sentinel too, not a score.
  sentinel <- (!is.na(status) & status == 1L) |
    (!is.na(home_score) & !is.na(away_score) &
     home_score == 0L & away_score == 0L)
  home_score[sentinel] <- NA_integer_
  away_score[sentinel] <- NA_integer_
  status_text <- paste(opt(c("status_type_name")),
                       opt(c("status_type_description")),
                       opt(c("status_type_detail")))
  out <- data.frame(
    game_id_nba = NA_character_,
    game_id_espn = as.character(pick_col(raw, c("game_id", "id"))),
    season = season_label_from_end_year(
      pick_col(raw, c("season", "season_year"))),
    season_phase = phase_from_espn_season_type(
      pick_col(raw, c("season_type"))),
    tipoff_utc = as_utc_posixct(pick_col(
      raw, c("game_date_time", "game_date_time_utc", "start_date"))),
    game_status = status,
    postponed = grepl("postpon", status_text, ignore.case = TRUE),
    is_neutral_site = as.logical(opt(c("neutral_site",
                                       "is_neutral_site"))) %in% TRUE,
    arena_name = as.character(opt(c("venue_full_name", "venue_name"))),
    arena_city = as.character(opt(c("venue_address_city",
                                    "venue_city", "city"))),
    arena_state = as.character(opt(c("venue_address_state",
                                     "venue_state", "state"))),
    home_team = normalize_espn_tricode(as.character(pick_col(
      raw, c("home_abbreviation", "home_team_abbreviation")))),
    away_team = normalize_espn_tricode(as.character(pick_col(
      raw, c("away_abbreviation", "away_team_abbreviation")))),
    home_team_name = as.character(opt(c("home_display_name",
                                        "home_team_name", "home_name"))),
    away_team_name = as.character(opt(c("away_display_name",
                                        "away_team_name", "away_name"))),
    home_score = home_score,
    away_score = away_score,
    stringsAsFactors = FALSE
  )
  out <- validate_canonical_schedule(out, source = "hoopR::load_nba_schedule")
  if (!is.null(crosswalk)) out <- apply_game_id_crosswalk(out, crosswalk)
  attr(out, "provenance") <- list(
    source = "hoopR::load_nba_schedule",
    seasons = sort(unique(out$season)),
    games = nrow(out),
    game_id_nba_missing = sum(is.na(out$game_id_nba)))
  out
}

#' Current/future schedule via hoopR (fallback reader)
#'
#' @param seasons Season *start* years (airball convention, e.g.
#'   2026 for 2026-27); converted to hoopR's end-year convention
#'   internally. Defaults to the current season.
#' @param crosswalk Optional ESPN<->NBA id crosswalk.
#' @param loader Injectable raw loader for tests; defaults to
#'   `hoopR::load_nba_schedule`. Must accept end-year `seasons`.
#' @export
load_schedule_hoopr <- function(seasons = NULL, crosswalk = NULL,
                                loader = NULL) {
  if (is.null(seasons)) seasons <- current_season_start_year()
  if (is.null(loader)) {
    require_hoopr("hoopR schedule fallback")
    loader <- function(seasons) hoopR::load_nba_schedule(seasons = seasons)
  }
  raw <- with_airball_progress(
    paste0("downloading schedule via hoopR for season(s) ",
           paste(seasons, collapse = ", ")),
    loader(seasons = as.integer(seasons) + 1L))  # end-year convention
  out <- map_hoopr_schedule(raw, crosswalk = crosswalk)
  prov <- attr(out, "provenance")
  prov$requested_start_years <- as.integer(seasons)
  prov$fetched_at_utc <- format(Sys.time(), tz = "UTC",
                                format = "%Y-%m-%dT%H:%M:%SZ")
  attr(out, "provenance") <- prov
  out
}

#' Current-season schedule: hoopR primary, CDN opt-in
#'
#' @param source `"hoopr"` (default): hoopR only; the NBA CDN is not
#'   attempted (it denies programmatic access, verified 2026-12-22).
#'   `"auto"`: CDN first, hoopR on failure with a warning naming the
#'   switch. `"cdn"`: CDN only, loud failure.
#' @param cache_dir CDN cache directory; see [fetch_nba_schedule_cdn()].
#' @param crosswalk Optional ESPN<->NBA id crosswalk, applied on
#'   either path without overwriting existing ids.
#' @param cdn_fetcher,hoopr_loader Injectable for tests.
#' @return List with `schedule` (canonical schema), `provenance`
#'   (names the source actually used, plus `fallback_reason` when the
#'   fallback fired), and `source_used` (`"nba_cdn"` or `"hoopR"`).
#' @export
fetch_current_schedule <- function(source = c("hoopr", "auto", "cdn"),
                                   cache_dir = NULL, crosswalk = NULL,
                                   cdn_fetcher = NULL,
                                   hoopr_loader = NULL) {
  source <- match.arg(source)
  if (is.null(cdn_fetcher)) {
    cdn_fetcher <- function() fetch_nba_schedule_cdn(cache_dir = cache_dir)
  }
  if (source == "hoopr") {
    airball_progress("reading current-season schedule via hoopR ",
                     "(source = \"hoopr\"); NBA CDN not attempted.")
    sched <- load_schedule_hoopr(crosswalk = crosswalk,
                                 loader = hoopr_loader)
    return(list(schedule = sched, provenance = attr(sched, "provenance"),
                source_used = "hoopR"))
  }
  cdn <- tryCatch(cdn_fetcher(), error = function(e) e)
  if (!inherits(cdn, "error")) {
    sched <- validate_canonical_schedule(cdn$schedule,
                                         source = "nba_cdn")
    if (!is.null(crosswalk)) {
      sched <- apply_game_id_crosswalk(sched, crosswalk)
    }
    prov <- cdn$provenance %||% attr(sched, "provenance")
    prov$source_used <- "nba_cdn"
    attr(sched, "provenance") <- prov
    return(list(schedule = sched, provenance = prov,
                source_used = "nba_cdn"))
  }
  if (source == "cdn") stop(cdn)  # loud, no substitution
  warning("airball: NBA CDN schedule fetch failed (",
          conditionMessage(cdn),
          "); falling back to hoopR::load_nba_schedule() for the ",
          "current season. Provenance on the result names hoopR as ",
          "the source actually used.", call. = FALSE)
  sched <- tryCatch(
    load_schedule_hoopr(crosswalk = crosswalk, loader = hoopr_loader),
    error = function(e) {
      stop("Both schedule sources failed.\n  NBA CDN: ",
           conditionMessage(cdn), "\n  hoopR fallback: ",
           conditionMessage(e), call. = FALSE)
    })
  prov <- attr(sched, "provenance")
  prov$source_used <- "hoopR"
  prov$fallback_reason <- conditionMessage(cdn)
  attr(sched, "provenance") <- prov
  list(schedule = sched, provenance = prov, source_used = "hoopR")
}
