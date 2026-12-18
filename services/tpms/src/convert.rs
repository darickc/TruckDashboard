//! crates/tpms's assessment as the API's messages.

use std::time::Duration;

use f250_proto::tpms::v1 as pb;
use tpms_core::tracker::{AlertKind, Assessment, Level, ReadingView, TyreState};
use tpms_core::{Bindings, Position};

use crate::Radio;

pub fn position(p: Position) -> pb::Position {
    match p {
        Position::TruckLf => pb::Position::TruckLf,
        Position::TruckRf => pb::Position::TruckRf,
        Position::TruckLr => pb::Position::TruckLr,
        Position::TruckRr => pb::Position::TruckRr,
        Position::TruckSpare => pb::Position::TruckSpare,
        Position::TrailerFl => pb::Position::TrailerFl,
        Position::TrailerFr => pb::Position::TrailerFr,
        Position::TrailerRl => pb::Position::TrailerRl,
        Position::TrailerRr => pb::Position::TrailerRr,
    }
}

pub fn from_pb(p: pb::Position) -> Option<Position> {
    Position::ALL.into_iter().find(|&q| position(q) == p)
}

fn ms(d: Duration) -> u64 {
    u64::try_from(d.as_millis()).unwrap_or(u64::MAX)
}

fn reading(r: &ReadingView) -> pb::Reading {
    pb::Reading {
        pressure_kpa: r.pressure_kpa,
        temperature_c: r.temperature_c,
        battery_v: r.battery_v,
        age_ms: ms(r.age),
        rssi_dbm: r.rssi.map_or(0, i32::from),
        family: r.family.name().to_string(),
        provenance: if r.verified {
            pb::Provenance::VerifiedOnTruck
        } else {
            pb::Provenance::ImportedUnverified
        } as i32,
    }
}

fn state(s: TyreState) -> pb::TyreState {
    match s {
        TyreState::NoSensor => pb::TyreState::NoSensor,
        TyreState::Waiting => pb::TyreState::Waiting,
        TyreState::Ok => pb::TyreState::Ok,
        TyreState::Low => pb::TyreState::Low,
        TyreState::High => pb::TyreState::High,
        TyreState::Hot => pb::TyreState::Hot,
        TyreState::FastLeak => pb::TyreState::FastLeak,
        TyreState::Stale => pb::TyreState::Stale,
    }
}

fn kind(k: AlertKind) -> pb::AlertKind {
    match k {
        AlertKind::Low => pb::AlertKind::Low,
        AlertKind::High => pb::AlertKind::High,
        AlertKind::Hot => pb::AlertKind::Hot,
        AlertKind::FastLeak => pb::AlertKind::FastLeak,
        AlertKind::NotHeard => pb::AlertKind::NotHeard,
        AlertKind::LowBattery => pb::AlertKind::LowBattery,
    }
}

pub fn status(
    a: &Assessment,
    b: &Bindings,
    radio: &Radio,
    simulated: bool,
    adapter: &str,
    example_limits: bool,
) -> pb::TpmsStatus {
    pb::TpmsStatus {
        available: radio.available,
        detail: radio.detail.clone(),
        simulated,
        adapter: adapter.to_string(),
        trailer_hitched: b.trailer_hitched,
        tyres: a
            .tyres
            .iter()
            .map(|t| pb::Tyre {
                position: position(t.position) as i32,
                sensor_id: t.sensor_id.clone().unwrap_or_default(),
                reading: t.reading.as_ref().map(reading),
                state: state(t.state) as i32,
                target_kpa: t.target_kpa,
                low_kpa: t.low_kpa,
                high_kpa: t.high_kpa,
            })
            .collect(),
        heard: a
            .heard
            .iter()
            .map(|h| pb::HeardSensor {
                sensor_id: h.sensor_id.clone(),
                label: h.label.clone().unwrap_or_default(),
                reading: Some(reading(&h.reading)),
            })
            .collect(),
        unsupported: a
            .unsupported
            .iter()
            .map(|u| pb::UnsupportedSensor {
                address: u.address.clone(),
                family: u.family.to_string(),
                detail: u.detail.clone(),
                age_ms: ms(u.age),
            })
            .collect(),
        alerts: a
            .alerts
            .iter()
            .map(|x| pb::Alert {
                level: match x.level {
                    Level::Advisory => pb::AlertLevel::Advisory,
                    Level::Critical => pb::AlertLevel::Critical,
                } as i32,
                kind: kind(x.kind) as i32,
                position: position(x.position) as i32,
                pressure_kpa: x.pressure_kpa,
                target_kpa: x.target_kpa,
                temperature_c: x.temperature_c,
                age_ms: ms(x.age),
                rate_kpa_per_min: x.rate_kpa_per_min,
                battery_v: x.battery_v,
            })
            .collect(),
        example_limits,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn positions_round_trip() {
        for p in Position::ALL {
            assert_eq!(from_pb(position(p)), Some(p));
        }
        assert_eq!(from_pb(pb::Position::Unspecified), None);
    }
}
