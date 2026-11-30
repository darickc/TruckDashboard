//! The destination kept across a restart (ADR-0054): the truck turned off
//! with a route on, at a gas stop, and the Pi with it. Once it is back,
//! guidance offers that destination; the driver resumes it (SetDestination)
//! or dismisses it (ClearRoute). It is never routed on its own.
//!
//! `route.json`, next to the saved places and the voice's setting, holds the
//! destination from the moment it is set (written so a power cut leaves the
//! old file or the new one, [`write_atomic`]) until the route is cleared or
//! arrived at. A destination set longer ago than the configured limit isn't
//! offered and its file is removed. "Set at" is the Pi's clock then; a clock
//! now behind it (not yet set after the power cut) can't tell its age, so it
//! is offered.

use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use f250_proto::nav::v1 as pb;
use serde::{Deserialize, Serialize};

use crate::places::write_atomic;
use crate::valhalla::LatLon;

/// What `route.json` holds.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Saved {
    pub latitude_deg: f64,
    pub longitude_deg: f64,
    #[serde(default)]
    pub name: String,
    #[serde(default)]
    pub detail: String,
    /// The Pi's clock when it was set, Unix seconds.
    pub set_at_unix_s: i64,
}

impl Saved {
    fn valid(&self) -> bool {
        self.latitude_deg.is_finite()
            && self.longitude_deg.is_finite()
            && (-90.0..=90.0).contains(&self.latitude_deg)
            && (-180.0..=180.0).contains(&self.longitude_deg)
    }
}

/// The Pi's clock, Unix seconds.
pub fn now_unix_s() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_secs() as i64)
}

/// The saved destination and the offer made from it.
#[derive(Debug)]
pub struct Resume {
    file: Option<PathBuf>,
    /// A destination is saved in the file.
    saved: bool,
    offer: Option<Saved>,
}

impl Resume {
    /// Nothing kept, nothing offered (tests, and a service without a state
    /// directory).
    pub fn none() -> Self {
        Resume {
            file: None,
            saved: false,
            offer: None,
        }
    }

    /// Reads `file`: its destination is offered if it was set within
    /// `within` of `now_unix_s`, or its age can't be told. An old,
    /// unreadable or invalid file is removed, and says so in the log.
    pub fn open(file: PathBuf, within: Duration, now_unix_s: i64) -> Self {
        let mut r = Resume {
            file: Some(file.clone()),
            saved: false,
            offer: None,
        };
        let bytes = match std::fs::read(&file) {
            Ok(b) => b,
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => return r,
            Err(e) => {
                eprintln!("[navigation] resume: {} can't be read: {e}", file.display());
                return r;
            }
        };
        let saved = match serde_json::from_slice::<Saved>(&bytes) {
            Ok(s) if s.valid() => s,
            Ok(_) => {
                eprintln!(
                    "[navigation] resume: {} has an invalid destination; removed",
                    file.display()
                );
                remove(&file);
                return r;
            }
            Err(e) => {
                eprintln!(
                    "[navigation] resume: {} isn't readable ({e}); removed",
                    file.display()
                );
                remove(&file);
                return r;
            }
        };
        let age_s = now_unix_s - saved.set_at_unix_s;
        if age_s > within.as_secs() as i64 {
            eprintln!(
                "[navigation] resume: the destination set {} h ago isn't offered (limit {} h); removed",
                age_s / 3600,
                within.as_secs() / 3600
            );
            remove(&file);
            return r;
        }
        eprintln!(
            "[navigation] resume: offering the destination {}{}",
            if saved.name.is_empty() {
                "on the map"
            } else {
                &saved.name
            },
            if age_s < 0 {
                " (the clock is behind when it was set: its age is unknown)".to_string()
            } else {
                format!(", set {} min ago", age_s / 60)
            }
        );
        r.saved = true;
        r.offer = Some(saved);
        r
    }

    /// A new destination: kept in the file, and any offer is gone.
    pub fn set(&mut self, to: LatLon, name: &str, detail: &str, now_unix_s: i64) {
        self.offer = None;
        let Some(f) = &self.file else { return };
        let saved = Saved {
            latitude_deg: to.0,
            longitude_deg: to.1,
            name: name.to_string(),
            detail: detail.to_string(),
            set_at_unix_s: now_unix_s,
        };
        let text = match serde_json::to_vec_pretty(&saved) {
            Ok(t) => t,
            Err(e) => {
                eprintln!("[navigation] resume: the destination wasn't saved: {e}");
                return;
            }
        };
        match write_atomic(f, &text) {
            Ok(()) => self.saved = true,
            Err(e) => eprintln!(
                "[navigation] resume: the destination wasn't saved to {}: {e}",
                f.display()
            ),
        }
    }

    /// The route is over: cleared, or arrived at. Nothing to resume.
    pub fn done(&mut self) {
        self.offer = None;
        if !self.saved {
            return;
        }
        self.saved = false;
        if let Some(f) = &self.file {
            remove(f);
        }
    }

    pub fn offer(&self) -> Option<&Saved> {
        self.offer.as_ref()
    }

    pub fn to_pb(&self) -> Option<pb::ResumeOffer> {
        self.offer.as_ref().map(|s| pb::ResumeOffer {
            destination: Some(pb::LatLon {
                latitude_deg: s.latitude_deg,
                longitude_deg: s.longitude_deg,
            }),
            name: s.name.clone(),
            detail: s.detail.clone(),
            set_at_unix_s: s.set_at_unix_s,
        })
    }
}

fn remove(f: &Path) {
    match std::fs::remove_file(f) {
        Ok(()) => {}
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {}
        Err(e) => eprintln!("[navigation] resume: {} wasn't removed: {e}", f.display()),
    }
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
            "f250-resume-{name}-{}-{:?}",
            std::process::id(),
            std::thread::current().id()
        ));
        let _ = std::fs::remove_dir_all(&d);
        std::fs::create_dir_all(&d).unwrap();
        Dir(d)
    }

    const DAY: Duration = Duration::from_secs(24 * 3600);
    const T: i64 = 1_796_000_000;
    const TO: LatLon = (39.8103, -98.5559);

    #[test]
    fn nothing_saved_offers_nothing() {
        let d = dir("none");
        let r = Resume::open(d.0.join("route.json"), DAY, T);
        assert!(r.offer().is_none());
        assert!(r.to_pb().is_none());
    }

    #[test]
    fn a_destination_survives_a_restart_and_is_offered() {
        let d = dir("restart");
        let f = d.0.join("state/route.json");
        let mut r = Resume::open(f.clone(), DAY, T);
        r.set(TO, "Grain elevator", "Smith Center", T);
        assert!(r.offer().is_none(), "the route being driven isn't offered");
        assert!(f.is_file());

        // The Pi is off for 20 minutes.
        let r = Resume::open(f.clone(), DAY, T + 20 * 60);
        let o = r.to_pb().expect("offered");
        let at = o.destination.unwrap();
        assert_eq!((at.latitude_deg, at.longitude_deg), TO);
        assert_eq!(o.name, "Grain elevator");
        assert_eq!(o.detail, "Smith Center");
        assert_eq!(o.set_at_unix_s, T);
        // Not yet answered: offered again after another restart.
        assert!(Resume::open(f, DAY, T + 40 * 60).offer().is_some());
    }

    #[test]
    fn resuming_or_a_new_destination_replaces_the_offer() {
        let d = dir("replace");
        let f = d.0.join("route.json");
        Resume::open(f.clone(), DAY, T).set(TO, "Home", "", T);
        let mut r = Resume::open(f.clone(), DAY, T + 60);
        assert!(r.offer().is_some());
        r.set((40.0, -99.0), "", "", T + 120);
        assert!(r.offer().is_none());
        let again = Resume::open(f, DAY, T + 180);
        let o = again.offer().unwrap();
        assert_eq!(
            (o.latitude_deg, o.longitude_deg, o.name.as_str()),
            (40.0, -99.0, "")
        );
    }

    #[test]
    fn cleared_or_arrived_isnt_offered() {
        let d = dir("done");
        let f = d.0.join("route.json");
        let mut r = Resume::open(f.clone(), DAY, T);
        r.set(TO, "Home", "", T);
        r.done();
        assert!(!f.exists());
        assert!(Resume::open(f.clone(), DAY, T + 60).offer().is_none());
        // Dismissing an offer removes it too.
        Resume::open(f.clone(), DAY, T).set(TO, "Home", "", T);
        let mut r = Resume::open(f.clone(), DAY, T + 60);
        r.done();
        assert!(r.offer().is_none());
        assert!(!f.exists());
    }

    #[test]
    fn too_old_isnt_offered_and_is_removed() {
        let d = dir("old");
        let f = d.0.join("route.json");
        Resume::open(f.clone(), DAY, T).set(TO, "Home", "", T);
        assert!(
            Resume::open(f.clone(), DAY, T + DAY.as_secs() as i64)
                .offer()
                .is_some()
        );
        assert!(
            Resume::open(f.clone(), DAY, T + DAY.as_secs() as i64 + 1)
                .offer()
                .is_none()
        );
        assert!(!f.exists());
    }

    #[test]
    fn a_clock_behind_offers_it() {
        let d = dir("clock");
        let f = d.0.join("route.json");
        Resume::open(f.clone(), DAY, T).set(TO, "Home", "", T);
        // The clock came up at 1970, or at the last saved time before this.
        assert!(Resume::open(f.clone(), DAY, 0).offer().is_some());
    }

    #[test]
    fn a_bad_file_is_removed_never_fatal() {
        let d = dir("bad");
        let f = d.0.join("route.json");
        for bytes in [
            &b"not json"[..],
            br#"{"latitude_deg": 95.0, "longitude_deg": 0.0, "set_at_unix_s": 0}"#,
            br#"{"name": "no position"}"#,
        ] {
            std::fs::write(&f, bytes).unwrap();
            assert!(Resume::open(f.clone(), DAY, T).offer().is_none());
            assert!(!f.exists());
        }
    }

    #[test]
    fn without_a_file_nothing_is_kept() {
        let mut r = Resume::none();
        r.set(TO, "Home", "", T);
        r.done();
        assert!(r.offer().is_none());
    }
}
