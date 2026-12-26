fixture_text <- function(day) {
  path <- testthat::test_path("fixtures",
                              paste0("injury-report-", day, ".txt"))
  readLines(path, warn = FALSE)
}
christmas <- function() {
  parse_injury_report_games(fixture_text("2026-12-25"))
}
clock <- function(x) as.POSIXct(x, tz = "UTC")

# One version of a report: rows of player, status, reason per team.
version <- function(at, date, match, ...) {
  rows <- list(...)
  do.call(rbind, lapply(rows, function(r) data.frame(
    at = clock(at), date = as.Date(date), match = match, tri = r[1],
    player = if (length(r) > 1L) r[2] else NA_character_,
    status = if (length(r) > 1L) r[3] else NA_character_,
    reason = if (length(r) > 1L) paste("Injury/Illness -", r[4])
             else "NOT YET SUBMITTED",
    player_id = NA_character_, stringsAsFactors = FALSE)))
}

test_that("a real report is read in full", {
  # The saved text is the start of an eight-page report.
  text <- sub("Page 1 of 8", "Page 1 of 1",
              fixture_text("2026-11-08"), fixed = TRUE)
  rows <- parse_injury_report_games(text)
  expect_equal(nrow(rows), 22L)
  expect_equal(unique(rows$at), clock("2026-11-08 22:30:00"))
  barlow <- rows[rows$player == "Barlow, Dominick", ]
  expect_equal(barlow$tri, "PHI")
  expect_equal(barlow$match, "PHI@CHI")
  expect_equal(barlow$reason,
               "Injury/Illness - Low Back Stress Reaction")
  expect_equal(rows$status[rows$player == "Doncic, Luka"], "Out")
  expect_true("Jackson Jr., Jaren" %in% rows$player)
})

test_that("page breaks, unfiled teams and shared times are read", {
  rows <- christmas()
  expect_equal(sum(!is.na(rows$player)), 37L)
  expect_equal(sum(rows$reason == "NOT YET SUBMITTED"), 16L)
  # The reason runs on to the top of the next page.
  expect_equal(rows$reason[which(rows$player == "Melton, De'Anthony")],
               "Injury/Illness - Left Knee Injury Management")
  expect_equal(rows$reason[which(rows$player == "Porzingis, Kristaps")],
               "Not With Team")
  # PHX@DAL starts at the same time as DET@CHI, so has no time.
  expect_equal(rows$match[which(rows$tri == "PHX")], "PHX@DAL")
  expect_equal(unique(rows$date[rows$tri == "LAC"]),
               as.Date("2026-12-26"))
})

test_that("a report that is not read in full is an error", {
  text <- fixture_text("2026-12-25")
  unreadable <- "injury_unreadable"
  expect_error(parse_injury_report_games("nothing"), class = unreadable)
  # A page is missing.
  cut <- text[seq_len(grep("Page 3 of 4", text) - 1L)]
  expect_error(parse_injury_report_games(cut), class = unreadable)
  # A player's name is lost.
  gone <- sub("Curry, Stephen", "              ", text, fixed = TRUE)
  expect_error(parse_injury_report_games(gone), class = unreadable)
  # A team shows up under another game.
  moved <- sub("DEN@GSW", "DEN@LAL", text, fixed = TRUE)
  expect_error(parse_injury_report_games(moved), class = unreadable)
})

test_that("the last version of each game counts", {
  rows <- rbind(
    version("2026-12-23 15:45:00", "2026-12-23", "GSW@LAC",
            c("GSW", "Curry, Stephen", "Questionable", "Elbow"),
            c("GSW", "Butler III, Jimmy", "Out", "ACL"), "LAC"),
    version("2026-12-23 21:45:00", "2026-12-23", "GSW@LAC",
            c("GSW", "Curry, Stephen", "Available", "Elbow"),
            c("GSW", "Butler III, Jimmy", "Out", "ACL")))
  out <- .injury_final(rows, "archive")
  gsw <- out[out$tri == "GSW", ]
  expect_equal(gsw$status[gsw$player == "Stephen Curry"], "Available")
  expect_equal(gsw$status[gsw$player == "Jimmy Butler III"], "Out")
  # The Clippers filed and listed nobody: one row, no player.
  lac <- out[out$tri == "LAC", ]
  expect_equal(nrow(lac), 1L)
  expect_true(lac$filed)
  expect_true(is.na(lac$player))
})

test_that("not filed is not the same as nobody out", {
  out <- .injury_final(christmas(), "live")
  expect_false(any(out$filed[out$date == as.Date("2026-12-26")]))
  expect_true(all(out$filed[out$date == as.Date("2026-12-25")]))
  now <- .injury_newest_filed(out)
  expect_setequal(now$tri, c("MIA", "BOS", "PHI", "LAL", "OKC", "MIN",
                             "DEN", "GSW", "SAS", "NYK"))
})

test_that("absences are counted in team games", {
  day <- function(d, status) {
    version(paste(d, "19:00:00"), d, "DEN@LAL",
            c("DEN", "Jones, Spencer", status, "Thumb"),
            c("LAL", "Doncic, Luka", "Out", "Calf"))
  }
  rows <- .injury_final(rbind(
    day("2026-12-01", "Out"), day("2026-12-03", "Available"),
    day("2026-12-05", "Out"), day("2026-12-20", "Out")), "archive")
  out <- .injury_runs(rows)
  jones <- out[which(out$player == "Spencer Jones"), ]
  expect_equal(jones$missed, c(0L, NA, 0L, 1L))
  expect_equal(jones$since[4], as.Date("2026-12-05"))
  luka <- out[which(out$player == "Luka Doncic"), ]
  expect_equal(luka$missed, 0:3)

  # Out from FirstSeen to LastSeen is true for every game in between.
  spells <- .injury_spells(rows)
  jones <- spells[spells$player == "Spencer Jones", ]
  jones <- jones[order(jones$first), ]
  expect_equal(jones$status, c("Out", "Available", "Out"))
  expect_equal(jones$last[3], as.Date("2026-12-20"))
  expect_equal(jones$games, c(1L, 1L, 2L))
})

test_that("reasons and names are cleaned", {
  expect_equal(.injury_type(c(
    "Injury/Illness - Left Ankle Sprain", "G League - Two-Way", "Rest",
    "Rest - Left Knee Injury Management", "Personal Reasons",
    "League Suspension", "Not With Team", "Concussion Protocol",
    "Return to Competition Reconditioning", NA)),
    c("injury", "g_league", "rest", "rest", "personal", "suspension",
      "other", "injury", "injury", NA))
  expect_equal(.injury_plain_reason(c(
    "Injury/Illness - Left Ankle; Sprain", "Injury/Illness - Illness; Illness",
    "Injury/Illness - Right Sciatica; -", "Personal Reasons", "-", NA)),
    c("Left Ankle Sprain", "Illness", "Right Sciatica",
      "Personal Reasons", "No reason given", NA))
  expect_equal(.injury_flip_name(c("Udeh, Jr., Ernest", "Fox, De'Aaron", NA)),
               c("Ernest Udeh Jr.", "De'Aaron Fox", NA))
  expect_equal(.injury_name_key("Nikola Joki\u0107"), "nikola jokic")
  expect_equal(.injury_name_key("Jimmy Butler III"),
               .injury_name_key("Jimmy Butler"))
})

test_that("older files keep their type column", {
  raw <- data.frame(
    report_datetime = clock("2018-12-20 17:30:00"),
    game_date = "2018-12-20", report_matchup = "DAL@LAC",
    team = "Dallas Mavericks",
    report_player_name = c("Barea, J.J.", "Spalding, Ray"),
    current_status = "Out", reason = c("Left ankle sprain", "-"),
    category = c("Injury/Illness", "G League Team"),
    person_id = c(200826, NA), stringsAsFactors = FALSE)
  rows <- .injury_shape(raw)
  expect_equal(.injury_type(rows$reason), c("injury", "g_league"))
  expect_equal(rows$player_id, c("200826", NA))
  raw$team <- NULL
  expect_error(.injury_shape(raw), "missing: team")
})

test_that("the live reader has to match the archive first", {
  archive <- version("2026-12-24 00:00:00", "2026-12-25", "MIA@BOS",
                     c("MIA", "Wiggins, Andrew", "Out", "Back"), "BOS")
  same <- function(at) if (at == clock("2026-12-24 00:00:00")) archive
  other <- function(at) {
    x <- same(at)
    if (!is.null(x)) x$status[1] <- "Available"
    x
  }
  expect_true(.injury_reader_check(archive, same))
  expect_false(.injury_reader_check(archive, other))
  expect_identical(.injury_reader_check(archive, function(at) NULL), NA)
  got <- .injury_live_since(max(archive$at), archive, get = other,
                            now = clock("2026-12-25 15:07:00"))
  expect_null(got$rows)
  expect_false(got$check)
})

test_that("live reports fill the days since the archive", {
  asked <- list()
  get <- function(at) {
    asked[[length(asked) + 1L]] <<- format(at, "%d %H:%M")
    if (at == clock("2026-12-24 23:30:00")) {
      return(version("2026-12-24 23:30:00", "2026-12-25", "MIA@BOS",
                     "MIA", "BOS"))
    }
    if (at == clock("2026-12-25 15:00:00")) return(christmas())
    NULL
  }
  got <- .injury_live_since(clock("2026-12-24 00:00:00"), get = get,
                            now = clock("2026-12-25 15:07:00"))
  expect_equal(unlist(asked), c("24 23:45", "24 23:30", "25 15:00"))
  final <- .injury_final(got$rows, "live")
  mia <- final[final$tri == "MIA", ]
  expect_true(mia$filed)
  expect_equal(mia$status, "Available")

  # A report that cannot be read is dropped, not half used.
  broken <- function(at) .injury_unreadable("a page is missing")
  got <- .injury_live_since(clock("2026-12-24 00:00:00"), get = broken,
                            now = clock("2026-12-25 15:07:00"))
  expect_null(got$rows)
  expect_false(got$check)

  # A site that does not answer is asked once.
  tries <- 0L
  silent <- function(at) {
    tries <<- tries + 1L
    stop("time-out")
  }
  got <- .injury_live_since(clock("2026-12-24 00:00:00"), get = silent,
                            now = clock("2026-12-25 15:07:00"))
  expect_null(got$rows)
  expect_identical(got$check, NA)
  expect_equal(tries, 1L)
})

test_that("report addresses follow the NBA's names", {
  url <- function(x) sub(".*Injury-Report_", "", .injury_live_url(clock(x)))
  expect_equal(url("2026-12-25 00:00:00"), "2026-12-25_12_00AM.pdf")
  expect_equal(url("2026-12-25 12:15:00"), "2026-12-25_12_15PM.pdf")
  expect_equal(url("2026-12-25 15:45:00"), "2026-12-25_03_45PM.pdf")
})

test_that("the table has the documented shape and can be extended", {
  archive <- rbind(
    version("2026-12-23 23:30:00", "2026-12-23", "DEN@LAL",
            c("DEN", "Brazile, Trevon", "Out", "Thumb"),
            c("LAL", "Thiero, Adou", "Available", "Face")),
    version("2026-12-23 23:30:00", "2026-12-23", "GSW@LAC",
            c("GSW", "Moody, Moses", "Out", "Knee"), "LAC"))
  local_mocked_bindings(
    .injury_archive_rows = function(season, cache_dir) archive,
    .injury_live_report = function(at) {
      if (at == clock("2026-12-23 23:30:00")) archive
      else if (at == clock("2026-12-25 15:00:00")) christmas()
    },
    .injury_now_clock = function(now) clock("2026-12-25 15:07:00"),
    .injury_season_of = function(d) 2026L)
  all <- nba_injury_report(season = 2026)
  expect_named(all, c(
    "Season", "Date", "Team", "Opponent", "Location", "Filed",
    "Player", "PlayerID", "Status", "Reason", "Type", "OutSince",
    "MissedBefore", "ReportTime", "Source"))
  expect_true(attr(all, "live_check"))
  den <- all[all$Team == "DEN" & all$Player %in% "Trevon Brazile", ]
  expect_equal(den$MissedBefore, 0:1)
  expect_equal(den$OutSince[2], as.Date("2026-12-23"))
  expect_equal(format(den$ReportTime[2], "%Y-%m-%d %H:%M"),
               "2026-12-25 20:00")

  # `previous` gives the same table without the archive.
  first <- nba_injury_report(season = 2026, live = FALSE)
  local_mocked_bindings(.injury_archive_rows = function(...) {
    stop("must not be read again")
  })
  again <- nba_injury_report(season = 2026, previous = first)
  expect_equal(as.data.frame(again), as.data.frame(all),
               ignore_attr = TRUE)
  # ... also after a trip through a csv file, where no value is "".
  csv <- as.data.frame(first)
  text <- c("Player", "PlayerID", "Status", "Reason", "Type")
  csv[text] <- lapply(csv[text], function(x) ifelse(is.na(x), "", x))
  again <- nba_injury_report(season = 2026, previous = csv)
  expect_equal(again$Player, all$Player)
  expect_equal(again$Status, all$Status)

  now <- nba_injury_report(season = 2026, previous = first,
                           current = TRUE, team = "Warriors")
  expect_equal(unique(now$Date), as.Date("2026-12-25"))
  expect_setequal(now$Player[now$Status == "Out"],
                  c("Jimmy Butler III", "De'Anthony Melton",
                    "Moses Moody", "Kristaps Porzingis"))
  expect_equal(now$Status[now$Player == "Stephen Curry"], "Questionable")
})

test_that("nba_injuries() returns true spells", {
  rows <- .injury_final(rbind(
    version("2026-12-21 19:00:00", "2026-12-21", "GSW@LAC",
            c("GSW", "Curry, Stephen", "Out", "Elbow"),
            c("GSW", "Moody, Moses", "Out", "Knee"), "LAC"),
    version("2026-12-23 23:30:00", "2026-12-23", "GSW@LAC",
            c("GSW", "Curry, Stephen", "Available", "Elbow"),
            c("GSW", "Moody, Moses", "Out", "Knee"), "LAC")), "archive")
  local_mocked_bindings(.injury_rows_from_files = function(...) rows)
  x <- nba_injuries("2026-12-20", "2026-12-24", team = "GSW")
  expect_true(all(c("Date", "Team", "Acquired", "Relinquished", "Notes",
                    "Player", "Status", "Reason", "FirstSeen",
                    "LastSeen", "Games") %in% names(x)))
  curry <- x[x$Player == "Stephen Curry" & x$Status == "Out", ]
  expect_equal(curry$LastSeen, as.Date("2026-12-21"))
  moody <- x[x$Player == "Moses Moody", ]
  expect_equal(moody$LastSeen, as.Date("2026-12-23"))
  expect_equal(moody$Games, 2L)
  expect_equal(nrow(nba_injuries("2026-12-20", "2026-12-24",
                                 player = "nobody")), 0L)
})

test_that("reasons in plain words", {
  expect_equal(.injury_plain_reason(c(
    "Injury/Illness - Left Ankle; Sprain", "Injury/Illness - N/A; Illness",
    "Injury/Illness - Left N/a; Fibula Stress Reaction", "Illness; N/A",
    "Injury/Illness - n/a; surgical recovery", "-", NA)),
    c("Left Ankle Sprain", "Illness", "Left Fibula Stress Reaction",
      "Illness", "Surgical recovery", "No reason given", NA))
})

test_that("report times do not depend on the time zone of the computer", {
  at <- clock("2026-12-23 23:30:00")
  attr(at, "tzone") <- NULL  # as in the archive files
  raw <- data.frame(
    report_datetime = at, game_date = "2026-12-23",
    report_matchup = "GSW@LAC", team = "Golden State Warriors",
    report_player_name = "Butler III, Jimmy", current_status = "Out",
    reason = "Injury/Illness - Right ACL; Repair / Surgery",
    person_id = 202710, stringsAsFactors = FALSE)
  old <- Sys.getenv("TZ", NA)
  on.exit(if (is.na(old)) Sys.unsetenv("TZ") else Sys.setenv(TZ = old))
  for (tz in c("UTC", "Asia/Dubai", "America/New_York", "Asia/Kolkata")) {
    Sys.setenv(TZ = tz)
    rows <- .injury_shape(raw)
    expect_equal(as.numeric(rows$at),
                 as.numeric(clock("2026-12-23 23:30:00")), info = tz)
    expect_equal(format(.injury_as_utc(rows$at), "%Y-%m-%d %H:%M"),
                 "2026-12-24 04:30", info = tz)
  }
})
