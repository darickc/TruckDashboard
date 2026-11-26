//! power-manager, Phase 6.7: the head unit's power key, pulse-only.
//!
//! The mini-box DCDC-USB is the only authority on power timing
//! ([ADR-0013](../../../docs/architecture/adr/0013-dcdc-usb-power-supply.md)).
//! When the ignition goes off it waits OFFDELAY, then pulses its PSW output,
//! which pulls BCM4 to ground (not J2: ADR-0013 amendment 2026-11-25). A
//! `gpio-key` overlay makes that a `KEY_POWER` press on its own input
//! device, read the same as the onboard button's. The supply's USB port isn't connected, so the Pi never
//! sees the ignition itself.
//!
//! The rules ([power-states.md](../../../docs/architecture/power-states.md)):
//!
//! - A press inside the boot window (`boot_key_ignore_s` after the kernel
//!   started) is ignored: a late ON pulse from the supply. Its usual ON pulse
//!   comes before Linux, so nothing reads it.
//! - Any later press shuts the Pi down. There is nothing to cancel it.
//! - The boot window ends on time alone, so a service that never gets ready
//!   can't stop the key-off pulse from working.
//!
//! logind ignores the key (`HandlePowerKey=ignore`); this service decides.
//! It powers off by exiting with [`POWER_OFF_EXIT`], and the unit's
//! `ExecStopPost` (run as root) calls `systemctl poweroff`. The service itself
//! needs no privileges.
//!
//! It also reads the 5-way switch ([`switch`]; ADR-0024, ADR-0025, ADR-0051):
//! five wires the kernel turns into keys, debounced here into short and long
//! presses. Which wire is which direction is the driver's setting
//! ([`switch_control`], served by [`switch_server`] for the dashboard's
//! Settings › Switch). A short press goes to audio-manager's `PressMediaKey`
//! ([`audio_link`]), a long one to camera-manager's `Move` ([`camera_link`];
//! ADR-0026). A slow or missing service never holds up the power key.
//!
//! Day/night and the backlight ([`display`], ADR-0028): the sun's elevation
//! from the wall clock and a configured location, or navigation's GPS
//! position and time ([`gps`], ADR-0028 amendment), the driver's Auto/Day/Night
//! and per-mode brightness, the backlight ramped from a thread of its own
//! ([`backlight`]), and the state served as `f250.power.v1` for the
//! dashboard ([`display_server`]).
//!
//! Not in this slice of 6.7: the hardware watchdog, and the dashboard's Power
//! button becoming Restart.
//!
//! Status: the power key is unit-tested `[SIM]`, and `[BENCH]` on the Pi 5
//! with its own button (bench-log 2026-11-09): presses after the window power
//! off, a press inside it is ignored. The DCDC-USB's PSW pulse on BCM4
//! hasn't been seen yet. The camera switch is `[SIM]` only: the `gpio-key` overlays haven't run
//! on the Pi, and the link to camera-manager is tested against a fake server.
//! Day/night and the backlight are `[SIM]`: unit-tested against a fake sysfs.

pub mod audio_link;
pub mod backlight;
pub mod camera_link;
pub mod display;
pub mod display_server;
pub mod gps;
pub mod link;
/// Moved to `crates/evdev` (shared with audio-manager's volume knob).
pub use f250_evdev as evdev;
pub mod policy;
pub mod switch;
pub mod switch_control;
pub mod switch_server;
pub mod uptime;

/// Exit status that makes the unit's `ExecStopPost` power the Pi off
/// (`agl/rootfs/opt/f250/libexec/power-manager-stopped`).
pub const POWER_OFF_EXIT: u8 = 42;
