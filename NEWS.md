# airball 2.1.1

Fixes from a check of every function and every season since 2002-03.

* `nba_player_travel()` works again with the default data source. The
  schedule has ESPN game ids and the player logs have NBA ids, so no
  game matched and it stopped with "Player logs did not join". Games
  without an id in common are now matched by date and team. The result
  has both ids.
* `Player Rest` counts from his last game, also when it was for another
  team or in another phase, and by player id, because names repeat.
  `season` is a label such as "2026-27". With the new argument `travel`
  you can pass a result of `nba_travel()` you already have, which saves
  most of the time.
* The Clippers' home game against Portland on 11 December 2023 was marked
  as the NBA Cup final. It is a regular-season game.
* `nba_travel()`: `phase` only chooses the rows you get. Before, the
  games you left out were also left out of the rest and the travel: with
  `phase = "RS"` the rest after the Cup final was too long, and with
  `phase = "PO"` the first playoff game had no rest at all.
* `nba_density()` counts across the regular season, the Cup final, the
  play-in and the playoffs.
* Seasons before 2012-13 have the New Jersey Nets and the Seattle
  SuperSonics. Their games were left out before, and with them the rest
  and the travel of their opponents were wrong.
* Injury reports: `ReportTime` no longer depends on the time zone of the
  computer. Outside UTC it was off by the difference, and the newest PDF
  of the NBA could be skipped.
* A game in progress has no score and no result yet.
* `nba_travel_plot()`: `season` is the year the season starts, as in the
  other functions (2026 is 2026-27; before, it gave 2025-26). `team` also
  takes codes. `path_color`, `path_size` and `path_curvature` work. If
  there is nothing to draw, or the `maps` package is missing, the error
  says so.
* `Notes` in `nba_injuries()` has a colon: "Out: Injury/Illness - Left
  Thumb Sprain".

# airball 2.1.0

* New `nba_injury_report()`: who is out, game by game, from the last
  version of the league's injury report for each game. It has the
  status, reason, type of absence, since when and for how many games
  the player is out, and whether the team has filed yet. For the
  current season it adds the NBA's newest PDF (every 15 minutes) to
  the daily season file, after checking the PDF reader against that
  file. With `current = TRUE` it returns the newest filed game of
  each team.
* `nba_injuries()` now builds its spells from the same rows. Before,
  a spell had the worst status of any version of the report, so a
  player who was questionable in the morning and played at night
  could count as out: in the first 453 games of 2026-27 that was
  true for 366 of 2,997 "out" player-games. Now `Status == "Out"`
  means out in every team game from `FirstSeen` to `LastSeen`.
  Concussion protocol and health and safety protocol entries are
  included.
* `nba_injuries()` changes for callers: new column `Games`; spells
  end when the player is not listed for a game, instead of after 14
  days; `source = "hoopr"` is now `"archive"`; `sample_every` is
  gone, because the PDF fallback reads every day.
* Names such as "Udeh, Jr., Ernest" are now "Ernest Udeh Jr.".

* Venue/date accuracy audit (2018-19 to 2026-27): Austin (Moody
  Center), Manchester (Co-op Live), Oakland (ORACLE Arena), Tampa
  (Amalie Arena), the Lake Buena Vista bubble and Hinkle
  Fieldhouse are now in the venue table (version
  2026.4-provisional), matched by arena name then city. Previously
  281 games had no coordinates or time zone and their `Date` fell
  back to the UTC date, a day late for evening tip-offs (e.g.
  Spurs-Houston in Austin is 23 Oct 2026, not 24 Oct; Spurs-Memphis
  in Austin is 26 Feb 2027, not 27 Feb). Historic/relocated home
  arenas (Golden State in Oakland, LA Clippers in Los Angeles,
  Toronto in Tampa in 2020-21) are home games, not neutral sites;
  Austin, Manchester and the bubble stay neutral-site. The NBA Cup
  championship game is marked `season_phase = "cup_final"` /
  `Phase = "CF"` on the hoopR path (it does not count in the
  regular-season standings) and is kept in the default
  `nba_travel()` phases so rest/travel still see it. All-Star /
  Rising Stars games are marked `"all_star"` and excluded by
  default. Postponed games that were never played at that slot no
  longer count for rest/travel/density. Seven games with a wrong
  arena city (and four with a wrong tip-off) in the source feed
  are corrected by ESPN game id.

* `nba_injuries()` has history from 2018-19: official injury reports
  instead of prosportstransactions.com, which blocks many networks
  outright (HTTP 403 / bot challenge, verified 2026-12-22) and is now
  only read with `source = "prosportstransactions"`. Default dates
  are the last 14 days (was 2017-2018), `team` accepts a nickname,
  full name or tricode, `cache_dir` keeps finished seasons, and the
  output adds `Player`, `Status`, `Reason`, `FirstSeen` and
  `LastSeen`.

# airball 2.0.0 (2026-12-22)

## Breaking changes

* nbastatR is fully removed (unmaintained), including for player-travel
  history. The Basketball-Reference future-games scrape is removed from
  the runtime path (validation cross-check only, outside the package).
* Current season: hoopR is the default primary source
  (`fetch_current_schedule()`, used by `nba_travel()`), after live
  verification on 2026-12-22 showed the NBA CDN schedule endpoint
  denies programmatic access (Akamai 403 / HTTP/2 resets) from both
  the development environment and a normal network. The thin CDN
  fetcher (`fetch_nba_schedule_cdn()` / `parse_schedule_cdn()`, with
  raw-payload cache, provenance sidecar and schema validation)
  remains opt-in via `schedule_source = "cdn"`, and `"auto"` tries
  the CDN first then falls back to hoopR with a warning naming the
  switch, never silently. Both paths map to the identical canonical
  schema; provenance always names the source actually used. On the
  hoopR path `game_id_nba` is `NA` unless a crosswalk is supplied,
  and ESPN season types have no play-in granularity (play-in games
  arrive as playoffs). Historical seasons and player game logs:
  hoopR loaders in Suggests only (`load_schedule_history()`,
  `load_player_game_logs_history()`).
* Both game ids are preserved (`game_id_nba`, `game_id_espn` via
  `apply_game_id_crosswalk()`); previously both were discarded.
* Sentinels replaced with `NA`: season-opener `Rest` (was 15),
  unplayed `W/L` (was "-"), `Return Home` is Yes/No (was Yes/"").
  `Rest` is now calendar days off (back-to-back = 0); previously it was
  days between games + 1. `Flight Time` is numeric hours.
* Travel is venue-to-venue (arena coordinates, versioned venue table)
  instead of city centroids; neutral sites use the actual venue or
  `NA`, never the home arena. Time-zone shift is DST-aware, evaluated
  at each tip-off instant (was standard-time offsets only).
* Output is ascending by team/tip-off (was descending). `team = NULL`
  means all teams everywhere. `flight_speed` defaults to 550 in both
  travel functions. Stale 2018-2020 defaults replaced with the current
  season.

## Internal

* Fetch/compute split: `compute_travel_features()` is pure and tested
  against a frozen CDN-schema fixture; no network in tests.
* testthat (edition 3) in Suggests; GitHub Actions R CMD check.
