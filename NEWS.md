# airball 1.1.0 (unreleased, prepared 2026-12-12)

## Breaking changes

* nbastatR is fully removed (unmaintained), including for player-travel
  history. The Basketball-Reference future-games scrape is removed from
  the runtime path (validation cross-check only, outside the package).
* Current season: thin NBA CDN schedule fetcher
  (`fetch_nba_schedule_cdn()` / `parse_schedule_cdn()`) with raw-payload
  cache, provenance sidecar, schema validation, and loud failure on
  access denial or schema drift. Historical seasons and player game
  logs: hoopR loaders in Suggests only (`load_schedule_history()`,
  `load_player_game_logs_history()`); core features run without hoopR.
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
