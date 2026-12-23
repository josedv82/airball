#' NBA Injury List
#'
#' Injury spells from the league's official game-day injury
#' reports, back to 2018-19. A spell is one player, one reason,
#' first seen to last seen, with the worst status reported in
#' between; gaps over 14 days split into a new spell.
#'
#' The historical source is the season file published by the
#' sportsdataverse project (one file per season, every report
#' entry). airball downloads it, parses it in memory and discards
#' it; no PDFs are stored. If that fails, `source = "auto"` falls
#' back to the NBA's own injury-report PDFs sampled across the
#' range. The NBA keeps only a rolling ~365 days of PDFs, so that
#' fallback covers recent windows only and can miss an injury that
#' appears and resolves between sampled dates.
#'
#' Before 2018-19 there is no official report archive.
#' prosportstransactions.com, the original source, blocks many
#' networks outright (HTTP 403, verified 2026-12-22), so it is
#' only used when asked for explicitly.
#'
#' Reading the fallback PDFs needs the `pdftools` package
#' (Suggests) or the `pdftotext` system binary (poppler-utils).
#'
#' @param start_date Date or `"YYYY-MM-DD"`. First date of the
#'   range. Defaults to 13 days ago.
#' @param end_date Date or `"YYYY-MM-DD"`. Last date of the range.
#'   Defaults to today.
#' @param player Character. Optional player name filter; a partial
#'   name (for example a surname) matches.
#' @param team Character. Optional team filter: nickname
#'   (`"Nuggets"`), full name (`"Denver Nuggets"`) or tricode
#'   (`"DEN"`). Blank means all teams.
#' @param source `"auto"` (default: historical official reports
#'   from 2018-19, falling back to NBA PDFs), `"hoopr"` (the
#'   historical reports only; kept name, hoopR itself is no longer
#'   needed), `"nba"` (official PDFs, rolling ~365-day archive) or
#'   `"prosportstransactions"` (the old transaction scrape).
#' @param cache_dir Optional directory for parsed season tables
#'   (`.rds`), so repeat historical queries do not refetch.
#'   PDFs are never stored. `NULL` (default) means no cache.
#' @param sample_every Integer. For the PDF fallback only: sample
#'   one report every this many days across the range (default 3,
#'   capped at 21 reports).
#'
#' @return A tibble of injury spells with columns `Date` (first
#'   seen), `Team` (team nickname), `Acquired` (always `NA` for
#'   the official-report sources; kept for compatibility),
#'   `Relinquished` (player name), `Notes` (worst status seen and
#'   reason), plus `Player`, `Status`, `Reason`, `FirstSeen` and
#'   `LastSeen`. Attributes include `source` and `coverage`. A
#'   range with no matching records returns an empty tibble with
#'   those columns. On failure a message explains why and `NA`
#'   is returned.
#'
#' @export
#' @examples
#' \dontrun{
#' nba_injuries(start_date = "2019-01-01", end_date = "2019-01-31",
#'              team = "LAL")
#' }
#'

.injury_team_full <- c(
  ATL = "Atlanta Hawks", BOS = "Boston Celtics",
  BKN = "Brooklyn Nets", CHA = "Charlotte Hornets",
  CHI = "Chicago Bulls", CLE = "Cleveland Cavaliers",
  DAL = "Dallas Mavericks", DEN = "Denver Nuggets",
  DET = "Detroit Pistons", GSW = "Golden State Warriors",
  HOU = "Houston Rockets", IND = "Indiana Pacers",
  LAC = "LA Clippers", LAL = "Los Angeles Lakers",
  MEM = "Memphis Grizzlies", MIA = "Miami Heat",
  MIL = "Milwaukee Bucks", MIN = "Minnesota Timberwolves",
  NOP = "New Orleans Pelicans", NYK = "New York Knicks",
  OKC = "Oklahoma City Thunder", ORL = "Orlando Magic",
  PHI = "Philadelphia 76ers", PHX = "Phoenix Suns",
  POR = "Portland Trail Blazers", SAC = "Sacramento Kings",
  SAS = "San Antonio Spurs", TOR = "Toronto Raptors",
  UTA = "Utah Jazz", WAS = "Washington Wizards")

.injury_team_nickname <- function(full) {
  nick <- c("Atlanta Hawks" = "Hawks", "Boston Celtics" = "Celtics",
            "Brooklyn Nets" = "Nets", "Charlotte Hornets" = "Hornets",
            "Chicago Bulls" = "Bulls",
            "Cleveland Cavaliers" = "Cavaliers",
            "Dallas Mavericks" = "Mavericks",
            "Denver Nuggets" = "Nuggets",
            "Detroit Pistons" = "Pistons",
            "Golden State Warriors" = "Warriors",
            "Houston Rockets" = "Rockets",
            "Indiana Pacers" = "Pacers", "LA Clippers" = "Clippers",
            "Los Angeles Lakers" = "Lakers",
            "Memphis Grizzlies" = "Grizzlies", "Miami Heat" = "Heat",
            "Milwaukee Bucks" = "Bucks",
            "Minnesota Timberwolves" = "Timberwolves",
            "New Orleans Pelicans" = "Pelicans",
            "New York Knicks" = "Knicks",
            "Oklahoma City Thunder" = "Thunder",
            "Orlando Magic" = "Magic",
            "Philadelphia 76ers" = "76ers", "Phoenix Suns" = "Suns",
            "Portland Trail Blazers" = "Blazers",
            "Sacramento Kings" = "Kings",
            "San Antonio Spurs" = "Spurs",
            "Toronto Raptors" = "Raptors", "Utah Jazz" = "Jazz",
            "Washington Wizards" = "Wizards")
  unname(nick[full])
}

# Resolve a team filter (tricode, full name or nickname, any case)
# to the full team name used in the reports; NULL means all teams.
.injury_resolve_team <- function(team) {
  if (is.null(team) || !nzchar(trimws(team))) return(NULL)
  team <- trimws(team)
  if (toupper(team) %in% names(.injury_team_full)) {
    return(unname(.injury_team_full[toupper(team)]))
  }
  full <- unname(.injury_team_full)
  hit <- full[tolower(full) == tolower(team)]
  if (length(hit)) return(hit)
  nick <- .injury_team_nickname(full)
  hit <- full[tolower(nick) == tolower(team)]
  if (length(hit)) return(hit)
  stop("Unknown team '", team, "'. Use a nickname, full name or ",
       "tricode, or leave blank for all teams.", call. = FALSE)
}

# "Doncic, Luka" -> "Luka Doncic"; suffixes stay with the surname.
.injury_flip_name <- function(x) {
  vapply(x, function(one) {
    parts <- trimws(strsplit(one, ",", fixed = TRUE)[[1]])
    if (length(parts) >= 2L) paste(parts[2], parts[1]) else one
  }, character(1), USE.NAMES = FALSE)
}

# Parse extracted text of one official injury report. Works with
# both pdftotext -layout and pdftools::pdf_text output: player
# rows are "Surname, First   Status   Reason", the reason may wrap
# onto lines above/below at the far right, and team headings set
# the current team. Only Injury/Illness and Return to Competition
# reasons are kept (G League assignments etc. are not injuries).
parse_nba_injury_report <- function(pages, team_full = NULL) {
  lines <- unlist(strsplit(paste(pages, collapse = "\n"), "\n",
                           fixed = TRUE))
  current_team <- NA_character_
  pending_reason <- ""
  out <- list()
  status_pat <- "(Out|Questionable|Doubtful|Probable|Available)"
  name_pat <- paste0(
    "([A-Z][A-Za-z'\u2019.-]+(?: [A-Z][A-Za-z'\u2019.-]+)*, ",
    "[A-Z][A-Za-z'\u2019.-]+(?: [A-Z]\\.)?",
    "(?: (?:Jr\\.|Sr\\.|II|III|IV))?)")
  for (ln in lines) {
    for (tn in unname(.injury_team_full)) {
      if (grepl(tn, ln, fixed = TRUE)) current_team <- tn
    }
    if (!is.null(team_full) && !is.na(current_team) &&
        !identical(current_team, team_full)) next
    m <- regmatches(ln, regexec(paste0(name_pat, "\\s+", status_pat,
                                       "\\b\\s*(.*)$"), ln))[[1]]
    if (length(m) < 4L) {
      if (grepl("^\\s{40,}Injury/Illness", ln) ||
          grepl("^\\s{40,}Return to Competition", ln)) {
        pending_reason <- trimws(ln)
      } else if (grepl("^\\s{40,}[A-Z]", ln) &&
                 !grepl("Injury Report:|Page [0-9]+ of", ln)) {
        if (nzchar(pending_reason)) {
          # Continuation of a wrapped reason above the player row.
          pending_reason <- paste(pending_reason, trimws(ln))
        } else if (length(out)) {
          # Wrapped reason continuing below the player row.
          last <- out[[length(out)]]
          last$reason <- paste(last$reason, trimws(ln))
          out[[length(out)]] <- last
        }
      }
      next
    }
    if (is.na(current_team)) next
    reason <- trimws(m[4])
    if (!nzchar(reason) && nzchar(pending_reason)) {
      reason <- pending_reason
    }
    pending_reason <- ""
    if (!grepl("Injury/Illness|Return to Competition", reason)) next
    out[[length(out) + 1L]] <- data.frame(
      team_full = current_team, player = .injury_flip_name(m[2]),
      status = m[3], reason = reason, stringsAsFactors = FALSE)
  }
  if (!length(out)) return(NULL)
  do.call(rbind, out)
}

# Extract text from a PDF: pdftools if installed, else the
# pdftotext binary, else a loud, actionable error.
.injury_pdf_text <- function(path) {
  if (requireNamespace("pdftools", quietly = TRUE)) {
    return(pdftools::pdf_text(path))
  }
  if (nzchar(Sys.which("pdftotext"))) {
    return(system2("pdftotext", c("-layout", path, "-"),
                   stdout = TRUE, stderr = FALSE))
  }
  stop("Reading NBA injury reports needs the pdftools package ",
       "(install.packages(\"pdftools\")) or the pdftotext system ",
       "binary (poppler-utils). Neither was found.",
       call. = FALSE)
}

.injury_report_dates <- function(start_date, end_date, sample_every) {
  dates <- unique(c(start_date,
                    seq(start_date, end_date, by = sample_every),
                    end_date))
  if (length(dates) > 21L) {
    dates <- dates[round(seq(1, length(dates), length.out = 21))]
  }
  dates
}

nba_injuries <- function(start_date = Sys.Date() - 13L,
                         end_date = Sys.Date(),
                         player = "",
                         team = "",
                         source = c("auto", "hoopr", "nba", "prosportstransactions"),
                         sample_every = 3L,
                         cache_dir = NULL) {
  source <- match.arg(source)
  if (source %in% c("auto", "hoopr")) {
    hist <- tryCatch(
      .nba_injuries_hoopr(start_date, end_date, player, team,
                          cache_dir),
      error = function(e) e)
    if (!inherits(hist, "error")) return(hist)
    if (identical(source, "hoopr")) {
      message("nba_injuries: ", conditionMessage(hist))
      return(NA)
    }
    airball_progress("injury history unavailable (",
                     conditionMessage(hist),
                     "); falling back to NBA report PDFs")
  }
  if (identical(source, "prosportstransactions")) {
    return(.nba_injuries_prosportstransactions(
      start_date, end_date, player, team))
  }
  result <- tryCatch({
    start_date <- as.Date(start_date)
    end_date <- as.Date(end_date)
    if (is.na(start_date) || is.na(end_date) ||
        end_date < start_date) {
      stop("start_date/end_date must be valid dates with ",
           "end_date >= start_date.", call. = FALSE)
    }
    team_full <- .injury_resolve_team(team)
    dates <- .injury_report_dates(start_date, end_date,
                                  max(1L, as.integer(sample_every)))
    seen <- list()
    fetched <- 0L
    with_airball_progress(
      sprintf("reading %d NBA injury report(s)", length(dates)), {
        for (d in dates) {
          d <- as.Date(d, origin = "1970-01-01")
          got <- NULL
          for (tm in c("10_30PM", "09_15PM", "05_30PM",
                       "12_00PM")) {
            url <- sprintf(paste0(
              "https://ak-static.cms.nba.com/referee/injury/",
              "Injury-Report_%s_%s.pdf"),
              format(d, "%Y-%m-%d"), tm)
            tmp <- tempfile(fileext = ".pdf")
            ok <- tryCatch({
              req <- httr2::request(url)
              req <- httr2::req_timeout(req, 20)
              req <- httr2::req_error(
                req, is_error = function(r) FALSE)
              resp <- httr2::req_perform(req)
              if (httr2::resp_status(resp) != 200L) FALSE else {
                writeBin(httr2::resp_body_raw(resp), tmp)
                TRUE
              }
            }, error = function(e) FALSE)
            if (isTRUE(ok)) {
              got <- tmp
              break
            }
          }
          if (is.null(got)) next
          fetched <- fetched + 1L
          rows <- parse_nba_injury_report(
            .injury_pdf_text(got), team_full)
          if (is.null(rows)) next
          pri <- c(Out = 5, Doubtful = 4, Questionable = 3,
                   Probable = 2, Available = 1)
          for (i in seq_len(nrow(rows))) {
            key <- paste(rows$team_full[i], rows$player[i],
                         rows$reason[i])
            if (is.null(seen[[key]])) {
              seen[[key]] <- list(
                team_full = rows$team_full[i],
                player = rows$player[i], status = rows$status[i],
                reason = rows$reason[i], first = d, last = d)
            } else {
              seen[[key]]$last <- d
              if (pri[[rows$status[i]]] >
                  pri[[seen[[key]]$status]]) {
                seen[[key]]$status <- rows$status[i]
              }
            }
          }
        }
      })
    if (!fetched) {
      stop("No NBA injury report PDFs could be fetched for ",
           format(start_date), " to ", format(end_date),
           " (reports exist for in-season dates).", call. = FALSE)
    }
    empty <- data.frame(
      Date = as.Date(character(0)), Team = character(0),
      Acquired = character(0), Relinquished = character(0),
      Notes = character(0), Player = character(0),
      Status = character(0), Reason = character(0),
      FirstSeen = as.Date(character(0)),
      LastSeen = as.Date(character(0)), stringsAsFactors = FALSE)
    data <- if (length(seen)) {
      do.call(rbind, lapply(seen, function(s) data.frame(
        Date = s$first, Team = .injury_team_nickname(s$team_full),
        Acquired = NA_character_, Relinquished = s$player,
        Notes = paste0(s$status, " \u2014 ", s$reason),
        Player = s$player, Status = s$status, Reason = s$reason,
        FirstSeen = s$first, LastSeen = s$last,
        stringsAsFactors = FALSE)))
    } else {
      empty
    }
    if (nzchar(trimws(player))) {
      data <- data[grepl(tolower(trimws(player)),
                         tolower(data$Player), fixed = TRUE), ]
    }
    data <- data[order(data$Date, data$Team, data$Player), ]
    rownames(data) <- NULL
    out <- dplyr::as_tibble(data)
    attr(out, "source") <- "NBA official injury report PDFs"
    attr(out, "sampled_dates") <- dates
    attr(out, "reports_fetched") <- fetched
    out
  }, error = function(cond) {
    message("nba_injuries: ", conditionMessage(cond))
    NA
  })
  result
}

# --- Legacy prosportstransactions source -------------------------
# Kept behind source = "prosportstransactions". The site blocks
# many networks (HTTP 403 / bot challenge, verified 2026-12-22).

.injuries_parse_page <- function(body) {
  if (grepl("One moment, please", body, fixed = TRUE)) {
    return(list(challenge = TRUE, has_table = FALSE,
                no_results = FALSE, rows = NULL, n_body_rows = 0L))
  }
  doc <- xml2::read_html(body)
  tables <- xml2::xml_find_all(
    doc, paste0("//table[contains(concat(' ', ",
                "normalize-space(@class), ' '), ' datatable ')]"))
  if (!length(tables)) {
    return(list(challenge = FALSE, has_table = FALSE,
                no_results = grepl(
                  "no results|no transactions|0 results",
                  tolower(body)),
                rows = NULL, n_body_rows = 0L))
  }
  trs <- xml2::xml_find_all(tables[[1]], ".//tr")
  cells <- lapply(trs, function(tr) {
    xml2::xml_text(xml2::xml_find_all(tr, "./th|./td"), trim = TRUE)
  })
  cells <- cells[lengths(cells) > 0L]
  if (!length(cells)) {
    return(list(challenge = FALSE, has_table = TRUE,
                no_results = FALSE, rows = NULL, n_body_rows = 0L))
  }
  header <- gsub("[^a-z]", "", tolower(cells[[1]]))
  has_header <- any(grepl("date", header))
  cols <- if (has_header) {
    match(c("date", "team", "acquired", "relinquished", "notes"),
          header)
  } else {
    1:5
  }
  body_rows <- if (has_header) cells[-1] else cells
  page_rows <- lapply(body_rows, function(r) {
    vals <- ifelse(is.na(cols) | cols > length(r), NA_character_,
                   r[pmin(cols, length(r))])
    stats::setNames(as.list(vals),
                    c("Date", "Team", "Acquired", "Relinquished",
                      "Notes"))
  })
  rows <- if (length(page_rows)) {
    do.call(rbind, lapply(page_rows, as.data.frame,
                          stringsAsFactors = FALSE))
  } else {
    NULL
  }
  list(challenge = FALSE, has_table = TRUE, no_results = FALSE,
       rows = rows, n_body_rows = length(body_rows))
}

.nba_injuries_prosportstransactions <- function(start_date, end_date,
                                                player, team) {
  result <- tryCatch({
    player_q <- gsub(" ", "+", player, fixed = TRUE)
    team_q <- gsub(" ", "+", team, fixed = TRUE)
    pages <- list()
    start <- 0L
    repeat {
      url <- paste0(
        "https://www.prosportstransactions.com/basketball/Search/",
        "SearchResults.php?Player=", player_q, "&Team=", team_q,
        "&BeginDate=", start_date, "&EndDate=", end_date,
        "&ILChkBx=yes&InjuriesChkBx=yes&PersonalChkBx=yes",
        "&Submit=Search&start=", start)
      req <- httr2::request(url)
      req <- httr2::req_headers(
        req, `User-Agent` = paste0(
          "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) ",
          "AppleWebKit/605.1.15 (KHTML, like Gecko) ",
          "Version/17.4 Safari/605.1.15"))
      req <- httr2::req_timeout(req, 30)
      req <- httr2::req_error(req, is_error = function(resp) FALSE)
      resp <- httr2::req_perform(req)
      if (httr2::resp_status(resp) != 200L) {
        stop(sprintf(paste0("prosportstransactions.com returned ",
                            "HTTP %d (blocked)."),
                     httr2::resp_status(resp)), call. = FALSE)
      }
      page <- .injuries_parse_page(httr2::resp_body_string(resp))
      if (page$challenge) {
        stop(paste0("prosportstransactions.com served a ",
                    "bot-challenge page; injury transactions ",
                    "cannot be read from this network right now."),
             call. = FALSE)
      }
      if (!page$has_table) {
        if (!length(pages) && page$no_results) break
        stop(paste0("prosportstransactions.com response had no ",
                    "transaction table (layout change or block)."),
             call. = FALSE)
      }
      if (!is.null(page$rows)) {
        pages[[length(pages) + 1L]] <- page$rows
      }
      if (page$n_body_rows < 25L) break
      start <- start + 25L
      if (start > 25L * 400L) {
        stop("Injury transaction pagination exceeded 400 pages; ",
             "narrow the date range.", call. = FALSE)
      }
    }
    empty <- data.frame(Date = as.Date(character(0)),
                        Team = character(0),
                        Acquired = character(0),
                        Relinquished = character(0),
                        Notes = character(0),
                        stringsAsFactors = FALSE)
    data <- if (length(pages)) do.call(rbind, pages) else empty
    clean_name <- function(x) {
      x <- trimws(sub("^[^A-Za-z]+", "", trimws(x)))
      x[!nzchar(x)] <- NA_character_
      x
    }
    data$Date <- suppressWarnings(as.Date(
      data$Date,
      tryFormats = c("%Y-%m-%d", "%m/%d/%Y", "%Y/%m/%d",
                     "%b %d, %Y", "%d %b %Y")))
    data$Team <- trimws(data$Team)
    data$Acquired <- clean_name(data$Acquired)
    data$Relinquished <- clean_name(data$Relinquished)
    data$Notes <- trimws(data$Notes)
    data <- data[order(data$Date), ]
    rownames(data) <- NULL
    out <- dplyr::as_tibble(data)
    attr(out, "source") <- "prosportstransactions.com"
    out
  }, error = function(cond) {
    message("nba_injuries: ", conditionMessage(cond))
    NA
  })
  result
}

# --- Historical: official injury reports, direct asset --------
# The sportsdataverse-data injury_report release publishes every
# entry of
# the league's official game-day injury reports from 2018-19
# one row per player per game per report
# version. That is the historical record: the NBA's own PDF
# archive only keeps a rolling ~365 days (verified 2026-12-22:
# 2025-12-22 present, 2025-12-21 gone). Rows are collapsed into
# injury spells: same team/player/reason with gaps over 14 days
# split into a new spell; Status is the worst seen in the spell.
# cache_dir (opt-in) stores the parsed season tables as .rds so
# repeat historical queries do not refetch; PDFs are never stored.

.injury_seasons_for_range <- function(start_date, end_date) {
  season_of <- function(d) {
    y <- as.integer(format(d, "%Y"))
    ifelse(as.integer(format(d, "%m")) >= 7L, y, y - 1L)
  }
  seq(season_of(as.Date(start_date)), season_of(as.Date(end_date)))
}

collapse_injury_spells <- function(rows) {
  # rows: team_full, player, status, reason, date (report/game date)
  if (is.null(rows) || !nrow(rows)) return(rows)
  rows <- rows[order(rows$team_full, rows$player, rows$reason,
                     rows$date), ]
  pri <- c(Out = 5, Doubtful = 4, Questionable = 3, Probable = 2,
           Available = 1)
  key <- paste(rows$team_full, rows$player, rows$reason)
  new_spell <- c(TRUE, key[-1] != key[-length(key)] |
                   as.numeric(diff(rows$date)) > 14)
  spell <- cumsum(new_spell)
  do.call(rbind, lapply(split(seq_len(nrow(rows)), spell),
    function(idx) {
      r <- rows[idx, ]
      data.frame(team_full = r$team_full[1], player = r$player[1],
                 status = r$status[which.max(pri[r$status])],
                 reason = r$reason[1], first = min(r$date),
                 last = max(r$date), reports = length(idx),
                 stringsAsFactors = FALSE)
    }))
}

.nba_injuries_hoopr <- function(start_date, end_date, player, team,
                                cache_dir = NULL) {
  start_date <- as.Date(start_date)
  end_date <- as.Date(end_date)
  if (is.na(start_date) || is.na(end_date) || end_date < start_date) {
    stop("start_date/end_date must be valid dates with ",
         "end_date >= start_date.", call. = FALSE)
  }
  team_full <- .injury_resolve_team(team)
  seasons <- .injury_seasons_for_range(start_date, end_date)
  if (max(seasons) < 2018L) {
    stop("Official injury-report coverage starts 2018-19; ",
         "earlier history is only in source = ",
         "\"prosportstransactions\".", call. = FALSE)
  }
  seasons <- seasons[seasons >= 2018L]
  frames <- list()
  for (s in seasons) {
    cache_file <- if (!is.null(cache_dir)) {
      dir.create(cache_dir, showWarnings = FALSE, recursive = TRUE)
      file.path(cache_dir,
                sprintf("nba-injury-report-%d.rds", s))
    }
    frame <- NULL
    if (!is.null(cache_file) && file.exists(cache_file)) {
      frame <- tryCatch(readRDS(cache_file),
                        error = function(e) NULL)
      if (!is.null(frame)) {
        airball_progress("injury history ", s, "-", s + 1,
                         " from cache (", nrow(frame), " rows)")
      }
    }
    if (is.null(frame)) {
      # Asset is named by season END year (2019 = 2018-19);
      # hoopR 3.1.0 does not export its loader, so fetch directly.
      url <- sprintf(paste0("https://github.com/sportsdataverse/",
        "sportsdataverse-data/releases/download/",
        "nba_stats_injury_report/injury_report_%d.rds"), s + 1L)
      tmp <- tempfile(fileext = ".rds")
      frame <- with_airball_progress(
        sprintf("loading injury history %d-%d", s, s + 1), {
          status <- utils::download.file(url, tmp, quiet = TRUE,
                                         mode = "wb")
          if (!identical(status, 0L) || !file.exists(tmp) ||
              file.size(tmp) == 0) {
            stop("Could not download injury history from ", url,
                 call. = FALSE)
          }
          readRDS(tmp)
        })
      unlink(tmp)
      frame <- as.data.frame(frame)
      if (!is.null(cache_file)) saveRDS(frame, cache_file)
    }
    frames[[length(frames) + 1L]] <- frame
  }
  raw <- do.call(rbind, frames)
  needed <- c("game_date", "team", "report_player_name",
              "current_status", "reason")
  if (!all(needed %in% names(raw))) {
    stop("Injury report schema changed; missing: ",
         paste(setdiff(needed, names(raw)), collapse = ", "),
         call. = FALSE)
  }
  rows <- data.frame(
    date = as.Date(raw$game_date), team_full = raw$team,
    player = .injury_flip_name(raw$report_player_name),
    status = raw$current_status, reason = raw$reason,
    stringsAsFactors = FALSE)
  # Release asset: category carries Injury/Illness, reason is
  # free text ("Ankle injury - left"). Older extracts put the
  # category inside reason; accept either.
  # Current-season asset: category is NA and reason is prefixed
  # "Injury/Illness - ...". Historical asset: category carries it,
  # reason is free text. Accept either signal.
  is_injury <- grepl("Injury/Illness|Return to Competition",
                     rows$reason)
  if ("category" %in% names(raw)) {
    is_injury <- is_injury |
      (!is.na(raw$category) & raw$category == "Injury/Illness")
  }
  is_injury[is.na(is_injury)] <- FALSE
  rows <- rows[!is.na(rows$date) & !is.na(rows$player) &
                 is_injury &
                 rows$date >= start_date & rows$date <= end_date, ]
  if (!is.null(team_full)) {
    rows <- rows[rows$team_full == team_full, ]
  }
  spells <- collapse_injury_spells(rows)
  empty <- data.frame(
    Date = as.Date(character(0)), Team = character(0),
    Acquired = character(0), Relinquished = character(0),
    Notes = character(0), Player = character(0),
    Status = character(0), Reason = character(0),
    FirstSeen = as.Date(character(0)),
    LastSeen = as.Date(character(0)), stringsAsFactors = FALSE)
  data <- if (!is.null(spells) && nrow(spells)) {
    data.frame(
      Date = spells$first,
      Team = .injury_team_nickname(spells$team_full),
      Acquired = NA_character_, Relinquished = spells$player,
      Notes = paste0(spells$status, " \u2014 ", spells$reason),
      Player = spells$player, Status = spells$status,
      Reason = spells$reason, FirstSeen = spells$first,
      LastSeen = spells$last, stringsAsFactors = FALSE)
  } else {
    empty
  }
  if (nzchar(trimws(player))) {
    data <- data[grepl(tolower(trimws(player)),
                       tolower(data$Player), fixed = TRUE), ]
  }
  data <- data[order(data$Date, data$Team, data$Player), ]
  rownames(data) <- NULL
  out <- dplyr::as_tibble(data)
  attr(out, "source") <-
    "NBA official injury reports, sportsdataverse-data release (2018-19 onwards)"
  attr(out, "coverage") <- list(
    from = start_date, to = end_date, seasons = seasons,
    report_rows = nrow(rows),
    note = paste0("Every published report entry in range, ",
                  "collapsed into spells (gap > 14 days splits). ",
                  "Coverage starts 2018-19."))
  out
}
