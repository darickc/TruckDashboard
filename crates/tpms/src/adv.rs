//! One advertisement, as BlueZ reports a device's properties after it.

/// What the decoders look at. BlueZ splits manufacturer data into a
/// company ID (the first two bytes, little-endian) and the rest.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Advertisement {
    /// The sender's Bluetooth address, most significant byte first (as
    /// written "30:5D:BE:11:11:11").
    pub address: [u8; 6],
    pub name: Option<String>,
    /// Company ID and the bytes after it.
    pub manufacturer: Vec<(u16, Vec<u8>)>,
    /// Advertised service UUIDs, 128-bit, lower case.
    pub service_uuids: Vec<String>,
    /// Service data by 128-bit UUID, lower case.
    pub service_data: Vec<(String, Vec<u8>)>,
    /// dBm, if BlueZ gave one.
    pub rssi: Option<i16>,
}

impl Advertisement {
    pub fn address_string(&self) -> String {
        format_address(&self.address)
    }

    pub fn has_service(&self, uuid: &str) -> bool {
        self.service_uuids
            .iter()
            .any(|u| u.eq_ignore_ascii_case(uuid))
    }
}

/// "30:5D:BE:11:11:11".
pub fn format_address(a: &[u8; 6]) -> String {
    a.iter()
        .map(|b| format!("{b:02X}"))
        .collect::<Vec<_>>()
        .join(":")
}

/// Reads "30:5D:BE:11:11:11" (either case).
pub fn parse_address(s: &str) -> Option<[u8; 6]> {
    let mut out = [0u8; 6];
    let mut parts = s.split(':');
    for b in &mut out {
        *b = u8::from_str_radix(parts.next()?, 16).ok()?;
    }
    parts.next().is_none().then_some(out)
}

/// A 16-bit UUID in the Bluetooth base UUID, as BlueZ writes it.
pub fn uuid16(short: u16) -> String {
    format!("0000{short:04x}-0000-1000-8000-00805f9b34fb")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn addresses_round_trip() {
        let a = [0x30, 0x5d, 0xbe, 0x11, 0x11, 0x11];
        assert_eq!(format_address(&a), "30:5D:BE:11:11:11");
        assert_eq!(parse_address("30:5d:be:11:11:11"), Some(a));
        assert_eq!(parse_address("30:5d:be:11:11"), None);
        assert_eq!(parse_address("30:5d:be:11:11:11:00"), None);
        assert_eq!(parse_address("zz:5d:be:11:11:11"), None);
    }

    #[test]
    fn short_uuids_expand() {
        assert_eq!(uuid16(0x27a5), "000027a5-0000-1000-8000-00805f9b34fb");
    }
}
