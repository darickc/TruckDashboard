//! Made-up sensors for the Mac and the browser (`--simulate`), fed through
//! the same decoder as the radio's: ITPMS (K) frames for the truck's four
//! wheels and the trailer's four, one sensor on no wheel that is screwed on
//! after 20 s, and one device of
//! the undecoded 0x0969 chip. Each sensor sends every few seconds (real
//! ITPMS sensors: about every 5.5 minutes when steady, tpms_ble#27).

use std::time::Duration;

use tokio::sync::mpsc;
use tpms_core::decode::{ITPMS_COMPANY, WOAN_COMPANY, encode_itpms};
use tpms_core::{Advertisement, Bindings, KPA_PER_PSI, Position};

pub const SCENARIOS: [&str; 4] = ["normal", "slow_leak", "fast_leak", "quiet_sensor"];

/// How often each simulated sensor sends.
pub const PERIOD: Duration = Duration::from_secs(4);

/// One simulated sensor.
#[derive(Clone, Copy, Debug)]
pub struct SimSensor {
    pub address: [u8; 6],
    pub wheel: Option<Position>,
    pub psi: f64,
    pub rssi: i16,
}

pub fn sensors() -> Vec<SimSensor> {
    let s = |n: u8, wheel, psi, rssi| SimSensor {
        address: [0x30, 0x5d, 0xbe, 0x00, 0x00, n],
        wheel,
        psi,
        rssi,
    };
    vec![
        s(1, Some(Position::TruckLf), 60.0, -58),
        s(2, Some(Position::TruckRf), 61.0, -60),
        s(3, Some(Position::TruckLr), 59.5, -63),
        s(4, Some(Position::TruckRr), 60.5, -64),
        s(5, Some(Position::TrailerFl), 50.0, -78),
        s(6, Some(Position::TrailerFr), 49.5, -80),
        s(7, Some(Position::TrailerRl), 50.5, -83),
        s(8, Some(Position::TrailerRr), 50.0, -84),
        // Off a tyre for 20 s, then screwed onto one: "just fitted".
        s(9, None, 60.0, -66),
    ]
}

/// The bindings a simulation starts with when none are saved: every
/// simulated sensor on its wheel, the trailer hitched.
pub fn bindings() -> Bindings {
    let mut b = Bindings {
        trailer_hitched: true,
        ..Bindings::default()
    };
    for s in sensors() {
        if let Some(p) = s.wheel {
            b.bind(p, &tpms_core::adv::format_address(&s.address));
        }
    }
    b
}

/// A sensor's pressure at `t` in a scenario; None: silent.
pub fn psi_at(scenario: &str, s: &SimSensor, t: Duration) -> Option<f64> {
    let min = t.as_secs_f64() / 60.0;
    match (scenario, s.wheel) {
        // 1 psi a minute: under the fast-leak limit, low after ~13 minutes.
        ("slow_leak", Some(Position::TrailerRr)) => Some((s.psi - min).max(0.0)),
        // 4 psi a minute after 30 s.
        ("fast_leak", Some(Position::TruckRr)) => {
            Some((s.psi - 4.0 * (min - 0.5).max(0.0)).max(0.0))
        }
        // Goes quiet after a minute, so its age grows and it goes stale.
        ("quiet_sensor", Some(Position::TrailerFl)) if t > Duration::from_secs(60) => None,
        (_, None) if t < Duration::from_secs(20) => Some(0.2),
        _ => Some(s.psi),
    }
}

pub fn frame(s: &SimSensor, psi: f64, t: Duration) -> Advertisement {
    // Tyres warm up over the first ten minutes.
    let warm = (t.as_secs_f64() / 600.0).min(1.0) * 12.0;
    Advertisement {
        address: s.address,
        manufacturer: vec![(
            ITPMS_COMPANY,
            encode_itpms(s.address, psi * KPA_PER_PSI, 18.0 + warm, 3.0),
        )],
        rssi: Some(s.rssi),
        ..Advertisement::default()
    }
}

fn woan() -> Advertisement {
    Advertisement {
        address: [0xb0, 0xe9, 0xfe, 0x12, 0x34, 0x56],
        manufacturer: vec![(WOAN_COMPANY, vec![0xb0, 0xe9, 0xfe, 0x12, 0x34, 0x56, 0x01])],
        rssi: Some(-90),
        ..Advertisement::default()
    }
}

/// Sends the scenario's frames until the receiver goes.
pub async fn run(scenario: String, tx: mpsc::Sender<Advertisement>) {
    let start = tokio::time::Instant::now();
    let all = sensors();
    let step = PERIOD / u32::try_from(all.len() + 1).unwrap_or(1);
    loop {
        for s in &all {
            let t = start.elapsed();
            if let Some(psi) = psi_at(&scenario, s, t)
                && tx.send(frame(s, psi, t)).await.is_err()
            {
                return;
            }
            tokio::time::sleep(step).await;
        }
        if tx.send(woan()).await.is_err() {
            return;
        }
        tokio::time::sleep(step).await;
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use tpms_core::decode::{Decoded, decode};

    #[test]
    fn frames_decode_to_their_wheels_sensor() {
        let b = bindings();
        for s in sensors() {
            let Decoded::Reading(f) = decode(&frame(&s, s.psi, Duration::ZERO)) else {
                panic!("not decoded");
            };
            assert_eq!(b.position_of(&f.sensor_id), s.wheel);
            assert!((f.pressure_kpa / KPA_PER_PSI - s.psi).abs() < 0.3);
        }
    }

    #[test]
    fn scenarios_change_one_wheel() {
        let all = sensors();
        let rr = all
            .iter()
            .find(|s| s.wheel == Some(Position::TruckRr))
            .copied();
        let rr = rr.unwrap_or_else(|| panic!("no RR"));
        let t = Duration::from_secs(90);
        assert_eq!(psi_at("normal", &rr, t), Some(rr.psi));
        assert!(psi_at("fast_leak", &rr, t).is_some_and(|p| (rr.psi - p - 4.0).abs() < 0.01));
        let fl = all
            .iter()
            .find(|s| s.wheel == Some(Position::TrailerFl))
            .copied();
        let fl = fl.unwrap_or_else(|| panic!("no FL"));
        assert_eq!(psi_at("quiet_sensor", &fl, t), None);
    }
}
