//! `tpms`: tyre pressure from Bluetooth sensors (ADR-0057). It listens to
//! the sensors' advertisements through BlueZ, never pairing, connecting or
//! writing, and serves them as `f250.tpms.v1.TpmsService`.
//!
//! - [`bluez`] turns on LE discovery on one adapter and passes on every
//!   advertisement BlueZ reports.
//! - [`sim`] makes up eight sensors' frames (`--simulate`).
//! - [`core`] keeps the readings (`crates/tpms`), the wheel bindings and
//!   the trailer switch (saved), and publishes the status.
//! - [`convert`] turns the crate's assessment into the API's messages.
//! - [`server`] serves `TpmsService`.

pub mod bluez;
pub mod convert;
pub mod core;
pub mod server;
pub mod sim;

/// The radio's side of the status: listening or not, and why not.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Radio {
    pub available: bool,
    pub detail: String,
}

impl Radio {
    pub fn unavailable(detail: impl Into<String>) -> Radio {
        Radio {
            available: false,
            detail: detail.into(),
        }
    }

    pub fn listening() -> Radio {
        Radio {
            available: true,
            detail: String::new(),
        }
    }
}
