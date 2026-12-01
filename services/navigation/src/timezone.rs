//! The local time zone from the truck's position (ADR-0055), so the
//! dashboard's clock follows the truck across zones.
//!
//! The zone comes from a current fix of a real receiver, looked up offline in
//! timezone-boundary-builder's zones (tzf-rs, its simplified "lite" data:
//! near a border it can be off by a few hundred metres). A simulated
//! position never changes it. A zone different from the one in use is taken
//! only once it has held for the configured time, so driving along a border
//! doesn't flip the clock; the first one after a start is taken at once.
//! The zone is kept in `timezone.json` next to the saved places, so the
//! clock is right after a restart before the receiver has a fix. Without a
//! zone (never a fix), none is sent and the dashboard shows the image's own.
//!
//! The UTC offset is the zone's at the time given, daylight saving
//! included, from the IANA rules built into chrono-tz.

use std::path::{Path, PathBuf};
use std::time::Duration;

use chrono::{DateTime, Offset, TimeZone, Utc};
use chrono_tz::{OffsetName, Tz};
use f250_proto::nav::v1 as pb;
use tzf_rs::EmbeddedFinder;

use crate::places::write_atomic;
use crate::valhalla::LatLon;

/// Looks a zone up by position: tzf-rs in production, a table in tests.
pub trait ZoneLookup: Send {
    /// The IANA zone at `at`, or None (the data has none there).
    fn zone_at(&self, at: LatLon) -> Option<String>;
}

/// tzf-rs over its built-in data, queried in place (little memory).
pub struct Tzf(EmbeddedFinder);

impl Tzf {
    pub fn new() -> Self {
        Tzf(EmbeddedFinder::new())
    }
}

impl Default for Tzf {
    fn default() -> Self {
        Self::new()
    }
}

impl ZoneLookup for Tzf {
    fn zone_at(&self, at: LatLon) -> Option<String> {
        let name = self.0.get_tz_name(at.1, at.0);
        (!name.is_empty()).then(|| name.to_string())
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Source {
    /// From a current fix since this start.
    Gps,
    /// From the last fix before this start.
    Kept,
}

/// A zone that chrono-tz knows, and where it came from.
#[derive(Debug, Clone, PartialEq)]
pub struct Zone {
    pub tz: Tz,
    pub source: Source,
}

/// The zone in use, a different one waiting to be taken, and the file it is
/// kept in.
pub struct ZoneTracker {
    lookup: Box<dyn ZoneLookup>,
    confirm_for: Duration,
    file: Option<PathBuf>,
    zone: Option<Zone>,
    /// A different zone seen on a current fix, and since when (monotonic).
    pending: Option<(Tz, Duration)>,
    /// A zone has been taken from a fix since this start.
    taken: bool,
}

impl ZoneTracker {
    /// `file` holds the zone from before a restart, if any; `confirm_for`
    /// is how long a different zone must hold before it is taken.
    pub fn new(lookup: Box<dyn ZoneLookup>, confirm_for: Duration, file: Option<PathBuf>) -> Self {
        let zone = file.as_deref().and_then(read).map(|tz| Zone {
            tz,
            source: Source::Kept,
        });
        if let (Some(z), Some(f)) = (&zone, &file) {
            eprintln!(
                "[navigation] time zone: {} from before this start ({})",
                z.tz.name(),
                f.display()
            );
        }
        ZoneTracker {
            lookup,
            confirm_for,
            file,
            zone,
            pending: None,
            taken: false,
        }
    }

    pub fn zone(&self) -> Option<&Zone> {
        self.zone.as_ref()
    }

    /// A new position: `at` only when it is a current fix of a real
    /// receiver. `now` is monotonic.
    pub fn update(&mut self, at: Option<LatLon>, now: Duration) {
        let Some(at) = at else {
            // No current fix: nothing new about where the truck is. A zone
            // waiting to be taken waits for fixes again.
            self.pending = None;
            return;
        };
        let Some(name) = self.lookup.zone_at(at) else {
            self.pending = None;
            return;
        };
        let Ok(tz) = name.parse::<Tz>() else {
            // A zone newer than chrono-tz's rules: keep the one in use.
            eprintln!(
                "[navigation] time zone: {name} isn't in this build's rules; kept the current one"
            );
            self.pending = None;
            return;
        };
        if self.zone.as_ref().is_some_and(|z| z.tz == tz) {
            self.pending = None;
            if !self.taken {
                self.taken = true;
                if let Some(z) = &mut self.zone {
                    z.source = Source::Gps;
                }
            }
            return;
        }
        let take = if !self.taken {
            true
        } else {
            match self.pending {
                Some((p, since)) if p == tz => now.saturating_sub(since) >= self.confirm_for,
                _ => {
                    self.pending = Some((tz, now));
                    self.confirm_for.is_zero()
                }
            }
        };
        if take {
            eprintln!(
                "[navigation] time zone: {} from the position (was {})",
                tz.name(),
                self.zone.as_ref().map_or("none", |z| z.tz.name())
            );
            self.zone = Some(Zone {
                tz,
                source: Source::Gps,
            });
            self.pending = None;
            self.taken = true;
            self.keep(tz);
        }
    }

    fn keep(&self, tz: Tz) {
        let Some(f) = &self.file else { return };
        let text = format!("{{\"zone\": \"{}\"}}\n", tz.name());
        if let Err(e) = write_atomic(f, text.as_bytes()) {
            eprintln!("[navigation] time zone: not kept in {}: {e}", f.display());
        }
    }

    /// The zone in use with its offset at `at` (UTC), for the API.
    pub fn to_pb(&self, at: DateTime<Utc>) -> Option<pb::TimeZone> {
        self.zone.as_ref().map(|z| {
            let offset = z.tz.offset_from_utc_datetime(&at.naive_utc());
            pb::TimeZone {
                name: z.tz.name().to_string(),
                utc_offset_s: offset.fix().local_minus_utc(),
                abbreviation: offset.abbreviation().unwrap_or_default().to_string(),
                source: match z.source {
                    Source::Gps => pb::TimeZoneSource::Gps,
                    Source::Kept => pb::TimeZoneSource::Kept,
                } as i32,
            }
        })
    }
}

/// The zone kept in `f`, or None (none, unreadable, or unknown).
fn read(f: &Path) -> Option<Tz> {
    let b = std::fs::read(f).ok()?;
    let v: serde_json::Value = serde_json::from_slice(&b).ok()?;
    let name = v.get("zone")?.as_str()?;
    match name.parse::<Tz>() {
        Ok(tz) => Some(tz),
        Err(_) => {
            eprintln!(
                "[navigation] time zone: {} holds an unknown zone ({name}); ignored",
                f.display()
            );
            None
        }
    }
}

/// The Pi's clock, for the offset.
pub fn utc_now() -> DateTime<Utc> {
    let d = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default();
    Utc.timestamp_opt(d.as_secs() as i64, d.subsec_nanos())
        .single()
        .unwrap_or_default()
}

#[cfg(test)]
#[allow(clippy::unwrap_used, clippy::expect_used)]
mod tests {
    use super::*;

    struct Dir(PathBuf);
    impl Drop for Dir {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    fn dir(name: &str) -> Dir {
        let d = std::env::temp_dir().join(format!(
            "f250-tz-{name}-{}-{:?}",
            std::process::id(),
            std::thread::current().id()
        ));
        let _ = std::fs::remove_dir_all(&d);
        std::fs::create_dir_all(&d).unwrap();
        Dir(d)
    }

    // Real places, looked up in the built-in data.
    const BOISE: LatLon = (43.615, -116.2023);
    const SALT_LAKE: LatLon = (40.7608, -111.891);
    const KANSAS: LatLon = (39.8103, -98.5559);
    const RENO: LatLon = (39.5296, -119.8138);
    const COEUR_D_ALENE: LatLon = (47.6777, -116.7805);
    const SMITH_CENTER: LatLon = (39.7792, -98.7851);

    #[test]
    fn the_built_in_data_knows_the_zones_here() {
        let t = Tzf::new();
        let z = |p| t.zone_at(p).unwrap();
        assert_eq!(z(BOISE), "America/Boise");
        assert_eq!(z(SALT_LAKE), "America/Denver");
        assert_eq!(z(KANSAS), "America/Chicago");
        assert_eq!(z(RENO), "America/Los_Angeles");
        // North Idaho is on Pacific time.
        assert_eq!(z(COEUR_D_ALENE), "America/Los_Angeles");
        // Every name it gives is one chrono-tz has rules for.
        for p in [BOISE, SALT_LAKE, KANSAS, RENO, COEUR_D_ALENE, SMITH_CENTER] {
            assert!(z(p).parse::<Tz>().is_ok());
        }
    }

    fn tracker(file: Option<PathBuf>) -> ZoneTracker {
        ZoneTracker::new(Box::new(Tzf::new()), Duration::from_secs(60), file)
    }

    const S: fn(u64) -> Duration = Duration::from_secs;

    fn name(t: &ZoneTracker) -> Option<&'static str> {
        t.zone().map(|z| z.tz.name())
    }

    #[test]
    fn the_first_fix_sets_it_at_once_and_it_is_kept() {
        let d = dir("first");
        let f = d.0.join("timezone.json");
        let mut t = tracker(Some(f.clone()));
        assert_eq!(name(&t), None);
        assert!(t.to_pb(utc_now()).is_none(), "none without a fix");
        t.update(None, S(0));
        assert_eq!(name(&t), None);
        t.update(Some(KANSAS), S(1));
        assert_eq!(name(&t), Some("America/Chicago"));
        assert_eq!(t.zone().unwrap().source, Source::Gps);
        assert!(
            std::fs::read_to_string(&f)
                .unwrap()
                .contains("America/Chicago")
        );

        // After a restart, before a fix: the kept zone.
        let mut t = tracker(Some(f.clone()));
        assert_eq!(name(&t), Some("America/Chicago"));
        assert_eq!(t.zone().unwrap().source, Source::Kept);
        // The first fix confirms it...
        t.update(Some(SMITH_CENTER), S(0));
        assert_eq!(t.zone().unwrap().source, Source::Gps);

        // ...or, if the truck moved while off, replaces it at once.
        let mut t = tracker(Some(f.clone()));
        t.update(Some(BOISE), S(0));
        assert_eq!(name(&t), Some("America/Boise"));
        assert!(
            std::fs::read_to_string(&f)
                .unwrap()
                .contains("America/Boise")
        );
    }

    #[test]
    fn a_new_zone_is_taken_once_it_has_held() {
        let mut t = tracker(None);
        t.update(Some(BOISE), S(0));
        // Across the line, then back within the minute: no change.
        t.update(Some(RENO), S(10));
        t.update(Some(RENO), S(40));
        assert_eq!(name(&t), Some("America/Boise"));
        t.update(Some(BOISE), S(50));
        t.update(Some(RENO), S(60));
        t.update(Some(RENO), S(119));
        assert_eq!(name(&t), Some("America/Boise"), "the minute starts again");
        t.update(Some(RENO), S(120));
        assert_eq!(name(&t), Some("America/Los_Angeles"));
        // Losing the fix restarts the wait.
        t.update(Some(SALT_LAKE), S(200));
        t.update(None, S(230));
        t.update(Some(SALT_LAKE), S(261));
        assert_eq!(name(&t), Some("America/Los_Angeles"));
        t.update(Some(SALT_LAKE), S(321));
        assert_eq!(name(&t), Some("America/Denver"));
    }

    struct Fixed(Option<&'static str>);
    impl ZoneLookup for Fixed {
        fn zone_at(&self, _: LatLon) -> Option<String> {
            self.0.map(str::to_string)
        }
    }

    #[test]
    fn no_zone_or_an_unknown_one_keeps_the_current() {
        let mut t = ZoneTracker::new(Box::new(Fixed(None)), S(0), None);
        t.update(Some(BOISE), S(0));
        assert_eq!(name(&t), None);
        let mut t = ZoneTracker::new(Box::new(Fixed(Some("Mars/Olympus_Mons"))), S(0), None);
        t.update(Some(BOISE), S(0));
        assert_eq!(name(&t), None);
    }

    #[test]
    fn a_bad_file_is_ignored() {
        let d = dir("bad");
        let f = d.0.join("timezone.json");
        for text in ["not json", "{\"zone\": \"Mars/Olympus_Mons\"}", "{}"] {
            std::fs::write(&f, text).unwrap();
            assert_eq!(name(&tracker(Some(f.clone()))), None, "{text}");
        }
    }

    #[test]
    fn the_offset_follows_daylight_saving() {
        let mut t = tracker(None);
        t.update(Some(BOISE), S(0));
        let winter = Utc.with_ymd_and_hms(2026, 12, 1, 3, 54, 0).unwrap();
        let summer = Utc.with_ymd_and_hms(2026, 7, 1, 12, 0, 0).unwrap();
        let w = t.to_pb(winter).unwrap();
        assert_eq!(
            (w.name.as_str(), w.utc_offset_s, w.abbreviation.as_str()),
            ("America/Boise", -7 * 3600, "MST")
        );
        assert_eq!(w.source, pb::TimeZoneSource::Gps as i32);
        let s = t.to_pb(summer).unwrap();
        assert_eq!(
            (s.utc_offset_s, s.abbreviation.as_str()),
            (-6 * 3600, "MDT")
        );
    }
}
