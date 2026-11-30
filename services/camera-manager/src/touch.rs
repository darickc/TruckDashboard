//! Tap to close (owner, 2026-11-29): while a camera is on screen, a tap
//! anywhere on the touchscreen closes it, as the dashboard's Close did.
//!
//! The camera's `waylandsink` window takes no input (GStreamer 1.28 binds no
//! seat), so a tap on the picture never reaches the dashboard. camera-manager
//! reads the touchscreen itself instead: every event device with `BTN_TOUCH`
//! and `INPUT_PROP_DIRECT` (`/dev/input/eventN`, group `input`), read
//! alongside the compositor, never grabbed.
//!
//! - A touch closes only if the camera was already on screen when the
//!   finger went down. The tap that opened a camera (a dashboard button,
//!   acted on at its release) went down before any camera showed, so its own
//!   release can't close it again, whichever of the two events camera-manager
//!   sees first.
//! - It closes at the release, as a tap: [`Move::Press`] from source
//!   "touch", which camera-policy treats as the switch's press (in reverse:
//!   back to the previous screen once reverse ends).
//! - A touchscreen plugged in later is found within [`RESCAN`].
//!
//! Status: `[SIM]` (tests below); the Pi's panel is UNVERIFIED until the bench.

use std::collections::HashSet;
use std::io::Read;
use std::path::{Path, PathBuf};
use std::time::Duration;

use camera_policy::Move;
use f250_evdev::{BTN_TOUCH, EV_KEY, EVENT_SIZE, Event, device_name, find_touchscreens};
use f250_proto::camera::v1 as pb;
use tokio::sync::{mpsc, oneshot, watch};

use crate::manager::Command;

/// A touchscreen plugged in later is found within this long.
pub const RESCAN: Duration = Duration::from_secs(5);

/// One touchscreen's taps.
#[derive(Debug, Default)]
pub struct Tap {
    /// The finger went down while a camera was on screen.
    armed: bool,
}

impl Tap {
    /// Whether this event closes the camera. `shown`: a camera is on screen
    /// now.
    pub fn step(&mut self, e: &Event, shown: bool) -> bool {
        if e.kind != EV_KEY || e.code != BTN_TOUCH {
            return false;
        }
        match e.value {
            1 => {
                self.armed = shown;
                false
            }
            0 => {
                let close = self.armed && shown;
                self.armed = false;
                close
            }
            _ => false,
        }
    }
}

/// Whether the view has a camera on screen (chosen, whatever its feed, and
/// not hidden by the speed limit).
pub fn shown(view: &pb::View) -> bool {
    view.camera != pb::Camera::Unspecified as i32 && !view.blocked_by_speed
}

/// Reads one touchscreen until it fails or the loop stops.
fn read_events(
    path: &Path,
    view: &watch::Receiver<pb::View>,
    cmds: &mpsc::Sender<Command>,
) -> std::io::Result<()> {
    let mut f = std::fs::File::open(path)?;
    let mut buf = [0u8; EVENT_SIZE];
    let mut tap = Tap::default();
    loop {
        f.read_exact(&mut buf)?;
        let e = Event::parse(&buf);
        if tap.step(&e, shown(&view.borrow())) {
            eprintln!("[camera] tap on the touchscreen: closing");
            let (reply, _) = oneshot::channel();
            let mv = Command::Move {
                mv: Move::Press,
                source: "touch".to_string(),
                reply,
            };
            if cmds.blocking_send(mv).is_err() {
                return Ok(());
            }
        }
    }
}

/// Finds touchscreens now and every [`RESCAN`], one reader thread each (a
/// blocking read never holds up the runtime), until the loop stops.
pub async fn run(sysfs: PathBuf, view: watch::Receiver<pb::View>, cmds: mpsc::Sender<Command>) {
    let (gone_tx, mut gone_rx) = mpsc::channel::<(PathBuf, String)>(8);
    let mut started: HashSet<PathBuf> = HashSet::new();
    let mut last_error: std::collections::HashMap<PathBuf, String> = Default::default();
    let mut rescan = tokio::time::interval(RESCAN);
    rescan.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Delay);
    let mut said_none = false;
    loop {
        tokio::select! {
            _ = rescan.tick() => {
                if cmds.is_closed() {
                    return;
                }
                let found = find_touchscreens(&sysfs);
                if found.is_empty() && started.is_empty() && !said_none {
                    eprintln!("[camera] tap to close: no touchscreen (BTN_TOUCH, INPUT_PROP_DIRECT); looking every {} s", RESCAN.as_secs());
                    said_none = true;
                }
                for path in found {
                    if !started.insert(path.clone()) {
                        continue;
                    }
                    if !last_error.contains_key(&path) {
                        let name = device_name(&sysfs, &path).unwrap_or_default();
                        eprintln!("[camera] tap to close: {} ({name})", path.display());
                    }
                    let (view, cmds, gone) = (view.clone(), cmds.clone(), gone_tx.clone());
                    std::thread::spawn(move || {
                        let why = match read_events(&path, &view, &cmds) {
                            Ok(()) => "closed".to_string(),
                            Err(e) => e.to_string(),
                        };
                        let _ = gone.blocking_send((path, why));
                    });
                }
            }
            Some((path, why)) = gone_rx.recv() => {
                if last_error.get(&path) != Some(&why) {
                    eprintln!("[camera] tap to close: {}: {why}", path.display());
                    last_error.insert(path.clone(), why);
                }
                started.remove(&path);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn touch(value: i32) -> Event {
        Event {
            kind: EV_KEY,
            code: BTN_TOUCH,
            value,
        }
    }

    #[test]
    fn a_tap_on_a_camera_closes_it_at_the_release() {
        let mut t = Tap::default();
        assert!(!t.step(&touch(1), true), "not at the touch");
        assert!(t.step(&touch(0), true));
    }

    #[test]
    fn the_tap_that_opened_a_camera_does_not_close_it() {
        let mut t = Tap::default();
        assert!(!t.step(&touch(1), false));
        // The dashboard opened a camera before (or after) this release.
        assert!(!t.step(&touch(0), true));
        // The next tap closes it.
        assert!(!t.step(&touch(1), true));
        assert!(t.step(&touch(0), true));
    }

    #[test]
    fn no_camera_no_close() {
        let mut t = Tap::default();
        assert!(!t.step(&touch(1), false));
        assert!(!t.step(&touch(0), false));
        // Closed some other way (the switch) while the finger was down.
        assert!(!t.step(&touch(1), true));
        assert!(!t.step(&touch(0), false));
    }

    #[test]
    fn other_events_are_ignored() {
        let mut t = Tap::default();
        assert!(!t.step(&touch(1), true));
        // ABS_MT_POSITION_X, SYN_REPORT, an autorepeat value.
        for e in [
            Event {
                kind: 3,
                code: 0x35,
                value: 400,
            },
            Event {
                kind: 0,
                code: 0,
                value: 0,
            },
            touch(2),
        ] {
            assert!(!t.step(&e, true));
        }
        assert!(t.step(&touch(0), true));
    }

    #[test]
    fn shown_means_a_camera_is_chosen() {
        assert!(!shown(&pb::View::default()));
        assert!(shown(&pb::View {
            camera: pb::Camera::Rear as i32,
            feed: pb::FeedState::Unavailable as i32,
            ..Default::default()
        }));
        assert!(!shown(&pb::View {
            camera: pb::Camera::Rear as i32,
            blocked_by_speed: true,
            ..Default::default()
        }));
    }
}
