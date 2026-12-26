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
#' Played games also carry `score_for`, `score_against`, `margin`
#' and a `result` string (e.g. `"W 112-104"`) from the row team's
#' perspective; these are outcome columns and must be excluded from
#' any pre-game feature set.
#' Travel is venue-to-venue great-circle distance; time-zone shift is
#' the signed UTC-offset change evaluated at each tip-off instant
#' (DST-aware).
#'
#' Contract B fields are emitted here, in the engine, not derived by
#' presentation clients: `rest_advantage_days` / `_hours`,
#' `travel_advantage_km`, `tz_advantage_hours` (opponent-relative;
#' `NA` + `rest_advantage_reason = "opponent_history_missing"` when
#' either side has no previous game), density counts
#' (`games_in_prev_7d_incl`, `_14d_incl`, `games_in_next_7d_incl`,
#' `_14d_incl`, `back_to_backs_in_prev_14d`, `is_back_to_back`,
#' `is_three_in_four`, `is_four_in_six`), cumulative travel
#' (`cumulative_travel_km_7d` / `_14d`; `NA` when a leg inside the
#' window is missing, never a partial sum), and altitude
#' (`venue_elevation_m`, `elevation_change_m`,
#' `is_high_altitude_venue` at the >= 1500 m convention, feature
#' dictionary 5.7; neutral sites not in the venue table get `NA`,
#' never the home arena's elevation). Density windows are venue-local
#' calendar days, trailing window \[date-(N-1), date\] including this
#' game (feature dictionary 5.6), grouped by team and season to match
#' `Rest`.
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
  # Postponed games that were never played at that slot (the
  # rescheduled game is a separate row) must not count for rest,
  # travel or density. A postponed flag on a game with a score is
  # kept: it was played.
  if ("postponed" %in% names(games)) {
    ghost <- games$postponed %in% TRUE & is.na(games$home_score) &
      is.na(games$away_score)
    if (any(ghost)) games <- games[!ghost, ]
  }
  venues <- all_team_venues()
  venue_of <- function(tricode) venues[match(tricode, venues$team_tricode), ]

  resolve_venue <- function(g) {
    home_v <- venue_of(g$home_team)
    arena_city <- if ("arena_city" %in% names(g)) g$arena_city else NA
    arena_name <- if ("arena_name" %in% names(g)) g$arena_name else NA
    # Historic / relocated home arena (Oakland, Los Angeles for the
    # Clippers, Tampa for Toronto in 2020-21): a home game at the
    # real venue, not a neutral site.
    if (is_historic_home(g$home_team, arena_city, g$season)) {
      hit <- special_venue(arena_name, arena_city)
      if (!is.null(hit)) {
        return(list(name = if (!is.na(arena_name)) arena_name
                    else hit$venue_name,
                    city = arena_city, lat = hit$latitude,
                    lon = hit$longitude, tz = hit$venue_tz,
                    elev = hit$venue_elevation_m, neutral = FALSE))
      }
    }
    neutral <- isTRUE(g$is_neutral_site) ||
      (!is.na(arena_city) && !identical(arena_city, home_v$venue_city))
    if (!neutral) {
      return(list(name = home_v$venue_name, city = home_v$venue_city,
                  lat = home_v$latitude, lon = home_v$longitude,
                  tz = home_v$venue_tz, elev = home_v$venue_elevation_m,
                  neutral = FALSE))
    }
    # Neutral site: use the actual venue. Special-venue table first
    # (by arena name, then city: Austin, Manchester, Las Vegas,
    # bubble, international), then a home-arena city match (e.g. a
    # showcase game in another team's arena). Otherwise
    # coordinates/tz are NA, never the home arena's.
    hit <- special_venue(arena_name, arena_city)
    if (is.null(hit) && !is.na(arena_city)) {
      city_hit <- venues[venues$venue_city == arena_city, ]
      if (nrow(city_hit) == 1L) {
        hit <- data.frame(venue_name = city_hit$venue_name,
                          latitude = city_hit$latitude,
                          longitude = city_hit$longitude,
                          venue_elevation_m = city_hit$venue_elevation_m,
                          venue_tz = city_hit$venue_tz,
                          stringsAsFactors = FALSE)
      }
    }
    if (!is.null(hit)) {
      list(name = if (!is.na(arena_name)) arena_name else hit$venue_name,
           city = arena_city,
           lat = hit$latitude, lon = hit$longitude, tz = hit$venue_tz,
           elev = hit$venue_elevation_m, neutral = TRUE)
    } else {
      list(name = arena_name, city = arena_city, lat = NA_real_,
           lon = NA_real_, tz = NA_character_, elev = NA_real_,
           neutral = TRUE)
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
        # Stable join key whichever id namespace the source supplied
        # (hoopR fallback rows may have game_id_nba = NA). Internal;
        # dropped before return.
        game_key = if (!is.na(g$game_id_nba)) paste0("nba:", g$game_id_nba)
                   else paste0("espn:", g$game_id_espn),
        Season = g$season, Phase = phase_label(g$season_phase),
        season_phase = g$season_phase,
        Date = as.Date(g$tipoff_utc,
                       tz = if (is.na(v$tz)) "UTC" else v$tz),
        tipoff_utc = g$tipoff_utc,
        Team = if (!is.na(team_v$team_name)) team_v$team_name
               else if (side == "home") g$home_team_name %||% tricode
               else g$away_team_name %||% tricode,
        team_tricode = tricode,
        Opponent = if (!is.na(opp_v$team_name)) opp_v$team_name
                   else if (side == "home") g$away_team_name %||% opp
                   else g$home_team_name %||% opp,
        opponent_tricode = opp,
        Location = if (side == "home") "Home" else "Away",
        is_neutral_site = v$neutral,
        `W/L` = if (is.na(score_for) || is.na(score_against)) NA_character_
                else if (score_for > score_against) "W" else "L",
        # Final score from this team's perspective. Outcome columns:
        # exclude from any pre-game feature set (target leakage).
        score_for = score_for, score_against = score_against,
        margin = if (is.na(score_for) || is.na(score_against)) NA_integer_
                 else as.integer(score_for - score_against),
        result = if (is.na(score_for) || is.na(score_against)) NA_character_
                 else paste0(if (score_for > score_against) "W " else "L ",
                             score_for, "-", score_against),
        City = v$city, Venue = v$name,
        Latitude = v$lat, Longitude = v$lon, TZ = v$tz,
        venue_elevation_m = v$elev,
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

  ## ---- Contract B: density, cumulative travel, altitude ----
  out$is_back_to_back <- !is.na(out$Rest) & out$Rest == 0
  out$is_high_altitude_venue <- ifelse(is.na(out$venue_elevation_m), NA,
                                       out$venue_elevation_m >= 1500)
  out$elevation_change_m <- NA_real_
  out$games_in_prev_7d_incl <- NA_integer_
  out$games_in_prev_14d_incl <- NA_integer_
  out$games_in_next_7d_incl <- NA_integer_
  out$games_in_next_14d_incl <- NA_integer_
  out$back_to_backs_in_prev_14d <- NA_integer_
  out$is_three_in_four <- FALSE
  out$is_four_in_six <- FALSE
  out$cumulative_travel_km_7d <- NA_real_
  out$cumulative_travel_km_14d <- NA_real_
  for (idx in split(seq_len(nrow(out)),
                    list(out$team_tricode, out$Season), drop = TRUE)) {
    d <- out$Date[idx]  # ascending: out is sorted by team, tip-off
    for (k in seq_along(idx)) {
      prev7 <- d >= d[k] - 6 & d <= d[k]
      prev14 <- d >= d[k] - 13 & d <= d[k]
      out$games_in_prev_7d_incl[idx[k]] <- sum(prev7)
      out$games_in_prev_14d_incl[idx[k]] <- sum(prev14)
      out$games_in_next_7d_incl[idx[k]] <- sum(d >= d[k] & d <= d[k] + 6)
      out$games_in_next_14d_incl[idx[k]] <- sum(d >= d[k] & d <= d[k] + 13)
      out$back_to_backs_in_prev_14d[idx[k]] <-
        sum(out$is_back_to_back[idx[prev14]])
      out$is_three_in_four[idx[k]] <- sum(d >= d[k] - 3 & d <= d[k]) >= 3
      out$is_four_in_six[idx[k]] <- sum(d >= d[k] - 5 & d <= d[k]) >= 4
      # Cumulative travel: NA if any leg in window is missing (e.g.
      # opener or unknown neutral venue); never a partial sum. The
      # opener's own leg is NA by definition, so windows containing it
      # are NA until it falls out of the window.
      legs7 <- out$Distance_km[idx[prev7]]
      legs14 <- out$Distance_km[idx[prev14]]
      if (!anyNA(legs7)) out$cumulative_travel_km_7d[idx[k]] <- sum(legs7)
      if (!anyNA(legs14)) out$cumulative_travel_km_14d[idx[k]] <- sum(legs14)
      if (k > 1L) {
        out$elevation_change_m[idx[k]] <-
          out$venue_elevation_m[idx[k]] - out$venue_elevation_m[idx[k - 1L]]
      }
    }
  }

  ## ---- Contract B: opponent-relative advantages ----
  # Join each row to the opponent's row for the same game. The two rows
  # are exact negatives. Missing opponent history => NA + reason.
  opp_key <- paste(out$game_key, out$opponent_tricode)
  self_key <- paste(out$game_key, out$team_tricode)
  opp_row <- match(opp_key, self_key)
  opp_rest <- out$Rest[opp_row]
  opp_hours <- out$hours_since_prev_tipoff[opp_row]
  opp_dist <- out$Distance_km[opp_row]
  opp_shift <- out$`Shift (hrs)`[opp_row]
  out$opponent_rest_days <- opp_rest
  out$rest_advantage_days <- out$Rest - opp_rest
  out$rest_advantage_hours <- out$hours_since_prev_tipoff - opp_hours
  # Positive = team travelled less / shifted less (advantaged).
  out$travel_advantage_km <- opp_dist - out$Distance_km
  out$tz_advantage_hours <- abs(opp_shift) - abs(out$`Shift (hrs)`)
  out$rest_advantage_reason <- ifelse(
    is.na(out$rest_advantage_days), "opponent_history_missing",
    NA_character_)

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
  out$game_key <- NULL
  attr(out, "venue_table_version") <- attr(venues, "venue_table_version")
  out
}

phase_label <- function(season_phase) {
  unname(c(regular = "RS", playoffs = "PO", play_in = "PI",
           preseason = "PS", all_star = "AS",
           cup_final = "CF")[season_phase] %||% season_phase)
}
