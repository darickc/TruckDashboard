# ADR 0054 — Resume the route after a restart

- **Status:** Accepted (owner, 2026-11-30: "If the pi shuts down while a
  route is active, give the user the option to resume the route when the pi
  boots back up. For example when stopping for gas and the truck is
  shutoff."). `[BENCH]` on the bench Pi across reboots (bench-log
  2026-11-30); not on the truck.
- **Date:** 2026-11-30
- **Refines:** [ADR-0035](0035-routing-with-valhalla.md) (the guide keeps the
  destination in memory only), [ADR-0040](0040-saved-places-and-spoken-directions.md)
  (navigation's state on the data drive).

## Context

The guide (`services/navigation`, `guide.rs`) held the destination only in
memory. Turning the truck off turns the Pi off with it (power-manager), so a
stop for gas lost the route: the driver had to find the destination again.

| Fact | Source | Status |
|---|---|---|
| The destination, its name and its second line come in `SetDestination`; the route is worked out again from wherever the truck is | `route.proto`, `guide.rs` | Verified (code) |
| navigation already keeps state across restarts next to the saved places: `places.json`, `voice.json`, on the data drive (the SD card while it is missing), written atomically | ADR-0040, `places::write_atomic` | Verified (code) |
| After a power cut the Pi's clock may not be right until GPS or the network sets it: the bench Pi's RTC battery is fitted and charging, but holding the time overnight with the power cut is untested | open question H20 | Open |

## Decision

1. **navigation keeps the destination** in `route.json`, next to
   `places.json` and `voice.json`, from the moment it is set (written
   atomically, so a power cut mid-write leaves the old file or the new one)
   until the route is cleared or arrived at. The file holds the point, the
   name, the second line and the Pi's clock when it was set.
2. **After a restart it is offered, never routed on its own.**
   `Guidance.resume` (`f250.nav.v1.ResumeOffer`) carries it until the
   driver resumes it (the dashboard sends `SetDestination` with it), dismisses
   it (`ClearRoute`) or sets another destination. The route is then worked
   out from where the truck is, like any destination. A destination set more
   than `--resume-within-h` hours ago (24, an example) isn't offered and its
   file is removed. A clock behind the time it was set can't tell its age, so
   it is offered. No new RPC: resuming and dismissing are the existing calls.
3. **The dashboard offers it on every screen,** in a bar over the bottom of
   the screen area (`ResumeRouteBar`): "Resume the route to Grain elevator?",
   the second line and "set at 2:14 PM" (the time it was set, not an age:
   the clock may not be right yet). Resume (60 px, filled) sets it and opens
   the Navigation screen; ✕ dismisses it. Shown only over a live link to
   navigation, with routing available and no destination set.

## Alternatives considered

- **Resume on its own.** The owner asked for the option. A route resumed
  without asking would speak directions to a destination the driver may no
  longer want (the trip ended at the gas stop).
- **Keep the whole route,** not just the destination. The truck may have
  moved, traffic changed, and Valhalla answers in well under a second
  (bench-log 2026-11-17); the destination is all that matters.
- **The recent destinations** (`places.json`) instead of a new file. They
  don't say whether the route was finished; arriving or ending the route
  would have to mark them.
- **Only on the Navigation screen.** The dashboard starts on Home; the offer
  would go unseen.

## Consequences

- An unfinished route is offered after any restart of navigation, not only
  a power cut (a crash, an update). Dismissing it is one tap.
- While offered, the bar covers the bottom 76 px of the screen showing
  (Home's lower row of buttons keeps its top half).
- A route left unfinished one day is offered the next (within 24 h). Ending
  it on the screen, or arriving, removes it.
- The offer waits while routing is unavailable (no routing data yet) and
  appears once it is.

## Revisit if

- The owner wants it resumed without asking, or only after short stops.
- Multi-stop routes are added: the remaining stops would be kept too.

## Tests

`[SIM]`: `resume.rs` unit tests (kept, offered after a restart, replaced,
cleared, arrived, too old, a clock behind, a bad file); `routing_end_to_end.rs`
over gRPC (kept while driving, offered and not routed after a restart,
dismissed, resumed, removed on arrival); the dashboard's `route_state_test`
and `resume_route_test` (every screen, 60 px targets, Resume opens
Navigation, Dismiss, hidden without a link or routing or while routing).
`[BENCH]` 2026-11-30 (the `d41848c` build): a destination kept on the data
drive, offered on Home after a reboot, resumed (the Navigation screen
opened, the voice loaded) and, after another reboot, dismissed with its
file removed. Not tested there: arriving, a real power cut, the 24 h
limit. Not on the truck.
