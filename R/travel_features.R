#' Travel + schedule features from a canonical schedule (pure computation)
#'
#' Fetch/compute split: this function takes the canonical game table
#' produced by [parse_schedule_cdn()] or [load_schedule_history()] and
#' computes per-team features. No network, fully fixture-testable.
#'
#' Definitions follow the suite feature dictionary: `Rest` is whole
#' calendar days off between games (back-to-back = 0, season opener =
#' `NA` with `rest_reason = "no_previous_game"`; the legacy sentinel
#' `15` is gone). Unplayed games have `W/L = NA` (legacy `"-"` is gone).
#' Travel is venue-to-venue great-circle distance; time-zone shift is
#' the signed UTC-offset change evaluated at each tip-off instant
#' (DST-aware).
#'
#' @param games Canonical schedule data frame.
#' @param flight_speed Assumed cruising speed, mph (flight-time proxy).
#' @param return_home If the gap between consecutive away games is at
#'   least this many rest days, the leg is modelled via the home venue
#'   and flagged in `Return Home`. Default 20 (rarely triggers);
#'   `Distance_direct` always carries the direct venue-to-venue leg.
#' @return One row per team-game, ascending by team and tip-off, with
#'   both game ids preserved.
#' @export
compute_travel_features <- function(games, flight_speed = 550,
                                    return_home = 20) {
  need <- c("game_id_nba", "game_id_espn", "season", "season_phase",
            "tipoff_utc", "home_team", "away_team", "home_score",
            "away_score")
  missing_cols <- setdiff(need, names(games))
  if (length(missing_cols)) {
    stop("`games` is missing canonical columns: ",
         paste(missing_cols, collapse = ", "),
         ". Build it with parse_schedule_cdn() or load_schedule_history().",
         call. = FALSE)
  }
  venues <- nba_venues()
  venue_of <- function(tricode) venues[match(tricode, venues$team_tricode), ]

  resolve_venue <- function(g) {
    home_v <- venue_of(g$home_team)
    arena_city <- if ("arena_city" %in% names(g)) g$arena_city else NA
    neutral <- isTRUE(g$is_neutral_site) ||
      (!is.na(arena_city) && !identical(arena_city, home_v$venue_city))
    if (!neutral) {
      return(list(name = home_v$venue_name, city = home_v$venue_city,
                  lat = home_v$latitude, lon = home_v$longitude,
                  tz = home_v$venue_tz, neutral = FALSE))
    }
    # Neutral site: use the actual venue if its city is in the table,
    # otherwise coordinates/tz are NA (never the home arena's).
    hit <- venues[venues$venue_city == arena_city, ]
    if (nrow(hit) == 1L) {
      list(name = g$arena_name %||% hit$venue_name, city = arena_city,
           lat = hit$latitude, lon = hit$longitude, tz = hit$venue_tz,
           neutral = TRUE)
    } else {
      list(name = if ("arena_name" %in% names(g)) g$arena_name else NA,
           city = arena_city, lat = NA_real_, lon = NA_real_,
           tz = NA_character_, neutral = TRUE)
    }
  }

  rows <- list()
  for (i in seq_len(nrow(games))) {
    g <- games[i, ]
    v <- resolve_venue(g)
    for (side in c("home", "away")) {
      tricode <- if (side == "home") g$home_team else g$away_team
      opp <- if (side == "home") g$away_team else g$home_team
      team_v <- venue_of(tricode)
      opp_v <- venue_of(opp)
      score_for <- if (side == "home") g$home_score else g$away_score
      score_against <- if (side == "home") g$away_score else g$home_score
      rows[[length(rows) + 1L]] <- data.frame(
        game_id_nba = g$game_id_nba, game_id_espn = g$game_id_espn,
        Season = g$season, Phase = phase_label(g$season_phase),
        season_phase = g$season_phase,
        Date = as.Date(g$tipoff_utc,
                       tz = if (is.na(v$tz)) "UTC" else v$tz),
        tipoff_utc = g$tipoff_utc,
        Team = team_v$team_name, team_tricode = tricode,
        Opponent = opp_v$team_name, opponent_tricode = opp,
        Location = if (side == "home") "Home" else "Away",
        is_neutral_site = v$neutral,
        `W/L` = if (is.na(score_for) || is.na(score_against)) NA_character_
                else if (score_for > score_against) "W" else "L",
        City = v$city, Venue = v$name,
        Latitude = v$lat, Longitude = v$lon, TZ = v$tz,
        home_latitude = team_v$latitude, home_longitude = team_v$longitude,
        check.names = FALSE, stringsAsFactors = FALSE
      )
    }
  }
  out <- do.call(rbind, rows)
  out$Season[is.na(out$Season)] <- "unknown"
  out <- out[order(out$team_tricode, out$tipoff_utc), ]
  rownames(out) <- NULL

  out$Rest <- NA_real_; out$rest_reason <- NA_character_
  out$hours_since_prev_tipoff <- NA_real_
  out$Distance_direct_km <- NA_real_; out$Distance_km <- NA_real_
  out$`Shift (hrs)` <- NA_real_
  out$`Return Home` <- "No"
  out$Route <- NA_character_

  for (idx in split(seq_len(nrow(out)),
                    list(out$team_tricode, out$Season), drop = TRUE)) {
    if (length(idx) < 2L) {
      out$rest_reason[idx] <- "no_previous_game"
      next
    }
    prev <- idx[-length(idx)]; curr <- idx[-1]
    rest <- as.numeric(out$Date[curr] - out$Date[prev]) - 1
    out$Rest[curr] <- rest
    out$hours_since_prev_tipoff[curr] <-
      as.numeric(difftime(out$tipoff_utc[curr], out$tipoff_utc[prev],
                          units = "hours"))
    direct <- haversine_km(out$Latitude[prev], out$Longitude[prev],
                           out$Latitude[curr], out$Longitude[curr])
    out$Distance_direct_km[curr] <- direct
    via_home <- rest >= return_home &
      out$Location[prev] == "Away" & out$Location[curr] == "Away"
    via_home[is.na(via_home)] <- FALSE
    dist <- direct
    if (any(via_home)) {
      j <- curr[via_home]; p <- prev[via_home]
      dist[via_home] <-
        haversine_km(out$Latitude[p], out$Longitude[p],
                      out$home_latitude[j], out$home_longitude[j]) +
        haversine_km(out$home_latitude[j], out$home_longitude[j],
                      out$Latitude[j], out$Longitude[j])
      out$`Return Home`[j] <- "Yes"
    }
    out$Distance_km[curr] <- dist
    out$`Shift (hrs)`[curr] <- tz_shift_hours(
      out$TZ[prev], out$tipoff_utc[prev], out$TZ[curr], out$tipoff_utc[curr])
    out$Route[curr] <- ifelse(!is.na(direct) & direct == 0, "No Travel",
                              paste(out$City[prev], out$City[curr],
                                    sep = " - "))
    out$rest_reason[idx[1]] <- "no_previous_game"
  }

  out$Distance <- round(out$Distance_km * 0.621371)  # legacy miles
  out$Distance_direct <- round(out$Distance_direct_km * 0.621371)
  out$`Direction (E/W)` <- ifelse(is.na(out$`Shift (hrs)`), NA_character_,
                            ifelse(out$`Shift (hrs)` > 0, "East",
                            ifelse(out$`Shift (hrs)` < 0, "West", "None")))
  out$`Flight Time` <- ifelse(is.na(out$Distance) | out$Distance == 0,
                              NA_real_,
                              pmax(out$Distance / flight_speed, 55 / 60))
  out$Month <- format(out$Date, "%b")
  out$Week <- as.integer(format(out$Date, "%U"))
  out$d.Latitude <- ave(out$Latitude, out$team_tricode, out$Season,
                        FUN = function(x) c(NA, head(x, -1)))
  out$d.Longitude <- ave(out$Longitude, out$team_tricode, out$Season,
                         FUN = function(x) c(NA, head(x, -1)))
  out$home_latitude <- NULL; out$home_longitude <- NULL
  attr(out, "venue_table_version") <- attr(venues, "venue_table_version")
  out
}

phase_label <- function(season_phase) {
  unname(c(regular = "RS", playoffs = "PO", play_in = "PI",
           preseason = "PS", all_star = "AS",
           cup_final = "CF")[season_phase] %||% season_phase)
}
