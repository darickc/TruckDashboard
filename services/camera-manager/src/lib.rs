//! camera-manager: shows the camera the policy picks in a window of its
//! own, which agl-compositor keeps inside the dashboard's activation area
//! ([ADR-0009](../../../docs/architecture/adr/0009-camera-rendering.md),
//! [ADR-0026](../../../docs/architecture/adr/0026-camera-manager-interfaces.md)),
//! records the front and rear cameras like a dashcam
//! ([ADR-0027](../../../docs/architecture/adr/0027-front-and-rear-recording.md)),
//! and serves `f250.camera.v1` so the dashboard can draw around it.
//!
//! - [`config`]: the command line.
//! - [`camera_settings`]: camera assignment and recording saved from the
//!   dashboard (ADR-0029), and the cameras plugged in now.
//! - [`media`]: how a camera is captured, display and recording branches.
//! - [`pipeline`]: display through `gst-launch-1.0` children (no recording).
//! - `gst` (feature `gstreamer`): in-process GStreamer, both branches from
//!   one capture.
//! - [`drive`]: the recordings on the data drive: retention, saved clips,
//!   the run counter.
//! - [`manager`]: the control loop around `crates/camera-policy`.
//! - [`server`]: the gRPC service.
//! - [`stamp`]: the time stamp, a subtitle track in each recording.
//! - [`touch`]: tap anywhere to close the camera on screen.
//!
//! Status: `[SIM]`. The loop's tests run against a fake `gst-launch` and a
//! fake media; the GStreamer media's tests run real pipelines from
//! `videotestsrc` in Linux (`make linux-test`). [`reverse_link`] follows the
//! gateway's reverse with --auto-reverse (ADR-0046, `[SIM]`); speed isn't
//! read (the speed limit is off). Recording `[BENCH]` 2026-11-10 on the Pi with two webcams
//! onto a tmpfs in the data drive's place (bench-log); no real drive yet.

pub mod camera_settings;
pub mod config;
pub mod drive;
#[cfg(feature = "gstreamer")]
pub mod gst;
pub mod manager;
pub mod media;
pub mod pipeline;
pub mod reverse_link;
pub mod server;
pub mod stamp;
pub mod touch;
