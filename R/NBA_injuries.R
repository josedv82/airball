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

# "Doncic, Luka" -> "Luka Doncic"; suffixes stay with the surname:
# "Udeh, Jr., Ernest" -> "Ernest Udeh Jr."
.injury_flip_name <- function(x) {
  vapply(x, function(one) {
    if (is.na(one)) return(NA_character_)
    parts <- trimws(strsplit(one, ",", fixed = TRUE)[[1]])
    parts <- parts[nzchar(parts)]
    n <- length(parts)
    if (n >= 2L) paste(parts[c(n, seq_len(n - 1L))], collapse = " ")
    else one
  }, character(1), USE.NAMES = FALSE)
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

#' NBA Injury List
#'
#' Injury spells from the league's official injury reports, back to
#' 2018-19. For "who was out in this game" use [nba_injury_report()]
#' instead: it has one row per player per game.
#'
#' A spell is one player and one reason over consecutive games of his
#' team. It is built from the last version of the report for each
#' game. Games he was out and games he was listed but not out are
#' different spells, so a row with `Status == "Out"` means that he
#' was out in every game from `FirstSeen` to `LastSeen`.
#'
#' The historical source is the season file published by the
#' sportsdataverse project (one file per season, every version of
#' every report). airball downloads it, parses it in memory and
#' discards it; no PDFs are stored. For the current season the NBA's
#' own PDFs add what the season file does not have yet. If the season
#' file cannot be read, `source = "auto"` uses the PDFs alone. The
#' NBA keeps only a rolling ~365 days of PDFs.
#'
#' Before 2018-19 there is no official report archive.
#' prosportstransactions.com, the original source, blocks many
#' networks outright (HTTP 403, verified 2026-12-22), so it is
#' only used when asked for explicitly.
#'
#' Reading the PDFs needs the `pdftools` package (Suggests) or the
#' `pdftotext` system binary (poppler-utils).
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
#' @param source `"auto"` (default: the season files from 2018-19
#'   plus the newest NBA PDFs), `"archive"` (the season files only),
#'   `"nba"` (official PDFs only, the last report of each day, at
#'   most 31 days) or `"prosportstransactions"` (the transaction
#'   list, the only one before 2018-19).
#' @param cache_dir Optional directory for parsed season tables
#'   (`.rds`), so repeat historical queries do not refetch.
#'   PDFs are never stored. `NULL` (default) means no cache.
#'
#' @return A tibble of injury spells with columns `Date` (first
#'   seen), `Team` (team nickname), `Acquired` (always `NA` for
#'   the official-report sources; kept for compatibility),
#'   `Relinquished` (player name), `Notes` (status and reason), plus
#'   `Player`, `Status`, `Reason`, `FirstSeen`, `LastSeen` (game
#'   dates) and `Games` (team games in the spell). `Status` is
#'   `"Out"`, or the worst other status of the spell. Only injuries
#'   and illness are here; rest, personal reasons, suspensions and G
#'   League players are in [nba_injury_report()].
#'   Attributes include `source` and `coverage`. A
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
nba_injuries <- function(start_date = Sys.Date() - 13L,
                         end_date = Sys.Date(),
                         player = "",
                         team = "",
                         source = c("auto", "archive", "nba",
                                    "prosportstransactions"),
                         cache_dir = NULL) {
  source <- match.arg(source)
  if (identical(source, "prosportstransactions")) {
    return(.nba_injuries_prosportstransactions(
      start_date, end_date, player, team))
  }
  tryCatch({
    if (source %in% c("auto", "archive")) {
      rows <- tryCatch(
        .injury_rows_from_files(start_date, end_date, cache_dir,
                                live = identical(source, "auto")),
        error = function(e) e)
      if (!inherits(rows, "error")) {
        return(.injury_spell_table(rows, start_date, end_date,
                                   player, team))
      }
      if (identical(source, "archive")) stop(rows)
      airball_progress("injury history unavailable (",
                       conditionMessage(rows),
                       "); reading the NBA's report PDFs instead")
    }
    .injury_spell_table(
      .injury_rows_from_pdfs(start_date, end_date),
      start_date, end_date, player, team)
  }, error = function(cond) {
    message("nba_injuries: ", conditionMessage(cond))
    NA
  })
}

.injury_check_range <- function(start_date, end_date) {
  start_date <- as.Date(start_date)
  end_date <- as.Date(end_date)
  if (is.na(start_date) || is.na(end_date) || end_date < start_date) {
    stop("start_date/end_date must be valid dates with ",
         "end_date >= start_date.", call. = FALSE)
  }
  c(start_date, end_date)
}

.injury_seasons_for_range <- function(start_date, end_date) {
  seq(.injury_season_of(start_date), .injury_season_of(end_date))
}

# The last version of each game in the range, from the season files.
.injury_rows_from_files <- function(start_date, end_date, cache_dir,
                                    live) {
  range <- .injury_check_range(start_date, end_date)
  seasons <- .injury_seasons_for_range(range[1], range[2])
  if (max(seasons) < 2018L) {
    stop("Official injury-report coverage starts 2018-19; ",
         "earlier history is only in source = ",
         "\"prosportstransactions\".", call. = FALSE)
  }
  seasons <- seasons[seasons >= 2018L]
  rows <- do.call(rbind, lapply(seasons, function(s) {
    .injury_from_previous(nba_injury_report(
      season = s, live = live, cache_dir = cache_dir))
  }))
  attr(rows, "seasons") <- seasons
  attr(rows, "from") <-
    "NBA official injury reports, sportsdataverse-data release (2018-19 onwards)"
  rows
}

# The same from the NBA's PDFs alone: the last report of each day.
.injury_rows_from_pdfs <- function(start_date, end_date,
                                   get = .injury_live_report,
                                   now = .injury_now_clock()) {
  range <- .injury_check_range(start_date, end_date)
  days <- seq(range[1], min(range[2], as.Date(now)), by = 1)
  if (length(days) > 31L) {
    stop("The NBA's PDFs can only be read for up to 31 days at a ",
         "time.", call. = FALSE)
  }
  found <- with_airball_progress(
    sprintf("reading %d NBA injury report(s)", length(days)),
    lapply(days, function(d) {
      d <- as.Date(d, origin = "1970-01-01")
      last <- as.POSIXct(paste(format(d), "23:45:00"), tz = "UTC")
      last <- min(last, as.POSIXct(
        floor(as.numeric(now) / 900) * 900, origin = "1970-01-01",
        tz = "UTC"))
      for (k in 0:23) {
        got <- get(last - k * 900)
        if (!is.null(got)) return(got)
      }
      NULL
    }))
  versions <- do.call(rbind, found)
  if (is.null(versions)) {
    stop("No NBA injury report PDFs could be fetched for ",
         format(range[1]), " to ", format(range[2]),
         " (reports exist for in-season dates).", call. = FALSE)
  }
  rows <- .injury_final(versions, "live")
  attr(rows, "seasons") <- .injury_seasons_for_range(range[1], range[2])
  attr(rows, "from") <- "NBA official injury report PDFs"
  rows
}

# Spells in the shape nba_injuries() has always returned.
.injury_spell_table <- function(rows, start_date, end_date, player,
                                team) {
  range <- .injury_check_range(start_date, end_date)
  seasons <- attr(rows, "seasons")
  from <- attr(rows, "from")
  rows <- rows[rows$date >= range[1] & rows$date <= range[2], ]
  full <- .injury_resolve_team(team)
  if (!is.null(full)) rows <- rows[rows$tri == .injury_tricode(full), ]
  # Spells need every game of the team, also those without him.
  sick <- rows
  drop <- !is.na(sick$player) & !(sick$type %in% "injury")
  sick[drop, c("player", "player_id", "status", "reason")] <- NA
  spells <- .injury_spells(sick)
  data <- if (is.null(spells)) {
    data.frame(
      Date = as.Date(character(0)), Team = character(0),
      Acquired = character(0), Relinquished = character(0),
      Notes = character(0), Player = character(0),
      Status = character(0), Reason = character(0),
      FirstSeen = as.Date(character(0)),
      LastSeen = as.Date(character(0)), Games = integer(0),
      stringsAsFactors = FALSE)
  } else {
    data.frame(
      Date = spells$first,
      Team = .injury_team_nickname(unname(.injury_team_full[spells$tri])),
      Acquired = NA_character_, Relinquished = spells$player,
      Notes = paste0(spells$status, " \u2014 ", spells$reason),
      Player = spells$player, Status = spells$status,
      Reason = spells$reason, FirstSeen = spells$first,
      LastSeen = spells$last, Games = spells$games,
      stringsAsFactors = FALSE)
  }
  if (nzchar(trimws(player))) {
    data <- data[grepl(tolower(trimws(player)),
                       tolower(data$Player), fixed = TRUE), ]
  }
  data <- data[order(data$Date, data$Team, data$Player), ]
  rownames(data) <- NULL
  out <- dplyr::as_tibble(data)
  attr(out, "source") <- from
  attr(out, "coverage") <- list(
    from = range[1], to = range[2], seasons = seasons,
    report_rows = sum(!is.na(rows$player)),
    note = paste0("The last version of the report for every game in ",
                  "range, collapsed into spells of consecutive team ",
                  "games. Coverage starts 2018-19."))
  out
}

# --- prosportstransactions source --------------------------------
# The only source before 2018-19, on request. The site blocks many
# networks (HTTP 403 / bot challenge, verified 2026-12-22).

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
