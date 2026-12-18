//! The sensor families. None of them is official: each layout was reverse
//! engineered by the project cited, so every formula here is
//! `IMPORTED_UNVERIFIED` until a gauge check (ADR-0057 decision 7). The
//! test vectors are the frames those projects published.

use crate::KPA_PER_PSI;
use crate::adv::{Advertisement, format_address, uuid16};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub enum Family {
    /// ITPMS (K), "WODHMIEY": company ID 0x00AC
    /// ([tpms_ble#27](https://github.com/bkbilly/tpms_ble/issues/27)).
    ItpmsK,
    /// DJTPMS: a CRC-checked 12-byte payload under any company ID
    /// ([Zen3515/djtpms](https://github.com/Zen3515/djtpms)).
    Djtpms,
    /// The 7-byte "BR" cap sensors (SYTPMS): service UUID 0x27A5 or the
    /// name "BR" ([upiir](https://github.com/upiir/arduino_tpms_tire_pressure),
    /// tpms_ble Type B).
    Br,
}

impl Family {
    pub fn name(self) -> &'static str {
        match self {
            Family::ItpmsK => "ITPMS (K)",
            Family::Djtpms => "DJTPMS",
            Family::Br => "BR",
        }
    }
}

/// One decoded reading.
#[derive(Clone, Debug, PartialEq)]
pub struct Frame {
    pub family: Family,
    /// The sensor's identity: from the payload where the family carries
    /// one (ITPMS: its own address), else the sender's address. A repeater
    /// relaying the frame gives the same ID (ADR-0057 decision 5).
    pub sensor_id: String,
    /// What's printed on the sensor, if known.
    pub label: Option<String>,
    /// Gauge pressure.
    pub pressure_kpa: f64,
    pub temperature_c: Option<f64>,
    pub battery_v: Option<f64>,
}

#[derive(Clone, Debug, PartialEq)]
pub enum Decoded {
    Reading(Frame),
    /// Looks like a tyre sensor whose readings can't be decoded.
    Unsupported {
        family: &'static str,
        detail: String,
    },
    /// A family's frame that failed its checks: wrong length, bad CRC, a
    /// value out of range.
    Rejected {
        family: Family,
        why: String,
    },
    /// Not a tyre sensor this crate knows.
    NotTpms,
}

pub const ITPMS_COMPANY: u16 = 0x00AC;
/// The other chip sold as ITPMS: no readings in its advertisements
/// (tpms_ble#27). Woan Technology's company ID, which SwitchBot devices use
/// too.
pub const WOAN_COMPANY: u16 = 0x0969;
/// ITPMS (K): 3.144 kPa per count, "confirmed via decompiled app source"
/// (tpms_ble#27; F).
pub const ITPMS_KPA_PER_COUNT: f64 = 3.144;
/// DJTPMS: gauge = absolute − 101 kPa (djtpms `const.py`).
pub const DJTPMS_ATMOSPHERE_KPA: f64 = 101.0;
/// "BR": the raw field read as absolute psi × 10, gauge = raw/10 − 14.5
/// (tpms_ble Type B's `- 145`; upiir reads it as gauge, which would be one
/// atmosphere high). Conflicting sources: ADR-0057 decision 7.
pub const BR_ATMOSPHERE_PSI: f64 = 14.5;

/// What a tyre can plausibly read; anything else is a bad frame.
const MAX_KPA: f64 = 1_700.0;
const MIN_C: f64 = -40.0;
const MAX_C: f64 = 125.0;

pub fn decode(adv: &Advertisement) -> Decoded {
    if (adv.has_service(&uuid16(0x27a5)) || adv.name.as_deref() == Some("BR"))
        && let Some(d) = br(adv)
    {
        return d;
    }
    for (company, data) in &adv.manufacturer {
        if *company == ITPMS_COMPANY {
            return itpms(data);
        }
    }
    for (company, data) in &adv.manufacturer {
        if let Some(d) = djtpms(adv, *company, data) {
            return d;
        }
    }
    if adv.manufacturer.iter().any(|(c, _)| *c == WOAN_COMPANY) {
        return Decoded::Unsupported {
            family: "Woan (company 0x0969)",
            detail: "no readings in its advertisements: possibly the ITPMS chip that needs a \
                     connection (not done), or another Woan/SwitchBot device"
                .into(),
        };
    }
    Decoded::NotTpms
}

fn checked(f: Frame) -> Decoded {
    let bad = |why: String| Decoded::Rejected {
        family: f.family,
        why,
    };
    if !(0.0..=MAX_KPA).contains(&f.pressure_kpa) {
        return bad(format!("pressure {:.0} kPa out of range", f.pressure_kpa));
    }
    if let Some(t) = f.temperature_c
        && !(MIN_C..=MAX_C).contains(&t)
    {
        return bad(format!("temperature {t:.0} °C out of range"));
    }
    Decoded::Reading(f)
}

/// ITPMS (K) / "WODHMIEY", 15 bytes after the company ID:
///
/// | Byte | Meaning |
/// |---|---|
/// | 0 | battery: × 0.01 + 1.22 V (tpms_ble; never checked) |
/// | 1 | pressure, counts of 3.144 kPa |
/// | 2 | temperature + 55 °C |
/// | 6 | pressure overflow: 0 or 1 (+256 counts) |
/// | 9–14 | the sensor's address, reversed |
///
/// Bytes 3–5, 7 and 8 aren't understood (the issue's posts disagree on byte
/// 7), so a frame whose byte 6 isn't 0 or 1 is rejected rather than read
/// another way.
fn itpms(data: &[u8]) -> Decoded {
    let family = Family::ItpmsK;
    if data.len() != 15 {
        return Decoded::Rejected {
            family,
            why: format!("{} bytes, not 15", data.len()),
        };
    }
    let overflow = match data[6] {
        0 => 0.0,
        1 => 256.0,
        b => {
            return Decoded::Rejected {
                family,
                why: format!("byte 6 is {b:#04x}, not 0 or 1"),
            };
        }
    };
    let mut address = [0u8; 6];
    for (i, b) in data[9..15].iter().rev().enumerate() {
        address[i] = *b;
    }
    checked(Frame {
        family,
        sensor_id: format_address(&address),
        label: Some(format!(
            "{:02X}{:02X}{:02X}",
            address[0], address[1], address[2]
        )),
        pressure_kpa: (f64::from(data[1]) + overflow) * ITPMS_KPA_PER_COUNT,
        temperature_c: Some(f64::from(data[2]) - 55.0),
        battery_v: Some(f64::from(data[0]) * 0.01 + 1.22),
    })
}

/// The bytes of an ITPMS (K) frame for these values: the simulation and
/// tests. Unknown bytes are the issue's example's.
pub fn encode_itpms(
    address: [u8; 6],
    pressure_kpa: f64,
    temperature_c: f64,
    battery_v: f64,
) -> Vec<u8> {
    let counts = (pressure_kpa / ITPMS_KPA_PER_COUNT)
        .round()
        .clamp(0.0, 511.0) as u16;
    let mut d = vec![
        ((battery_v - 1.22) / 0.01).round().clamp(0.0, 255.0) as u8,
        (counts & 0xff) as u8,
        (temperature_c + 55.0).round().clamp(0.0, 255.0) as u8,
        0x00,
        0x0a,
        0x76,
        u8::from(counts > 255),
        0x96,
        0x28,
    ];
    d.extend(address.iter().rev());
    d
}

/// DJTPMS: the last 12 bytes are battery V × 10, °C (signed), absolute kPa
/// (big-endian), flags, CRC-8 over the company ID's two bytes (either
/// order, as djtpms tries) and the four value bytes. Only a 12-byte payload
/// is tried, so other devices' data rarely passes the CRC by chance; the
/// value checks catch most of the rest.
fn djtpms(adv: &Advertisement, company: u16, data: &[u8]) -> Option<Decoded> {
    if data.len() != 12 {
        return None;
    }
    let [lo, hi] = company.to_le_bytes();
    let pairs = if lo == hi {
        vec![(lo, hi)]
    } else {
        vec![(lo, hi), (hi, lo)]
    };
    let ok = pairs
        .iter()
        .any(|&(a, b)| crc8(&[a, b, data[0], data[1], data[2], data[3]]) == data[5]);
    if !ok {
        return None;
    }
    let battery = f64::from(data[0]) / 10.0;
    if !(1.5..=4.0).contains(&battery) {
        return Some(Decoded::Rejected {
            family: Family::Djtpms,
            why: format!("battery {battery:.1} V out of range"),
        });
    }
    let absolute = f64::from(u16::from_be_bytes([data[2], data[3]]));
    Some(checked(Frame {
        family: Family::Djtpms,
        // djtpms identifies a sensor by its address. One integrator says
        // these sensors change address (F): bench step 1 checks.
        sensor_id: adv.address_string(),
        label: None,
        pressure_kpa: (absolute - DJTPMS_ATMOSPHERE_KPA).max(0.0),
        temperature_c: Some(f64::from(data[1] as i8)),
        battery_v: Some(battery),
    }))
}

/// CRC-8, polynomial 0x2F, initial 0xDF, MSB first, no final XOR (djtpms).
pub fn crc8(bytes: &[u8]) -> u8 {
    let mut crc: u8 = 0xdf;
    for b in bytes {
        crc ^= b;
        for _ in 0..8 {
            crc = if crc & 0x80 != 0 {
                (crc << 1) ^ 0x2f
            } else {
                crc << 1
            };
        }
    }
    crc
}

/// "BR": 7 bytes, of which BlueZ reports the first two as the company ID:
/// status, battery V × 10 (the company ID's high byte), then °C, pressure
/// (big-endian, psi × 10, absolute), and two checksum bytes nobody has
/// worked out, so nothing checks the frame but its values.
fn br(adv: &Advertisement) -> Option<Decoded> {
    let (company, data) = adv.manufacturer.iter().find(|(_, d)| d.len() == 5)?;
    let absolute_psi = f64::from(u16::from_be_bytes([data[1], data[2]])) / 10.0;
    Some(checked(Frame {
        family: Family::Br,
        sensor_id: adv.address_string(),
        label: None,
        pressure_kpa: ((absolute_psi - BR_ATMOSPHERE_PSI) * KPA_PER_PSI).max(0.0),
        temperature_c: Some(f64::from(data[0] as i8)),
        battery_v: Some(f64::from(company >> 8) / 10.0),
    }))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::adv::parse_address;

    fn hex(s: &str) -> Vec<u8> {
        let s: String = s.chars().filter(|c| !c.is_whitespace()).collect();
        (0..s.len())
            .step_by(2)
            .map(|i| u8::from_str_radix(&s[i..i + 2], 16).unwrap_or_default())
            .collect()
    }

    fn adv(address: &str, manufacturer: Vec<(u16, Vec<u8>)>) -> Advertisement {
        Advertisement {
            address: parse_address(address).unwrap_or_default(),
            manufacturer,
            ..Advertisement::default()
        }
    }

    fn reading(d: Decoded) -> Frame {
        match d {
            Decoded::Reading(f) => f,
            other => panic!("not a reading: {other:?}"),
        }
    }

    fn close(a: f64, b: f64) -> bool {
        (a - b).abs() < 0.01
    }

    /// tpms_ble#27, second post: the app showed 1.6 bar and 31 °C.
    #[test]
    fn itpms_issue_frame_matches_the_app() {
        // 0201060303b0fb12ffac00 | be3356000a76009628111111be5d30
        let f = reading(decode(&adv(
            "11:11:11:BE:5D:30",
            vec![(ITPMS_COMPANY, hex("be3356000a76009628111111be5d30"))],
        )));
        assert_eq!(f.family, Family::ItpmsK);
        assert!(close(f.pressure_kpa, 160.344), "{}", f.pressure_kpa);
        assert_eq!(f.temperature_c, Some(31.0));
        assert!(close(f.battery_v.unwrap_or_default(), 3.12));
        assert_eq!(f.sensor_id, "30:5D:BE:11:11:11");
        assert_eq!(f.label.as_deref(), Some("305DBE"));
    }

    /// tpms_ble#27, first post: the app showed 29 °C (no pressure given).
    #[test]
    fn itpms_first_frame_temperature() {
        let f = reading(decode(&adv(
            "AA:BB:CC:DD:EE:FF",
            vec![(ITPMS_COMPANY, hex("c03e54000a17008d28111111be5d30"))],
        )));
        assert_eq!(f.temperature_c, Some(29.0));
        assert!(close(f.pressure_kpa, 62.0 * 3.144));
        // The ID is the payload's, not the sender's: a repeater relaying
        // the frame is the same sensor.
        assert_eq!(f.sensor_id, "30:5D:BE:11:11:11");
    }

    #[test]
    fn itpms_overflow_bit_adds_256_counts() {
        let mut d = hex("be3356000a76009628111111be5d30");
        d[6] = 1;
        let f = reading(decode(&adv("11:11:11:BE:5D:30", vec![(ITPMS_COMPANY, d)])));
        assert!(close(f.pressure_kpa, (51.0 + 256.0) * 3.144));
    }

    #[test]
    fn itpms_bad_frames_are_rejected() {
        let mut d = hex("be3356000a76009628111111be5d30");
        d[6] = 2;
        assert!(matches!(
            decode(&adv("11:11:11:BE:5D:30", vec![(ITPMS_COMPANY, d)])),
            Decoded::Rejected {
                family: Family::ItpmsK,
                ..
            }
        ));
        assert!(matches!(
            decode(&adv(
                "11:11:11:BE:5D:30",
                vec![(ITPMS_COMPANY, hex("be3356"))]
            )),
            Decoded::Rejected { .. }
        ));
    }

    #[test]
    fn itpms_encoding_decodes_back() {
        let address = [0x30, 0x5d, 0xbe, 0x00, 0x00, 0x01];
        for kpa in [0.0, 200.0, 345.0, 1_379.0] {
            let d = encode_itpms(address, kpa, 21.0, 3.0);
            let f = reading(decode(&adv("00:00:00:00:00:00", vec![(ITPMS_COMPANY, d)])));
            assert!(
                (f.pressure_kpa - kpa).abs() <= ITPMS_KPA_PER_COUNT / 2.0,
                "{kpa}"
            );
            assert_eq!(f.temperature_c, Some(21.0));
            assert!(close(f.battery_v.unwrap_or_default(), 3.0));
            assert_eq!(f.sensor_id, "30:5D:BE:00:00:01");
        }
    }

    /// 200 psi, the B-Qtech kit's top, fits the 9-bit field.
    #[test]
    fn itpms_reaches_200_psi() {
        let kpa = 200.0 * KPA_PER_PSI;
        let d = encode_itpms([1, 2, 3, 4, 5, 6], kpa, 20.0, 3.0);
        let f = reading(decode(&adv("01:02:03:04:05:06", vec![(ITPMS_COMPANY, d)])));
        assert!((f.pressure_kpa / KPA_PER_PSI - 200.0).abs() < 0.5);
    }

    /// djtpms `tests/components/djtpms/test_ble.py`, company ID 0.
    #[test]
    fn djtpms_test_vectors() {
        for (payload, v, c, gauge) in [
            ("1F1D014400CB0C3D5E4E8BE6", 3.1, 29.0, 223.0),
            ("1E1E012A004C0C3D5E4E8B8A", 3.0, 30.0, 197.0),
            // The README's example.
            ("1F27015400060C3D5E4E8BE6", 3.1, 39.0, 239.0),
        ] {
            let f = reading(decode(&adv("0C:3D:5E:4E:8B:8A", vec![(0, hex(payload))])));
            assert_eq!(f.family, Family::Djtpms, "{payload}");
            assert!(close(f.battery_v.unwrap_or_default(), v));
            assert_eq!(f.temperature_c, Some(c));
            assert!(
                close(f.pressure_kpa, gauge),
                "{payload}: {}",
                f.pressure_kpa
            );
            assert_eq!(f.sensor_id, "0C:3D:5E:4E:8B:8A");
        }
    }

    #[test]
    fn djtpms_bad_crc_is_not_a_sensor() {
        let mut d = hex("1F1D014400CB0C3D5E4E8BE6");
        d[5] ^= 1;
        assert_eq!(
            decode(&adv("0C:3D:5E:4E:8B:8A", vec![(0, d)])),
            Decoded::NotTpms
        );
    }

    #[test]
    fn djtpms_crc_with_a_company_id_either_order() {
        let mut d = hex("1F1D014400000C3D5E4E8BE6");
        d[5] = crc8(&[0x34, 0x12, d[0], d[1], d[2], d[3]]);
        assert!(matches!(
            decode(&adv("0C:3D:5E:4E:8B:8A", vec![(0x1234, d.clone())])),
            Decoded::Reading(_)
        ));
        d[5] = crc8(&[0x12, 0x34, d[0], d[1], d[2], d[3]]);
        assert!(matches!(
            decode(&adv("0C:3D:5E:4E:8B:8A", vec![(0x1234, d)])),
            Decoded::Reading(_)
        ));
    }

    /// upiir's example `80 1f 1a 00 92 14 74`: BlueZ reports company 0x1f80
    /// and the five bytes after it.
    #[test]
    fn br_upiir_example() {
        let mut a = adv("4A:12:00:00:34:56", vec![(0x1f80, hex("1a00921474"))]);
        a.name = Some("BR".into());
        let f = reading(decode(&a));
        assert_eq!(f.family, Family::Br);
        assert!(close(f.battery_v.unwrap_or_default(), 3.1));
        assert_eq!(f.temperature_c, Some(26.0));
        // 14.6 psi absolute: 0.1 psi gauge, an unmounted sensor.
        assert!(
            close(f.pressure_kpa, 0.1 * KPA_PER_PSI),
            "{}",
            f.pressure_kpa
        );
    }

    /// matthewgream's example `80 1e 18 00 97 a4 92`, by its service UUID.
    #[test]
    fn br_by_service_uuid() {
        let mut a = adv("4A:12:00:00:34:57", vec![(0x1e80, hex("180097a492"))]);
        a.service_uuids = vec![uuid16(0x27a5)];
        let f = reading(decode(&a));
        assert_eq!(f.temperature_c, Some(24.0));
        assert!(close(f.battery_v.unwrap_or_default(), 3.0));
        assert!(close(f.pressure_kpa, 0.6 * KPA_PER_PSI));
    }

    #[test]
    fn woan_chip_is_unsupported_not_decoded() {
        let d = decode(&adv(
            "B0:E9:FE:00:00:01",
            vec![(WOAN_COMPANY, hex("b0e9fe000001"))],
        ));
        assert!(matches!(d, Decoded::Unsupported { .. }));
    }

    #[test]
    fn other_devices_are_not_tpms() {
        assert_eq!(
            decode(&adv("00:11:22:33:44:55", vec![(0x004c, hex("0215aabb"))])),
            Decoded::NotTpms
        );
        assert_eq!(decode(&Advertisement::default()), Decoded::NotTpms);
    }

    #[test]
    fn crc8_matches_the_readme() {
        assert_eq!(crc8(&[0x00, 0x00, 0x1f, 0x27, 0x01, 0x54]), 0x06);
    }
}
