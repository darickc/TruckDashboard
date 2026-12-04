# ADR 0027 — Front and rear cameras record like a dashcam, kept by retention settings

- **Status:** Accepted (owner, 2026-11-10). Built `[SIM]` (2026-11-10):
  the rules for names, retention and saved clips, and the on-drive store
  (`crates/recording`); recording in camera-manager (decisions 1–10, see
  "As built"), its API in `f250.camera.v1`, and the dashboard's REC
  indicator, advisory and Save clip button. Tested against a fake media and
  with real GStreamer pipelines from `videotestsrc` in Linux (GStreamer
  1.26, `make linux-test`). `[BENCH]` 2026-11-10 on the Pi with two
  webcams onto a tmpfs standing in for the drive
  ([bench-log](../../hardware/bench-log.md)): segments, 1 s clusters,
  retention, saved clips, clean and unclean stops, the window joining the
  recording capture, about 1 % of one core. In the Yocto images from
  `f3bf43b`: flashed and recording on the Pi (2026-11-10). Not yet: a real drive, a
  power cut. Every figure below is an estimate to check on the bench
  first (see "To measure"). The retention values are recommendations until
  the drive is chosen (H31)
- **Date:** 2026-11-10
- **Builds on:** [ADR-0026](0026-camera-manager-interfaces.md) (camera-manager),
  [ADR-0024](0024-camera-selection-switch-and-can-reverse.md) (the front
  camera, amended 2026-11-10), [ADR-0009](0009-camera-rendering.md) (a
  camera window in an activation area), [ADR-0016](0016-stage1-sideload-layout.md)
  and [ADR-0022](0022-grow-root-on-first-boot.md) (the `f250-data` drive)
- **Amends:** ADR-0026 decisions 2 and 3, once recording is built (Consequences)

## Context

The owner wants the front and rear cameras recorded while driving, like a
dashcam, keeping only so much: so many days, so many recordings, so much
space (2026-11-10). Left and right are only for looking, not recording.

What constrains it:

- **The Pi 5 has no hardware H.264 encoder** (or H.264 decoder). Raspberry
  Pi's white paper says its software encoder (libx264 on the four A76
  cores) does 1080p30 in real time: one stream, measured on an otherwise
  idle Pi ([compatibility matrix](../../hardware/compatibility-matrix.md#cameras-and-video)).
  The dashboard and the gateway share those cores.
- **A V4L2 camera is normally streamed by one process at a time.** Today
  camera-manager runs a `gst-launch-1.0` child only for the camera on screen
  (ADR-0026 decisions 2 and 3). A camera that records all the time and is
  sometimes shown must have both from one capture.
- **USB.** RP1 has two USB controllers, each with one USB 3 and one USB 2
  port (V, Raspberry Pi docs). A USB 2 bus budgets about 384 Mbit/s for
  video, and `uvcvideo` reserves bandwidth by a camera's declared maximum,
  so two cameras on one bus can refuse to start even when their real
  traffic would fit (F).
- **Storage.** Continuous video would wear out the SD card and could fill
  it. The project already has a data drive (`f250-data`, NVMe HAT or USB
  SSD, `DATA_DRIVE=1`), and the recorder refuses to write to the SD card
  without it.
- **Power.** Ignition off → OFFDELAY (1 min) → the PSW pulse → power-manager
  shuts down → the supply cuts power later
  ([power-states.md](../power-states.md)). A crash or a blown fuse cuts power
  with no warning.
- **Time.** The RTC battery isn't fitted yet (H20): until it is, the clock
  starts each boot at the last shutdown time and jumps when NTP answers, if
  it ever does in the truck. *(2026-11-17: fitted and charging; holding the
  time with the power cut is still to test. See decision 10's amendment.)*

## Decision

1. **Front and rear record continuously while the head unit runs**, which is
   while the ignition is on plus OFFDELAY. Each is a setting, on by default
   once that camera has a device. Left and right are never recorded. No
   audio, ever.
2. **Each recorded camera is captured once and feeds two branches**:
   `v4l2src ! tee`, with a recording branch that always runs and a display
   branch (decode, `waylandsink`) linked only while that camera is on
   screen. This needs GStreamer **in camera-manager's process**
   (gstreamer-rs), the fallback ADR-0026 already names:
   - It replaces the `gst-launch` children for every camera, so there is one
     way to run a pipeline. A camera that isn't recorded still runs only
     while shown (ADR-0026 decision 2 stays for left and right).
   - Frames are counted with a pad probe, not by parsing `gst-launch -v`
     output, which also settles ADR-0026's UNVERIFIED frame count.
   - The no-frozen-frame rule stays: no frames for `--frame-timeout-ms` →
     the display branch is removed, its window closes, and the view says
     unavailable. A recording branch that stops getting frames marks the
     recording failed (decision 9) and the pipeline restarts with backoff.
   - What is lost: a GStreamer crash now takes camera-manager down with it.
     systemd restarts it (`Restart=on-failure`, the watchdog), and the
     dashboard already shows no camera while it is gone (rule 4).
3. **Record what the camera sends; don't re-encode by default.**

   | Camera sends | Recorded as | Pi CPU |
   |---|---|---|
   | H.264 (a UVC H.264 camera) | H.264 as it comes | parsing only |
   | MJPEG | MJPEG as it comes | muxing only |
   | Raw (YUYV) | not recorded; MJPEG or H.264 required | — |

   Re-encoding MJPEG to H.264 (`x264enc`) is a per-camera option, off,
   allowed only after the bench shows the headroom. Resolution and frame
   rate are per-camera settings; 1280×720 at 30 fps is the example default.
   Showing an H.264 camera needs a software H.264 decoder on the Pi; whether
   the image has one, and what it costs, is UNVERIFIED. Many H.264 UVC
   cameras also offer MJPEG on a second stream, which the display branch can
   use instead.
4. **One-minute segments in Matroska** (`splitmuxsink`, `matroskamux`).
   Segment length is a setting (60 s, an example). On a clean stop (SIGTERM
   at shutdown) each pipeline gets an end-of-stream so the last segment is
   finished.
5. **Video reaches the drive every second** (owner, 2026-11-10). In a crash
   the power can go with no warning (a torn cable or fuse; the DCDC-USB's
   OFFDELAY covers only the ignition), and those last seconds are the ones
   that matter. Left to itself, Linux keeps written data in memory for up
   to about 30 s before writing it out, so a power cut would lose the
   crash. So:
   - the muxer closes a Matroska cluster at least every second
     (`max-cluster-duration`), so each second is complete data, and
   - camera-manager calls `fdatasync` on the segment being written every
     `RECORD_SYNC_S` (1 s, an example).

   A power cut then loses about the last second. The cut segment has no
   ending (no cues): it plays up to the last synced cluster, and seeking in
   it may not work. At 1–7 MB/s per camera this is light work for an NVMe
   drive. A drive that ignores the flush command would still lose its own
   cache; drives with power-loss protection don't. Which property names
   and defaults GStreamer 1.28 has here, and what a sync costs, are
   UNVERIFIED until the bench.
6. **Recordings live only on the data drive**, in
   `/var/lib/f250/storage/video/<camera>/`. With no drive mounted, nothing
   records, the Cameras tab says why, and the SD card is never used, as the
   recorder already does with `DATA_DRIVE=1`.
7. **Retention: oldest first, by settings.** A pass runs before each new
   segment and once a minute. The values are recommendations (2026-11-10)
   for the two likely drive sizes, not measured requirements; the owner
   sets them once the drive is chosen (H31):

   | Setting | 512 GB drive | 1 TB drive | Meaning, and why this value |
   |---|---|---|---|
   | `RECORD_MAX_AGE_DAYS` | 14 | 14 | Delete segments older than this. Two weeks covers noticing an incident days later (a scrape, a claim), without keeping months of where the truck went |
   | `RECORD_MAX_GB` | 250 | 550 | Front and rear video together. About half the drive: the rest is for telemetry, CAN logs, offline maps (6.5) and media |
   | `RECORD_MIN_FREE_GB` | 50 | 100 | Always free on the drive, about 10 %: the SSD stays fast and the other writers never run out |
   | `RECORD_PROTECTED_MAX_GB` | 25 | 50 | Saved clips (decision 8) |
   | `RECORD_MAX_SEGMENTS` | 0 (off) | 0 (off) | Per camera. Age and size already cover it |
   | `RECORD_SEGMENT_S` | 60 | 60 | Segment length |
   | `RECORD_SYNC_S` | 1 | 1 | How often the segment being written is forced to the drive (decision 5) |
   | `RECORD_UNCLEAN_PROTECT_MIN` | 5 | 5 | Minutes protected before an unclean stop; 0 turns it off (decision 8). Five covers the lead-up to a crash |
   | `RECORD_CLIP_BEFORE_S`, `RECORD_CLIP_AFTER_S` | 120, 60 | 120, 60 | What "save clip" keeps around the segment being written (decision 8) |

   What that keeps at 2 hours of driving a day (estimates from the table
   below): with H.264 cameras, 14 days is 100–200 GB, so the age limit
   decides on either drive. With MJPEG at 720p, 250 GB holds 9–19 hours
   (about 5–9 days) and 550 GB holds 20–42 hours (10–14 days): the size
   limit decides.

   Whichever limit bites first wins. The segment being written is never
   deleted. Deleting is whole segments, never a truncation.

   **Age is only judged on a trusted clock.** While the clock isn't trusted
   *now*, nothing is deleted by age: a clock that jumped forward must not
   delete a week of video. Segments without a trusted time (decision 10)
   are ordered by run and sequence, so a trusted segment that is too old
   takes every segment recorded before it with it; one stamped in the
   future is never old. Size and free space still apply on any clock.
8. **Protected clips.** "Save clip" (a dashboard button only; no switch
   gesture, owner 2026-11-10) protects the current segment and the ones
   around it (2 minutes before and 1 after, recommendations) by moving them
   to `video/protected/`. A file being written is never moved: the finished
   ones before it move at once, and the current one and the ones after it
   move as each finishes, with the cap checked again each time. A saved clip of both cameras is about 0.25–0.5 GB
   with H.264 and 0.9–1.8 GB with MJPEG at 720p, so 25 GB holds roughly
   50–100 or 14–28 clips. Retention never deletes protected clips; they
   have their own cap (`RECORD_PROTECTED_MAX_GB`). When the cap is
   full, a new save is refused and says so, rather than deleting an older
   saved clip.

   **After an unclean stop, the last minutes are protected by themselves**
   (owner, 2026-11-10, "maybe": a setting, on by default). camera-manager
   writes a clean-stop marker after it has finished its segments at
   shutdown. If the marker is missing when it starts (power cut, crash),
   the segments from the last `RECORD_UNCLEAN_PROTECT_MIN` minutes of the
   previous run (5, recommended) are protected before retention runs, so a
   crash recording isn't deleted by the next drive's retention pass. It
   needs no extra hardware and no crash detection. A camera-manager crash
   with the power still on counts too, which protects a few minutes that
   didn't need it; that is the cheaper mistake. The cut segment is
   partial, so one more segment than the minutes need is taken. If the
   protected cap is short, the minutes closest to the stop are protected
   first and the rest stay unprotected, and the dashboard says so.
9. **Recording state is visible and never claimed.** `f250.camera.v1` gains a
   recording status per camera (recording, not recording and why, drive
   free space), and later the settings and "save clip" calls. The dashboard
   shows a REC indicator per camera only while camera-manager reports it.
   A recorded camera that stops recording raises an advisory alert ("Front
   camera not recording: no frames"), so a dead dashcam isn't discovered
   after the incident it missed.
10. **Timestamps are labelled by what the clock knows.** Each segment's name
   carries the boot number and a sequence (`b0042-s00317`), and the wall
   time only when the clock is trusted (`timedatectl` says synchronized, or
   the RTC is set: H20). An index file per camera records both. A segment
   recorded on an untrusted clock is never named with a wrong date as if it
   were right (CLAUDE.md rule 4, applied to time).
   *Amended 2026-11-17 `[SIM]`: the RTC cell is fitted but not yet shown to
   hold the time with the power cut (H20), so "synchronized" stays the
   default. `RECORD_TRUST_CLOCK=always` (`camera-manager --clock always`)
   trusts the clock as it reads unless it reads before 2026
   (`clock_sync::plausible`, the floor power-manager's
   `DISPLAY_TRUST_CLOCK=always` uses); set both once H20 passes. A bad value
   is reported and treated as synchronized: it never stops the cameras.*
11. **Settings live in `/etc/default/f250` for now** (`RECORD_CAMERAS=front,rear`
    and the table above), read by `camera-start`. A settings screen (the
    dashboard, through camera-manager's API, as camera assignment will) comes
    later. *Built 2026-11-11: [ADR-0029](0029-settings-screen.md); the screen
    sets which cameras record, and retention stays here.*

## As built (2026-11-10, `[SIM]`)

- **camera-manager** (`services/camera-manager`): `media.rs` is the seam
  between the control loop and GStreamer: one capture per camera, with a
  display branch and a recording branch. `gst.rs` (feature `gstreamer`) is
  decision 2: `v4l2src ! capsfilter ! tee`, the recording branch `queue
  (leaky) ! [h264parse] ! splitmuxsink (matroskamux)`, the display branch
  added and removed at an idle moment, frames counted by pad probes, an
  end-of-stream at a stop (3 s at most). Both queues are leaky: a slow drive
  drops recorded frames rather than freezing the picture.
- **Two media, one choice per build.** GStreamer's development files aren't
  on the Mac, so the feature is off by default there and camera-manager
  falls back to the `gst-launch-1.0` children of ADR-0026 (display only),
  saying it can't record. `make deploy` and `make linux-test` build the
  feature. `--media launch` (`CAMERA_MEDIA=launch`) keeps the bench-tested
  display path on a GStreamer build, without recording, in case the
  in-process one misbehaves on the Pi.
- **`--caps` stays one setting**: the part before the first `!` is what
  the camera sends, what the `tee` sees and what is recorded; the rest is
  the display branch's decoder. Per-camera caps (the bench's finding) are
  still to do.
- **Segments** are named by camera-manager through `splitmuxsink`'s
  `format-location` signal, so names follow decision 10. `max-cluster-duration`
  is set to 1 s: `matroskamux` has it on 1.26 and on the Pi's 1.28.5
  (default 65.5 s, so setting it matters). On the bench, a copy of the
  segment being written played to about 0.75 s before the copy. `fdatasync` runs
  every `RECORD_SYNC_S` on the segment being written, off the loop's thread,
  and once more when a segment closes.
- **The drive thread** (`drive.rs`) owns the store: the run counter, the
  unclean-stop protection, retention (as each segment opens, which is the
  moment after "before each new segment", and once a minute), saved clips.
  Besides the segments being written, it never deletes the newest segment
  of each camera in this run, in case one opened after the loop's snapshot.
- **The clock** is trusted while `timedatectl` says `NTPSynchronized=yes`
  (the kernel's flag), or timesyncd's `/run/systemd/timesync/synchronized`
  exists. The drive thread asks on each pass, and naming reads the cached
  answer. On image 6114c52 connman keeps the time and timesyncd doesn't
  run, so the file alone never trusted the clock (bench, 2026-11-10).
  Asking timedatectl works from inside the unit's sandbox.
- **Settings** (decision 11): `RECORD_CAMERAS` and `RECORD_*` in
  `/etc/default/f250`; `camera-start` passes `--record` only for cameras
  with a device and only with `DATA_DRIVE=1`, so a head unit without a data
  drive doesn't warn about recording forever. With `DATA_DRIVE=1` and no
  drive mounted, the cameras say "not recording: no data drive mounted".
  camera-manager reads `RECORD_*` from its environment.
- **The drive**: `stage1-setup.sh` makes `video/` on the drive
  `agl-driver:f250 0750`; the unit may write only there
  (`ReadWritePaths=-/var/lib/f250/storage/video`) and starts after the
  drive's mount. A drive mounted after camera-manager started needs a
  restart of the unit.
- **The dashboard**: a REC pill in the status bar ("REC FRONT REAR"; "SIM
  REC" with the simulated source), a red dot on each recording camera's
  button in camera mode, Save clip there and on the Cameras tab (whose
  right half reports each camera, the drive and the saved clips), and an
  advisory in the alert banner for each camera set to record that isn't.
- **Not built**: the index file per camera (decision 10: the names already
  carry the run, sequence and trusted time), `x264enc` re-encoding,
  per-camera caps, and settings on screen.
- **The image** (meta-f250, `f3bf43b`): `f250-services` builds camera-manager
  with the feature (`DEPENDS += "gstreamer1.0 glib-2.0"`), and the image
  installs `gstreamer1.0-plugins-good-matroska` and `-multifile`, which pull
  `libgstriff-1.0-0` and `libgstpbutils-1.0-0` (names from the build's
  package list). Both images built on 2026-11-10 with all four packages, and
  the packaged camera-manager links `libgstreamer-1.0.so.0` and defaults to
  `--media gstreamer`. The development image, flashed, records with nothing
  installed by hand ([bench-log](../../hardware/bench-log.md), 2026-11-10).

## Options considered

1. **gstreamer-rs in camera-manager, one capture per camera with a `tee`**
   (chosen). One process owns each camera, so display and recording can't
   fight over it, and frame counting is a real API.
2. **A recorder process per camera, plus a second consumer for display.**
   Needs the camera shared between processes: PipeWire's camera nodes or
   `v4l2loopback`. PipeWire camera sharing on this image and the
   `v4l2loopback` module (out of tree) are both UNVERIFIED, and either adds
   a moving part between the camera and the screen.
3. **Keep `gst-launch`, with the display window always open and hidden.**
   Hiding needs agl-shell to address the window, and `waylandsink` sets no
   app id (ADR-0009). Not possible today.
4. **Hold-up power and crash detection** (not chosen, owner 2026-11-10).
   A supercapacitor or small UPS with a power-fail signal would let the Pi
   finish its segments and shut down cleanly after the supply is lost, and
   an accelerometer (or deceleration from the wheel speeds) could protect a
   clip at the moment of a crash. Both are new hardware or unverified
   signals; decisions 5 and 8 cover the main loss without them. A
   purpose-built dashcam (G-sensor, supercapacitor) stays the better
   primary record if crash footage matters; this one is a second copy, like
   the rest of the camera system, which is not a safety system.
5. **Re-encode everything to H.264 on the Pi.** Smallest files from any
   camera, but at least one core per 1080p stream on a Pi that also draws
   the dashboard. Kept as an option, not the default.

## Consequences

- ADR-0026 decision 3 (`gst-launch` children) is superseded once this is
  built, and decision 2 holds only for cameras that aren't recorded.
- **The image needs more GStreamer:** the `matroska` and `multifile`
  (`splitmuxsink`) plugins from gst-plugins-good; neither is in the
  `6114c52` manifest. Package names to take from the build's package list,
  not guessed. The build needs GStreamer's headers for gstreamer-rs, and
  `f250-services-crates.inc` grows. *Done in `f3bf43b`: see "As built".*
- **Camera choice (new question H33):** H.264 UVC cameras for front and rear
  would keep the Pi's CPU free and the files small; MJPEG cameras work but
  need much more drive. One camera per USB controller.
- **The data drive becomes a requirement** for recording, and its size
  decides the retention that's possible. At 2 hours of driving a day, about
  10 GB/hour writes roughly 7 TB a year, within a normal NVMe drive's
  rating.
- **Heat:** two cameras recording all the time, in a truck cab, need the
  Pi's active cooler.

### Estimates, front and rear together (UNVERIFIED)

| Recorded as | Bitrate per camera (est.) | Per hour, both | 200 GB holds |
|---|---|---|---|
| H.264 1080p30 from the camera | 4–8 Mbit/s | 3.5–7 GB | 28–57 h |
| MJPEG 720p30 as it comes | 15–30 Mbit/s | 13–27 GB | 7–15 h |
| MJPEG 1080p30 as it comes | 30–60 Mbit/s | 27–54 GB | 4–7 h |

MJPEG bitrates depend heavily on the scene and the camera's quality setting.

### Measured 2026-11-10 [BENCH] (two webcams, a desk scene; [bench-log](../../hardware/bench-log.md))

| Camera, MJPEG as it comes | Mbit/s | GB/hour | Record CPU | Decode-for-display CPU |
|---|---|---|---|---|
| Logitech C920 (`08e5`) 1920×1080 | 93.7 | 42.1 | 0.1 % | 41.8 % of one core |
| C920 1280×720 | 85.2 | 38.3 | 0.1 % | 31.7 % |
| C920 640×480 | 34.5 | 15.5 | — | — |
| Logitech C250 640×480 | 6.4 | 2.9 | 0.1 % | 5.2 % (with the window) |

- **C920-class MJPEG is two to three times the estimate above.** Front
  and rear at 1080p would be about 84 GB/hour: the 512 GB drive's 250 GB
  budget holds about 3 hours, the 1 TB drive's 550 GB about 6.5. The age
  limit would never decide; the size limit would, within a day or two of
  driving. This makes H.264 cameras (H33) or encoding on the Pi (not
  measured: no `x264enc` on the image) much more important than assumed.
- **Recording as-is costs no CPU; showing does.** Decoding a 1080p MJPEG
  stream for the window takes about 42 % of one core. A camera's display
  branch should use a small stream (a second, lower mode, or scaling in
  the camera), and camera-manager needs caps per camera: today one
  `--caps` applies to every camera.
- **Two cameras on one USB 2 bus work:** C920 1080p and C250 480p together,
  both at 30 fps, about 98 Mbit/s combined, no bandwidth errors.
- Neither webcam offers H.264; the newer C920 (`08e5`) dropped it.

### To measure on the bench before building (webcam first, then the chosen cameras)

1. CPU and write rate: MJPEG as it comes into Matroska segments, 640×480 and
   the camera's highest MJPEG mode, with and without the display branch.
   *Done for MJPEG to a file (above); Matroska waits for the plugins.*
2. `x264enc` at 720p30 and 1080p30 (`ultrafast`, `superfast`): CPU while the
   dashboard runs. *Set up 2026-12-03:* `agl/scripts/x264-bench.sh` records
   the rear camera as MJPEG and through `x264enc` (ultrafast, superfast,
   veryfast, 720p, and with a display branch) and reports CPU, temperature,
   clock, frames written and GB an hour. The development image gets
   `x264enc` from meta-f250's gst-plugins-ugly bbappend; the bench Pi has
   it by `rpm -i`. *Done for the rear camera on a still scene:* see the
   amendment of 2026-12-03 below.
3. Two cameras at once, on one USB controller and on two. *One controller
   done (above).*
4. Pull the power mid-segment, several times: is the cut segment playable,
   and how close to the cut does it reach (the goal: within about 1 s,
   decision 5)? Then the next start: are the last minutes protected
   (decision 8)?
5. A clean shutdown: is the last segment finished within the shutdown time?

## Owner's decisions (2026-11-10)

- Accepted, including the move to gstreamer-rs (decision 2).
- Sync every second (decision 5) and protect the minutes before an unclean
  stop (decision 8); no hold-up power or crash sensor (option 4).
- "Save clip" is a dashboard button only; no switch gesture.
- Retention: the recommended values in decision 7, to be set for the drive
  once it is chosen (H31).

## Revisit if

- The bench shows `x264enc` fits two 720p streams with room to spare: make
  H.264 the default for MJPEG cameras.
- gstreamer-rs proves hard to build in meta-f250: option 2, with whichever
  camera sharing the image supports.
- A camera's H.264 can't be shown without an expensive software decode: use
  its MJPEG stream for display, or record MJPEG.


## Amendment: the Cameras screen's layout (2026-11-18)

From the design review (owner, 2026-11-18: "Cameras truck picker"). What
the screen says is unchanged; how it is laid out changes:

- **A camera is picked on a top-down truck**: Front above it, Rear below,
  Left and Right beside it, each a full touch target sending the same move
  as the 5-way switch. The drawing places the buttons; it makes no claim
  about where the cameras are mounted.
- **Recording is its own card** on the right: each camera's line as before,
  then the drive and the saved clips as bars. The drive's bar is video
  against video plus free space (the room left for it; other data shares
  the drive), the clips' bar is against their cap and turns amber at 90 %.
- **Save clip and Recordings to USB sit side by side** under it; Save clip
  uses its compact form (one detail line). Without camera-manager the right
  side keeps only Recordings to USB, which doesn't need it.
- The reverse line (and the speed-limit line when it applies) stays under
  the picker; the line about the camera switch is dropped. "Not a safety
  system. Always use the mirrors." stays on the screen in every state.

[SIM]: `test/widget/cameras_screen_test.dart` (the buttons' places and
moves, the bars, offline, under an alert in both themes) and the existing
recording and camera-mode tests; checked in the browser at 800×480.

## Amendment: H.264 front, MJPEG rear, per-camera caps (2026-11-29)

The owner's cameras arrived: the front sends H.264 itself (H33), the rear
is an AHD 1080p camera through a USB adapter that sends MJPEG only. Both
run at 1920×1080 30 fps (owner, 2026-11-29). Bench numbers:
[bench-log](../../hardware/bench-log.md) 2026-11-29.

1. **Caps per camera.** `--camera-caps NAME=CAPS` (camera-start:
   `CAMERA_CAPS_FRONT` … `CAMERA_CAPS_REAR`) replaces `--caps` for that
   camera; `--caps` stays the default for the rest. Decision 3 holds per
   camera: the front records H.264 as it comes (parsing only), the rear
   MJPEG as it comes.
2. **Showing H.264: FFmpeg's decoder on the CPU.** The question left
   UNVERIFIED in decision 3 is answered: the image gets `avdec_h264`
   (`gstreamer1.0-libav`) and `h264parse` (`videoparsersbad`). Both FFmpeg
   recipes carry `LICENSE_FLAGS = "commercial"` (codec patents); the build
   accepts it for `gstreamer1.0-libav` and `ffmpeg` only, as AGL's
   `meta-agl-ic-container` does. Cost: ~16 % of one core at 1080p30. The
   front's single stream rules out a separate MJPEG stream for display.
3. **What it costs while recording.** The display branch joins the
   recording's stream, so the front's picture waits for the next keyframe:
   up to 2 s with this camera (one every 60 frames). The rear (MJPEG, every
   frame a keyframe) shows in under 50 ms while recording. Reverse uses the
   rear, so reverse is not slowed.
4. **Storage.** The rear's MJPEG 1080p30 records at ~66 Mbit/s, ~30 GB an
   hour; the front's H.264 at ~1 GB an hour. With `RECORD_MAX_GB=250` that
   is roughly 8 hours of driving kept, not 14 days: the age limit rarely
   applies and the size limit does the work. Re-encoding the rear
   (`x264enc`, decision 3's option) stays off until the bench shows the
   headroom; a lower rear resolution is the cheaper lever if 8 hours is
   too short.

## Amendment: re-encoding the rear camera, measured (2026-12-03)

`agl/scripts/x264-bench.sh` on the bench Pi, the rear camera's 1080p30
MJPEG decoded and re-encoded with x264 beside the dashboard, gateway and
camera-manager, a lit and mostly still room, no fan
([bench-log](../../hardware/bench-log.md) 2026-12-03). [BENCH]

| Rear camera recorded as | CPU, of one core | GB an hour |
|---|---|---|
| MJPEG as it comes (today) | 0.01 | 30.7 |
| H.264 ultrafast, 8 Mbit/s ceiling | 0.9 | 3.6 |
| H.264 ultrafast, CRF 23 alone (24 Mbit/s) | 1.1 | 10.7 |
| H.264 superfast, CRF 23 | 2.1 | 8.4 |
| H.264 veryfast, CRF 23 | 3.65 (93 % of the Pi) | 7.8 |
| H.264 ultrafast 720p30, CRF 23 | 0.6 | 7.1 |

1. **What it shows.** Decision 3's option fits: ultrafast with a bit-rate
   ceiling costs about a quarter of the Pi and cuts the rear's recording
   about eightfold. The slower presets aren't worth it: two to four times
   the CPU for files a fifth smaller. No frame was dropped, and a display
   branch on the same decode kept 30 fps, so the reverse view isn't held
   up by the encoder.
2. **A ceiling, not CRF alone.** This camera's picture is grainy, and CRF
   23 spends 17–24 Mbit/s on it. Side by side, a 2 Mbit/s ceiling smears
   flat areas, 4 still blocks them, 8 looks close to the MJPEG on a still
   scene. Retention at 8 Mbit/s: rear 3.6 + front ~1 GB an hour, so
   `RECORD_MAX_GB=250` holds about 54 hours of driving, and the age limit
   decides again (decision 7).
3. **x264enc's `bitrate` is the ceiling even in `pass=qual`** (default
   2048 kbit/s): camera-manager has to set it.
4. **Not decided:** making H.264 the rear's default needs camera-manager's
   re-encode option (not built), the plugin in the release image (it's in
   the development image only), and the open checks: a moving scene from
   the truck (the ceiling bites harder and the encoder works harder),
   the cab's heat with the fan (veryfast reached 82.6 °C without one), and
   both cameras recording at once.

## Amendment: the time stamp, a subtitle track (2026-12-03)

The owner asked for a date and time stamp on both cameras' recordings
(2026-12-03) and chose a subtitle track over burning it into the picture:
burning it in means decoding and re-encoding, about a core more for the
front alone (amendment above), while a track costs nothing.

1. **Every segment has a second track**, S_TEXT/UTF8 ("subrip" to
   ffmpeg), beside the video as it comes: an `appsrc` into a subtitle pad
   of `splitmuxsink`, so each segment gets the lines of its own time.
   Players show it as a caption (VLC, mpv: subtitles on); the video is
   untouched, so there is still no decoding for recording.
2. **What it says follows decision 10**, as the names do: `2026-12-03
   21:44:57 UTC` while the clock is trusted; otherwise `Clock not set: run
   8, 00:12:34 since start` (the run in the names, the time since
   camera-manager started), never a date. UTC, like the names and the
   services; only the dashboard shows local time.
3. **A line every 200 ms**, the text changing once a second.
   `splitmuxsink` holds the video until every stream has reached its time,
   so a line a second held the recording up to a second (the tests' frame
   counts stalled); 200 ms keeps that wait short. About 7 kB a minute.
4. **A stamp that can't be added never stops the recording.** The image
   lacked gst-plugins-base's app plugin, and the first build on the Pi
   refused to record at all; now it records video only and logs "recording
   without a time stamp". The image recipe installs
   `gstreamer1.0-plugins-base-app` (with `libgstapp-1.0-0`).
5. **The front's names start up to 2 s late.** Its first stamp in segment
   `b00008-s000001-20261203T214459Z` reads 21:44:57: the file is named when
   `splitmuxsink` opens it, after the camera's first keyframe (one every
   2 s), while the stamp is the time beside each frame. The rear (every
   frame a keyframe) matched its name. The names are left as they are;
   the stamp is the closer time.

[SIM] `make linux-test` (tests/gst.rs: the track in each segment, in
order, about five lines a second; an untrusted clock's text through the
manager; recording without the app plugin). [BENCH] on the bench Pi, the
app plugin installed by hand and camera-manager swapped in for the test:
both cameras recorded with the stamp, a 60 s segment holding 1,800 frames
and 300 lines, camera-manager ~1 % of one core; then the original binary
and recording off were put back. The run's segments (b00008) are on the
drive for retention. Not checked: how VLC or mpv on the owner's computer
shows 200 ms lines (ffmpeg exports them as ordinary cues), and an export
through "Recordings to USB".

## Amendment: the date always, from the clock as it reads (2026-12-03)

The owner wants the date in every recording's name and time stamp, with no
RTC connected and no "unconfirmed" marker: the clock will be set once the
head unit is installed. Decision 10 changes for the image's default only:

1. **`RECORD_TRUST_CLOCK=always` in `/etc/default/f250`.** Segment names
   carry the clock's time (`b00042-s000317-20261203T214459Z.mkv`) and the
   stamp reads `2026-12-03 21:44:57 UTC`, synchronized or not. Only a clock
   reading before 2026 (`clock_sync::plausible`) still gets the undated name
   and `Clock not set: run N, ...`. `synchronized` stays available and stays
   camera-manager's own default.
2. **What this accepts:** after a cold start without an RTC the clock reads
   the last shutdown's time (H20, 2026-11-07) until gps-clock sets it from
   a fix (ADR-0049), so the first minutes of a drive can be named and
   stamped with that older time. Order is still by run and sequence, never
   by the time in the name.
3. **The age limit judges a dated segment only by its own time.** Before,
   the newest segment older than the cutoff took every segment recorded
   before it; with every segment dated, a cold start named behind (say the
   image's build date, after a reflash) would have taken newer video
   recorded before it. Now it takes only undated segments with it
   (`crates/recording` retention, test
   `a_cold_start_named_behind_takes_only_untimed_video_with_it`). A
   segment named behind can itself go early by age: the one cost left.

[SIM] `make rust-test`, `make agl-test`. Not on the Pi: the bench Pi's
settings file has no `RECORD_TRUST_CLOCK` line (so synchronized), and it
runs the camera-manager from before the time stamp.
