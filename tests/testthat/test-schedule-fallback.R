# Frozen SYNTHETIC hoopR-shaped fixture: column names/types mirror the
# documented hoopR::load_nba_schedule() output (CRAN reference checked
# 2026-12-13); values are invented. No network, no hoopR download.
hoopr_fixture <- function() {
  data.frame(
    game_id = c(401000001L, 401000002L, 401000003L),
    season = c(2027L, 2027L, 2027L),          # end year = 2026-27
    season_type = c(2L, 2L, 3L),              # regular, regular, post
    game_date_time = as.POSIXct(
      c("2026-10-21 00:00:00", "2026-10-22 00:30:00",
        "2027-04-18 17:00:00"), tz = "UTC"),
    venue_full_name = c("Madison Square Garden", "TD Garden",
                        "TD Garden"),
    venue_address_city = c("New York", "Boston", "Boston"),
    venue_address_state = c("NY", "MA", "MA"),
    neutral_site = c(FALSE, FALSE, FALSE),
    home_abbreviation = c("NY", "BOS", "BOS"),   # ESPN style
    away_abbreviation = c("BOS", "MIA", "MIA"),
    home_display_name = c("New York Knicks", "Boston Celtics",
                          "Boston Celtics"),
    away_display_name = c("Boston Celtics", "Miami Heat",
                          "Miami Heat"),
    home_score = c(110L, 0L, 0L),
    away_score = c(105L, 0L, 0L),
    status_type_state = c("post", "pre", "pre"),
    status_type_completed = c(TRUE, FALSE, FALSE),
    stringsAsFactors = FALSE
  )
}

test_that("hoopR mapping matches canonical CDN schema exactly", {
  sched <- map_hoopr_schedule(hoopr_fixture())
  cdn <- parse_schedule_cdn(testthat::test_path(
    "fixtures", "scheduleLeagueV2_fixture.json"))
  expect_identical(names(sched), names(cdn))
  expect_identical(sched$game_id_espn,
                   c("401000001", "401000002", "401000003"))
  expect_true(all(is.na(sched$game_id_nba)))  # filled only via crosswalk
  expect_identical(unique(sched$season), "2026-27")  # end year -> label
  expect_identical(sched$home_team[1], "NYK")        # ESPN NY -> NYK
  expect_identical(sched$season_phase,
                   c("regular", "regular", "playoffs"))
  expect_identical(sched$game_status, c(3L, 1L, 1L))
  expect_identical(sched$home_score[1], 110L)
  expect_true(all(is.na(sched$home_score[-1])))      # never 0-0
  expect_equal(attr(sched$tipoff_utc, "tzone"), "UTC")
  expect_equal(attr(sched, "provenance")$source,
               "hoopR::load_nba_schedule")
})

test_that("crosswalk fills game_id_nba, never overwrites game_id_espn", {
  cw <- data.frame(game_id_espn = "401000001",
                   game_id_nba = "0022600001")
  sched <- map_hoopr_schedule(hoopr_fixture(), crosswalk = cw)
  expect_identical(sched$game_id_nba[1], "0022600001")
  expect_identical(sched$game_id_espn[1], "401000001")
  expect_true(is.na(sched$game_id_nba[2]))
})

test_that("hoopR schema drift fails loudly with column names", {
  raw <- hoopr_fixture(); raw$game_id <- NULL
  expect_error(map_hoopr_schedule(raw), "schema drift")
  raw <- hoopr_fixture(); raw$game_date_time[1] <- NA
  expect_error(map_hoopr_schedule(raw), "no tip-off")
  expect_error(map_hoopr_schedule(hoopr_fixture()[0, ]), "empty")
})

test_that("loader receives end years for start-year requests", {
  seen <- NULL
  loader <- function(seasons) { seen <<- seasons; hoopr_fixture() }
  load_schedule_hoopr(seasons = 2026, loader = loader)
  expect_identical(seen, 2027L)
})

test_that("fallback: CDN denial warns and switches, provenance names hoopR", {
  deny <- function() stop("NBA CDN schedule fetch failed: HTTP 403")
  loader <- function(seasons) hoopr_fixture()
  expect_warning(
    res <- fetch_current_schedule(source = "auto", cdn_fetcher = deny,
                                  hoopr_loader = loader),
    "falling back to hoopR")
  expect_identical(res$source_used, "hoopR")
  expect_match(res$provenance$fallback_reason, "403")
  expect_equal(nrow(res$schedule), 3L)
})

test_that("fallback: CDN success never touches hoopR", {
  cdn <- parse_schedule_cdn(testthat::test_path(
    "fixtures", "scheduleLeagueV2_fixture.json"))
  ok <- function() list(schedule = cdn,
                        provenance = attr(cdn, "provenance"))
  boom <- function(seasons) stop("hoopR must not be called")
  res <- fetch_current_schedule(source = "auto", cdn_fetcher = ok,
                                hoopr_loader = boom)
  expect_identical(res$source_used, "nba_cdn")
  expect_null(res$provenance$fallback_reason)
})

test_that("source = 'cdn' fails loudly; both failing reports both", {
  deny <- function() stop("denied")
  expect_error(fetch_current_schedule(source = "cdn",
                                      cdn_fetcher = deny), "denied")
  boom <- function(seasons) stop("hoopR down")
  expect_warning(
    expect_error(fetch_current_schedule(source = "auto",
                                        cdn_fetcher = deny,
                                        hoopr_loader = boom),
                 "Both schedule sources failed"),
    "falling back to hoopR")
})

test_that("fallback rows feed compute_travel_features (ESPN-id join)", {
  sched <- map_hoopr_schedule(hoopr_fixture())
  feats <- compute_travel_features(sched)
  expect_true(all(is.na(feats$game_id_nba)))
  expect_false("game_key" %in% names(feats))
  bos <- feats[feats$team_tricode == "BOS" &
               feats$game_id_espn == "401000002", ]
  # BOS played 2026-10-21 (NY) then 2026-10-22: back-to-back, and the
  # opponent (MIA, no previous game) advantage is NA + reason, which
  # only works if the opponent join used game_id_espn.
  expect_equal(bos$Rest, 0)
  expect_true(is.na(bos$rest_advantage_days))
  expect_equal(bos$rest_advantage_reason, "opponent_history_missing")
})

test_that("default source is hoopR and never attempts the CDN", {
  boom <- function() stop("CDN must not be attempted by default")
  loader <- function(seasons) hoopr_fixture()
  res <- suppressMessages(
    fetch_current_schedule(cdn_fetcher = boom, hoopr_loader = loader))
  expect_identical(res$source_used, "hoopR")
  expect_null(res$provenance$fallback_reason)
})
