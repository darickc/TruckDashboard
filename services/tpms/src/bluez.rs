//! BlueZ over the system D-Bus with zbus (ADR-0057 decisions 2–4): LE
//! discovery on one adapter with `DuplicateData`, so BlueZ raises
//! PropertiesChanged for ManufacturerData and ServiceData on every
//! advertisement. Nothing here pairs, connects or writes to a device.
//!
//! `[SIM]` only so far: no sensor has been heard through it. The D-Bus
//! value conversion is unit-tested; the session needs a Pi.

use std::collections::{BTreeMap, HashMap};
use std::time::Duration;

use tokio::sync::{mpsc, watch};
use tokio_stream::StreamExt;
use tpms_core::Advertisement;
use tpms_core::adv::parse_address;
use zbus::zvariant::{OwnedObjectPath, OwnedValue, Value as Z};
use zbus::{Connection, MatchRule, MessageStream, Proxy, fdo};

use crate::Radio;

const BLUEZ: &str = "org.bluez";
const DEVICE: &str = "org.bluez.Device1";

fn err(e: impl std::fmt::Display) -> String {
    e.to_string()
}

/// What BlueZ has said about one device, kept so a PropertiesChanged that
/// carries only ManufacturerData still has the address and name.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct DeviceProps {
    pub adv: Advertisement,
}

impl DeviceProps {
    /// Takes one Device1 property. Returns true if it was advertisement
    /// data (a new frame).
    pub fn update(&mut self, key: &str, v: &Z<'_>) -> bool {
        let v = unwrap(v);
        match key {
            "Address" => {
                if let Z::Str(s) = v
                    && let Some(a) = parse_address(s.as_str())
                {
                    self.adv.address = a;
                }
                false
            }
            "Name" => {
                if let Z::Str(s) = v {
                    self.adv.name = Some(s.as_str().to_string());
                }
                false
            }
            "RSSI" => {
                if let Z::I16(n) = v {
                    self.adv.rssi = Some(*n);
                }
                false
            }
            "UUIDs" => {
                if let Z::Array(a) = v {
                    self.adv.service_uuids = a
                        .iter()
                        .filter_map(|x| match unwrap(x) {
                            Z::Str(s) => Some(s.as_str().to_lowercase()),
                            _ => None,
                        })
                        .collect();
                }
                false
            }
            "ManufacturerData" => {
                if let Z::Dict(d) = v {
                    self.adv.manufacturer = d
                        .iter()
                        .filter_map(|(k, v)| match (unwrap(k), bytes(v)) {
                            (Z::U16(c), Some(b)) => Some((*c, b)),
                            _ => None,
                        })
                        .collect();
                }
                true
            }
            "ServiceData" => {
                if let Z::Dict(d) = v {
                    self.adv.service_data = d
                        .iter()
                        .filter_map(|(k, v)| match (unwrap(k), bytes(v)) {
                            (Z::Str(u), Some(b)) => Some((u.as_str().to_lowercase(), b)),
                            _ => None,
                        })
                        .collect();
                }
                true
            }
            _ => false,
        }
    }
}

fn unwrap<'a>(v: &'a Z<'a>) -> &'a Z<'a> {
    match v {
        Z::Value(inner) => unwrap(inner),
        other => other,
    }
}

fn bytes(v: &Z<'_>) -> Option<Vec<u8>> {
    match unwrap(v) {
        Z::Array(a) => a
            .iter()
            .map(|x| match unwrap(x) {
                Z::U8(b) => Some(*b),
                _ => None,
            })
            .collect(),
        _ => None,
    }
}

/// Listens on `adapter` ("hci1") until the process ends, starting again 5 s
/// after each failure (BlueZ restarted, the adapter unplugged).
pub async fn run(adapter: String, tx: mpsc::Sender<Advertisement>, radio: watch::Sender<Radio>) {
    loop {
        let e = session(&adapter, &tx, &radio)
            .await
            .err()
            .unwrap_or_default();
        if tx.is_closed() {
            return;
        }
        eprintln!("[tpms] BlueZ ({adapter}): {e}; trying again in 5 s");
        radio.send_replace(Radio::unavailable(format!(
            "Bluetooth {adapter} unavailable: {e}"
        )));
        tokio::time::sleep(Duration::from_secs(5)).await;
    }
}

async fn session(
    adapter: &str,
    tx: &mpsc::Sender<Advertisement>,
    radio: &watch::Sender<Radio>,
) -> Result<(), String> {
    let conn = Connection::system()
        .await
        .map_err(|e| format!("no system D-Bus ({e})"))?;
    let path = format!("/org/bluez/{adapter}");
    let a = Proxy::new(&conn, BLUEZ, path.as_str(), "org.bluez.Adapter1")
        .await
        .map_err(err)?;
    let powered: bool = a
        .get_property("Powered")
        .await
        .map_err(|e| format!("no adapter {adapter} ({e})"))?;
    if !powered {
        a.set_property("Powered", true)
            .await
            .map_err(|e| format!("can't power {adapter} on ({e})"))?;
    }

    // Listen before discovery starts, so the first frames aren't missed.
    let props_rule = MatchRule::builder()
        .msg_type(zbus::message::Type::Signal)
        .interface("org.freedesktop.DBus.Properties")
        .map_err(err)?
        .member("PropertiesChanged")
        .map_err(err)?
        .path_namespace(path.as_str())
        .map_err(err)?
        .build();
    let om_rule = MatchRule::builder()
        .msg_type(zbus::message::Type::Signal)
        .interface("org.freedesktop.DBus.ObjectManager")
        .map_err(err)?
        .build();
    let mut props = MessageStream::for_match_rule(props_rule, &conn, Some(256))
        .await
        .map_err(err)?;
    let mut om = MessageStream::for_match_rule(om_rule, &conn, Some(64))
        .await
        .map_err(err)?;
    let dbus = fdo::DBusProxy::new(&conn).await.map_err(err)?;
    let mut owner = dbus
        .receive_name_owner_changed_with_args(&[(0, BLUEZ)])
        .await
        .map_err(err)?;

    let mut filter: HashMap<&str, Z<'_>> = HashMap::new();
    filter.insert("Transport", Z::from("le"));
    filter.insert("DuplicateData", Z::from(true));
    a.call_method("SetDiscoveryFilter", &(filter,))
        .await
        .map_err(|e| format!("SetDiscoveryFilter: {e}"))?;
    a.call_method("StartDiscovery", &())
        .await
        .map_err(|e| format!("StartDiscovery: {e}"))?;
    eprintln!("[tpms] listening on {adapter} (LE discovery)");
    radio.send_replace(Radio::listening());

    let mut devices: BTreeMap<String, DeviceProps> = BTreeMap::new();
    let prefix = format!("{path}/");
    let objects = fdo::ObjectManagerProxy::builder(&conn)
        .destination(BLUEZ)
        .map_err(err)?
        .path("/")
        .map_err(err)?
        .build()
        .await
        .map_err(err)?
        .get_managed_objects()
        .await
        .map_err(err)?;
    for (p, ifaces) in objects {
        if let Some(d) = ifaces.get(DEVICE)
            && p.as_str().starts_with(&prefix)
        {
            let mut dev = DeviceProps::default();
            for (k, v) in d {
                dev.update(k, v);
            }
            devices.insert(p.as_str().to_string(), dev);
        }
    }

    let mut check = tokio::time::interval(Duration::from_secs(30));
    loop {
        tokio::select! {
            m = props.next() => {
                let m = m.ok_or("the D-Bus connection closed")?.map_err(err)?;
                let Some(p) = m.header().path().map(|p| p.as_str().to_string()) else { continue };
                if !p.starts_with(&prefix) { continue }
                let Ok((iface, changed, _)) =
                    m.body().deserialize::<(String, HashMap<String, OwnedValue>, Vec<String>)>()
                else { continue };
                if iface != DEVICE { continue }
                let dev = devices.entry(p).or_default();
                let mut frame = false;
                for (k, v) in &changed {
                    frame |= dev.update(k, v);
                }
                if frame && tx.send(dev.adv.clone()).await.is_err() {
                    return Ok(());
                }
            }
            m = om.next() => {
                let m = m.ok_or("the D-Bus connection closed")?.map_err(err)?;
                match m.header().member().map(|n| n.as_str().to_string()).as_deref() {
                    Some("InterfacesAdded") => {
                        let Ok((p, ifaces)) = m
                            .body()
                            .deserialize::<(OwnedObjectPath, HashMap<String, HashMap<String, OwnedValue>>)>()
                        else { continue };
                        let Some(d) = ifaces.get(DEVICE) else { continue };
                        if !p.as_str().starts_with(&prefix) { continue }
                        let mut dev = DeviceProps::default();
                        let mut frame = false;
                        for (k, v) in d {
                            frame |= dev.update(k, v);
                        }
                        if frame && tx.send(dev.adv.clone()).await.is_err() {
                            return Ok(());
                        }
                        devices.insert(p.as_str().to_string(), dev);
                    }
                    Some("InterfacesRemoved") => {
                        if let Ok((p, _)) = m.body().deserialize::<(OwnedObjectPath, Vec<String>)>() {
                            devices.remove(p.as_str());
                        }
                    }
                    _ => {}
                }
            }
            _ = owner.next() => {
                return Err("bluetoothd restarted".into());
            }
            _ = check.tick() => {
                // Discovery belongs to this connection; if it stopped (the
                // adapter was reset), start it again.
                let on: bool = a.get_property("Discovering").await.map_err(err)?;
                if !on {
                    a.call_method("StartDiscovery", &())
                        .await
                        .map_err(|e| format!("StartDiscovery again: {e}"))?;
                    eprintln!("[tpms] discovery had stopped on {adapter}; started again");
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use zbus::zvariant::{Array, Dict, Signature};

    fn byte_array(b: &[u8]) -> Z<'static> {
        let mut a = Array::new(&Signature::U8);
        for x in b {
            let _ = a.append(Z::U8(*x));
        }
        Z::Value(Box::new(Z::Array(a)))
    }

    #[test]
    fn manufacturer_data_as_bluez_sends_it() {
        let mut d = Dict::new(&Signature::U16, &Signature::Variant);
        let _ = d.append(Z::U16(0x00ac), byte_array(&[1, 2, 3]));
        let mut dev = DeviceProps::default();
        assert!(dev.update("ManufacturerData", &Z::Dict(d)));
        assert_eq!(dev.adv.manufacturer, vec![(0x00ac, vec![1, 2, 3])]);
    }

    #[test]
    fn address_name_rssi_and_uuids() {
        let mut dev = DeviceProps::default();
        assert!(!dev.update("Address", &Z::from("30:5D:BE:11:11:11")));
        assert!(!dev.update("Name", &Z::from("BR")));
        assert!(!dev.update("RSSI", &Z::I16(-71)));
        let mut uuids = Array::new(&Signature::Str);
        let _ = uuids.append(Z::from("000027A5-0000-1000-8000-00805F9B34FB"));
        assert!(!dev.update("UUIDs", &Z::Array(uuids)));
        assert_eq!(dev.adv.address, [0x30, 0x5d, 0xbe, 0x11, 0x11, 0x11]);
        assert_eq!(dev.adv.name.as_deref(), Some("BR"));
        assert_eq!(dev.adv.rssi, Some(-71));
        assert!(dev.adv.has_service("000027a5-0000-1000-8000-00805f9b34fb"));
    }

    #[test]
    fn service_data_counts_as_a_frame() {
        let mut d = Dict::new(&Signature::Str, &Signature::Variant);
        let _ = d.append(
            Z::from("0000FD3D-0000-1000-8000-00805F9B34FB"),
            byte_array(&[9]),
        );
        let mut dev = DeviceProps::default();
        assert!(dev.update("ServiceData", &Z::Dict(d)));
        assert_eq!(
            dev.adv.service_data,
            vec![("0000fd3d-0000-1000-8000-00805f9b34fb".to_string(), vec![9])]
        );
    }
}
