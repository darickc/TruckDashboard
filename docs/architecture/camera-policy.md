# Camera policy

Status: the policy is implemented in `crates/camera-policy` and unit-tested
**[SIM]** (Phase 6.6). Rendering is decided ([ADR-0009](adr/0009-camera-rendering.md)):
a camera window in an activation area, about 90 ms with a USB webcam
**[BENCH]**. `services/camera-manager` runs it **[SIM]**
([ADR-0026](adr/0026-camera-manager-interfaces.md)). No truck camera exists yet, and the
reverse decoder isn't verified.

> **Not a safety system.** This camera system can be unavailable while booting,
> after a crash, or when the camera fails. The mirrors and normal reversing
> procedure stay mandatory. The UI says so on first use and in the manual.

## Inputs

How the view is chosen: [ADR-0024](adr/0024-camera-selection-switch-and-can-reverse.md)
(owner, 2026-11-09).

| Input | Source | Never |
|---|---|---|
| 5-way switch | A 5-way switch in the cab (up, down, left, right, press) on Pi GPIO, read by the power-manager ([wiring](../wiring/power-and-inputs.md#5-way-switch)). A **long** press picks a camera; a short press is media and calls ([ADR-0051](adr/0051-five-way-switch-media-and-cameras.md)). Part TBD ([H32](../hardware/open-questions.md)) | — |
| Reverse | The gateway, from HS-CAN broadcast `230` byte 0 (`10` in R), listen-only. A **candidate** decoder until its truck check ([CAN_CENSUS](../diagnostics/CAN_CENSUS.md#reverse-found-event-matched-candidates)) | A reverse-lamp tap; asking the gateway to transmit |
| Speed | Gateway signal, only if the optional `manual_max_speed` is set | — |

There are no turn-signal inputs: the turn signals aren't on HS-CAN, and side
views are picked with the switch instead.

The camera manager **never** asks the gateway to transmit anything.

## Policy (pure function plus timers; fully unit-tested)

Priority, highest first:

1. **Reverse** shows the rear camera.
   - **Off by default** (`auto_reverse`); on the Pi it is on with
     `TRANSPORT=can` (`CAMERA_AUTO_REVERSE`, ADR-0046), following the
     gateway's reader of `230` (verified on the truck 2026-11-10). Off, the
     indicator says so, and the switch's Back is the way to see the rear
     camera.
   - Activates when reverse has been reported for at least `rev_debounce_ms`
     (default 150 ms, an example).
   - Stays up for `rev_hold_ms` after reverse clears (default 2000 ms, an
     example).
   - If the reverse signal is **stale or unknown** (no CAN adapter, gateway
     down, the gateway marks it invalid, or no sample for `rev_stale_ms`,
     default 500 ms, an example: the broadcast comes about 31 times a second),
     there is no automatic rear view, and the UI shows that reverse is
     unknown. It is never treated as "not in reverse" silently.
   - If reverse goes unknown **while the rear view is up**, and the last
     sample said reverse, the rear view stays (owner, 2026-11-09), with the
     unknown warning,
     until the signal comes back or the switch moves. Any move then takes
     over at once. Dropping the rear camera mid-reverse on a CAN glitch would
     be worse than keeping it, and the switch is the way out. If the last
     sample said reverse had ended, the hold runs out as usual.
2. **The switch's choice**, latched until the next move. A move is a
   **long press** (held `switch_long_press_ms`, 600 ms by default, an
   example); a short press goes to audio-manager instead (ADR-0051).
   Which wire is Up, Down, Left, Right or Press is set on the dashboard,
   since it depends on how the switch is mounted. The move names are the
   API's (`f250.camera.v1` `SwitchMove`):

   | Held | Move | Default (configuration) |
   |---|---|---|
   | Left / Right | Left / Right | That side's camera |
   | Down | Back | Rear camera |
   | Up | Forward | Front camera (owner, 2026-11-10; until then no camera) |
   | Press | Press | No camera: back to the previous screen |

   - Allowed at any speed (owner). `manual_max_speed` is an optional limit,
     off by default. Set, it hides a chosen camera while the speed is above
     it **or unknown**, and the UI says why; the choice stays latched and
     shows again when slow. It never hides reverse, and never blocks "no
     camera".
   - A contact must be the only one closed for `switch_debounce_ms` (default
     30 ms, an example) to start a press, and held for the long-press time to
     be a move, reported once while still held. power-manager does this
     before passing the move to camera-manager's `Move` call
     ([ADR-0025](adr/0025-camera-switch-through-gpio-key.md),
     [ADR-0026](adr/0026-camera-manager-interfaces.md) decision 6), which maps
     it to a camera and latches it. A move that can't be delivered within
     about a second is dropped, never applied late.
   - Moving the switch during reverse records the choice; it shows once
     reverse ends.

When reverse ends, the UI shows the switch's choice if there is one, otherwise
the screen or app that was showing before reverse.

| Situation | Result |
|---|---|
| A camera is missing or has failed | Show a "Camera unavailable" panel in its slot, never a frozen frame, and log it. A camera counts as unavailable until its pipeline reports frames |
| A frame is stale (no new frame for `--frame-timeout-ms`, 1000 ms, an example) | Same panel. camera-manager kills the pipeline, which closes its window: freezing the last frame is not allowed |

## Rendering ([ADR-0009](adr/0009-camera-rendering.md), accepted 2026-11-09)

camera-manager shows the camera in its own `waylandsink` window. The
dashboard's `config.toml` sets an activation area right of its camera
buttons and below its status bar, and agl-compositor keeps every app window
inside it, so alerts stay visible above the camera. About 90 ms glass to
glass with a USB webcam, 5 % of one core [BENCH]. The "Camera unavailable"
panel is the dashboard's, drawn in the same area when camera-manager reports
no frames.

The dashboard's side (`apps/infotainment/lib/ui/shell/camera_mode.dart`,
[BENCH] 2026-11-10): while camera-manager reports a camera, every tab gives
way to camera mode (owner, 2026-11-10: the biggest picture, no camera strip;
2026-11-29: full width, tap to close, ADR-0009 amendment).

| Region (px) | What |
|---|---|
| y 0–44, full width | Status bar, with the camera's name (or REVERSE). While an alert is active it takes this bar's place, with a SIM mark on simulated data: above the camera, never under it |
| y 44–479, full width | The camera window, 800×435 (owner, 2026-11-29: the biggest picture, all of it). A 16:9 picture shows whole at 773×435 with bars at the sides; nothing is cropped. No buttons: a tap anywhere closes the camera (camera-manager reads the touchscreen, since its window takes no input), and the switch changes cameras. Under the window, the dashboard's area: "Starting…", "unavailable" with camera-manager's reason, or, while live, a note that shows only if the window isn't there |

The window stops one row short of the bottom: agl-compositor 0.0.24 ignored
an activation area reaching the screen's bottom edge and showed the camera
full-screen ([bench-log](../hardware/bench-log.md) 2026-11-10).

Without camera-manager (the stream drops) the dashboard claims no camera:
it shows its screens and a CAMERAS OFFLINE chip. The browser preview and the
in-app simulator use a simulated camera-manager and say SIMULATED: no camera
picture.

## Hardware selection criteria (Phase 6)

- **Start with UVC USB cameras or UVC capture devices.** They use V4L2 with no
  vendor driver.
- CVBS and AHD need capture hardware whose Linux driver works on the AGL kernel
  (6.18). Choose by working driver support, **not** advertised resolution.
- Front and rear are to be recorded ([ADR-0027](adr/0027-front-and-rear-recording.md),
  accepted): cameras that send H.264 themselves are preferred for those two
  (H33).
- Up to four cameras (front, left, right, rear) means checking USB bandwidth.
  MJPEG or H.264 output is preferred; a camera that sends H.264 itself would
  let the front and rear be recorded without the Pi encoding (the Pi 5 has no
  hardware H.264 encoder).
- Assign each camera by USB port: `CAMERA_FRONT`, `CAMERA_LEFT`,
  `CAMERA_RIGHT`, `CAMERA_REAR` in `/etc/default/f250`, each a
  `/dev/v4l/by-path/...-video-index0` name. Identical cameras share a by-id
  name, so by-id can't tell them apart; by-path follows the port.
- **A UVC webcam works on the AGL image** (Logitech C250, 640×480 at ~30 fps
  in YUYV and MJPEG; [bench-log](../hardware/bench-log.md) 2026-11-09). The
  images from `6114c52` carry `v4l2src`, `jpegdec`, `appsink` and
  `waylandsink`. On them the webcam decodes at ~29 fps. Without an
  activation area, a `waylandsink` window goes full-screen over the dashboard
  and hides its alerts (bench-log 2026-11-09), which is why ADR-0009 confines
  it.
