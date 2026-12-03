//! The time stamp in each recording (ADR-0027 amendment, 2026-12-03): a
//! subtitle track in every segment, one line a second, beside the camera's
//! video as it comes. Nothing is drawn into the picture, so the front's H.264
//! and the rear's MJPEG are still recorded without decoding. Players show the
//! track as a caption (VLC, mpv: subtitles on).
//!
//! The stamp follows decision 10, as the segment names do: the date and time
//! only while the clock is trusted, in UTC like the names (the services keep
//! UTC; only the dashboard shows local time). Otherwise it says the clock
//! isn't set and gives the run and the time since camera-manager started, so
//! it never shows a wrong date as if it were right (CLAUDE.md rule 4).

use std::sync::Arc;
use std::time::Duration;

/// The stamp's text for now, called once a second from GStreamer's side.
pub type Stamp = Arc<dyn Fn() -> String + Send + Sync>;

/// The text: `wall` is the trusted UTC time, `None` while the clock isn't
/// trusted; `run` is the run number in the segment names (`b0042`).
pub fn text(wall: Option<u64>, run: u32, since_start: Duration) -> String {
    match wall {
        Some(t) => recording::segment::format_utc_readable(t),
        None => {
            let s = since_start.as_secs();
            format!(
                "Clock not set: run {run}, {:02}:{:02}:{:02} since start",
                s / 3600,
                s / 60 % 60,
                s % 60
            )
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_trusted_clock_stamps_the_date_in_utc() {
        assert_eq!(
            text(Some(1_796_330_912), 42, Duration::from_secs(5)),
            "2026-12-03 20:48:32 UTC"
        );
    }

    #[test]
    fn an_untrusted_clock_never_stamps_a_date() {
        let t = text(None, 42, Duration::from_secs(3 * 3600 + 25 * 60 + 7));
        assert_eq!(t, "Clock not set: run 42, 03:25:07 since start");
        assert!(!t.contains("20"), "no year: {t}");
        assert_eq!(
            text(None, 1, Duration::ZERO),
            "Clock not set: run 1, 00:00:00 since start"
        );
    }
}
