//! Readings per sensor, put on wheels by the bindings and judged against
//! the limits. Times are a monotonic clock the caller keeps (`now` since
//! some start), so tests drive it by hand.
//!
//! Rule 4: a reading's age always goes with it. A sensor not heard for the
//! stale time keeps its last value, marked stale, and only fresh readings
//! raise low, high, hot or fast-leak alerts (ADR-0057 decision 8).

use std::collections::{BTreeMap, VecDeque};
use std::time::Duration;

use crate::adv::Advertisement;
use crate::decode::{Decoded, Family, decode};
use crate::limits::{Bindings, Limits, Position};

/// How far back a fast leak is looked for.
pub const LEAK_WINDOW: Duration = Duration::from_secs(5 * 60);
/// The shortest span a leak rate is worked out over: shorter is noise
/// (ITPMS steps are 3.1 kPa).
pub const LEAK_MIN_SPAN: Duration = Duration::from_secs(60);
/// A sensor no wheel has, unheard this long, is dropped from the list.
pub const FORGET_UNBOUND: Duration = Duration::from_secs(30 * 60);
/// Under this a sensor is off a tyre (one atmosphere reads near zero on
/// gauge): 5 psi.
pub const OFF_TYRE_KPA: f64 = 34.5;
/// At least this, after reading off a tyre, and the sensor was just screwed
/// onto a valve: 10 psi.
pub const ON_TYRE_KPA: f64 = 69.0;
/// A sensor fitted this recently goes to the top of the list for binding.
pub const FITTED_RECENTLY: Duration = Duration::from_secs(10 * 60);
/// A new history point at least this often, even with no change.
const HISTORY_EVERY: Duration = Duration::from_secs(10);

#[derive(Clone, Copy, Debug, PartialEq)]
struct Sample {
    at: Duration,
    pressure_kpa: f64,
    temperature_c: Option<f64>,
    battery_v: Option<f64>,
}

#[derive(Clone, Debug)]
struct Track {
    family: Family,
    label: Option<String>,
    last: Sample,
    rssi: Option<i16>,
    history: VecDeque<(Duration, f64)>,
    /// When its pressure jumped from off a tyre to on one.
    fitted_at: Option<Duration>,
}

#[derive(Clone, Debug)]
struct Unsupported {
    family: &'static str,
    detail: String,
    at: Duration,
}

/// What one advertisement turned out to be.
#[derive(Clone, Debug, PartialEq)]
pub enum Ingested {
    Reading { sensor_id: String },
    Unsupported,
    Rejected { family: Family, why: String },
    NotTpms,
}

#[derive(Clone, Debug, Default)]
pub struct Tracker {
    sensors: BTreeMap<String, Track>,
    unsupported: BTreeMap<String, Unsupported>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum TyreState {
    NoSensor,
    Waiting,
    Ok,
    Low,
    High,
    Hot,
    FastLeak,
    Stale,
}

#[derive(Clone, Debug, PartialEq)]
pub struct ReadingView {
    pub pressure_kpa: f64,
    pub temperature_c: Option<f64>,
    pub battery_v: Option<f64>,
    pub age: Duration,
    pub rssi: Option<i16>,
    pub family: Family,
    /// A gauge has checked this position (limits' `verified`).
    pub verified: bool,
}

#[derive(Clone, Debug, PartialEq)]
pub struct TyreView {
    pub position: Position,
    pub sensor_id: Option<String>,
    pub reading: Option<ReadingView>,
    pub state: TyreState,
    pub target_kpa: f64,
    pub low_kpa: f64,
    pub high_kpa: f64,
}

#[derive(Clone, Debug, PartialEq)]
pub struct HeardView {
    pub sensor_id: String,
    pub label: Option<String>,
    pub reading: ReadingView,
    /// How long ago it went from off a tyre to on one: it was just screwed
    /// onto a valve. The way to tell eight new sensors apart when binding.
    pub fitted_age: Option<Duration>,
}

#[derive(Clone, Debug, PartialEq)]
pub struct UnsupportedView {
    pub address: String,
    pub family: &'static str,
    pub detail: String,
    pub age: Duration,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Level {
    Advisory,
    Critical,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum AlertKind {
    Low,
    High,
    Hot,
    FastLeak,
    NotHeard,
    LowBattery,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Alert {
    pub level: Level,
    pub kind: AlertKind,
    pub position: Position,
    pub pressure_kpa: f64,
    pub target_kpa: f64,
    pub temperature_c: f64,
    pub age: Duration,
    pub rate_kpa_per_min: f64,
    pub battery_v: f64,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Assessment {
    /// Every position, in [`Position::ALL`] order.
    pub tyres: Vec<TyreView>,
    /// Sensors heard that no wheel has, strongest first.
    pub heard: Vec<HeardView>,
    pub unsupported: Vec<UnsupportedView>,
    /// Critical first, then by position. None for wheels not monitored.
    pub alerts: Vec<Alert>,
}

impl Tracker {
    pub fn ingest(&mut self, now: Duration, adv: &Advertisement) -> Ingested {
        match decode(adv) {
            Decoded::Reading(f) => {
                let sample = Sample {
                    at: now,
                    pressure_kpa: f.pressure_kpa,
                    temperature_c: f.temperature_c,
                    battery_v: f.battery_v,
                };
                let t = self
                    .sensors
                    .entry(f.sensor_id.clone())
                    .or_insert_with(|| Track {
                        family: f.family,
                        label: f.label.clone(),
                        last: sample,
                        rssi: adv.rssi,
                        history: VecDeque::new(),
                        fitted_at: None,
                    });
                if t.last.pressure_kpa < OFF_TYRE_KPA && sample.pressure_kpa >= ON_TYRE_KPA {
                    t.fitted_at = Some(now);
                }
                t.family = f.family;
                t.label = f.label;
                t.last = sample;
                t.rssi = adv.rssi.or(t.rssi);
                // A repeater's copy of the same frame lands here too: the
                // history only grows on a change or every HISTORY_EVERY.
                let grow = t.history.back().is_none_or(|&(at, p)| {
                    (p - sample.pressure_kpa).abs() > f64::EPSILON
                        || now.saturating_sub(at) >= HISTORY_EVERY
                });
                if grow {
                    t.history.push_back((now, sample.pressure_kpa));
                }
                while t
                    .history
                    .front()
                    .is_some_and(|&(at, _)| now.saturating_sub(at) > LEAK_WINDOW)
                {
                    t.history.pop_front();
                }
                Ingested::Reading {
                    sensor_id: f.sensor_id,
                }
            }
            Decoded::Unsupported { family, detail } => {
                self.unsupported.insert(
                    adv.address_string(),
                    Unsupported {
                        family,
                        detail,
                        at: now,
                    },
                );
                Ingested::Unsupported
            }
            Decoded::Rejected { family, why } => Ingested::Rejected { family, why },
            Decoded::NotTpms => Ingested::NotTpms,
        }
    }

    /// Forgets sensors no wheel has and unsupported devices not heard for
    /// [`FORGET_UNBOUND`].
    pub fn prune(&mut self, now: Duration, bindings: &Bindings) {
        self.sensors.retain(|id, t| {
            bindings.position_of(id).is_some() || now.saturating_sub(t.last.at) < FORGET_UNBOUND
        });
        self.unsupported
            .retain(|_, u| now.saturating_sub(u.at) < FORGET_UNBOUND);
    }

    fn view(&self, t: &Track, now: Duration, verified: bool) -> ReadingView {
        ReadingView {
            pressure_kpa: t.last.pressure_kpa,
            temperature_c: t.last.temperature_c,
            battery_v: t.last.battery_v,
            age: now.saturating_sub(t.last.at),
            rssi: t.rssi,
            family: t.family,
            verified,
        }
    }

    pub fn assess(&self, now: Duration, bindings: &Bindings, limits: &Limits) -> Assessment {
        let mut out = Assessment::default();
        for p in Position::ALL {
            let (tyre, alerts) = self.tyre(now, p, bindings, limits);
            if bindings.monitored(p) {
                out.alerts.extend(alerts);
            }
            out.tyres.push(tyre);
        }
        out.alerts.sort_by_key(|a| std::cmp::Reverse(a.level));
        for (id, t) in &self.sensors {
            if bindings.position_of(id).is_none() {
                out.heard.push(HeardView {
                    sensor_id: id.clone(),
                    label: t.label.clone(),
                    reading: self.view(t, now, false),
                    fitted_age: t.fitted_at.map(|at| now.saturating_sub(at)),
                });
            }
        }
        // Just fitted first (the latest first), then the strongest.
        out.heard.sort_by_key(|h| {
            let fitted = h.fitted_age.filter(|a| *a < FITTED_RECENTLY);
            (
                fitted.is_none(),
                fitted.unwrap_or_default(),
                std::cmp::Reverse(h.reading.rssi.unwrap_or(i16::MIN)),
            )
        });
        out.unsupported = self
            .unsupported
            .iter()
            .map(|(address, u)| UnsupportedView {
                address: address.clone(),
                family: u.family,
                detail: u.detail.clone(),
                age: now.saturating_sub(u.at),
            })
            .collect();
        out
    }

    fn tyre(
        &self,
        now: Duration,
        p: Position,
        bindings: &Bindings,
        limits: &Limits,
    ) -> (TyreView, Vec<Alert>) {
        let mut v = TyreView {
            position: p,
            sensor_id: bindings.sensor(p).map(str::to_string),
            reading: None,
            state: TyreState::NoSensor,
            target_kpa: limits.target_kpa(p),
            low_kpa: limits.low_kpa(p),
            high_kpa: limits.high_kpa(p),
        };
        let Some(id) = v.sensor_id.as_deref() else {
            return (v, Vec::new());
        };
        let Some(t) = self.sensors.get(id) else {
            v.state = TyreState::Waiting;
            return (v, Vec::new());
        };
        let r = self.view(t, now, limits.verified.contains(&p));
        let alert = |level, kind| Alert {
            level,
            kind,
            position: p,
            pressure_kpa: r.pressure_kpa,
            target_kpa: v.target_kpa,
            temperature_c: r.temperature_c.unwrap_or_default(),
            age: r.age,
            rate_kpa_per_min: 0.0,
            battery_v: r.battery_v.unwrap_or_default(),
        };
        let mut alerts = Vec::new();
        if r.age >= limits.stale_after() {
            v.state = TyreState::Stale;
            alerts.push(alert(Level::Advisory, AlertKind::NotHeard));
            v.reading = Some(r);
            return (v, alerts);
        }
        let leak = leak_rate(&t.history, now);
        let low = r.pressure_kpa < v.low_kpa;
        let high = r.pressure_kpa > v.high_kpa;
        let hot = r.temperature_c.is_some_and(|c| c >= limits.hot_c);
        let fast = leak.is_some_and(|k| k >= limits.fast_leak_kpa_per_min());
        if fast {
            let mut a = alert(Level::Critical, AlertKind::FastLeak);
            a.rate_kpa_per_min = leak.unwrap_or_default();
            alerts.push(a);
        }
        if low {
            alerts.push(alert(Level::Critical, AlertKind::Low));
        }
        if hot {
            alerts.push(alert(Level::Critical, AlertKind::Hot));
        }
        if high {
            alerts.push(alert(Level::Advisory, AlertKind::High));
        }
        if r.battery_v.is_some_and(|b| b < limits.low_battery_v) {
            alerts.push(alert(Level::Advisory, AlertKind::LowBattery));
        }
        v.state = if fast {
            TyreState::FastLeak
        } else if low {
            TyreState::Low
        } else if hot {
            TyreState::Hot
        } else if high {
            TyreState::High
        } else {
            TyreState::Ok
        };
        v.reading = Some(r);
        (v, alerts)
    }
}

/// The fastest fall within [`LEAK_WINDOW`], kPa per minute: from the
/// highest earlier point to the latest, over at least [`LEAK_MIN_SPAN`].
/// None without enough history; a rise is 0.
fn leak_rate(history: &VecDeque<(Duration, f64)>, now: Duration) -> Option<f64> {
    let &(t1, p1) = history.back()?;
    history
        .iter()
        .filter(|&&(at, _)| {
            now.saturating_sub(at) <= LEAK_WINDOW && t1.saturating_sub(at) >= LEAK_MIN_SPAN
        })
        .map(|&(at, p0)| (p0 - p1) / (t1 - at).as_secs_f64() * 60.0)
        .fold(None, |best: Option<f64>, r| {
            Some(best.map_or(r, |b| b.max(r)))
        })
        .map(|r| r.max(0.0))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::KPA_PER_PSI;
    use crate::adv::parse_address;
    use crate::decode::{ITPMS_COMPANY, WOAN_COMPANY, encode_itpms};

    const LF: [u8; 6] = [0x30, 0x5d, 0xbe, 0, 0, 1];
    const LF_ID: &str = "30:5D:BE:00:00:01";

    fn frame(address: [u8; 6], psi: f64, c: f64) -> Advertisement {
        Advertisement {
            // A repeater's or the sensor's own: the ID is in the payload.
            address: parse_address("11:22:33:44:55:66").unwrap_or_default(),
            manufacturer: vec![(
                ITPMS_COMPANY,
                encode_itpms(address, psi * KPA_PER_PSI, c, 3.0),
            )],
            rssi: Some(-70),
            ..Advertisement::default()
        }
    }

    fn s(secs: u64) -> Duration {
        Duration::from_secs(secs)
    }

    fn bound() -> Bindings {
        let mut b = Bindings::default();
        b.bind(Position::TruckLf, LF_ID);
        b
    }

    fn lf(a: &Assessment) -> &TyreView {
        &a.tyres[0]
    }

    #[test]
    fn a_wheel_with_no_sensor_and_a_sensor_not_yet_heard() {
        let t = Tracker::default();
        let a = t.assess(s(0), &Bindings::default(), &Limits::default());
        assert_eq!(a.tyres.len(), 8);
        assert_eq!(lf(&a).state, TyreState::NoSensor);
        let a = t.assess(s(0), &bound(), &Limits::default());
        assert_eq!(lf(&a).state, TyreState::Waiting);
        assert!(a.alerts.is_empty());
    }

    #[test]
    fn a_good_reading_is_ok_and_carries_its_age() {
        let mut t = Tracker::default();
        assert_eq!(
            t.ingest(s(10), &frame(LF, 60.0, 20.0)),
            Ingested::Reading {
                sensor_id: LF_ID.into()
            }
        );
        let a = t.assess(s(70), &bound(), &Limits::default());
        let tyre = lf(&a);
        assert_eq!(tyre.state, TyreState::Ok);
        let r = tyre
            .reading
            .as_ref()
            .unwrap_or_else(|| panic!("no reading"));
        assert_eq!(r.age, s(60));
        assert!((r.pressure_kpa / KPA_PER_PSI - 60.0).abs() < 0.5);
        assert!(!r.verified);
        assert!(a.alerts.is_empty());
        assert!(
            a.heard.is_empty(),
            "a bound sensor isn't offered for binding"
        );
    }

    #[test]
    fn stale_keeps_the_last_value_and_raises_only_not_heard() {
        let mut t = Tracker::default();
        t.ingest(s(0), &frame(LF, 30.0, 20.0)); // low
        let a = t.assess(s(15 * 60), &bound(), &Limits::default());
        assert_eq!(lf(&a).state, TyreState::Stale);
        assert!(lf(&a).reading.is_some());
        assert_eq!(a.alerts.len(), 1);
        assert_eq!(a.alerts[0].kind, AlertKind::NotHeard);
        assert_eq!(a.alerts[0].level, Level::Advisory);
        assert_eq!(a.alerts[0].age, s(15 * 60));
    }

    #[test]
    fn low_high_hot_and_battery() {
        let l = Limits::default();
        let mut t = Tracker::default();
        t.ingest(s(0), &frame(LF, 40.0, 20.0));
        let a = t.assess(s(1), &bound(), &l);
        assert_eq!(lf(&a).state, TyreState::Low);
        assert_eq!(a.alerts[0].kind, AlertKind::Low);
        assert_eq!(a.alerts[0].level, Level::Critical);

        t.ingest(s(2), &frame(LF, 80.0, 20.0));
        let a = t.assess(s(3), &bound(), &l);
        assert_eq!(lf(&a).state, TyreState::High);
        assert_eq!(a.alerts[0].level, Level::Advisory);

        t.ingest(s(4), &frame(LF, 60.0, 90.0));
        let a = t.assess(s(5), &bound(), &l);
        assert_eq!(lf(&a).state, TyreState::Hot);
        assert_eq!(a.alerts[0].kind, AlertKind::Hot);

        let mut adv = frame(LF, 60.0, 20.0);
        adv.manufacturer[0].1 = encode_itpms(LF, 60.0 * KPA_PER_PSI, 20.0, 2.4);
        t.ingest(s(6), &adv);
        let a = t.assess(s(7), &bound(), &l);
        assert_eq!(lf(&a).state, TyreState::Ok);
        assert_eq!(a.alerts.len(), 1);
        assert_eq!(a.alerts[0].kind, AlertKind::LowBattery);
    }

    #[test]
    fn a_fast_leak_needs_a_minute_of_falling() {
        let l = Limits::default(); // 2 psi/min
        let mut t = Tracker::default();
        t.ingest(s(0), &frame(LF, 60.0, 20.0));
        t.ingest(s(30), &frame(LF, 58.0, 20.0));
        // 2 psi in 30 s: too short a span to judge.
        assert_eq!(lf(&t.assess(s(30), &bound(), &l)).state, TyreState::Ok);
        t.ingest(s(90), &frame(LF, 55.0, 20.0));
        let a = t.assess(s(90), &bound(), &l);
        assert_eq!(lf(&a).state, TyreState::FastLeak);
        let leak = &a.alerts[0];
        assert_eq!(leak.kind, AlertKind::FastLeak);
        assert!(
            (leak.rate_kpa_per_min / KPA_PER_PSI - 3.33).abs() < 0.4,
            "{}",
            leak.rate_kpa_per_min
        );
    }

    #[test]
    fn a_slow_leak_is_not_fast() {
        let mut t = Tracker::default();
        for (i, psi) in [60.0, 59.5, 59.0, 58.5].into_iter().enumerate() {
            t.ingest(s(i as u64 * 60), &frame(LF, psi, 20.0));
        }
        assert_eq!(
            lf(&t.assess(s(180), &bound(), &Limits::default())).state,
            TyreState::Ok
        );
    }

    #[test]
    fn a_refill_is_not_a_leak() {
        let mut t = Tracker::default();
        t.ingest(s(0), &frame(LF, 40.0, 20.0));
        t.ingest(s(120), &frame(LF, 60.0, 20.0));
        let a = t.assess(s(120), &bound(), &Limits::default());
        assert_eq!(lf(&a).state, TyreState::Ok);
    }

    #[test]
    fn the_unhitched_trailer_is_shown_but_not_alerted() {
        let mut b = Bindings::default();
        let rr = [0x30, 0x5d, 0xbe, 0, 0, 9];
        b.bind(Position::TrailerRr, "30:5D:BE:00:00:09");
        let mut t = Tracker::default();
        t.ingest(s(0), &frame(rr, 20.0, 20.0));
        let a = t.assess(s(1), &b, &Limits::default());
        assert_eq!(a.tyres[7].state, TyreState::Low);
        assert!(a.alerts.is_empty());
        b.trailer_hitched = true;
        assert_eq!(t.assess(s(1), &b, &Limits::default()).alerts.len(), 1);
    }

    #[test]
    fn critical_alerts_come_first() {
        let mut b = bound();
        let rf = [0x30, 0x5d, 0xbe, 0, 0, 2];
        b.bind(Position::TruckRf, "30:5D:BE:00:00:02");
        let mut t = Tracker::default();
        t.ingest(s(0), &frame(LF, 80.0, 20.0)); // high: advisory
        t.ingest(s(0), &frame(rf, 20.0, 20.0)); // low: critical
        let a = t.assess(s(1), &b, &Limits::default());
        assert_eq!(a.alerts[0].kind, AlertKind::Low);
        assert_eq!(a.alerts[1].kind, AlertKind::High);
    }

    #[test]
    fn unbound_sensors_are_offered_then_forgotten() {
        let mut t = Tracker::default();
        let mut near = frame([1, 2, 3, 4, 5, 6], 50.0, 20.0);
        near.rssi = Some(-40);
        t.ingest(s(0), &frame(LF, 60.0, 20.0));
        t.ingest(s(0), &near);
        let a = t.assess(s(1), &Bindings::default(), &Limits::default());
        assert_eq!(a.heard.len(), 2);
        assert_eq!(a.heard[0].sensor_id, "01:02:03:04:05:06", "strongest first");
        assert_eq!(a.heard[1].label.as_deref(), Some("305DBE"));
        t.prune(FORGET_UNBOUND, &bound());
        let a = t.assess(FORGET_UNBOUND, &bound(), &Limits::default());
        assert!(a.heard.is_empty());
        assert!(lf(&a).reading.is_some(), "a bound sensor is kept");
    }

    #[test]
    fn a_sensor_screwed_on_is_offered_first() {
        let mut t = Tracker::default();
        let a = [0x30, 0x5d, 0xbe, 0, 0, 0x0a];
        let b = [0x30, 0x5d, 0xbe, 0, 0, 0x0b];
        let mut near = frame(b, 0.2, 20.0);
        near.rssi = Some(-40);
        t.ingest(s(0), &frame(a, 0.1, 20.0));
        t.ingest(s(0), &near);
        let none = Bindings::default();
        let h = t.assess(s(1), &none, &Limits::default()).heard;
        assert_eq!(h[0].sensor_id, "30:5D:BE:00:00:0B", "strongest first");
        assert!(h.iter().all(|x| x.fitted_age.is_none()));
        // A is screwed onto a 60 psi tyre.
        t.ingest(s(30), &frame(a, 60.0, 20.0));
        let h = t.assess(s(38), &none, &Limits::default()).heard;
        assert_eq!(h[0].sensor_id, "30:5D:BE:00:00:0A");
        assert_eq!(h[0].fitted_age, Some(s(8)));
        // Ten minutes on it's no longer news.
        let later = s(30) + FITTED_RECENTLY;
        t.ingest(later, &frame(a, 60.0, 20.0));
        t.ingest(later, &near);
        let h = t.assess(later, &none, &Limits::default()).heard;
        assert_eq!(h[0].sensor_id, "30:5D:BE:00:00:0B");
    }

    #[test]
    fn verified_positions_say_so() {
        let mut t = Tracker::default();
        t.ingest(s(0), &frame(LF, 60.0, 20.0));
        let l = Limits {
            verified: vec![Position::TruckLf],
            ..Limits::default()
        };
        let a = t.assess(s(1), &bound(), &l);
        assert!(lf(&a).reading.as_ref().is_some_and(|r| r.verified));
    }

    #[test]
    fn unsupported_devices_are_listed() {
        let mut t = Tracker::default();
        let adv = Advertisement {
            address: [0xb0, 0xe9, 0xfe, 0, 0, 1],
            manufacturer: vec![(WOAN_COMPANY, vec![1, 2, 3])],
            ..Advertisement::default()
        };
        assert_eq!(t.ingest(s(0), &adv), Ingested::Unsupported);
        let a = t.assess(s(5), &Bindings::default(), &Limits::default());
        assert_eq!(a.unsupported.len(), 1);
        assert_eq!(a.unsupported[0].address, "B0:E9:FE:00:00:01");
        assert_eq!(a.unsupported[0].age, s(5));
    }
}
