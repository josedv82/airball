<!-- badges: start -->
[![R-CMD-check](https://github.com/josedv82/airball/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/josedv82/airball/actions/workflows/R-CMD-check.yaml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](https://opensource.org/licenses/MIT)
[![Lifecycle: experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://www.tidyverse.org/lifecycle/#experimental)
<!-- badges: end -->

# {airball}

Schedule, travel and recovery-load metrics for NBA teams: how hard was
the schedule around this game?

<img src="man/images/airballlogo.PNG" align="right" width="300" />

> **Not an R user?** The same metrics are available over the web
> via [airball_api](https://github.com/josedv82/airball_api) —
> live at https://airball-api.onrender.com, no sign-up needed.
> Start with
> [/v1/teams/LAL/road-trip](https://airball-api.onrender.com/v1/teams/LAL/road-trip)
> (swap in any team code).

## Why

The impact of schedule density and fixture congestion on team
performance and injury risk is frequently discussed across sports and
leagues. **{airball}** computes the common schedule and travel metrics
practitioners model with — distance travelled, time-zone change, rest,
density — from public data, at team and player level, with definitions
kept consistent and provenance recorded on every result.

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

`nba_travel()` returns one row per team-game, ascending by team and
tip-off, including future (unplayed) games for the current season.

## What each row contains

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

Missing values are honest: a season opener has `Rest = NA` with
`rest_reason = "no_previous_game"`, unplayed games have `W/L = NA`,
and cumulative windows that cannot be computed in full are `NA`,
never partial sums presented as complete. (Pre-2.0.0 versions used
sentinel values such as `Rest = 15`; see NEWS.md.)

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
[{nbastatR}](https://github.com/abresler/nbastatR) (unmaintained) or
scrapes Basketball-Reference at runtime.

- **Default (`schedule_source = "hoopr"`)**: schedule and player game
  logs via [{hoopR}](https://hoopr.sportsdataverse.org/) loaders
  (ESPN data), kept in Suggests so the package stays light. On this
  path `game_id_espn` is always present and `game_id_nba` is `NA`
  unless you supply an id crosswalk
  (`apply_game_id_crosswalk()`); ESPN season types do not distinguish
  play-in games, which arrive as playoffs.
- **Opt-in (`schedule_source = "cdn"`)**: a thin fetcher for the NBA
  CDN whole-season schedule JSON (official NBA game ids, UTC
  tip-offs, arenas), with raw-payload cache and provenance sidecar.
  Note that on live verification (2026-12-22) that endpoint denied
  programmatic access (Akamai 403) from both the development
  environment and a normal network, which is why it is not the
  default.
- **`schedule_source = "auto"`**: try the CDN first, fall back to
  hoopR on failure with a warning naming the switch.

Whichever path is used, the schema is identical and
`attr(result, "schedule_provenance")` names the source actually used.

## Player metrics

`nba_player_travel()` works like `nba_travel()` and adds per-player
rest, games played, minutes and common box-score stats. It only
returns played games, since it requires player game logs.

```r
nba_player_travel(start_season = 2018, end_season = 2020,
                  team = "Cleveland Cavaliers",
                  player = "Jose Calderon")
```

## Density descriptors

`nba_density()` summarises a `nba_travel()` result into common
game-density descriptors per team/season/phase.

```r
datos <- nba_travel()
nba_density(df = datos)
```

## Flight-path plots

`nba_travel_plot()` takes a `nba_travel()` result and returns a
ggplot object you can customise further.

```r
datos <- nba_travel(start_season = 2015, end_season = 2018)
nba_travel_plot(data = datos, season = 2017,
                team = c("Boston Celtics", "Miami Heat"))
```

<img src="man/images/plot2.png" width="800" />

Results also combine with third-party libraries for interactive
plots, e.g. [{echarts4r}](https://echarts4r.john-coene.com/) 3D
globes using the `Longitude`/`Latitude`/`d.Longitude`/`d.Latitude`
columns.

<img src="man/images/globe.gif" width="800" />

## Injuries

`nba_injuries()` returns injury transactions (date, team, acquired,
relinquished, notes) from
[prosportstransactions.com](https://www.prosportstransactions.com/)
for a date range, optionally filtered by player or team.

```r
nba_injuries(start_date = "2014-01-01", end_date = "2014-01-10")
```

## Breaking changes in 2.0.0

2.0.0 is a breaking release: nbastatR removed, sentinel values
replaced with `NA` + reason, `Rest` is now calendar days off,
travel is venue-to-venue, output is ascending, defaults are the
current season and 550 mph. See [NEWS.md](NEWS.md) for the full list.

## Part of a suite

airball is the engine; [airball_api](https://github.com/josedv82/airball_api)
is the delivery layer that serves these features over HTTP for
dashboards and apps, so definitions stay consistent everywhere.

## Acknowledgements

Schedule and player data via the
[SportsDataverse](https://sportsdataverse.org/) hoopR package.
Earlier versions of airball built on Alex Bresler's
[{nbastatR}](https://github.com/abresler/nbastatR); thanks to Alex
for that work.

## Citation

```r
citation("airball")
```

## Disclaimer

The metrics and calculations in this package are estimations and
might not accurately represent actual travel management plans by
teams. Travel distance is a great-circle venue-to-venue load proxy,
not flight routing.
