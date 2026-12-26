# Frozen fixture — SYNTHETIC

`scheduleLeagueV2_fixture.json` is hand-built from the documented
NBA CDN scheduleLeagueV2 schema (field names as documented by hoopR's
`nba_schedule` reference). It is NOT a captured live payload: live CDN
access from the development environment was denied by Akamai on
2026-12-12. Replace/extend it with a real captured payload (redacted
to a few games) after the first successful live fetch, and keep this
note honest about which is which.

`injury-report-2026-11-08.txt` is the first page and a half of a real
report, as `pdftotext -layout` gives it.

`injury-report-2026-12-25.txt` has the content and layout of the
3:00 PM report of 25 December 2026, typed in again from the NBA's
PDF. It covers what the parser finds hard: a reason that runs on to
the next page, teams that have not filed, two games at the same time
and names with suffixes.
