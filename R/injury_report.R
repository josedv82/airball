#' Who is out, game by game, from the official NBA injury report
#'
#' One row per listed player per game, taken from the last version of
#' the league's injury report for that game. This is the function to
#' use for "who was out against Boston" or "who is out tonight".
#' [nba_injuries()] turns the same rows into spells.
#'
#' Teams file a report the day before a game and keep changing it
#' until tip-off, so a player can be questionable in the morning and
#' available at night. Only the last version counts here.
#'
#' Two sources are joined. The archive (the season file published by
#' the sportsdataverse project, every version since December 2018) is
#' updated about once a day. The live report is the PDF the NBA
#' publishes every 15 minutes; it fills the days the archive does not
#' have yet, up to now. A live report that cannot be read in full is
#' not used. Before the live reader is trusted it has to give the
#' same rows as the archive for a report that is in both.
#'
#' Regular season, play-in, playoffs and NBA Cup are here; preseason
#' games are not.
#'
#' @param season Season start year, e.g. `2026` for 2026-27. Default:
#'   the season `date` falls in, or the current one.
#' @param date Optional game date, or a vector of them.
#' @param team Optional tricode, nickname or full name.
#' @param current `TRUE` returns one game per team: the newest game
#'   the team has filed a report for. Use it for "who is out now".
#' @param live Read the NBA's newest PDFs for the days the archive
#'   does not have yet. Needs `pdftools` or the `pdftotext` binary.
#' @param previous Optional result of an earlier call for the same
#'   season. The archive is then not downloaded again; only reports
#'   published since are read.
#' @param cache_dir Optional directory for the season files, as in
#'   [nba_injuries()].
#'
#' @return A tibble with
#'   \describe{
#'     \item{Season, Date, Team, Opponent, Location}{The game. `Team`
#'       and `Opponent` are tricodes, `Location` is `"Home"` or
#'       `"Away"`.}
#'     \item{Filed}{`FALSE` when the team has not sent its report
#'       yet. Then the list is unknown, which is not the same as
#'       nobody being out.}
#'     \item{Player, PlayerID, Status}{`Status` is `"Out"`,
#'       `"Doubtful"`, `"Questionable"`, `"Probable"` or
#'       `"Available"`. A team that filed and listed nobody has one
#'       row with `Player = NA`.}
#'     \item{Reason, Type}{The reason as reported, and its type:
#'       `"injury"` (injury or illness), `"g_league"`, `"rest"`,
#'       `"personal"`, `"suspension"` or `"other"`.}
#'     \item{OutSince, MissedBefore}{For players who are out: the
#'       first game of this absence, and how many games in a row he
#'       had already missed before this one.}
#'     \item{ReportTime, Source}{When that version was published
#'       (UTC), and `"archive"` or `"live"`.}
#'   }
#'   `attr(x, "live_check")` says whether the live reader matched the
#'   archive, and `attr(x, "report_time")` is the newest report read.
#' @export
#' @examples
#' \dontrun{
#' # Who is out now, every team
#' now <- nba_injury_report(current = TRUE)
#' subset(now, Status == "Out" & Type != "g_league")
#'
#' # Denver, one night
#' nba_injury_report(date = "2026-12-23", team = "DEN")
#'
#' # A whole season
#' nba_injury_report(season = 2025)
#' }
nba_injury_report <- function(season = NULL, date = NULL, team = NULL,
                              current = FALSE, live = TRUE,
                              previous = NULL, cache_dir = NULL) {
  if (!is.null(date)) date <- as.Date(date)
  if (is.null(season)) {
    season <- .injury_season_of(if (is.null(date)) Sys.Date()
                                else max(date))
  }
  season <- as.integer(season)
  if (length(season) != 1L || is.na(season) || season < 2018L) {
    stop("Injury reports start in 2018-19: `season` must be one ",
         "start year from 2018.", call. = FALSE)
  }
  tri <- NULL
  if (!is.null(team)) {
    tri <- .injury_tricode(.injury_resolve_team(team))
  }
  check <- NA
  if (is.null(previous)) {
    versions <- .injury_archive_rows(season, cache_dir)
    final <- .injury_final(versions, "archive")
    since <- max(versions$at)
  } else {
    final <- .injury_from_previous(previous)
    since <- max(final$at)
    versions <- NULL
    check <- attr(previous, "live_check")
  }
  if (isTRUE(live) && season == .injury_season_of(Sys.Date())) {
    extra <- .injury_live_since(since, versions, final)
    check <- if (is.null(versions)) check else extra$check
    if (!is.null(extra$rows)) {
      newer <- .injury_final(extra$rows, "live")
      newer$player_id <- .injury_ids(newer, final)
      # A newer version of the same game replaces the old one.
      gone <- paste(final$date, final$tri) %in%
        paste(newer$date, newer$tri)
      final <- rbind(final[!gone, ], newer)
    }
  }
  out <- .injury_runs(final)
  newest <- max(out$at)
  if (!is.null(tri)) out <- out[out$tri == tri, ]
  if (isTRUE(current)) out <- .injury_newest_filed(out)
  if (!is.null(date)) out <- out[out$date %in% date, ]
  res <- dplyr::as_tibble(data.frame(
    Season = rep(season, nrow(out)), Date = out$date, Team = out$tri,
    Opponent = out$opp, Location = ifelse(out$home, "Home", "Away"),
    Filed = out$filed, Player = out$player,
    PlayerID = out$player_id, Status = out$status,
    Reason = .injury_plain_reason(out$reason), Type = out$type,
    OutSince = out$since, MissedBefore = out$missed,
    ReportTime = .injury_as_utc(out$at), Source = out$source,
    stringsAsFactors = FALSE))
  attr(res, "live_check") <- check
  attr(res, "report_time") <- .injury_as_utc(newest)
  attr(res, "raw_reason") <- out$reason
  res
}

# --- names, teams, times ------------------------------------------

.injury_season_of <- function(d) {
  d <- as.Date(d)
  y <- as.integer(format(d, "%Y"))
  bubble <- d >= as.Date("2020-09-01") & d <= as.Date("2020-10-11")
  ifelse(as.integer(format(d, "%m")) >= 9L & !bubble, y, y - 1L)
}

.injury_tricode <- function(full) {
  full <- sub("^Los Angeles Clippers$", "LA Clippers", full)
  names(.injury_team_full)[match(full, .injury_team_full)]
}

# Report times are New York clock times. They are kept as plain
# clock times (tz "UTC" in name only) until the very end.
.injury_as_utc <- function(clock) {
  x <- as.POSIXct(format(clock, "%Y-%m-%d %H:%M:%S"),
                  tz = "America/New_York")
  attr(x, "tzone") <- "UTC"
  x
}

.injury_now_clock <- function(now = Sys.time()) {
  as.POSIXct(format(now, "%Y-%m-%d %H:%M:%S",
                    tz = "America/New_York"), tz = "UTC")
}

# Accented letters to plain ones, by hand: iconv() depends on the
# locale and drops them in the C locale of a server.
.injury_accents <- c(
  a = paste0("\u00c0\u00c1\u00c2\u00c3\u00c4\u00c5\u00e0\u00e1",
             "\u00e2\u00e3\u00e4\u00e5\u0100\u0101\u0102\u0103",
             "\u0104\u0105"),
  c = paste0("\u00c7\u00e7\u0106\u0107\u0108\u0109\u010a\u010b",
             "\u010c\u010d"),
  d = "\u010e\u010f\u0110\u0111",
  e = paste0("\u00c8\u00c9\u00ca\u00cb\u00e8\u00e9\u00ea\u00eb",
             "\u0112\u0113\u0114\u0115\u0116\u0117\u0118\u0119",
             "\u011a\u011b"),
  g = "\u011c\u011d\u011e\u011f\u0120\u0121\u0122\u0123",
  h = "\u0124\u0125",
  i = paste0("\u00cc\u00cd\u00ce\u00cf\u00ec\u00ed\u00ee\u00ef",
             "\u0128\u0129\u012a\u012b\u012c\u012d\u012e\u012f",
             "\u0130\u0131"),
  j = "\u0134\u0135",
  k = "\u0136\u0137",
  l = "\u0139\u013a\u013b\u013c\u013d\u013e\u0141\u0142",
  n = "\u00d1\u00f1\u0143\u0144\u0145\u0146\u0147\u0148",
  o = paste0("\u00d2\u00d3\u00d4\u00d5\u00d6\u00d8\u00f2\u00f3",
             "\u00f4\u00f5\u00f6\u00f8\u014c\u014d\u014e\u014f",
             "\u0150\u0151"),
  r = "\u0154\u0155\u0156\u0157\u0158\u0159",
  s = paste0("\u015a\u015b\u015c\u015d\u015e\u015f\u0160\u0161",
             "\u017f"),
  t = "\u0162\u0163\u0164\u0165",
  u = paste0("\u00d9\u00da\u00db\u00dc\u00f9\u00fa\u00fb\u00fc",
             "\u0168\u0169\u016a\u016b\u016c\u016d\u016e\u016f",
             "\u0170\u0171\u0172\u0173"),
  w = "\u0174\u0175",
  y = "\u00dd\u00fd\u00ff\u0176\u0177\u0178",
  z = "\u0179\u017a\u017b\u017c\u017d\u017e")

# The same key for every spelling: no accents, dots or suffix.
.injury_name_key <- function(x) {
  x <- enc2utf8(as.character(x))
  x <- chartr(paste(.injury_accents, collapse = ""),
              paste(strrep(names(.injury_accents), nchar(.injury_accents)),
                    collapse = ""), x)
  x <- tolower(gsub("-", " ", x))
  x <- trimws(gsub(" +", " ", gsub("[^a-z ]", "", x)))
  sub(" (jr|sr|ii|iii|iv|v)$", "", x)
}

.injury_type <- function(reason) {
  r <- tolower(reason)
  out <- rep("other", length(r))
  out[grepl("^personal", r)] <- "personal"
  out[grepl("suspension", r)] <- "suspension"
  out[grepl(paste0("injury|illness|surger|sprain|strain|soreness|",
                   "return to competition|concussion|recovery|",
                   "inflammation|health and safety|self isolating"),
            r)] <- "injury"
  out[grepl("^rest\\b", r)] <- "rest"
  out[grepl("^g league", r)] <- "g_league"
  out[is.na(reason)] <- NA_character_
  out
}

# "Injury/Illness - Left Ankle; Sprain" -> "Left Ankle Sprain"
.injury_plain_reason <- function(x) {
  vapply(x, function(one) {
    if (is.na(one)) return(NA_character_)
    one <- gsub("Injury/Illness\\s*-\\s*", "", one)
    one <- gsub("(^|\\s)N/A(?=[\\s;]|$)", "\\1", one, perl = TRUE,
                ignore.case = TRUE)
    parts <- gsub("^[ -]+|[ -]+$", "", strsplit(one, ";")[[1]])
    parts <- unique(parts[nzchar(parts)])
    one <- gsub("\\s+", " ", paste(parts, collapse = " "))
    if (!nzchar(one)) return("No reason given")
    paste0(toupper(substr(one, 1L, 1L)), substring(one, 2L))
  }, character(1), USE.NAMES = FALSE)
}

# --- the archive ---------------------------------------------------

# One season file as published, optionally kept in cache_dir.
.injury_archive <- function(season, cache_dir = NULL) {
  cache_file <- if (!is.null(cache_dir)) {
    dir.create(cache_dir, showWarnings = FALSE, recursive = TRUE)
    file.path(cache_dir, sprintf("nba-injury-report-%d.rds", season))
  }
  # Past seasons do not change; the current one is read again.
  if (!is.null(cache_file) && file.exists(cache_file) &&
      season < .injury_season_of(Sys.Date())) {
    frame <- tryCatch(readRDS(cache_file), error = function(e) NULL)
    if (!is.null(frame)) {
      airball_progress("injury history ", season, "-", season + 1,
                       " from cache (", nrow(frame), " rows)")
      return(frame)
    }
  }
  # Named by season END year (2019 = 2018-19); hoopR 3.1.0 does not
  # export its loader, so fetch directly.
  url <- sprintf(paste0("https://github.com/sportsdataverse/",
    "sportsdataverse-data/releases/download/",
    "nba_stats_injury_report/injury_report_%d.rds"), season + 1L)
  tmp <- tempfile(fileext = ".rds")
  on.exit(unlink(tmp))
  frame <- with_airball_progress(
    sprintf("loading injury history %d-%d", season, season + 1), {
      status <- utils::download.file(url, tmp, quiet = TRUE, mode = "wb")
      if (!identical(as.integer(status), 0L) || !file.exists(tmp) ||
          file.size(tmp) == 0) {
        stop("Could not download injury history from ", url,
             call. = FALSE)
      }
      as.data.frame(readRDS(tmp))
    })
  if (!is.null(cache_file)) saveRDS(frame, cache_file)
  frame
}

# Every row of every version of one season, in one shape. Three season
# files start with the preseason, which is not part of any count here.
.injury_opening <- c("2019" = "2019-10-22", "2020" = "2020-12-22",
                     "2021" = "2021-10-19")

.injury_archive_rows <- function(season, cache_dir = NULL) {
  rows <- .injury_shape(.injury_archive(season, cache_dir))
  opening <- .injury_opening[as.character(season)]
  if (!is.na(opening)) rows <- rows[rows$date >= as.Date(opening), ]
  rows
}

.injury_shape <- function(raw) {
  needed <- c("report_datetime", "game_date", "report_matchup", "team",
              "report_player_name", "current_status", "reason")
  if (!all(needed %in% names(raw))) {
    stop("Injury report schema changed; missing: ",
         paste(setdiff(needed, names(raw)), collapse = ", "),
         call. = FALSE)
  }
  reason <- raw$reason
  # 2018-19 and part of 2019-20 carry the type in `category` and
  # free text in `reason`; later seasons have both in `reason`.
  if ("category" %in% names(raw)) {
    cat_ok <- !is.na(raw$category) & nzchar(raw$category) &
      raw$category != "-"
    text <- ifelse(is.na(reason) | reason %in% c("-", ""), "", reason)
    add <- cat_ok & !startsWith(text, as.character(raw$category))
    reason[add] <- ifelse(nzchar(text[add]),
                          paste(raw$category[add], "-", text[add]),
                          as.character(raw$category[add]))
  }
  id <- if ("person_id" %in% names(raw)) {
    suppressWarnings(as.numeric(as.character(raw$person_id)))
  } else rep(NA_real_, nrow(raw))
  rows <- data.frame(
    # The archive has New York clock times, stored as if they were UTC.
    # Without tz = "UTC" here they moved by the time zone of the computer.
    at = as.POSIXct(format(raw$report_datetime, "%Y-%m-%d %H:%M:%S",
                           tz = "UTC"), tz = "UTC"),
    date = as.Date(raw$game_date), match = raw$report_matchup,
    tri = .injury_tricode(raw$team),
    player = raw$report_player_name, status = raw$current_status,
    reason = reason,
    player_id = ifelse(is.na(id), NA_character_,
                       format(id, scientific = FALSE, trim = TRUE)),
    stringsAsFactors = FALSE)
  # All-Star and exhibition sides are not NBA teams.
  rows[!is.na(rows$tri) & !is.na(rows$match) & !is.na(rows$at), ]
}

# --- the live report ------------------------------------------------

.injury_unreadable <- function(...) {
  stop(structure(class = c("injury_unreadable", "error", "condition"),
                 list(message = paste0("Injury report not used: ", ...),
                      call = NULL)))
}

# Rows of one official report, from pdftotext -layout or
# pdftools::pdf_text output. Strict: anything on the page that does
# not end up in a row is an error, never a silently shorter list.
parse_injury_report_games <- function(pages) {
  text <- gsub("\f", "\n", paste(pages, collapse = "\n"), fixed = TRUE)
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
  title <- regmatches(text, regexec(paste0(
    "Injury Report: (\\d\\d/\\d\\d/\\d\\d) (\\d\\d:\\d\\d [AP]M)"),
    text))[[1]]
  if (length(title) != 3L) .injury_unreadable("no title")
  at <- .injury_clock(title[2], title[3])
  page <- regmatches(lines, regexpr("Page \\d+ of \\d+", lines))
  total <- unique(sub(".* of ", "", page))
  if (length(total) != 1L ||
      length(unique(page)) != as.integer(total)) {
    .injury_unreadable("a page is missing")
  }
  status_at <- paste0("(?:(?<=\\s\\s)|^)(Out|Doubtful|Questionable|",
                      "Probable|Available)(?=\\s\\s|\\s*$)")
  lead_at <- paste0("^\\s*(\\d\\d/\\d\\d/\\d{4})?\\s*",
                    "(\\d\\d:\\d\\d \\(ET\\))?\\s*",
                    "([A-Z]{3}@[A-Z]{3})?\\s*")
  teams <- c(unname(.injury_team_full), "Los Angeles Clippers")
  teams <- teams[order(-nchar(teams))]
  furniture <- "Injury Report: |Page \\d+ of \\d+|Game Date\\s+Game Time"

  rows <- list()
  block <- list()
  day <- game <- side <- NA_character_
  statuses <- 0L

  close_block <- function() {
    # One table row takes one, two or three lines: the reason wraps
    # above and below the player's own line.
    if (!length(block)) return(invisible())
    is_row <- vapply(block, function(b) !is.null(b$player), logical(1))
    words <- vapply(block, function(b) b$words, character(1))
    if (!any(is_row)) {          # the reason runs on from the last page
      n <- length(rows)
      if (!n || is.na(rows[[n]]$player)) {
        .injury_unreadable("words without a player: ", words[1])
      }
      rows[[n]]$reason <<- trimws(paste(c(rows[[n]]$reason, words),
                                        collapse = " "))
    } else {
      if (sum(is_row) > 1L && !all(is_row)) {
        .injury_unreadable("two players share one wrapped reason")
      }
      for (i in which(is_row)) {
        row <- block[[i]]
        if (!all(is_row)) row$words <- paste(words, collapse = " ")
        row$reason <- trimws(gsub("\\s+", " ", row$words))
        row$words <- NULL
        rows[[length(rows) + 1L]] <<- row
      }
    }
    block <<- list()
  }

  for (ln in lines) {
    if (!nzchar(trimws(ln)) || grepl(furniture, ln)) {
      close_block()
      next
    }
    m <- regmatches(ln, regexec(lead_at, ln, perl = TRUE))[[1]]
    rest <- substring(ln, nchar(m[1]) + 1L)
    if (nzchar(m[2])) day <- m[2]
    if (nzchar(m[4])) game <- m[4]
    for (tn in teams) {
      if (startsWith(rest, tn)) {
        side <- .injury_tricode(tn)
        rest <- substring(rest, nchar(tn) + 1L)
        break
      }
    }
    base <- list(day = day, game = game, tri = side,
                 player = NA_character_, status = NA_character_,
                 reason = "NOT YET SUBMITTED")
    if (identical(trimws(rest), "NOT YET SUBMITTED")) {
      close_block()
      rows[[length(rows) + 1L]] <- base
      next
    }
    hit <- regexpr(status_at, rest, perl = TRUE)
    if (hit > 0L) {
      statuses <- statuses + 1L
      name <- trimws(substring(rest, 1L, hit - 1L))
      status <- substring(rest, hit,
                          hit + attr(hit, "match.length") - 1L)
      if (!nzchar(name) || is.na(day) || is.na(game) || is.na(side)) {
        .injury_unreadable("a status without a player: ", trimws(ln))
      }
      if (!side %in% strsplit(game, "@", fixed = TRUE)[[1]]) {
        .injury_unreadable(side, " is not playing in ", game)
      }
      base$player <- name
      base$status <- status
      base$words <- trimws(substring(
        rest, hit + attr(hit, "match.length")))
      block[[length(block) + 1L]] <- base
    } else if (nzchar(trimws(rest))) {
      block[[length(block) + 1L]] <- list(words = trimws(rest))
    }
  }
  close_block()
  players <- sum(vapply(rows, function(r) !is.na(r$player), logical(1)))
  if (!length(rows) || players != statuses) {
    .injury_unreadable(players, " players for ", statuses, " statuses")
  }
  pick <- function(nm) vapply(rows, `[[`, character(1), nm)
  data.frame(at = at, date = as.Date(pick("day"), "%m/%d/%Y"),
             match = pick("game"), tri = pick("tri"),
             player = pick("player"), status = pick("status"),
             reason = pick("reason"), player_id = NA_character_,
             stringsAsFactors = FALSE)
}

.injury_clock <- function(day, time) {
  # %p depends on the locale, so the hour is worked out by hand.
  h <- as.integer(substring(time, 1, 2)) %% 12L +
    if (grepl("PM", time)) 12L else 0L
  as.POSIXct(sprintf("%s %02d:%s:00",
                     format(as.Date(day, "%m/%d/%y"), "%Y-%m-%d"), h,
                     substring(time, 4, 5)), tz = "UTC")
}

.injury_live_url <- function(at) {
  h <- as.integer(format(at, "%H"))
  sprintf(paste0("https://ak-static.cms.nba.com/referee/injury/",
                 "Injury-Report_%s_%02d_%s%s.pdf"),
          format(at, "%Y-%m-%d"), if (h %% 12L == 0L) 12L else h %% 12L,
          format(at, "%M"), if (h < 12L) "AM" else "PM")
}

# The report of one quarter of an hour: rows, or NULL when the NBA
# has none for that time. Errors when the site cannot be reached, so
# nobody waits for one time-out after the other, and with class
# injury_unreadable when the report cannot be read in full.
.injury_live_report <- function(at) {
  tmp <- tempfile(fileext = ".pdf")
  on.exit(unlink(tmp))
  req <- httr2::request(.injury_live_url(at))
  req <- httr2::req_timeout(req, 15)
  req <- httr2::req_error(req, is_error = function(r) FALSE)
  resp <- httr2::req_perform(req)
  if (httr2::resp_status(resp) != 200L) return(NULL)
  body <- httr2::resp_body_raw(resp)
  if (length(body) < 5L || !identical(rawToChar(body[1:4]), "%PDF")) {
    return(NULL)
  }
  writeBin(body, tmp)
  rows <- parse_injury_report_games(.injury_pdf_text(tmp))
  if (rows$at[1] != at) {
    .injury_unreadable("asked for ", format(at), ", got ",
                       format(rows$at[1]))
  }
  rows
}

# Rows the archive has for a report and the live reader does not.
.injury_differences <- function(ours, archive) {
  flat <- function(x) {
    x <- x[!is.na(x$player), ]
    unique(paste(x$date, x$tri,
                 .injury_name_key(.injury_flip_name(x$player)),
                 x$status))
  }
  setdiff(flat(archive), flat(ours))
}

# Does the live reader give the archive's rows for the newest report
# that is in both? NA when there was nothing to compare.
.injury_reader_check <- function(versions, get = .injury_live_report) {
  times <- sort(unique(versions$at), decreasing = TRUE)
  times <- times[as.integer(format(times, "%M")) %% 15L == 0L]
  for (i in seq_len(min(8L, length(times)))) {
    ours <- get(times[i])
    if (is.null(ours)) next
    lost <- .injury_differences(ours, versions[versions$at == times[i], ])
    airball_progress("live injury report ", format(times[i], "%Y-%m-%d %H:%M"),
                     " New York: ", sum(!is.na(ours$player)),
                     " players, ", length(lost),
                     " different from the archive")
    return(!length(lost))
  }
  NA
}

# Live rows published after `since`: the last report of each day the
# archive does not have, and the newest one of today.
.injury_live_since <- function(since, versions = NULL, final = NULL,
                               get = .injury_live_report,
                               now = .injury_now_clock()) {
  tryCatch({
    check <- NA
    if (!is.null(versions)) {
      check <- .injury_reader_check(versions, get)
      if (!isTRUE(check)) {
        airball_progress("live injury report not used: ",
                         if (is.na(check)) "nothing to compare it with"
                         else "it does not match the archive")
        return(list(rows = NULL, check = check))
      }
    }
    step <- 15 * 60
    first_of <- function(from, tries) {
      for (k in seq_len(tries) - 1L) {
        at <- from - k * step
        if (at <= since) return(NULL)
        got <- get(at)
        if (!is.null(got)) return(got)
      }
      NULL
    }
    now <- as.POSIXct(floor(as.numeric(now) / step) * step,
                      origin = "1970-01-01", tz = "UTC")
    found <- list()
    day <- as.Date(since)
    repeat {
      last <- as.POSIXct(paste(format(day), "23:45:00"), tz = "UTC")
      if (last >= now) break
      found[[length(found) + 1L]] <- first_of(last, 8L)
      day <- day + 1L
    }
    found[[length(found) + 1L]] <- first_of(now, 24L)
    rows <- do.call(rbind, found)
    if (!is.null(rows)) {
      airball_progress("live injury reports read up to ",
                       format(max(rows$at), "%Y-%m-%d %H:%M"), " New York")
    }
    list(rows = rows, check = check)
  }, injury_unreadable = function(e) {
    airball_progress(conditionMessage(e))
    list(rows = NULL, check = FALSE)
  }, error = function(e) {
    airball_progress("live injury report not used: ", conditionMessage(e))
    list(rows = NULL, check = NA)
  })
}

# --- one list for each game -----------------------------------------

# The last version of each game. Every team that filed has at least
# one row, with player NA when it listed nobody.
.injury_final <- function(rows, source) {
  key <- paste(rows$date, rows$match)
  newest <- tapply(as.numeric(rows$at), key, max)
  rows <- rows[as.numeric(rows$at) == newest[key], ]
  key <- paste(rows$date, rows$match)
  games <- rows[!duplicated(key), c("at", "date", "match")]
  sides <- strsplit(games$match, "@", fixed = TRUE)
  away <- vapply(sides, `[`, "", 1L)
  home <- vapply(sides, `[`, "", 2L)
  both <- rbind(
    data.frame(games, tri = away, opp = home, home = FALSE,
               stringsAsFactors = FALSE),
    data.frame(games, tri = home, opp = away, home = TRUE,
               stringsAsFactors = FALSE))
  rows <- rows[rows$tri %in% c(away, home), ]
  side <- paste(rows$date, rows$match, rows$tri)
  waiting <- unique(side[which(rows$reason == "NOT YET SUBMITTED")])
  listed <- rows[!is.na(rows$player), ]
  listed_side <- paste(listed$date, listed$match, listed$tri)
  listed <- listed[!duplicated(paste(listed_side, listed$player)), ]
  both_side <- paste(both$date, both$match, both$tri)
  i <- match(paste(listed$date, listed$match, listed$tri), both_side)
  listed <- listed[!is.na(i), ]
  i <- i[!is.na(i)]
  empty <- !both_side %in% both_side[i]
  out <- rbind(
    data.frame(both[i, ], player = .injury_flip_name(listed$player),
               player_id = listed$player_id, status = listed$status,
               reason = listed$reason, stringsAsFactors = FALSE),
    if (any(empty)) data.frame(
      both[empty, ], player = NA_character_, player_id = NA_character_,
      status = NA_character_, reason = NA_character_,
      stringsAsFactors = FALSE))
  out$filed <- !paste(out$date, out$match, out$tri) %in% waiting
  out$type <- .injury_type(out$reason)
  out$source <- source
  out <- out[order(out$date, out$tri, out$player), ]
  rownames(out) <- NULL
  out
}

.injury_from_previous <- function(previous) {
  raw <- attr(previous, "raw_reason")
  # A table that was saved as csv comes back with "" for no value.
  text <- function(x) {
    x <- as.character(x)
    ifelse(nzchar(x), x, NA_character_)
  }
  at <- as.POSIXct(format(previous$ReportTime, "%Y-%m-%d %H:%M:%S",
                          tz = "America/New_York"), tz = "UTC")
  data.frame(
    at = at, date = as.Date(previous$Date),
    match = ifelse(previous$Location == "Home",
                   paste0(previous$Opponent, "@", previous$Team),
                   paste0(previous$Team, "@", previous$Opponent)),
    tri = previous$Team, opp = previous$Opponent,
    home = previous$Location == "Home",
    player = text(previous$Player),
    player_id = text(previous$PlayerID),
    status = text(previous$Status),
    reason = if (length(raw) == nrow(previous)) raw
             else text(previous$Reason),
    filed = previous$Filed, type = text(previous$Type),
    source = previous$Source, stringsAsFactors = FALSE)
}

# NBA player ids for live rows, from the archive's own matching.
.injury_ids <- function(live, known) {
  known <- known[!is.na(known$player_id) & !is.na(known$player), ]
  k <- .injury_name_key(known$player)
  n <- .injury_name_key(live$player)
  id <- known$player_id[match(paste(live$tri, n), paste(known$tri, k))]
  ifelse(is.na(live$player), NA_character_,
         ifelse(is.na(id), known$player_id[match(n, k)], id))
}

# Since when each player is out, counted in his team's games.
.injury_runs <- function(rows) {
  rows <- rows[order(rows$date, rows$tri, rows$player), ]
  rows$since <- as.Date(NA)
  rows$missed <- NA_integer_
  who <- ifelse(is.na(rows$player_id), .injury_name_key(rows$player),
                rows$player_id)
  for (tm in unique(rows$tri)) {
    mine <- which(rows$tri == tm)
    days <- sort(unique(rows$date[mine]))
    out <- mine[which(rows$status[mine] == "Out")]
    if (!length(out)) next
    g <- match(rows$date[out], days)
    ord <- order(who[out], g)
    out <- out[ord]
    g <- g[ord]
    w <- who[out]
    fresh <- c(TRUE, w[-1] != w[-length(w)] | diff(g) != 1L)
    run <- cumsum(fresh)
    start <- g[fresh][run]
    rows$since[out] <- days[start]
    rows$missed[out] <- as.integer(g - start)
  }
  rownames(rows) <- NULL
  rows
}

.injury_newest_filed <- function(rows) {
  filed <- rows[rows$filed, ]
  last <- tapply(as.numeric(filed$date), filed$tri, max)
  filed[as.numeric(filed$date) == last[filed$tri], ]
}

# --- spells, for nba_injuries() -------------------------------------

# A spell is a player on the report with one reason, out in every one
# of his team's games from first to last (or listed but not out in
# every one of them). So "Out" between FirstSeen and LastSeen is true
# for each game in between.
.injury_spells <- function(rows) {
  listed <- rows[!is.na(rows$player), ]
  if (!nrow(listed)) return(NULL)
  days <- split(rows$date, rows$tri)
  g <- integer(nrow(listed))
  for (tm in names(days)) {
    i <- listed$tri == tm
    g[i] <- match(listed$date[i], sort(unique(days[[tm]])))
  }
  pri <- c(Out = 5, Doubtful = 4, Questionable = 3, Probable = 2,
           Available = 1)
  key <- paste(listed$tri, .injury_name_key(listed$player),
               listed$reason, listed$status == "Out", sep = "\r")
  ord <- order(key, g)
  listed <- listed[ord, ]
  key <- key[ord]
  g <- g[ord]
  n <- length(key)
  spell <- cumsum(c(TRUE, key[-1] != key[-n] | diff(g) != 1L))
  first <- !duplicated(spell)
  last <- !duplicated(spell, fromLast = TRUE)
  p <- unname(pri[listed$status])
  worst <- tapply(p, spell, max)
  data.frame(
    tri = listed$tri[first], player = listed$player[first],
    status = names(pri)[match(worst, pri)],
    reason = listed$reason[first], first = listed$date[first],
    last = listed$date[last], games = as.integer(table(spell)),
    stringsAsFactors = FALSE)
}
