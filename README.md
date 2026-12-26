<!-- badges: start -->
[![R-CMD-check](https://github.com/josedv82/airball/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/josedv82/airball/actions/workflows/R-CMD-check.yaml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](https://opensource.org/licenses/MIT)
[![Lifecycle: experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://www.tidyverse.org/lifecycle/#experimental)
<!-- badges: end -->

# {airball}

<img src="man/images/airballlogo.PNG" align="right" width="160" alt="airball logo" />

What is the schedule like around a given NBA game? That's the question this
package answers: travel, time zones, rest, density and other related metrics
for every NBA team and its players, for every game. And who was out.

> Prefer an API? The same data is served over HTTP by
> [airball_api](https://github.com/josedv82/airball_api), live at
> https://airball-api.onrender.com.
>
> [NBA Schedule Density](https://josedv82.github.io/NBA-Game-Density-App/web/)
> is a demo app that provides an example of how this data can be used.
>
> Other than that, feel free to use the package when you want the raw tables
> to run your own analysis.

## Install

```r
# install.packages("remotes")
remotes::install_github("josedv82/airball")
install.packages("hoopR")     # where the schedule comes from
install.packages("pdftools")  # only for today's injury report
install.packages("maps")      # only for the flight maps
```

## Travel and rest

```r
library(airball)
library(dplyr)

nba_travel(team = "DEN") |>
  filter(Date >= "2026-12-21") |>
  head(6)
```

All 58 columns. Scroll the table sideways.

<table>
<tr><th nowrap>game_id_nba</th><th nowrap>game_id_espn</th><th nowrap>Season</th><th nowrap>Phase</th><th nowrap>season_phase</th><th nowrap>Date</th><th nowrap>tipoff_utc</th><th nowrap>Team</th><th nowrap>team_tricode</th><th nowrap>Opponent</th><th nowrap>opponent_tricode</th><th nowrap>Location</th><th nowrap>is_neutral_site</th><th nowrap>W/L</th><th nowrap>score_for</th><th nowrap>score_against</th><th nowrap>margin</th><th nowrap>result</th><th nowrap>City</th><th nowrap>Venue</th><th nowrap>Latitude</th><th nowrap>Longitude</th><th nowrap>TZ</th><th nowrap>venue_elevation_m</th><th nowrap>Rest</th><th nowrap>rest_reason</th><th nowrap>hours_since_prev_tipoff</th><th nowrap>Distance_direct_km</th><th nowrap>Distance_km</th><th nowrap>Shift (hrs)</th><th nowrap>Return Home</th><th nowrap>Route</th><th nowrap>is_back_to_back</th><th nowrap>is_high_altitude_venue</th><th nowrap>elevation_change_m</th><th nowrap>games_in_prev_7d_incl</th><th nowrap>games_in_prev_14d_incl</th><th nowrap>games_in_next_7d_incl</th><th nowrap>games_in_next_14d_incl</th><th nowrap>back_to_backs_in_prev_14d</th><th nowrap>is_three_in_four</th><th nowrap>is_four_in_six</th><th nowrap>cumulative_travel_km_7d</th><th nowrap>cumulative_travel_km_14d</th><th nowrap>opponent_rest_days</th><th nowrap>rest_advantage_days</th><th nowrap>rest_advantage_hours</th><th nowrap>travel_advantage_km</th><th nowrap>tz_advantage_hours</th><th nowrap>rest_advantage_reason</th><th nowrap>Distance</th><th nowrap>Distance_direct</th><th nowrap>Direction (E/W)</th><th nowrap>Flight Time</th><th nowrap>Month</th><th nowrap>Week</th><th nowrap>d.Latitude</th><th nowrap>d.Longitude</th></tr>
<tr><td nowrap>NA</td><td nowrap>401910168</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>regular</td><td nowrap>2026-12-21</td><td nowrap>2026-12-22 03:30:00</td><td nowrap>Denver Nuggets</td><td nowrap>DEN</td><td nowrap>LA Clippers</td><td nowrap>LAC</td><td nowrap>Away</td><td nowrap>FALSE</td><td nowrap>W</td><td nowrap align="right">126</td><td nowrap align="right">88</td><td nowrap align="right">38</td><td nowrap>W 126-88</td><td nowrap>Inglewood</td><td nowrap>Intuit Dome</td><td nowrap align="right">33.94</td><td nowrap align="right">-118.34</td><td nowrap>America/Los_Angeles</td><td nowrap align="right">38</td><td nowrap align="right">1</td><td nowrap>NA</td><td nowrap align="right">49.5</td><td nowrap align="right">1348.7</td><td nowrap align="right">1348.7</td><td nowrap align="right">-1</td><td nowrap>No</td><td nowrap>Denver - Inglewood</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">-1571</td><td nowrap align="right">4</td><td nowrap align="right">6</td><td nowrap align="right">4</td><td nowrap align="right">8</td><td nowrap align="right">0</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">3945.56</td><td nowrap align="right">6427.76</td><td nowrap align="right">0</td><td nowrap align="right">1</td><td nowrap align="right">25</td><td nowrap align="right">-1348.7</td><td nowrap align="right">-1</td><td nowrap>NA</td><td nowrap align="right">838</td><td nowrap align="right">838</td><td nowrap>West</td><td nowrap align="right">1.52</td><td nowrap>Dec</td><td nowrap align="right">51</td><td nowrap align="right">39.75</td><td nowrap align="right">-105.01</td></tr>
<tr><td nowrap>NA</td><td nowrap>401910184</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>regular</td><td nowrap>2026-12-23</td><td nowrap>2026-12-24 03:00:00</td><td nowrap>Denver Nuggets</td><td nowrap>DEN</td><td nowrap>Los Angeles Lakers</td><td nowrap>LAL</td><td nowrap>Away</td><td nowrap>FALSE</td><td nowrap>W</td><td nowrap align="right">132</td><td nowrap align="right">110</td><td nowrap align="right">22</td><td nowrap>W 132-110</td><td nowrap>Los Angeles</td><td nowrap>Crypto.com Arena</td><td nowrap align="right">34.04</td><td nowrap align="right">-118.27</td><td nowrap>America/Los_Angeles</td><td nowrap align="right">71</td><td nowrap align="right">1</td><td nowrap>NA</td><td nowrap align="right">47.5</td><td nowrap align="right">12.94</td><td nowrap align="right">12.94</td><td nowrap align="right">0</td><td nowrap>No</td><td nowrap>Inglewood - Los Angeles</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">33</td><td nowrap align="right">4</td><td nowrap align="right">7</td><td nowrap align="right">4</td><td nowrap align="right">8</td><td nowrap align="right">0</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">2938.38</td><td nowrap align="right">6440.7</td><td nowrap align="right">1</td><td nowrap align="right">0</td><td nowrap align="right">-0.5</td><td nowrap align="right">-12.94</td><td nowrap align="right">0</td><td nowrap>NA</td><td nowrap align="right">8</td><td nowrap align="right">8</td><td nowrap>None</td><td nowrap align="right">0.92</td><td nowrap>Dec</td><td nowrap align="right">51</td><td nowrap align="right">33.94</td><td nowrap align="right">-118.34</td></tr>
<tr><td nowrap>NA</td><td nowrap>401909101</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>regular</td><td nowrap>2026-12-25</td><td nowrap>2026-12-26 03:30:00</td><td nowrap>Denver Nuggets</td><td nowrap>DEN</td><td nowrap>Golden State Warriors</td><td nowrap>GSW</td><td nowrap>Away</td><td nowrap>FALSE</td><td nowrap>NA</td><td nowrap align="right">NA</td><td nowrap align="right">NA</td><td nowrap align="right">NA</td><td nowrap>NA</td><td nowrap>San Francisco</td><td nowrap>Chase Center</td><td nowrap align="right">37.77</td><td nowrap align="right">-122.39</td><td nowrap>America/Los_Angeles</td><td nowrap align="right">5</td><td nowrap align="right">1</td><td nowrap>NA</td><td nowrap align="right">48.5</td><td nowrap align="right">556</td><td nowrap align="right">556</td><td nowrap align="right">0</td><td nowrap>No</td><td nowrap>Los Angeles - San Francisco</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">-66</td><td nowrap align="right">4</td><td nowrap align="right">7</td><td nowrap align="right">4</td><td nowrap align="right">8</td><td nowrap align="right">0</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">1917.64</td><td nowrap align="right">5476.16</td><td nowrap align="right">1</td><td nowrap align="right">0</td><td nowrap align="right">0.5</td><td nowrap align="right">3.85</td><td nowrap align="right">0</td><td nowrap>NA</td><td nowrap align="right">345</td><td nowrap align="right">345</td><td nowrap>None</td><td nowrap align="right">0.92</td><td nowrap>Dec</td><td nowrap align="right">51</td><td nowrap align="right">34.04</td><td nowrap align="right">-118.27</td></tr>
<tr><td nowrap>NA</td><td nowrap>401910203</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>regular</td><td nowrap>2026-12-27</td><td nowrap>2026-12-28 01:00:00</td><td nowrap>Denver Nuggets</td><td nowrap>DEN</td><td nowrap>Indiana Pacers</td><td nowrap>IND</td><td nowrap>Home</td><td nowrap>FALSE</td><td nowrap>NA</td><td nowrap align="right">NA</td><td nowrap align="right">NA</td><td nowrap align="right">NA</td><td nowrap>NA</td><td nowrap>Denver</td><td nowrap>Ball Arena</td><td nowrap align="right">39.75</td><td nowrap align="right">-105.01</td><td nowrap>America/Denver</td><td nowrap align="right">1609</td><td nowrap align="right">1</td><td nowrap>NA</td><td nowrap align="right">45.5</td><td nowrap align="right">1520.54</td><td nowrap align="right">1520.54</td><td nowrap align="right">1</td><td nowrap>No</td><td nowrap>San Francisco - Denver</td><td nowrap>FALSE</td><td nowrap>TRUE</td><td nowrap align="right">1604</td><td nowrap align="right">4</td><td nowrap align="right">7</td><td nowrap align="right">4</td><td nowrap align="right">8</td><td nowrap align="right">0</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">3438.19</td><td nowrap align="right">6035.04</td><td nowrap align="right">0</td><td nowrap align="right">1</td><td nowrap align="right">18.5</td><td nowrap align="right">-924.87</td><td nowrap align="right">-1</td><td nowrap>NA</td><td nowrap align="right">945</td><td nowrap align="right">945</td><td nowrap>East</td><td nowrap align="right">1.72</td><td nowrap>Dec</td><td nowrap align="right">52</td><td nowrap align="right">37.77</td><td nowrap align="right">-122.39</td></tr>
<tr><td nowrap>NA</td><td nowrap>401910210</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>regular</td><td nowrap>2026-12-28</td><td nowrap>2026-12-29 03:30:00</td><td nowrap>Denver Nuggets</td><td nowrap>DEN</td><td nowrap>Minnesota Timberwolves</td><td nowrap>MIN</td><td nowrap>Home</td><td nowrap>FALSE</td><td nowrap>NA</td><td nowrap align="right">NA</td><td nowrap align="right">NA</td><td nowrap align="right">NA</td><td nowrap>NA</td><td nowrap>Denver</td><td nowrap>Ball Arena</td><td nowrap align="right">39.75</td><td nowrap align="right">-105.01</td><td nowrap>America/Denver</td><td nowrap align="right">1609</td><td nowrap align="right">0</td><td nowrap>NA</td><td nowrap align="right">26.5</td><td nowrap align="right">0</td><td nowrap align="right">0</td><td nowrap align="right">0</td><td nowrap>No</td><td nowrap>No Travel</td><td nowrap>TRUE</td><td nowrap>TRUE</td><td nowrap align="right">0</td><td nowrap align="right">4</td><td nowrap align="right">8</td><td nowrap align="right">4</td><td nowrap align="right">7</td><td nowrap align="right">1</td><td nowrap>TRUE</td><td nowrap>TRUE</td><td nowrap align="right">2089.49</td><td nowrap align="right">6035.04</td><td nowrap align="right">0</td><td nowrap align="right">0</td><td nowrap align="right">0.5</td><td nowrap align="right">1520.54</td><td nowrap align="right">1</td><td nowrap>NA</td><td nowrap align="right">0</td><td nowrap align="right">0</td><td nowrap>None</td><td nowrap align="right">NA</td><td nowrap>Dec</td><td nowrap align="right">52</td><td nowrap align="right">39.75</td><td nowrap align="right">-105.01</td></tr>
<tr><td nowrap>NA</td><td nowrap>401910230</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>regular</td><td nowrap>2026-12-31</td><td nowrap>2026-12-31 21:00:00</td><td nowrap>Denver Nuggets</td><td nowrap>DEN</td><td nowrap>Minnesota Timberwolves</td><td nowrap>MIN</td><td nowrap>Away</td><td nowrap>FALSE</td><td nowrap>NA</td><td nowrap align="right">NA</td><td nowrap align="right">NA</td><td nowrap align="right">NA</td><td nowrap>NA</td><td nowrap>Minneapolis</td><td nowrap>Target Center</td><td nowrap align="right">44.98</td><td nowrap align="right">-93.28</td><td nowrap>America/Chicago</td><td nowrap align="right">264</td><td nowrap align="right">2</td><td nowrap>NA</td><td nowrap align="right">65.5</td><td nowrap align="right">1124.11</td><td nowrap align="right">1124.11</td><td nowrap align="right">1</td><td nowrap>No</td><td nowrap>Denver - Minneapolis</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">-1345</td><td nowrap align="right">4</td><td nowrap align="right">7</td><td nowrap align="right">4</td><td nowrap align="right">8</td><td nowrap align="right">1</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">3200.66</td><td nowrap align="right">4562.3</td><td nowrap align="right">2</td><td nowrap align="right">0</td><td nowrap align="right">0</td><td nowrap align="right">0</td><td nowrap align="right">0</td><td nowrap>NA</td><td nowrap align="right">698</td><td nowrap align="right">698</td><td nowrap>East</td><td nowrap align="right">1.27</td><td nowrap>Dec</td><td nowrap align="right">52</td><td nowrap align="right">39.75</td><td nowrap align="right">-105.01</td></tr>
</table>

One row per team and game. Games still to be played are there too, with `NA` for
the result. `Rest` is days off, so a back-to-back is 0. `rest_advantage_days` is
Denver's rest minus the opponent's.

For older seasons, or more than one team:

```r
nba_travel(start_season = 2018, end_season = 2020, team = c("LAL", "BOS"))
```

<details>
<summary>What the columns are</summary>

| | Columns |
| --- | --- |
| Game | `Season`, `Phase`, `season_phase`, `Date`, `Month`, `Week`, `tipoff_utc`, `Team`, `team_tricode`, `Opponent`, `opponent_tricode`, `Location`, `is_neutral_site`, `game_id_espn`, `game_id_nba` |
| Arena | `City`, `Venue`, `Latitude`, `Longitude`, `TZ`, and `d.Latitude`, `d.Longitude` for the arena before |
| Result | `W/L`, `score_for`, `score_against`, `margin`, `result`. Leave these out of anything that predicts a game |
| Rest | `Rest`, `hours_since_prev_tipoff`, `rest_reason` (why `Rest` is `NA`) |
| Travel | `Distance_km` and `Distance` (miles), `Distance_direct_km` and `Distance_direct`, `Route`, `Return Home`, `Flight Time`, `Direction (E/W)`, `Shift (hrs)` for the time zones |
| Against the opponent | `opponent_rest_days`, `rest_advantage_days`, `rest_advantage_hours`, `rest_advantage_reason`, `travel_advantage_km`, `tz_advantage_hours` |
| Density | `is_back_to_back`, `is_three_in_four`, `is_four_in_six`, `back_to_backs_in_prev_14d`, `games_in_prev_7d_incl`, `games_in_prev_14d_incl`, `games_in_next_7d_incl`, `games_in_next_14d_incl`, `cumulative_travel_km_7d`, `cumulative_travel_km_14d` |
| Altitude | `venue_elevation_m`, `elevation_change_m`, `is_high_altitude_venue` (1,500 m and up, so Denver) |

`Phase` is `"RS"` regular season, `"PO"` playoffs, `"PI"` play-in and `"CF"`
NBA Cup final. Every option is in `?nba_travel`.

</details>

## Who flies the most?

```r
library(ggplot2)

nba_travel() |>
  group_by(Team) |>
  summarise(km = sum(Distance_km, na.rm = TRUE)) |>
  ggplot(aes(km, reorder(Team, km))) +
  geom_col(fill = "#e8175d") +
  labs(title = "Who flies the most, 2026-27", x = "km", y = NULL) +
  theme_minimal()
```

<p><img src="man/images/km.png" width="800" alt="Kilometres per team in 2026-27. New Orleans fly the most, about 92,000 km. New York fly the least, about 58,000 km." /></p>

## Flight paths

```r
nba_travel() |>
  nba_travel_plot(team = c("BOS", "DEN", "POR"), ncolumns = 3)
```

<p><img src="man/images/flights.png" width="800" alt="Flight paths of Boston, Denver and Portland in 2026-27" /></p>

You get a ggplot object back, so you can edit it as much as you want. The
coordinates also work with other libraries. This is
[{echarts4r}](https://echarts4r.john-coene.com/):

<p><img src="man/images/globe.gif" width="800" alt="Flight paths on a turning 3D globe" /></p>

## Who is out

```r
nba_injury_report(date = "2026-12-23", team = "GSW")
```

<table>
<tr><th nowrap>Season</th><th nowrap>Date</th><th nowrap>Team</th><th nowrap>Opponent</th><th nowrap>Location</th><th nowrap>Filed</th><th nowrap>Player</th><th nowrap>PlayerID</th><th nowrap>Status</th><th nowrap>Reason</th><th nowrap>Type</th><th nowrap>OutSince</th><th nowrap>MissedBefore</th><th nowrap>ReportTime</th><th nowrap>Source</th></tr>
<tr><td nowrap align="right">2026</td><td nowrap>2026-12-23</td><td nowrap>GSW</td><td nowrap>LAC</td><td nowrap>Away</td><td nowrap>TRUE</td><td nowrap>Charles Bassey</td><td nowrap>1629646</td><td nowrap>Available</td><td nowrap>Illness</td><td nowrap>injury</td><td nowrap>NA</td><td nowrap align="right">NA</td><td nowrap>2026-12-24 04:30:00</td><td nowrap>archive</td></tr>
<tr><td nowrap align="right">2026</td><td nowrap>2026-12-23</td><td nowrap>GSW</td><td nowrap>LAC</td><td nowrap>Away</td><td nowrap>TRUE</td><td nowrap>De'Anthony Melton</td><td nowrap>1629001</td><td nowrap>Out</td><td nowrap>Left Knee Injury Management</td><td nowrap>injury</td><td nowrap>2026-12-16</td><td nowrap align="right">4</td><td nowrap>2026-12-24 04:30:00</td><td nowrap>archive</td></tr>
<tr><td nowrap align="right">2026</td><td nowrap>2026-12-23</td><td nowrap>GSW</td><td nowrap>LAC</td><td nowrap>Away</td><td nowrap>TRUE</td><td nowrap>Draymond Green</td><td nowrap>203110</td><td nowrap>Available</td><td nowrap>Left Abdominal Injury Management</td><td nowrap>injury</td><td nowrap>NA</td><td nowrap align="right">NA</td><td nowrap>2026-12-24 04:30:00</td><td nowrap>archive</td></tr>
<tr><td nowrap align="right">2026</td><td nowrap>2026-12-23</td><td nowrap>GSW</td><td nowrap>LAC</td><td nowrap>Away</td><td nowrap>TRUE</td><td nowrap>Jimmy Butler III</td><td nowrap>202710</td><td nowrap>Out</td><td nowrap>Right ACL Repair / Surgery</td><td nowrap>injury</td><td nowrap>2026-10-21</td><td nowrap align="right">29</td><td nowrap>2026-12-24 04:30:00</td><td nowrap>archive</td></tr>
<tr><td nowrap align="right">2026</td><td nowrap>2026-12-23</td><td nowrap>GSW</td><td nowrap>LAC</td><td nowrap>Away</td><td nowrap>TRUE</td><td nowrap>Kristaps Porzingis</td><td nowrap>204001</td><td nowrap>Out</td><td nowrap>Not With Team</td><td nowrap>other</td><td nowrap>2026-10-21</td><td nowrap align="right">29</td><td nowrap>2026-12-24 04:30:00</td><td nowrap>archive</td></tr>
<tr><td nowrap align="right">2026</td><td nowrap>2026-12-23</td><td nowrap>GSW</td><td nowrap>LAC</td><td nowrap>Away</td><td nowrap>TRUE</td><td nowrap>Moses Moody</td><td nowrap>1630541</td><td nowrap>Out</td><td nowrap>Left Patellar Tendon Repair / Surgery</td><td nowrap>injury</td><td nowrap>2026-10-21</td><td nowrap align="right">29</td><td nowrap>2026-12-24 04:30:00</td><td nowrap>archive</td></tr>
<tr><td nowrap align="right">2026</td><td nowrap>2026-12-23</td><td nowrap>GSW</td><td nowrap>LAC</td><td nowrap>Away</td><td nowrap>TRUE</td><td nowrap>Stephen Curry</td><td nowrap>201939</td><td nowrap>Available</td><td nowrap>Right Elbow Injury Management</td><td nowrap>injury</td><td nowrap>NA</td><td nowrap align="right">NA</td><td nowrap>2026-12-24 04:30:00</td><td nowrap>archive</td></tr>
</table>

This is the NBA's official injury report, back to December 2018. Teams change
it until tip-off, so a player can be questionable at noon and play at night.
You always get the last version. I checked it against the box scores: of
about 57,000 players listed out, two played that night.

```r
nba_injury_report(current = TRUE)   # who is out now, every team
nba_injury_report(season = 2025)    # a whole season
```

If `Filed` is `FALSE`, the team has not sent its report yet. That means
unknown, not nobody out.

Want absences instead of games? `nba_injuries()` puts them together:

```r
nba_injuries(start_date = "2026-12-01", end_date = "2026-12-23", team = "DEN")
```

<table>
<tr><th nowrap>Date</th><th nowrap>Team</th><th nowrap>Acquired</th><th nowrap>Relinquished</th><th nowrap>Notes</th><th nowrap>Player</th><th nowrap>Status</th><th nowrap>Reason</th><th nowrap>FirstSeen</th><th nowrap>LastSeen</th><th nowrap>Games</th></tr>
<tr><td nowrap>2026-12-02</td><td nowrap>Nuggets</td><td nowrap>NA</td><td nowrap>Christian Braun</td><td nowrap>Available: Injury/Illness - Illness</td><td nowrap>Christian Braun</td><td nowrap>Available</td><td nowrap>Injury/Illness - Illness</td><td nowrap>2026-12-02</td><td nowrap>2026-12-02</td><td nowrap align="right">1</td></tr>
<tr><td nowrap>2026-12-02</td><td nowrap>Nuggets</td><td nowrap>NA</td><td nowrap>Spencer Jones</td><td nowrap>Out: Injury/Illness - Left Thumb Sprain</td><td nowrap>Spencer Jones</td><td nowrap>Out</td><td nowrap>Injury/Illness - Left Thumb Sprain</td><td nowrap>2026-12-02</td><td nowrap>2026-12-17</td><td nowrap align="right">6</td></tr>
<tr><td nowrap>2026-12-19</td><td nowrap>Nuggets</td><td nowrap>NA</td><td nowrap>Trevon Brazile</td><td nowrap>Out: Injury/Illness - Right Thumb Sprain</td><td nowrap>Trevon Brazile</td><td nowrap>Out</td><td nowrap>Injury/Illness - Right Thumb Sprain</td><td nowrap>2026-12-19</td><td nowrap>2026-12-23</td><td nowrap align="right">3</td></tr>
</table>

## Players

```r
nba_player_travel(team = "DEN", player = "Nikola Jokić") |>
  tail(5)
```

His minutes and points, every column of `nba_travel()`, and at the end
`Player Rest` and `Team Rest`.

<table>
<tr><th nowrap>game_id_nba</th><th nowrap>game_id_espn</th><th nowrap>season</th><th nowrap>game_date</th><th nowrap>team</th><th nowrap>player_id</th><th nowrap>player</th><th nowrap>minutes</th><th nowrap>points</th><th nowrap>Season</th><th nowrap>Phase</th><th nowrap>season_phase</th><th nowrap>Date</th><th nowrap>tipoff_utc</th><th nowrap>Team</th><th nowrap>team_tricode</th><th nowrap>Opponent</th><th nowrap>opponent_tricode</th><th nowrap>Location</th><th nowrap>is_neutral_site</th><th nowrap>W/L</th><th nowrap>score_for</th><th nowrap>score_against</th><th nowrap>margin</th><th nowrap>result</th><th nowrap>City</th><th nowrap>Venue</th><th nowrap>Latitude</th><th nowrap>Longitude</th><th nowrap>TZ</th><th nowrap>venue_elevation_m</th><th nowrap>Rest</th><th nowrap>rest_reason</th><th nowrap>hours_since_prev_tipoff</th><th nowrap>Distance_direct_km</th><th nowrap>Distance_km</th><th nowrap>Shift (hrs)</th><th nowrap>Return Home</th><th nowrap>Route</th><th nowrap>is_back_to_back</th><th nowrap>is_high_altitude_venue</th><th nowrap>elevation_change_m</th><th nowrap>games_in_prev_7d_incl</th><th nowrap>games_in_prev_14d_incl</th><th nowrap>games_in_next_7d_incl</th><th nowrap>games_in_next_14d_incl</th><th nowrap>back_to_backs_in_prev_14d</th><th nowrap>is_three_in_four</th><th nowrap>is_four_in_six</th><th nowrap>cumulative_travel_km_7d</th><th nowrap>cumulative_travel_km_14d</th><th nowrap>opponent_rest_days</th><th nowrap>rest_advantage_days</th><th nowrap>rest_advantage_hours</th><th nowrap>travel_advantage_km</th><th nowrap>tz_advantage_hours</th><th nowrap>rest_advantage_reason</th><th nowrap>Distance</th><th nowrap>Distance_direct</th><th nowrap>Direction (E/W)</th><th nowrap>Flight Time</th><th nowrap>Month</th><th nowrap>Week</th><th nowrap>d.Latitude</th><th nowrap>d.Longitude</th><th nowrap>Player Rest</th><th nowrap>Team Rest</th></tr>
<tr><td nowrap>0022600367</td><td nowrap>401910116</td><td nowrap>2026-27</td><td nowrap>2026-12-15</td><td nowrap>DEN</td><td nowrap>203999</td><td nowrap>Nikola Jokić</td><td nowrap align="right">34</td><td nowrap align="right">30</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>regular</td><td nowrap>2026-12-15</td><td nowrap>2026-12-16 04:00:00</td><td nowrap>Denver Nuggets</td><td nowrap>DEN</td><td nowrap>Portland Trail Blazers</td><td nowrap>POR</td><td nowrap>Away</td><td nowrap>FALSE</td><td nowrap>W</td><td nowrap align="right">120</td><td nowrap align="right">111</td><td nowrap align="right">9</td><td nowrap>W 120-111</td><td nowrap>Portland</td><td nowrap>Moda Center</td><td nowrap align="right">45.53</td><td nowrap align="right">-122.67</td><td nowrap>America/Los_Angeles</td><td nowrap align="right">15</td><td nowrap align="right">2</td><td nowrap>NA</td><td nowrap align="right">73.5</td><td nowrap align="right">1020.12</td><td nowrap align="right">1020.12</td><td nowrap align="right">-1</td><td nowrap>No</td><td nowrap>Salt Lake City - Portland</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">-1273</td><td nowrap align="right">3</td><td nowrap align="right">5</td><td nowrap align="right">4</td><td nowrap align="right">8</td><td nowrap align="right">0</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">3502.32</td><td nowrap align="right">6751.86</td><td nowrap align="right">2</td><td nowrap align="right">0</td><td nowrap align="right">0.5</td><td nowrap align="right">-1020.12</td><td nowrap align="right">-1</td><td nowrap>NA</td><td nowrap align="right">634</td><td nowrap align="right">634</td><td nowrap>West</td><td nowrap align="right">1.15</td><td nowrap>Dec</td><td nowrap align="right">50</td><td nowrap align="right">40.77</td><td nowrap align="right">-111.9</td><td nowrap align="right">2</td><td nowrap align="right">2</td></tr>
<tr><td nowrap>0022600383</td><td nowrap>401910132</td><td nowrap>2026-27</td><td nowrap>2026-12-17</td><td nowrap>DEN</td><td nowrap>203999</td><td nowrap>Nikola Jokić</td><td nowrap align="right">39</td><td nowrap align="right">29</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>regular</td><td nowrap>2026-12-17</td><td nowrap>2026-12-18 02:00:00</td><td nowrap>Denver Nuggets</td><td nowrap>DEN</td><td nowrap>Atlanta Hawks</td><td nowrap>ATL</td><td nowrap>Home</td><td nowrap>FALSE</td><td nowrap>L</td><td nowrap align="right">115</td><td nowrap align="right">122</td><td nowrap align="right">-7</td><td nowrap>L 115-122</td><td nowrap>Denver</td><td nowrap>Ball Arena</td><td nowrap align="right">39.75</td><td nowrap align="right">-105.01</td><td nowrap>America/Denver</td><td nowrap align="right">1609</td><td nowrap align="right">1</td><td nowrap>NA</td><td nowrap align="right">46</td><td nowrap align="right">1576.74</td><td nowrap align="right">1576.74</td><td nowrap align="right">1</td><td nowrap>No</td><td nowrap>Portland - Denver</td><td nowrap>FALSE</td><td nowrap>TRUE</td><td nowrap align="right">1594</td><td nowrap align="right">3</td><td nowrap align="right">5</td><td nowrap align="right">4</td><td nowrap align="right">7</td><td nowrap align="right">0</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">3558.52</td><td nowrap align="right">7615.05</td><td nowrap align="right">2</td><td nowrap align="right">-1</td><td nowrap align="right">-26</td><td nowrap align="right">-634.62</td><td nowrap align="right">-1</td><td nowrap>NA</td><td nowrap align="right">980</td><td nowrap align="right">980</td><td nowrap>East</td><td nowrap align="right">1.78</td><td nowrap>Dec</td><td nowrap align="right">50</td><td nowrap align="right">45.53</td><td nowrap align="right">-122.67</td><td nowrap align="right">1</td><td nowrap align="right">1</td></tr>
<tr><td nowrap>0022600399</td><td nowrap>401910148</td><td nowrap>2026-27</td><td nowrap>2026-12-19</td><td nowrap>DEN</td><td nowrap>203999</td><td nowrap>Nikola Jokić</td><td nowrap align="right">37</td><td nowrap align="right">18</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>regular</td><td nowrap>2026-12-19</td><td nowrap>2026-12-20 02:00:00</td><td nowrap>Denver Nuggets</td><td nowrap>DEN</td><td nowrap>Los Angeles Lakers</td><td nowrap>LAL</td><td nowrap>Home</td><td nowrap>FALSE</td><td nowrap>L</td><td nowrap align="right">106</td><td nowrap align="right">114</td><td nowrap align="right">-8</td><td nowrap>L 106-114</td><td nowrap>Denver</td><td nowrap>Ball Arena</td><td nowrap align="right">39.75</td><td nowrap align="right">-105.01</td><td nowrap>America/Denver</td><td nowrap align="right">1609</td><td nowrap align="right">1</td><td nowrap>NA</td><td nowrap align="right">48</td><td nowrap align="right">0</td><td nowrap align="right">0</td><td nowrap align="right">0</td><td nowrap>No</td><td nowrap>No Travel</td><td nowrap>FALSE</td><td nowrap>TRUE</td><td nowrap align="right">0</td><td nowrap align="right">3</td><td nowrap align="right">6</td><td nowrap align="right">4</td><td nowrap align="right">7</td><td nowrap align="right">0</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">2596.86</td><td nowrap align="right">7615.05</td><td nowrap align="right">0</td><td nowrap align="right">1</td><td nowrap align="right">23</td><td nowrap align="right">1124.11</td><td nowrap align="right">1</td><td nowrap>NA</td><td nowrap align="right">0</td><td nowrap align="right">0</td><td nowrap>None</td><td nowrap align="right">NA</td><td nowrap>Dec</td><td nowrap align="right">50</td><td nowrap align="right">39.75</td><td nowrap align="right">-105.01</td><td nowrap align="right">1</td><td nowrap align="right">1</td></tr>
<tr><td nowrap>0022600419</td><td nowrap>401910168</td><td nowrap>2026-27</td><td nowrap>2026-12-21</td><td nowrap>DEN</td><td nowrap>203999</td><td nowrap>Nikola Jokić</td><td nowrap align="right">29</td><td nowrap align="right">13</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>regular</td><td nowrap>2026-12-21</td><td nowrap>2026-12-22 03:30:00</td><td nowrap>Denver Nuggets</td><td nowrap>DEN</td><td nowrap>LA Clippers</td><td nowrap>LAC</td><td nowrap>Away</td><td nowrap>FALSE</td><td nowrap>W</td><td nowrap align="right">126</td><td nowrap align="right">88</td><td nowrap align="right">38</td><td nowrap>W 126-88</td><td nowrap>Inglewood</td><td nowrap>Intuit Dome</td><td nowrap align="right">33.94</td><td nowrap align="right">-118.34</td><td nowrap>America/Los_Angeles</td><td nowrap align="right">38</td><td nowrap align="right">1</td><td nowrap>NA</td><td nowrap align="right">49.5</td><td nowrap align="right">1348.7</td><td nowrap align="right">1348.7</td><td nowrap align="right">-1</td><td nowrap>No</td><td nowrap>Denver - Inglewood</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">-1571</td><td nowrap align="right">4</td><td nowrap align="right">6</td><td nowrap align="right">4</td><td nowrap align="right">8</td><td nowrap align="right">0</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">3945.56</td><td nowrap align="right">6427.76</td><td nowrap align="right">0</td><td nowrap align="right">1</td><td nowrap align="right">25</td><td nowrap align="right">-1348.7</td><td nowrap align="right">-1</td><td nowrap>NA</td><td nowrap align="right">838</td><td nowrap align="right">838</td><td nowrap>West</td><td nowrap align="right">1.52</td><td nowrap>Dec</td><td nowrap align="right">51</td><td nowrap align="right">39.75</td><td nowrap align="right">-105.01</td><td nowrap align="right">1</td><td nowrap align="right">1</td></tr>
<tr><td nowrap>0022600435</td><td nowrap>401910184</td><td nowrap>2026-27</td><td nowrap>2026-12-23</td><td nowrap>DEN</td><td nowrap>203999</td><td nowrap>Nikola Jokić</td><td nowrap align="right">30</td><td nowrap align="right">14</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>regular</td><td nowrap>2026-12-23</td><td nowrap>2026-12-24 03:00:00</td><td nowrap>Denver Nuggets</td><td nowrap>DEN</td><td nowrap>Los Angeles Lakers</td><td nowrap>LAL</td><td nowrap>Away</td><td nowrap>FALSE</td><td nowrap>W</td><td nowrap align="right">132</td><td nowrap align="right">110</td><td nowrap align="right">22</td><td nowrap>W 132-110</td><td nowrap>Los Angeles</td><td nowrap>Crypto.com Arena</td><td nowrap align="right">34.04</td><td nowrap align="right">-118.27</td><td nowrap>America/Los_Angeles</td><td nowrap align="right">71</td><td nowrap align="right">1</td><td nowrap>NA</td><td nowrap align="right">47.5</td><td nowrap align="right">12.94</td><td nowrap align="right">12.94</td><td nowrap align="right">0</td><td nowrap>No</td><td nowrap>Inglewood - Los Angeles</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">33</td><td nowrap align="right">4</td><td nowrap align="right">7</td><td nowrap align="right">4</td><td nowrap align="right">8</td><td nowrap align="right">0</td><td nowrap>FALSE</td><td nowrap>FALSE</td><td nowrap align="right">2938.38</td><td nowrap align="right">6440.7</td><td nowrap align="right">1</td><td nowrap align="right">0</td><td nowrap align="right">-0.5</td><td nowrap align="right">-12.94</td><td nowrap align="right">0</td><td nowrap>NA</td><td nowrap align="right">8</td><td nowrap align="right">8</td><td nowrap>None</td><td nowrap align="right">0.92</td><td nowrap>Dec</td><td nowrap align="right">51</td><td nowrap align="right">33.94</td><td nowrap align="right">-118.34</td><td nowrap align="right">1</td><td nowrap align="right">1</td></tr>
</table>

Only games he played in. If he sat one out, the data can't tell whether he
travelled with the team.

## Back-to-backs and 3 in 4

```r
nba_travel(team = "DEN") |>
  nba_density() |>
  filter(Date >= "2026-12-21") |>
  head(6)
```

<table>
<tr><th nowrap>game_id_nba</th><th nowrap>game_id_espn</th><th nowrap>Season</th><th nowrap>Phase</th><th nowrap>Date</th><th nowrap>Team</th><th nowrap>Opponent</th><th nowrap>W/L</th><th nowrap>Location</th><th nowrap>B2B</th><th nowrap>B2B-1st</th><th nowrap>B2B-2nd</th><th nowrap>3in4</th><th nowrap>4in5</th><th nowrap>5in7</th></tr>
<tr><td nowrap>NA</td><td nowrap>401910168</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>2026-12-21</td><td nowrap>Denver Nuggets</td><td nowrap>LA Clippers</td><td nowrap>W</td><td nowrap>Away</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td></tr>
<tr><td nowrap>NA</td><td nowrap>401910184</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>2026-12-23</td><td nowrap>Denver Nuggets</td><td nowrap>Los Angeles Lakers</td><td nowrap>W</td><td nowrap>Away</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td></tr>
<tr><td nowrap>NA</td><td nowrap>401909101</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>2026-12-25</td><td nowrap>Denver Nuggets</td><td nowrap>Golden State Warriors</td><td nowrap>NA</td><td nowrap>Away</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td></tr>
<tr><td nowrap>NA</td><td nowrap>401910203</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>2026-12-27</td><td nowrap>Denver Nuggets</td><td nowrap>Indiana Pacers</td><td nowrap>NA</td><td nowrap>Home</td><td nowrap>Yes</td><td nowrap>Yes</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td></tr>
<tr><td nowrap>NA</td><td nowrap>401910210</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>2026-12-28</td><td nowrap>Denver Nuggets</td><td nowrap>Minnesota Timberwolves</td><td nowrap>NA</td><td nowrap>Home</td><td nowrap>Yes</td><td nowrap>No</td><td nowrap>Yes</td><td nowrap>Yes</td><td nowrap>No</td><td nowrap>No</td></tr>
<tr><td nowrap>NA</td><td nowrap>401910230</td><td nowrap>2026-27</td><td nowrap>RS</td><td nowrap>2026-12-31</td><td nowrap>Denver Nuggets</td><td nowrap>Minnesota Timberwolves</td><td nowrap>NA</td><td nowrap>Away</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td><td nowrap>No</td></tr>
</table>

## Good to know

- **These are estimates.** Distance is a straight line from arena to arena. I
  don't know any team's real travel plan.
- **Unknown is `NA`, never 0.** The first game of the season has no rest days,
  because there was no game before it.
- **Schedule and player logs** come from
  [{hoopR}](https://hoopr.sportsdataverse.org/) (ESPN data), play-in games from
  ESPN. There is also a reader for the NBA's own schedule file
  (`schedule_source = "cdn"`), but the NBA blocks most scripts, so it is off by
  default.
- **Coming from version 1?** 2.0.0 changed units, defaults and the meaning
  of some columns. See [NEWS.md](NEWS.md).

## Built with airball

- [airball_api](https://github.com/josedv82/airball_api): the same data over HTTP
- [NBA Schedule Density](https://github.com/josedv82/NBA-Game-Density-App): the app
- [NBA Schedule XGBoost Classifier](https://github.com/josedv82/NBA_Schedule_XGBoost_Classifier): the win chance in the app

Thanks to the [SportsDataverse](https://sportsdataverse.org/) for the data,
and to [{nbastatR}](https://github.com/abresler/nbastatR), which did a lot of
the heavy work in earlier versions.

`citation("airball")` gives you the citation. MIT licence.
