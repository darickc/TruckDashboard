# ADR 0055 — The clock's time zone from the position

- **Status:** Accepted (owner, 2026-11-30: "Make the time zone follow the
  GPS position"). `[BENCH]` on the bench Pi with a stand-in for gpsd
  (bench-log 2026-11-30); not with a receiver or on the truck.
- **Date:** 2026-11-30
- **Refines:** the image's fixed zone (`F250_TIMEZONE`, America/Boise,
  commit `6d15e46`), which stays the fallback.

## Context

The image now has a fixed local zone, America/Boise. The truck drives
across zones: North Idaho, Oregon and Nevada are on Pacific time, Kansas on
Central. Only the dashboard shows local time; the services log and record in
UTC.

| Fact | Source | Status |
|---|---|---|
| `tzf-rs` 2.3.0 finds the IANA zone of a point offline, from `tzf-dist`'s built-in data: timezone-boundary-builder's zones, simplified ("lite", about 4 MB), queried in place | crate metadata, `tzf-dist` README | Verified (crate source) |
| Code MIT; the data ODbL 1.0 (`tzf-dist` `LICENSE_DATA`), the same source and licence as the time zones already in the routing data | crate metadata, [map-data.md](../../setup/map-data.md) | Verified |
| It answers America/Boise for Boise, America/Los_Angeles for Coeur d'Alene and Reno, America/Denver for Salt Lake City, America/Chicago in Kansas | `timezone.rs` tests | `[SIM]` |
| The lite data is simplified at borders; tzf publishes the change per release (`BORDER_CHANGE.md`), not checked here | `tzf-dist` README | UNVERIFIED (size of the error) |
| `chrono-tz` 0.10 has the IANA rules built in (MIT OR Apache-2.0): the offset now, daylight saving included | crate metadata, tests (MST −7 h, MDT −6 h) | Verified |
| navigation's binary grows from 8.6 to 14.1 MB (release, macOS arm64) | `ls -l` | `[SIM]` |
| Dart's `DateTime` reads the system zone once per process: changing `/etc/localtime` while the dashboard runs doesn't move its clock | glibc `localtime_r` initialises the zone once; the dashboard needed a restart after `timedatectl` (bench-log 2026-11-30) | `[BENCH]` |

## Decision

1. **navigation finds the zone** (`timezone.rs`) from each current fix of a
   real receiver, with `tzf-rs` and its built-in data. A simulated position
   never sets it: the simulated loop in Kansas would put the bench Pi's
   clock on Central time.
2. **A different zone is taken once it has held** on current fixes for
   `--time-zone-confirm-s` (60 s, an example), so a road along a zone line
   doesn't flip the clock; losing the fix restarts the wait. The first zone
   after navigation starts is taken at once (the truck may have been moved
   while off).
3. **It is kept** in `timezone.json`, next to the saved places, and used
   after a restart until the first fix ("last GPS position").
4. **`Position.time_zone`** (`f250.nav.v1.TimeZone`) carries the name, the
   offset now (chrono-tz), the abbreviation and where it came from. Absent
   until a receiver has ever had a fix.
5. **The dashboard formats wall time itself** (`WallClock`): UTC plus that
   offset, instead of changing the system zone. That needs no privileges,
   works without restarting the dashboard, and leaves logs in UTC. Without
   a zone it uses the image's own (America/Boise). The last zone heard is
   kept while navigation is down. The status bar clock, the resume bar's
   "set at", the recordings list, the diagnostics event log and the phone's
   "today" use it. Settings › Display says which zone and from where.
6. **The credit:** Diagnostics → Licences' "Time zones" entry now names the
   clock as well as the routing data (ODbL).

## Alternatives considered

- **Set the system zone** (timedated's `SetTimezone`) from the position.
  It needs a polkit rule or root for navigation, and the dashboard would
  have to restart to see it (Dart reads the zone once).
- **The full-precision data** (about 14 MB, git only in tzf-rs): more
  accurate at borders, for a clock a few hundred metres don't matter.
- **The zone from the routing data** (Valhalla's tiles have one): only
  where routing data was built, and only through a route request.
- **The `timezone` Dart package** with the zone name: the rules in two
  places; navigation already has them.

## Consequences

- The clock can be up to a minute (the confirm time) late changing zone
  after crossing a line, and wrong near a border by the lite data's error.
- A zone is never taken from a simulated position or a stale fix.
- Times are shown in the zone the truck is in now, also for past events
  (a recording made before crossing a line shows in the new zone).
- navigation's binary is about 5.4 MB bigger.
- Updating the zone boundaries or rules means a new crate version
  (`tzf-dist`, `chrono-tz`) and an image.

## Revisit if

- The clock is wrong at a border the truck uses.
- Recordings need the zone they were made in.

## Tests

`[SIM]`: `timezone.rs` (real lookups, first fix at once, confirm time,
kept across a restart, unknown or bad zones, daylight saving), the
publisher (a real fix sets it, a simulated one doesn't), the dashboard's
`wall_clock_test` and `time_zone_test` (status bar, Settings, kept while
navigation is down) with the existing tests at 800×480; the real binary on
the Mac against a stand-in for gpsd (Boise, then Reno).

`[BENCH]` 2026-11-30, the `946fbfd` build, navigation reading a stand-in
for gpsd: a fix in Kansas put the status bar on Central time at once; moved
to Boise, the clock changed 61 s later; restarted without a fix, Settings ›
Display read "America/Boise (MST) · last GPS position". Not with a
receiver, not across a real zone line.
