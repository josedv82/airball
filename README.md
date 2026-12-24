<!-- badges: start -->
[![R-CMD-check](https://github.com/josedv82/airball/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/josedv82/airball/actions/workflows/R-CMD-check.yaml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](https://opensource.org/licenses/MIT)
[![Lifecycle: experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://www.tidyverse.org/lifecycle/#experimental)
<!-- badges: end -->

# {airball}

What is the schedule like around a given NBA game? That's the question this
package answers: travel, time zones, rest, density and other related metrics for every NBA
team and its players, for every game.

<img src="man/images/airballlogo.PNG" align="right" width="300" />

> Don't want to run R? The same numbers are served over HTTP by
> [airball_api](https://github.com/josedv82/airball_api), live at
> https://airball-api.onrender.com, and there's a
> [Road Trip Report](https://josedv82.github.io/road-trip-report/)
> that turns them into a one-page report per team. Use this package
> when you want the raw tables and your own analysis.

## Installation

Not on CRAN. Install the development version from GitHub:

```r
# install.packages("remotes")
remotes::install_github("josedv82/airball")

# Schedule data comes via hoopR (Suggests, installed separately):
install.packages("hoopR")
```

## Quick start

```r
library(airball)

# Current season, one team (tricodes or full names both work)
lal <- nba_travel(team = "LAL")
head(lal)

# A historical range, two teams
nba_travel(start_season = 2017, end_season = 2020,
           team = c("Los Angeles Lakers", "Boston Celtics"),
           phase = "RS")
```

`nba_travel()` gives you one row per team-game, in date order,
including games that haven't been played yet this season. Future
games are half the point: you want to see the bad stretch coming,
not read about it afterwards.

## What's in each row

Quite a lot. The short version:

- **Identity**: `game_id_nba` and `game_id_espn` (both preserved;
  neither is ever fabricated — see Data sources), season, phase,
  venue-local `Date`, `tipoff_utc`, team/opponent, home/away/neutral.
- **Result** (played games): `W/L`, `score_for`, `score_against`,
  `margin` and a `result` string such as `"W 112-104"`, from the
  row team's perspective. These are outcome columns: exclude them
  from any pre-game feature set.
- **Travel**: venue-to-venue distance (`Distance_km`,
  `Distance_direct_km`), route, estimated flight time, direction
  (E/W), return-home modelling for long gaps between away games.
- **Time zones**: venue IANA time zone and signed shift in hours,
  evaluated at each tip-off instant so daylight-saving changes are
  handled correctly.
- **Rest**: calendar days off (`Rest`; back-to-back = 0) and
  `hours_since_prev_tipoff`.
- **Opponent-relative advantage**: `rest_advantage_days`,
  `rest_advantage_hours`, `travel_advantage_km`,
  `tz_advantage_hours` — how much more or less rest/travel/time-zone
  load you carry than tonight's opponent.
- **Density**: games in the previous/next 7 and 14 days,
  back-to-backs in 14 days, 3-in-4 and 4-in-6 flags, cumulative
  travel km over 7/14 days.
- **Altitude**: `venue_elevation_m`, `elevation_change_m`, and a
  high-altitude flag (>= 1,500 m; Denver is currently the only home
  venue above it).

Missing values stay missing. A season opener has `Rest = NA` with
`rest_reason = "no_previous_game"`, because there was no previous
game. Unplayed games have `W/L = NA`. Cumulative windows that can't
be computed in full are `NA`, not partial sums pretending to be
totals. Older versions used made-up sentinel values like `Rest = 15`
for openers. That was a mistake and 2.0.0 removed it. See NEWS.md.

## Arguments

- `start_season` / `end_season`: season start years (e.g. `2017` for
  2017-18). Default: the current season.
- `team`: full name(s) or tricode(s); `NULL` (default) = all teams.
- `return_home`: rest-day gap after which an away-to-away leg is
  modelled via home. Default 20.
- `phase`: any of `"RS"`, `"PO"`, `"PI"`, `"PS"`. Default
  `c("RS", "PO")`.
- `flight_speed`: assumed cruising speed in mph for flight-time
  estimates. Default 550.
- `schedule_source`: current-season data source, see below.

## Data sources

Since 2.0.0 the package no longer depends on
[{nbastatR}](https://github.com/abresler/nbastatR), which isn't
maintained anymore, and it doesn't scrape Basketball-Reference at
runtime either. Both were fine until they weren't.

- **Default (`schedule_source = "hoopr"`)**: schedule and player game
  logs via [{hoopR}](https://hoopr.sportsdataverse.org/) loaders
  (ESPN data), kept in Suggests so the package stays light. On this
  path `game_id_espn` is always present and `game_id_nba` is `NA`
  unless you supply an id crosswalk
  (`apply_game_id_crosswalk()`); ESPN season types do not distinguish
  play-in games, which arrive as playoffs.
- **Opt-in (`schedule_source = "cdn"`)**: a small fetcher for the NBA
  CDN whole-season schedule JSON (official NBA game ids, UTC
  tip-offs, arenas), with a cache and provenance recorded. In theory
  this is the best source. In practice, when I tested it live
  (2026-12-22) the endpoint blocked programmatic access (Akamai 403)
  from everywhere I tried. That's why it isn't the default. If it
  ever opens up, switching is one argument.
- **`schedule_source = "auto"`**: try the CDN first, fall back to
  hoopR on failure with a warning naming the switch.

Whichever path is used, the schema is identical and
`attr(result, "schedule_provenance")` names the source actually used.

## Player metrics

`nba_player_travel()` is the same idea per player: rest, games
played, minutes, the usual box-score stats. It only returns games
the player actually played in, because it works from game logs.
Worth remembering what that means: if a player sat out, this can't
tell you whether he travelled with the team or stayed home. It
infers load from where he played. Usually that's close enough.
Sometimes it isn't, and you should know the difference.

```r
nba_player_travel(start_season = 2018, end_season = 2020,
                  team = "Cleveland Cavaliers",
                  player = "Jose Calderon")
```

## Density descriptors

`nba_density()` rolls a `nba_travel()` result up into density
summaries per team, season and phase. Handy when you want the
season-level picture instead of game by game.

```r
datos <- nba_travel()
nba_density(df = datos)
```

## Flight-path plots

`nba_travel_plot()` draws the flight paths from a `nba_travel()`
result and hands you back a ggplot object to mess with.

```r
datos <- nba_travel(start_season = 2015, end_season = 2018)
nba_travel_plot(data = datos, season = 2017,
                team = c("Boston Celtics", "Miami Heat"))
```

<img src="man/images/plot2.png" width="800" />

The coordinate columns also work nicely with other plotting
libraries, if you want to get fancy. [{echarts4r}](https://echarts4r.john-coene.com/)
3D globes, that sort of thing:

<img src="man/images/globe.gif" width="800" />

## Injuries

`nba_injuries()` returns injury spells for a date range, optionally
filtered by player or team. A spell is one player, one reason,
first seen to last seen, with the worst status reported in between
(Out, Doubtful, Questionable, Probable). Gaps over 14 days split
into a new spell.

```r
nba_injuries(start_date = "2019-01-01", end_date = "2019-01-31",
             team = "LAL")
```

History goes back to 2018-19. The source is the league's official
game-day injury reports, published one file per season by the
sportsdataverse project; airball downloads the season file, parses
it in memory and discards it. If that fails it falls back to the
NBA's own injury-report PDFs, sampled across the window. The NBA
only keeps about a year of those PDFs, so the fallback is recent
windows only. You never have to store PDFs either way.

Before 2018-19 there is no official report archive. For older
history use `source = "prosportstransactions"`, the original
transaction scrape. It blocks some server IPs, which is why it is
no longer the default.

Repeat historical queries refetch the season file unless you pass
`cache_dir`, which stores the parsed season tables there.

## Breaking changes in 2.0.0

2.0.0 broke things on purpose: nbastatR gone, sentinel values
replaced with honest `NA` plus a reason, `Rest` now means calendar
days off, travel is arena-to-arena, output runs oldest to newest,
defaults are the current season and 550 mph. If your old code
breaks, that's probably why. Full list in [NEWS.md](NEWS.md).

## Part of a suite

Three repos, one set of definitions:

- airball — this package. The engine.
- [airball_api](https://github.com/josedv82/airball_api) — the same
  numbers over HTTP, for dashboards and apps.
- [road-trip-report](https://github.com/josedv82/road-trip-report) —
  a one-page report per team, live at
  https://josedv82.github.io/road-trip-report/

## Acknowledgements

Schedule and player data via the
[SportsDataverse](https://sportsdataverse.org/) hoopR package.
Earlier versions of airball were built on Alex Bresler's
[{nbastatR}](https://github.com/abresler/nbastatR). Thanks, Alex.
That package carried a lot of us for a long time.

## Citation

```r
citation("airball")
```

## Disclaimer

These are estimates. Travel distance is straight-line,
arena-to-arena, not the flight the team actually took, and I don't
know any team's real travel plan. The numbers describe the demand
the schedule creates. Treat them that way and they're useful.
Treat them as exact and they'll mislead you.
