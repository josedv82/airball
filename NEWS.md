# airball (development version)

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

* `nba_injuries()` now has historical access: by default it reads
  every published official injury report from 2018-19 via hoopR
  (`load_nba_stats_injury_report`, Suggests), collapsed into injury
  spells, with an opt-in `cache_dir` for parsed season tables.
  The NBA's own PDF archive only keeps a rolling ~365 days
  (verified 2026-12-22), so PDFs are the fallback, instead of
  prosportstransactions.com, which blocks many networks outright
  (HTTP 403 / bot challenge, verified 2026-12-22). The old source
  remains available with `source = "prosportstransactions"`.
  Breaking: default dates are now the last 14 days (was
  2017-2018); `team` accepts nickname, full name or tricode;
  output keeps `Date`/`Team`/`Acquired`/`Relinquished`/`Notes`
  and adds `Player`, `Status`, `Reason`, `FirstSeen`, `LastSeen`
  plus `source`/`sampled_dates`/`reports_fetched` attributes.
  Reading the PDFs needs `pdftools` (Suggests) or the `pdftotext`
  binary; without either it messages how to install and returns
  `NA`. Sampled, not daily-complete: an injury appearing and
  resolving between sampled dates can be missed.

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
