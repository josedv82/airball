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

> Prefer an API? The same data is served over HTTP by
> [airball_api](https://github.com/josedv82/airball_api), live at
> https://airball-api.onrender.com.
> 
> [NBA Schedule Density](https://josedv82.github.io/NBA-Game-Density-App/web/)
> is a demo app that provides an example of how this data can be used.

> Other than that, feel free to use the package when you want the raw tables to run your own analysis.

## Installation

Not on CRAN yet. To install the development version from GitHub:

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
including games that haven't been played yet this season.

## What's in each row

The short version:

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

A season opener has `Rest = NA` with `rest_reason = "no_previous_game"`, because there was no previous
game (i.e. first game of the season). Unplayed games have `W/L = NA`.

## Arguments

- `start_season` / `end_season`: season start years (e.g. `2017` for
  2017-18). Default: the current season.
- `team`: full name(s) or tricode(s); `NULL` (default) = all teams.
- `return_home`: rest-day gap after which an away-to-away leg is
  modelled via home. Default 20.
- `phase`: any of `"RS"`, `"PO"`, `"PI"`, `"CF"` (NBA Cup final),
  `"PS"`, `"AS"`. Default `c("RS", "PO", "PI", "CF")`: every game
  that counts for rest/travel load, with the Cup final marked
  `"CF"` rather than regular season.
- `flight_speed`: assumed cruising speed in mph for flight-time
  estimates. Default 550.
- `schedule_source`: current-season data source, see below.

## Data sources

- **Default (`schedule_source = "hoopr"`)**: schedule and player game
  logs via [{hoopR}](https://hoopr.sportsdataverse.org/) loaders
  (ESPN data). On this
  path `game_id_espn` is always present and `game_id_nba` is `NA`
  unless you supply an id crosswalk
  (`apply_game_id_crosswalk()`). hoopR's loader omits play-in games,
  so those are fetched from ESPN's scoreboard (season type 5) and
  merged in marked `"PI"`: they count for rest and travel, never as
  regular season.
- **Opt-in (`schedule_source = "cdn"`)**: a small fetcher for the NBA
  CDN whole-season schedule JSON (official NBA game ids, UTC
  tip-offs, arenas). In theory
  this is the best source. In practice, when I tested it live
  (2026-12-22) the endpoint blocked programmatic access (Akamai 403)
  from everywhere I tried. That's why it isn't the default. If it
  ever opens up, switching is one argument.
- **`schedule_source = "auto"`**: try the CDN first, fall back to
  hoopR on failure with a warning.

Whichever path is used, the schema is identical and
`attr(result, "schedule_provenance")` names the source used.

## Player metrics

`nba_player_travel()` is the same idea per player: rest, games
played, minutes, the usual box-score stats. It only returns games
the player actually played in, because it works from game logs.
Important: if a player sat out, this can't
tell you whether he travelled with the team or stayed home. It
infers load from where he played. Usually that's close enough but errors are possible.

```r
nba_player_travel(start_season = 2018, end_season = 2020,
                  team = "Cleveland Cavaliers",
                  player = "Jose Calderon")
```

## Density descriptors

`nba_density()` rolls a `nba_travel()` result up into density
summaries per team, season and phase. Helpful when you want the
season-level picture instead of game by game.

```r
datos <- nba_travel()
nba_density(df = datos)
```

## Flight-path plots

`nba_travel_plot()` draws the flight paths from a `nba_travel()`
result and hands you back a ggplot object you can work with and edit as much as you want..

```r
datos <- nba_travel(start_season = 2015, end_season = 2018)
nba_travel_plot(data = datos, season = 2017,
                team = c("Boston Celtics", "Miami Heat"))
```

<img src="man/images/plot2.png" width="800" />

The coordinate columns also work nicely with other plotting
libraries, if you want something more fancy. [{echarts4r}](https://echarts4r.john-coene.com/)
3D globes, for example:

<img src="man/images/globe.gif" width="800" />

## Injuries

Two functions, one source: the league's official injury report.

`nba_injury_report()` is the one to use for "who was out". One row
per listed player per game, from the last version of the report for
that game. Teams keep changing the report until tip-off, so a player
can be questionable at noon and available at night. Only the last
word counts.

```r
# Who is out now, every team
now <- nba_injury_report(current = TRUE)
subset(now, Status == "Out" & Type != "g_league")

# One team, one night
nba_injury_report(date = "2026-12-23", team = "DEN")

# A whole season
nba_injury_report(season = 2025)
```

Each row also says since when he is out (`OutSince`), how many games
in a row he had missed before this one (`MissedBefore`), the type of
absence (injury, rest, personal, suspension, G League) and when that
version was published. If a team has not sent its report yet,
`Filed` is `FALSE`. That means unknown, not nobody out.

`nba_injuries()` gives the same thing as spells, for a date range,
injuries and illness only. If `Status` is `"Out"`, he was out in
every game from `FirstSeen` to `LastSeen`.

```r
nba_injuries(start_date = "2019-01-01", end_date = "2019-01-31",
             team = "LAL")
```

History goes back to December 2018. It comes from the season files
of the sportsdataverse project, which keep every version of every
report. Those files are updated about once a day, so for the current
season airball adds the PDF the NBA publishes every 15 minutes.
Before it uses a PDF, it reads one that is also in the season file
and checks that both say the same. A PDF that cannot be read in full
is not used. Reading PDFs needs the `pdftools` package or the
`pdftotext` program.

I checked the lists against the box scores of all seasons since
2018-19: of 57,195 players listed out, two played that night.

Before 2018-19 there is no official report archive. For older
history use `source = "prosportstransactions"`, a transaction list
that blocks some networks.

Season files are downloaded again on every call unless you pass
`cache_dir`, which keeps the finished seasons there.

## Breaking changes in 2.0.0

2.0.0 broke things on purpose: nbastatR gone, sentinel values
replaced with honest `NA` plus the reason why, `Rest` now means calendar
days off, travel is arena-to-arena (not city to city), output runs oldest to newest,
defaults are the current season, and travel speed is set to 550 mph. These are breaking changes so you will need to adjust your old code. Full list of changes in [NEWS.md](NEWS.md).

## Part of a suite

This is part of my NBA travel ecosystem work, including:

- airball — this package. The engine.
- [airball_api](https://github.com/josedv82/airball_api) — the same
  numbers over HTTP, for dashboards and apps.
- [NBA Schedule Density](https://josedv82.github.io/NBA-Game-Density-App/web/)
  ([repo](https://github.com/josedv82/NBA-Game-Density-App)) — the one
  app on top: schedule density, Team, Next stretch, Tired and Fresh
  tags, Schedule luck, Just back and win chance.
- [NBA Schedule XGBoost Classifier](https://github.com/josedv82/NBA_Schedule_XGBoost_Classifier)
  — the win-chance model behind the app.


## Acknowledgements

Schedule and player data via the
[SportsDataverse](https://sportsdataverse.org/) hoopR package.
Earlier versions of airball were built on
[{nbastatR}](https://github.com/abresler/nbastatR).
(That package did a lot of heavy work for a long time).

## Citation

```r
citation("airball")
```

## Disclaimer

These are estimates. Travel distance is straight-line,
arena-to-arena, not the flight the team actually took, and I don't
know any team's real travel plan, so these are pure estimations. The numbers describe the demand
the schedule creates. Treat this as what it is, estimations.
