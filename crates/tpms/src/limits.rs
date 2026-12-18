//! Wheel positions, which sensor is on which, and the limits. The built-in
//! limits are examples, not this truck's placard (rule 10, ADR-0057
//! decision 9): the owner's own go in a limits file.

use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

use crate::KPA_PER_PSI;

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Position {
    TruckLf,
    TruckRf,
    TruckLr,
    TruckRr,
    /// The trailer's front axle, left.
    TrailerFl,
    TrailerFr,
    /// The trailer's rear axle, left.
    TrailerRl,
    TrailerRr,
}

impl Position {
    pub const ALL: [Position; 8] = [
        Position::TruckLf,
        Position::TruckRf,
        Position::TruckLr,
        Position::TruckRr,
        Position::TrailerFl,
        Position::TrailerFr,
        Position::TrailerRl,
        Position::TrailerRr,
    ];

    pub fn is_trailer(self) -> bool {
        matches!(
            self,
            Position::TrailerFl | Position::TrailerFr | Position::TrailerRl | Position::TrailerRr
        )
    }

    pub fn name(self) -> &'static str {
        match self {
            Position::TruckLf => "Left front",
            Position::TruckRf => "Right front",
            Position::TruckLr => "Left rear",
            Position::TruckRr => "Right rear",
            Position::TrailerFl => "Trailer left front",
            Position::TrailerFr => "Trailer right front",
            Position::TrailerRl => "Trailer left rear",
            Position::TrailerRr => "Trailer right rear",
        }
    }
}

/// One axle's cold target.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Target {
    pub target_psi: f64,
}

/// The limits file (JSON). Every field is optional; a missing one takes the
/// example. Pressures in psi, as the placard and the sidewalls give them.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Limits {
    pub truck_front: Target,
    pub truck_rear: Target,
    pub trailer: Target,
    /// Low: this fraction under the target. Example 0.25: the FMVSS 138
    /// warning point.
    pub low_below_target: f64,
    /// High: this fraction over the target. Example 0.20.
    pub high_above_target: f64,
    /// Example 85 °C.
    pub hot_c: f64,
    /// A fall at least this fast, over at least a minute. Example 2.
    pub fast_leak_psi_per_min: f64,
    /// Example 2.6 V (where tpms_ble's battery curve reaches 0 %).
    pub low_battery_v: f64,
    /// Not heard for this long: stale. Example 15: ITPMS sensors report
    /// every 5.5 minutes when the pressure is steady (tpms_ble#27, F).
    pub stale_after_min: f64,
    /// Positions whose reading a gauge has checked, each with a
    /// VERIFICATION_LOG entry: shown as VERIFIED_ON_TRUCK.
    pub verified: Vec<Position>,
}

impl Default for Limits {
    /// The examples. Round numbers, not this truck's or trailer's placard.
    fn default() -> Self {
        Limits {
            truck_front: Target { target_psi: 60.0 },
            truck_rear: Target { target_psi: 60.0 },
            trailer: Target { target_psi: 50.0 },
            low_below_target: 0.25,
            high_above_target: 0.20,
            hot_c: 85.0,
            fast_leak_psi_per_min: 2.0,
            low_battery_v: 2.6,
            stale_after_min: 15.0,
            verified: Vec::new(),
        }
    }
}

impl Limits {
    pub fn from_json(text: &str) -> Result<Limits, String> {
        let l: Limits = serde_json::from_str(text).map_err(|e| e.to_string())?;
        l.check()?;
        Ok(l)
    }

    /// Whether the file sets every axle's target (truck front, truck rear,
    /// trailer). Only then are the limits the owner's; a file that changes
    /// only the stale time, or one axle, still leaves example targets, and
    /// the screen keeps saying "Example limits" (rule 10).
    pub fn sets_every_target(text: &str) -> bool {
        serde_json::from_str::<serde_json::Value>(text)
            .ok()
            .and_then(|v| {
                v.as_object().map(|o| {
                    ["truck_front", "truck_rear", "trailer"]
                        .iter()
                        .all(|k| o.contains_key(*k))
                })
            })
            .unwrap_or(false)
    }

    fn check(&self) -> Result<(), String> {
        for (name, t) in [
            ("truck_front", self.truck_front),
            ("truck_rear", self.truck_rear),
            ("trailer", self.trailer),
        ] {
            if !(1.0..=200.0).contains(&t.target_psi) {
                return Err(format!("{name}.target_psi must be 1–200"));
            }
        }
        if !(0.0..1.0).contains(&self.low_below_target)
            || !(0.0..=2.0).contains(&self.high_above_target)
        {
            return Err("low_below_target must be 0–1 and high_above_target 0–2".into());
        }
        if self.stale_after_min <= 0.0 || self.fast_leak_psi_per_min <= 0.0 {
            return Err("stale_after_min and fast_leak_psi_per_min must be above 0".into());
        }
        Ok(())
    }

    pub fn target_kpa(&self, p: Position) -> f64 {
        let t = match p {
            Position::TruckLf | Position::TruckRf => self.truck_front,
            Position::TruckLr | Position::TruckRr => self.truck_rear,
            _ => self.trailer,
        };
        t.target_psi * KPA_PER_PSI
    }

    pub fn low_kpa(&self, p: Position) -> f64 {
        self.target_kpa(p) * (1.0 - self.low_below_target)
    }

    pub fn high_kpa(&self, p: Position) -> f64 {
        self.target_kpa(p) * (1.0 + self.high_above_target)
    }

    pub fn fast_leak_kpa_per_min(&self) -> f64 {
        self.fast_leak_psi_per_min * KPA_PER_PSI
    }

    pub fn stale_after(&self) -> std::time::Duration {
        std::time::Duration::from_secs_f64(self.stale_after_min * 60.0)
    }
}

/// Which sensor is on which wheel, and whether the trailer is hitched. The
/// service saves it (JSON) and the dashboard changes it.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Bindings {
    pub wheels: BTreeMap<Position, String>,
    pub trailer_hitched: bool,
}

impl Bindings {
    pub fn from_json(text: &str) -> Result<Bindings, String> {
        serde_json::from_str(text).map_err(|e| e.to_string())
    }

    pub fn to_json(&self) -> String {
        serde_json::to_string_pretty(self).unwrap_or_default()
    }

    pub fn sensor(&self, p: Position) -> Option<&str> {
        self.wheels.get(&p).map(String::as_str)
    }

    pub fn position_of(&self, sensor: &str) -> Option<Position> {
        self.wheels
            .iter()
            .find(|(_, s)| s.eq_ignore_ascii_case(sensor))
            .map(|(p, _)| *p)
    }

    /// Puts `sensor` on `p`, moving it off any other wheel; an empty
    /// `sensor` clears the wheel.
    pub fn bind(&mut self, p: Position, sensor: &str) {
        let sensor = sensor.trim();
        if sensor.is_empty() {
            self.wheels.remove(&p);
            return;
        }
        self.wheels.retain(|_, s| !s.eq_ignore_ascii_case(sensor));
        self.wheels.insert(p, sensor.to_uppercase());
    }

    /// The positions shown and alerted on.
    pub fn monitored(&self, p: Position) -> bool {
        !p.is_trailer() || self.trailer_hitched
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_partial_limits_file_keeps_the_examples() {
        let l = Limits::from_json(r#"{"trailer": {"target_psi": 65}, "verified": ["truck_lf"]}"#)
            .unwrap_or_default();
        assert!((l.target_kpa(Position::TrailerRr) - 65.0 * KPA_PER_PSI).abs() < 1e-9);
        assert!((l.target_kpa(Position::TruckLf) - 60.0 * KPA_PER_PSI).abs() < 1e-9);
        assert_eq!(l.verified, vec![Position::TruckLf]);
        assert!((l.low_kpa(Position::TruckLf) - 45.0 * KPA_PER_PSI).abs() < 1e-6);
        assert!((l.high_kpa(Position::TruckLf) - 72.0 * KPA_PER_PSI).abs() < 1e-6);
    }

    #[test]
    fn limits_are_examples_until_every_target_is_set() {
        assert!(!Limits::sets_every_target(r#"{"stale_after_min": 2}"#));
        assert!(!Limits::sets_every_target(
            r#"{"trailer": {"target_psi": 65}}"#
        ));
        assert!(Limits::sets_every_target(
            r#"{"truck_front": {"target_psi": 60}, "truck_rear": {"target_psi": 70}, "trailer": {"target_psi": 65}}"#
        ));
        assert!(!Limits::sets_every_target("not json"));
    }

    #[test]
    fn bad_limits_files_are_refused() {
        assert!(Limits::from_json(r#"{"trailer": {"target_psi": 900}}"#).is_err());
        assert!(Limits::from_json(r#"{"low_below_target": 1.5}"#).is_err());
        assert!(Limits::from_json(r#"{"typo": 1}"#).is_err());
        assert!(Limits::from_json("not json").is_err());
    }

    #[test]
    fn binding_moves_a_sensor_and_clears_a_wheel() {
        let mut b = Bindings::default();
        b.bind(Position::TruckLf, "30:5d:be:11:11:11");
        assert_eq!(b.sensor(Position::TruckLf), Some("30:5D:BE:11:11:11"));
        b.bind(Position::TruckRf, "30:5D:BE:11:11:11");
        assert_eq!(b.sensor(Position::TruckLf), None);
        assert_eq!(b.position_of("30:5d:be:11:11:11"), Some(Position::TruckRf));
        b.bind(Position::TruckRf, "");
        assert!(b.wheels.is_empty());
    }

    #[test]
    fn bindings_round_trip_through_json() {
        let mut b = Bindings {
            trailer_hitched: true,
            ..Bindings::default()
        };
        b.bind(Position::TrailerRl, "AA:BB:CC:DD:EE:FF");
        assert_eq!(Bindings::from_json(&b.to_json()), Ok(b));
    }

    #[test]
    fn the_trailer_is_monitored_only_when_hitched() {
        let mut b = Bindings::default();
        assert!(b.monitored(Position::TruckRr));
        assert!(!b.monitored(Position::TrailerFl));
        b.trailer_hitched = true;
        assert!(b.monitored(Position::TrailerFl));
    }
}
