//! The service's state: the tracker, the bindings (saved to a JSON file)
//! and the limits, and the status it publishes.

use std::collections::BTreeSet;
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::time::Duration;

use f250_proto::tpms::v1 as pb;
use tokio::sync::watch;
use tokio::time::Instant;
use tpms_core::tracker::{Ingested, Tracker};
use tpms_core::{Advertisement, Bindings, Limits, Position};

use crate::Radio;
use crate::convert::status;

/// What the core needs to start.
pub struct Setup {
    pub limits: Limits,
    /// No limits file: the limits are the built-in examples.
    pub example_limits: bool,
    /// Where the bindings are saved. None: kept in memory only (tests).
    pub state_file: Option<PathBuf>,
    pub bindings: Bindings,
    pub simulated: bool,
    pub adapter: String,
}

struct Inner {
    tracker: Tracker,
    bindings: Bindings,
    radio: Radio,
    /// What has been logged once: new sensors, rejection reasons.
    logged: BTreeSet<String>,
}

pub struct Core {
    inner: Mutex<Inner>,
    limits: Limits,
    example_limits: bool,
    state_file: Option<PathBuf>,
    simulated: bool,
    adapter: String,
    start: Instant,
    out: watch::Sender<pb::TpmsStatus>,
}

fn lock<T>(m: &Mutex<T>) -> std::sync::MutexGuard<'_, T> {
    m.lock().unwrap_or_else(std::sync::PoisonError::into_inner)
}

/// Reads the saved bindings. A missing file is no bindings; an unreadable
/// one is an error the caller logs, then starts empty rather than refusing
/// to run.
pub fn load_bindings(path: &Path) -> Result<Option<Bindings>, String> {
    match std::fs::read_to_string(path) {
        Ok(text) => Bindings::from_json(&text)
            .map(Some)
            .map_err(|e| format!("{}: {e}", path.display())),
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(None),
        Err(e) => Err(format!("{}: {e}", path.display())),
    }
}

/// Reads the limits file. Missing, or not setting every axle's target:
/// the limits are (partly) examples, and the status says so.
pub fn load_limits(path: Option<&Path>) -> Result<(Limits, bool), String> {
    let Some(path) = path else {
        return Ok((Limits::default(), true));
    };
    match std::fs::read_to_string(path) {
        Ok(text) => Limits::from_json(&text)
            .map(|l| (l, !Limits::sets_every_target(&text)))
            .map_err(|e| format!("{}: {e}", path.display())),
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok((Limits::default(), true)),
        Err(e) => Err(format!("{}: {e}", path.display())),
    }
}

fn save(path: &Path, b: &Bindings) -> Result<(), String> {
    if let Some(dir) = path.parent() {
        std::fs::create_dir_all(dir).map_err(|e| format!("{}: {e}", dir.display()))?;
    }
    let tmp = path.with_extension("json.tmp");
    std::fs::write(&tmp, b.to_json()).map_err(|e| format!("{}: {e}", tmp.display()))?;
    std::fs::rename(&tmp, path).map_err(|e| format!("{}: {e}", path.display()))
}

impl Core {
    pub fn new(setup: Setup) -> (Core, watch::Receiver<pb::TpmsStatus>) {
        let (out, rx) = watch::channel(pb::TpmsStatus::default());
        let core = Core {
            inner: Mutex::new(Inner {
                tracker: Tracker::default(),
                bindings: setup.bindings,
                radio: Radio::unavailable("starting"),
                logged: BTreeSet::new(),
            }),
            limits: setup.limits,
            example_limits: setup.example_limits,
            state_file: setup.state_file,
            simulated: setup.simulated,
            adapter: setup.adapter,
            start: Instant::now(),
            out,
        };
        core.publish();
        (core, rx)
    }

    fn now(&self) -> Duration {
        self.start.elapsed()
    }

    fn log_once(inner: &mut Inner, key: String, line: impl FnOnce() -> String) {
        if inner.logged.insert(key) {
            eprintln!("[tpms] {}", line());
        }
    }

    pub fn ingest(&self, adv: &Advertisement) {
        let now = self.now();
        let mut inner = lock(&self.inner);
        match inner.tracker.ingest(now, adv) {
            Ingested::Reading { sensor_id } => {
                let at = inner.bindings.position_of(&sensor_id);
                Self::log_once(&mut inner, format!("sensor {sensor_id}"), || match at {
                    Some(p) => format!("heard {sensor_id} ({})", p.name()),
                    None => format!("heard {sensor_id}, on no wheel"),
                });
            }
            Ingested::Unsupported => {
                let a = adv.address_string();
                Self::log_once(&mut inner, format!("unsupported {a}"), || {
                    format!("heard {a}: a device whose readings can't be decoded (company 0x0969)")
                });
            }
            Ingested::Rejected { family, why } => {
                Self::log_once(&mut inner, format!("rejected {family:?} {why}"), || {
                    format!(
                        "{} frame from {} rejected: {why}",
                        family.name(),
                        adv.address_string()
                    )
                });
                return;
            }
            Ingested::NotTpms => return,
        }
        drop(inner);
        self.publish();
    }

    pub fn set_radio(&self, radio: Radio) {
        lock(&self.inner).radio = radio;
        self.publish();
    }

    /// Ages count, stale marks come, forgotten sensors go: once a second.
    pub fn tick(&self) {
        let now = self.now();
        {
            let mut inner = lock(&self.inner);
            let b = inner.bindings.clone();
            inner.tracker.prune(now, &b);
        }
        self.publish();
    }

    fn change(&self, f: impl FnOnce(&mut Bindings)) -> Result<(), String> {
        let mut inner = lock(&self.inner);
        let mut b = inner.bindings.clone();
        f(&mut b);
        if let Some(path) = &self.state_file {
            save(path, &b)?;
        }
        inner.bindings = b;
        drop(inner);
        self.publish();
        Ok(())
    }

    pub fn bind(&self, p: Position, sensor_id: &str) -> Result<(), String> {
        let r = self.change(|b| b.bind(p, sensor_id));
        if r.is_ok() {
            match sensor_id.trim() {
                "" => eprintln!("[tpms] {}: no sensor", p.name()),
                s => eprintln!("[tpms] {}: sensor {s}", p.name()),
            }
        }
        r
    }

    pub fn set_trailer_hitched(&self, hitched: bool) -> Result<(), String> {
        self.change(|b| b.trailer_hitched = hitched)
    }

    pub fn publish(&self) {
        let now = self.now();
        let s = {
            let inner = lock(&self.inner);
            let a = inner.tracker.assess(now, &inner.bindings, &self.limits);
            status(
                &a,
                &inner.bindings,
                &inner.radio,
                self.simulated,
                &self.adapter,
                self.example_limits,
            )
        };
        self.out.send_if_modified(|cur| {
            if *cur == s {
                false
            } else {
                *cur = s;
                true
            }
        });
    }
}

/// Feeds the core: every frame from the radio or the simulation, the
/// radio's state, and a tick a second (ages, stale marks, the watchdog).
/// Ends when the frames' sender goes.
pub async fn pump(
    core: std::sync::Arc<Core>,
    mut frames: tokio::sync::mpsc::Receiver<Advertisement>,
    mut radio: watch::Receiver<Radio>,
    heartbeat: Option<f250_sd_notify::Heartbeat>,
) {
    core.set_radio(radio.borrow_and_update().clone());
    let mut tick = tokio::time::interval(Duration::from_secs(1));
    let mut radio_open = true;
    loop {
        tokio::select! {
            f = frames.recv() => match f {
                Some(adv) => core.ingest(&adv),
                None => return,
            },
            r = radio.changed(), if radio_open => {
                if r.is_err() {
                    radio_open = false;
                } else {
                    core.set_radio(radio.borrow_and_update().clone());
                }
            }
            _ = tick.tick() => {
                core.tick();
                if let Some(h) = &heartbeat {
                    h.beat();
                }
            }
        }
    }
}
