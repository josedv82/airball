#' NBA venue reference table
#'
#' Versioned reference data for venue-to-venue travel (approved default,
#' 2026-12-11). Coordinates are arena locations, not city centroids.
#' Arena naming rights change; the name/city reported by the schedule
#' source is preserved on each game row and this table is used for
#' coordinates, the IANA time zone and venue elevation.
#'
#' `venue_elevation_m` values are rounded city/arena elevations and are
#' PROVISIONAL (venue_table_version says so). Arena names were checked
#' against the current-arena list on 2026-12-13 (Philadelphia:
#' Xfinity Mobile Arena since Aug 2025; Phoenix: Mortgage Matchup
#' Center since Oct 2025; the other 28 names matched). Elevations are
#' good enough for the >= 1500 m high-altitude flag:
#' Denver (~1609 m) is the only home venue above it and Salt Lake City
#' (~1288 m) is clearly below it, so no classification sits near the
#' threshold. Raw metres should not be quoted to metre precision until
#' the spot-check lands.
#'
#' @return A data frame, one row per team, with attribute
#'   `venue_table_version`.
#' @export
nba_venues <- function() {
  venues <- data.frame(
    team_tricode = c("ATL","BOS","BKN","CHA","CHI","CLE","DAL","DEN","DET",
                     "GSW","HOU","IND","LAC","LAL","MEM","MIA","MIL","MIN",
                     "NOP","NYK","OKC","ORL","PHI","PHX","POR","SAC","SAS",
                     "TOR","UTA","WAS"),
    team_name = c("Atlanta Hawks","Boston Celtics","Brooklyn Nets",
                  "Charlotte Hornets","Chicago Bulls","Cleveland Cavaliers",
                  "Dallas Mavericks","Denver Nuggets","Detroit Pistons",
                  "Golden State Warriors","Houston Rockets","Indiana Pacers",
                  "LA Clippers","Los Angeles Lakers","Memphis Grizzlies",
                  "Miami Heat","Milwaukee Bucks","Minnesota Timberwolves",
                  "New Orleans Pelicans","New York Knicks",
                  "Oklahoma City Thunder","Orlando Magic",
                  "Philadelphia 76ers","Phoenix Suns","Portland Trail Blazers",
                  "Sacramento Kings","San Antonio Spurs","Toronto Raptors",
                  "Utah Jazz","Washington Wizards"),
    venue_name = c("State Farm Arena","TD Garden","Barclays Center",
                   "Spectrum Center","United Center","Rocket Arena",
                   "American Airlines Center","Ball Arena",
                   "Little Caesars Arena","Chase Center","Toyota Center",
                   "Gainbridge Fieldhouse","Intuit Dome","Crypto.com Arena",
                   "FedExForum","Kaseya Center","Fiserv Forum","Target Center",
                   "Smoothie King Center","Madison Square Garden",
                   "Paycom Center","Kia Center","Xfinity Mobile Arena",
                   "Mortgage Matchup Center","Moda Center","Golden 1 Center",
                   "Frost Bank Center","Scotiabank Arena","Delta Center",
                   "Capital One Arena"),
    venue_city = c("Atlanta","Boston","Brooklyn","Charlotte","Chicago",
                   "Cleveland","Dallas","Denver","Detroit","San Francisco",
                   "Houston","Indianapolis","Inglewood","Los Angeles",
                   "Memphis","Miami","Milwaukee","Minneapolis","New Orleans",
                   "New York","Oklahoma City","Orlando","Philadelphia",
                   "Phoenix","Portland","Sacramento","San Antonio","Toronto",
                   "Salt Lake City","Washington"),
    latitude = c(33.7573,42.3662,40.6826,35.2251,41.8807,41.4965,32.7905,
                 39.7487,42.3411,37.7680,29.7508,39.7640,33.9450,34.0430,
                 35.1382,25.7814,43.0451,44.9795,29.9490,40.7505,35.4634,
                 28.5392,39.9012,33.4457,45.5316,38.5802,29.4270,43.6435,
                 40.7683,38.8981),
    longitude = c(-84.3963,-71.0621,-73.9754,-80.8392,-87.6742,-81.6882,
                  -96.8103,-105.0077,-83.0553,-122.3877,-95.3621,-86.1555,
                  -118.3430,-118.2673,-90.0505,-80.1870,-87.9172,-93.2760,
                  -90.0821,-73.9934,-97.5151,-81.3839,-75.1720,-112.0712,
                  -122.6668,-121.4997,-98.4375,-79.3791,-111.9011,-77.0209),
    venue_elevation_m = c(321, 6, 10, 230, 181, 199, 131, 1609, 190,
                          5, 15, 218, 38, 71, 100, 2, 188, 264, 1, 10,
                          360, 34, 12, 331, 15, 9, 198, 76, 1288, 15),
    venue_tz = c("America/New_York","America/New_York","America/New_York",
                 "America/New_York","America/Chicago","America/New_York",
                 "America/Chicago","America/Denver","America/New_York",
                 "America/Los_Angeles","America/Chicago",
                 "America/Indiana/Indianapolis","America/Los_Angeles",
                 "America/Los_Angeles","America/Chicago","America/New_York",
                 "America/Chicago","America/Chicago","America/Chicago",
                 "America/New_York","America/Chicago","America/New_York",
                 "America/New_York","America/Phoenix","America/Los_Angeles",
                 "America/Los_Angeles","America/Chicago","America/Toronto",
                 "America/Denver","America/New_York"),
    stringsAsFactors = FALSE
  )
  attr(venues, "venue_table_version") <- "2026.4-provisional"
  venues
}

#' UTC offset of an IANA time zone at a given instant (DST-aware)
#'
#' Replaces the legacy standard-time-only offset table. The offset is
#' evaluated at the actual tip-off instant, so daylight-saving
#' transitions are honoured (e.g. America/Denver is -7 in January and
#' -6 in July; America/Phoenix is -7 year-round).
#'
#' @param tz IANA time zone name(s).
#' @param instant POSIXct instant(s), interpreted in UTC.
#' @return Numeric offset in hours east of UTC.
#' @export
utc_offset_hours <- function(tz, instant) {
  if (length(tz) != length(instant)) {
    if (length(tz) == 1L) tz <- rep(tz, length(instant))
    else if (length(instant) == 1L) instant <- rep(instant, length(tz))
    else stop("`tz` and `instant` have incompatible lengths.", call. = FALSE)
  }
  vapply(seq_along(tz), function(i) {
    if (is.na(tz[i]) || is.na(instant[i])) return(NA_real_)
    if (!tz[i] %in% OlsonNames()) {
      stop("Unknown IANA time zone: ", tz[i], call. = FALSE)
    }
    lt <- as.POSIXlt(instant[i], tz = tz[i])
    # POSIXlt$gmtoff is seconds east of UTC where available.
    off <- lt$gmtoff
    if (is.null(off) || is.na(off)) {
      z <- format(instant[i], tz = tz[i], format = "%z")
      sign <- if (substr(z, 1, 1) == "-") -1 else 1
      off <- sign * (as.integer(substr(z, 2, 3)) * 3600 +
                     as.integer(substr(z, 4, 5)) * 60)
    }
    off / 3600
  }, numeric(1))
}

#' Signed time-zone shift between two venues at their tip-off instants
#'
#' Positive = clocks move forward (eastward), negative = westward.
#' @param prev_tz IANA time zone of the previous venue.
#' @param prev_instant Previous tip-off instant (POSIXct, UTC).
#' @param tz IANA time zone of the current venue.
#' @param instant Current tip-off instant (POSIXct, UTC).
#' @return Signed shift in hours.
#' @export
tz_shift_hours <- function(prev_tz, prev_instant, tz, instant) {
  utc_offset_hours(tz, instant) - utc_offset_hours(prev_tz, prev_instant)
}

# Great-circle distance in km (haversine). Load proxy, not a flight plan.
haversine_km <- function(lat1, lon1, lat2, lon2) {
  rad <- pi / 180
  dlat <- (lat2 - lat1) * rad
  dlon <- (lon2 - lon1) * rad
  a <- sin(dlat / 2)^2 + cos(lat1 * rad) * cos(lat2 * rad) * sin(dlon / 2)^2
  6371.0088 * 2 * asin(pmin(1, sqrt(a)))
}

# Special venues: neutral sites (international / showcase / Cup),
# relocated home arenas (Toronto in Tampa, 2020-21), the 2019-20
# bubble, and historic home arenas whose city differs from the
# current home city in nba_venues() (Golden State in Oakland until
# 2019, LA Clippers in Los Angeles until 2024). Without these rows
# those games got NA coordinates/time zone, and their Date fell back
# to the UTC date -- a day late for evening tip-offs in the Americas
# (audit 2026-12-24: 281 of 11,507 games in 2018-19..2026-27,
# including every Austin and Manchester game). Matched by arena
# name first, then city, so e.g. Hinkle Fieldhouse (Indianapolis)
# does not inherit Gainbridge Fieldhouse coordinates. Alias rows
# cover source naming variants. Elevations rounded, provisional
# like the home table.
neutral_venues <- function() {
  data.frame(
    venue_city = c("Mexico City","Paris","London","Berlin","Abu Dhabi",
                   "Las Vegas","Honolulu","Vancouver","Montreal","Tokyo",
                   "Austin","Manchester","Oakland","Tampa",
                   "Lake Buena Vista","Indianapolis",
                   "Paris","London","Mexico City","Mexico City",
                   "Los Angeles","Los Angeles",
                   "East Rutherford","Oklahoma City"),
    venue_name = c("Arena CDMX","Accor Arena","The O2 Arena","Uber Arena",
                   "Etihad Arena","T-Mobile Arena","Stan Sheriff Center",
                   "Rogers Arena","Bell Centre","Saitama Super Arena",
                   "Moody Center","Co-op Live","ORACLE Arena",
                   "Amalie Arena","ESPN Wide World of Sports Complex",
                   "Hinkle Fieldhouse",
                   "Bercy Arena","O2 Arena (ENG)",
                   "Arena Ciudad de Mexico","Mexico City Arena",
                   "Crypto.com Arena","crypto.com Arena",
                   "IZOD Center","Paycom Center"),
    latitude = c(19.4956,48.8386,51.5030,52.5050,24.4570,
                 36.1029,21.2933,49.2778,45.4961,35.8950,
                 30.2810,53.4864,37.7503,27.9428,
                 28.3371,39.8436,
                 48.8386,51.5030,19.4956,19.4956,
                 34.0430,34.0430,
                 40.8117,35.4634),
    longitude = c(-99.1753,2.3786,0.0032,13.4435,54.6050,
                  -115.1784,-157.8185,-123.1088,-73.5693,139.6300,
                  -97.7305,-2.1997,-122.2031,-82.4519,
                  -81.5560,-86.1672,
                  2.3786,0.0032,-99.1753,-99.1753,
                  -118.2673,-118.2673,
                  -74.0676,-97.5151),
    venue_elevation_m = c(2240,35,5,34,5,610,5,10,30,10,
                          150,40,5,5,30,218,
                          35,5,2240,2240,71,71,
                          2,360),
    venue_tz = c("America/Mexico_City","Europe/Paris","Europe/London",
                 "Europe/Berlin","Asia/Dubai","America/Los_Angeles",
                 "Pacific/Honolulu","America/Vancouver","America/Toronto",
                 "Asia/Tokyo",
                 "America/Chicago","Europe/London",
                 "America/Los_Angeles","America/New_York",
                 "America/New_York","America/Indiana/Indianapolis",
                 "Europe/Paris","Europe/London","America/Mexico_City",
                 "America/Mexico_City","America/Los_Angeles",
                 "America/Los_Angeles","America/New_York",
                 "America/Chicago"),
    stringsAsFactors = FALSE)
}

# Look up a special venue by arena name (exact, case-insensitive),
# then by city (first row for that city). Returns a one-row data
# frame or NULL.
special_venue <- function(arena_name, arena_city) {
  nv <- neutral_venues()
  if (!is.null(arena_name) && length(arena_name) == 1L &&
      !is.na(arena_name) && nzchar(arena_name)) {
    hit <- nv[tolower(nv$venue_name) == tolower(arena_name), ]
    if (nrow(hit) >= 1L) return(hit[1, ])
    # Source variants: "The O2" vs "The O2 Arena", "Oracle Arena"
    # vs "ORACLE Arena" (case handled above).
    hit <- nv[tolower(sub(" Arena$", "", nv$venue_name)) ==
              tolower(sub(" Arena$", "", arena_name)), ]
    if (nrow(hit) >= 1L) return(hit[1, ])
  }
  if (!is.null(arena_city) && length(arena_city) == 1L &&
      !is.na(arena_city) && nzchar(arena_city)) {
    hit <- nv[nv$venue_city == arena_city, ]
    if (nrow(hit) >= 1L) return(hit[1, ])
  }
  NULL
}

# Teams that no longer exist under this name. The schedule source has
# them from 2002-03: New Jersey to 2011-12 (then Brooklyn) and Seattle
# to 2007-08 (then Oklahoma City). Same columns as nba_venues().
historic_teams <- function() {
  data.frame(
    team_tricode = c("NJN", "SEA"),
    team_name = c("New Jersey Nets", "Seattle SuperSonics"),
    venue_name = c("Prudential Center", "KeyArena"),
    venue_city = c("Newark", "Seattle"),
    latitude = c(40.7335, 47.6221),
    longitude = c(-74.1711, -122.3540),
    venue_elevation_m = c(5, 40),
    venue_tz = c("America/New_York", "America/Los_Angeles"),
    stringsAsFactors = FALSE)
}

# The 30 teams of today plus the historic ones: for looking games up.
all_team_venues <- function() {
  today <- nba_venues()
  out <- rbind(today, historic_teams())
  attr(out, "venue_table_version") <- attr(today, "venue_table_version")
  out
}

# Games at a team's historic or relocated home arena are home
# games, not neutral-site games, even though the city differs from
# the current home city: Golden State in Oakland (to 2018-19), LA
# Clippers in Los Angeles (to 2023-24), Toronto in Tampa (2020-21,
# COVID border restrictions), New Jersey in East Rutherford (to
# 2009-10), New Orleans in Oklahoma City (2005-06 and 2006-07, after
# hurricane Katrina). Austin (San Antonio showcase games)
# and the Lake Buena Vista bubble stay neutral-site.
is_historic_home <- function(home_team, arena_city, season) {
  if (is.na(arena_city) || is.na(home_team)) return(FALSE)
  (home_team == "GSW" && arena_city == "Oakland") ||
    (home_team == "LAC" && arena_city == "Los Angeles") ||
    (home_team == "NJN" && arena_city == "East Rutherford") ||
    (home_team == "NOP" && arena_city == "Oklahoma City" &&
     season %in% c("2005-06", "2006-07")) ||
    (home_team == "TOR" && arena_city == "Tampa" &&
     identical(season, "2020-21"))
}
