//! Tyre pressure from Bluetooth sensors (ADR-0057). Pure logic: no radio,
//! no clock of its own. `services/tpms` feeds it advertisements and asks it
//! for the tyres' state.
//!
//! - [`adv`]: one advertisement as BlueZ reports it.
//! - [`decode`]: the sensor families (ITPMS (K), DJTPMS, "BR"), every
//!   formula `IMPORTED_UNVERIFIED`.
//! - [`limits`]: wheel positions and the limits, the built-in ones
//!   examples (rule 10).
//! - [`tracker`]: readings per sensor, bound to wheels; ages, stale, fast
//!   leaks and alerts.

pub mod adv;
pub mod decode;
pub mod limits;
pub mod tracker;

pub use adv::Advertisement;
pub use decode::{Decoded, Family, Frame, decode};
pub use limits::{Bindings, Limits, Position};
pub use tracker::{Assessment, Tracker};

/// kPa per psi.
pub const KPA_PER_PSI: f64 = 6.894_757;
