#!/bin/bash
# What re-encoding the rear camera's MJPEG to H.264 costs on the Pi
# (ADR-0027 decision 3, "To measure" item 2). The Pi 5 has no hardware H.264
# encoder, so this is x264 on the CPU.
#
# Runs on the Pi under AGL, as root, on the development image (x264enc,
# gstreamer1.0-plugins-ugly-x264). Leave the dashboard and the gateway running
# as they normally are: the point is the load next to them. The rear camera
# must be free: not shown and not recorded (the owner keeps recording off).
#
# Each case records the rear camera for DURATION seconds into OUT, then the
# script reads the file back and prints:
#   cpu1     the GStreamer process, % of one core (after WARMUP seconds)
#   sys      the whole Pi, % of all four cores, the same window
#   temp     SoC °C at the end and the highest seen
#   mhz      the lowest CPU clock seen (below 2400 means it throttled)
#   fps      frames written per second of video (30 means nothing dropped)
#   mbit, gb_h  the file's bit rate, and GB per hour of recording
#   view     with a display branch: its average frame rate while encoding
#
# Cases (CASES, space-separated; all by default):
#   mjpeg           MJPEG as it comes, 1080p30: today's recording, the baseline
#   ultrafast       jpegdec, x264 speed-preset ultrafast, 1080p30
#   superfast       the same, superfast (smaller files, more CPU)
#   veryfast        the same, veryfast
#   ultrafast-720   the camera's 720p30 MJPEG mode, ultrafast
#   ultrafast-view  ultrafast 1080p30 with a display branch as well (one
#                   jpegdec feeding both, fpsdisplaysink into fakesink: the
#                   decode is shared, the compositor's work isn't measured)
#
# The encoder sits behind a leaky queue, as camera-manager would put it, so a
# slow encoder drops recorded frames (fps below 30) instead of holding up the
# camera or the view.
#
# Environment:
#   DEV       the rear camera's V4L2 node (default: found by USB ID ff02:afa1,
#             the MACROSILICON AHD adapter)
#   DURATION  seconds per case (60)
#   WARMUP    seconds at the start of each case left out of the CPU figures (5)
#   REST      seconds between cases, for the temperature to settle (20)
#   OUT       where the recordings go (/var/lib/f250/storage/x264-bench, on the
#             data drive; MJPEG is ~500 MB a minute, so not a tmpfs)
#   CRF       x264's constant quality (pass=qual, quantizer=; 23, x264's default)
#   MAXRATE   x264's bit-rate ceiling in kbit/s (25000). x264enc's
#             `bitrate` (default 2048) is the VBV ceiling even in constant
#             quality, so without it every case comes out at ~2 Mbit/s
#   KEYINT    frames between keyframes (30: one a second)
#   TUNE      x264enc tune (empty; zerolatency drops lookahead and B-frames:
#             less video held in memory when the power goes, bigger files)
#   SRC       a GStreamer source to use instead of the camera, giving
#             image/jpeg; @W@ and @H@ are replaced by the case's size. For
#             trying the script without the camera, e.g.
#             SRC='videotestsrc is-live=true pattern=ball ! video/x-raw,width=@W@,height=@H@,framerate=30/1 ! jpegenc'
#
# Changes nothing on the Pi but OUT. Delete OUT when done.
#
# On a development image built before x264enc was added, install the two
# packages from the build VM's tmp/deploy/rpm/aarch64 first:
#   rpm -i --test gstreamer1.0-plugins-ugly-x264-*.rpm libx264-165-*.rpm
#   rpm -i gstreamer1.0-plugins-ugly-x264-*.rpm libx264-165-*.rpm
# Then, from the Mac:
#   ssh root@<pi> 'bash -s' < agl/scripts/x264-bench.sh
# (environment settings go before bash: ssh root@<pi> 'CASES=mjpeg bash -s' < ...)
#
# Status: [SIM] runs in Docker (Debian trixie's GStreamer 1.26) with
# SRC=videotestsrc, 2026-12-03: every case records, reads back 30 fps and
# reports. [BENCH] on the bench Pi (AGL 22.0.1, 2026-12-03; bench-log
# 2026-12-03), the rear camera on a lit, mostly still room. A dark or still
# picture makes x264 look cheaper than it is: the MJPEG-rate warning catches a
# missing picture, not a still one.
set -uo pipefail

DURATION="${DURATION:-60}"
WARMUP="${WARMUP:-5}"
REST="${REST:-20}"
OUT="${OUT:-/var/lib/f250/storage/x264-bench}"
CRF="${CRF:-23}"
KEYINT="${KEYINT:-30}"
MAXRATE="${MAXRATE:-25000}"
TUNE="${TUNE:-}"
SRC="${SRC:-}"
CASES="${CASES:-mjpeg ultrafast superfast veryfast ultrafast-720 ultrafast-view}"

die() { echo "x264-bench: $*" >&2; exit 1; }
num() { [[ "$2" =~ ^[0-9]+$ ]] || die "$1 must be a whole number: $2"; }
num DURATION "$DURATION"; num WARMUP "$WARMUP"; num REST "$REST"; num CRF "$CRF"; num KEYINT "$KEYINT"; num MAXRATE "$MAXRATE"
(( DURATION > WARMUP + 2 )) || die "DURATION must be more than WARMUP + 2"
for c in $CASES; do
  [[ " mjpeg ultrafast superfast veryfast ultrafast-720 ultrafast-view " == *" $c "* ]] || die "unknown case: $c"
done

command -v gst-launch-1.0 >/dev/null || die "gst-launch-1.0 not found"
for e in jpegdec matroskamux x264enc h264parse; do
  gst-inspect-1.0 "$e" >/dev/null 2>&1 || die "GStreamer element $e not found (x264enc: gstreamer1.0-plugins-ugly-x264)"
done
if [[ "$CASES" == *view* ]]; then
  gst-inspect-1.0 fpsdisplaysink >/dev/null 2>&1 || die "fpsdisplaysink not found (gstreamer1.0-plugins-bad-debugutilsbad)"
fi

# The rear camera: the capture node (index 0) of the USB device ff02:afa1.
find_rear() {
  local v dev
  for v in /sys/class/video4linux/video*; do
    [[ -e "$v/device" ]] || continue
    [[ "$(cat "$v/index" 2>/dev/null)" == 0 ]] || continue
    dev="$(readlink -f "$v/device")/.."
    if [[ "$(cat "$dev/idVendor" 2>/dev/null)" == ff02 && "$(cat "$dev/idProduct" 2>/dev/null)" == afa1 ]]; then
      echo "/dev/${v##*/}"
      return 0
    fi
  done
  return 1
}

if [[ -z "$SRC" ]]; then
  DEV="${DEV:-$(find_rear)}" || die "no rear camera (USB ff02:afa1) found; set DEV=/dev/videoN"
  [[ -c "$DEV" ]] || die "$DEV is not a V4L2 device"
  SRC="v4l2src device=$DEV do-timestamp=true ! image/jpeg,width=@W@,height=@H@,framerate=30/1"
  if [[ "$OUT" == /var/lib/f250/storage/* ]] && ! grep -q ' /var/lib/f250/storage ' /proc/mounts; then
    die "no data drive at /var/lib/f250/storage; set OUT= to somewhere with a few GB free (not a tmpfs)"
  fi
else
  DEV="(SRC)"
fi
mkdir -p "$OUT" || die "can't create $OUT"

TICK="$(getconf CLK_TCK 2>/dev/null || echo 100)"
TEMP_FILE=/sys/class/thermal/thermal_zone0/temp
FREQ_FILE=/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq

# utime + stime of a process, in clock ticks.
proc_ticks() { awk '{ print $14 + $15 }' "/proc/$1/stat" 2>/dev/null; }
# busy and total jiffies of all CPUs together.
sys_ticks() { awk '/^cpu / { t = 0; for (i = 2; i <= NF; i++) t += $i; print t - $5 - $6, t }' /proc/stat; }
temp_c() { [[ -r "$TEMP_FILE" ]] && awk '{ printf "%.1f", $1 / 1000 }' "$TEMP_FILE" || echo -; }
freq_mhz() { [[ -r "$FREQ_FILE" ]] && awk '{ printf "%d", $1 / 1000 }' "$FREQ_FILE" || echo -; }

x264() {
  local preset="$1" tune=""
  [[ -n "$TUNE" ]] && tune=" tune=$TUNE"
  echo "queue leaky=downstream max-size-buffers=30 max-size-bytes=0 max-size-time=0 ! videoconvert ! video/x-raw,format=I420 ! x264enc speed-preset=$preset pass=qual quantizer=$CRF bitrate=$MAXRATE key-int-max=$KEYINT$tune ! h264parse"
}

pipeline() {
  local name="$1" file="$2" w=1920 h=1080 src
  [[ "$name" == *-720 ]] && { w=1280; h=720; }
  src="${SRC//@W@/$w}"
  src="${src//@H@/$h}"
  case "$name" in
    mjpeg)
      echo "$src ! queue ! matroskamux ! filesink location=$file" ;;
    ultrafast|superfast|veryfast|ultrafast-720)
      echo "$src ! jpegdec ! $(x264 "${name%-720}") ! matroskamux ! filesink location=$file" ;;
    ultrafast-view)
      echo "$src ! jpegdec ! tee name=t t. ! queue leaky=downstream max-size-buffers=2 ! fpsdisplaysink name=view video-sink=fakesink text-overlay=false sync=false t. ! $(x264 ultrafast) ! matroskamux ! filesink location=$file" ;;
    *) return 1 ;;
  esac
}

# Frames in a recording and the seconds between its first and last frame.
read_back() {
  gst-launch-1.0 -v filesrc location="$1" ! matroskademux ! fakesink silent=false 2>/dev/null |
    awk '
      /last-message = chain/ {
        if (match($0, /pts: [0-9]+:[0-9]+:[0-9.]+/)) {
          split(substr($0, RSTART + 5, RLENGTH - 5), p, ":")
          s = p[1] * 3600 + p[2] * 60 + p[3]
          if (n == 0) first = s
          last = s
          n++
        }
      }
      END { printf "%d %.3f\n", n, (n > 1 ? last - first : 0) }'
}

RESULTS="$OUT/results.tsv"
{
  echo "# x264-bench $(date -u +%Y-%m-%dT%H:%M:%SZ) on $(uname -n), $(uname -r)"
  echo "# device $DEV, DURATION=$DURATION WARMUP=$WARMUP CRF=$CRF MAXRATE=$MAXRATE KEYINT=$KEYINT TUNE=${TUNE:-none}"
  echo "# image: $(. /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-unknown}"; cat /etc/f250-build 2>/dev/null)"
  echo "# load before: $(cut -d' ' -f1-3 /proc/loadavg); temp $(temp_c) C"
  for u in f250-dashboard f250-gateway f250-camera-manager; do
    systemctl is-active "$u" >/dev/null 2>&1 && echo "# $u active" || echo "# $u not active"
  done
  printf 'case\tcpu1\tsys\ttemp\ttemp_max\tmhz_min\tfps\tframes\tseconds\tmbit\tgb_h\tview\tformat\n'
} | tee "$RESULTS"

first=1
for name in $CASES; do
  file="$OUT/$name.mkv"
  log="$OUT/$name.log"
  pipe="$(pipeline "$name" "$file")" || die "unknown case: $name"
  if (( ! first && REST > 0 )); then sleep "$REST"; fi
  first=0
  rm -f "$file"
  echo "== $name: $pipe" >&2
  # shellcheck disable=SC2086 # the pipeline is words for gst-launch
  gst-launch-1.0 -e -v $pipe >"$log" 2>&1 &
  pid=$!

  sleep "$WARMUP"
  if ! kill -0 "$pid" 2>/dev/null; then
    tail -n 15 "$log" >&2
    die "$name: gst-launch stopped during the warm-up (is the camera in use? log: $log)"
  fi
  p0="$(proc_ticks "$pid")"; read -r b0 t0 < <(sys_ticks); s0=$SECONDS
  tmax="$(temp_c)"; fmin="$(freq_mhz)"
  while (( SECONDS - s0 < DURATION - WARMUP )); do
    sleep 1
    kill -0 "$pid" 2>/dev/null || break
    t="$(temp_c)"; f="$(freq_mhz)"
    [[ "$t" != - ]] && awk -v a="$t" -v b="$tmax" 'BEGIN { exit !(a > b) }' && tmax="$t"
    [[ "$f" != - && "$fmin" != - ]] && (( f < fmin )) && fmin="$f"
  done
  p1="$(proc_ticks "$pid")"; read -r b1 t1 < <(sys_ticks); el=$(( SECONDS - s0 ))
  kill -0 "$pid" 2>/dev/null || { tail -n 15 "$log" >&2; die "$name: gst-launch stopped early (log: $log)"; }
  kill -INT "$pid"
  for _ in $(seq 1 20); do kill -0 "$pid" 2>/dev/null || break; sleep 0.5; done
  kill -0 "$pid" 2>/dev/null && { kill "$pid"; echo "$name: no clean EOS in 10 s; killed" >&2; }
  wait "$pid" 2>/dev/null

  cpu1="$(awk -v a="$p0" -v b="$p1" -v t="$TICK" -v e="$el" 'BEGIN { printf "%.0f", (b - a) / t / e * 100 }')"
  sys="$(awk -v b0="$b0" -v b1="$b1" -v t0="$t0" -v t1="$t1" 'BEGIN { printf "%.0f", (b1 - b0) / (t1 - t0) * 100 }')"
  read -r frames secs < <(read_back "$file")
  bytes="$(stat -c %s "$file" 2>/dev/null || echo 0)"
  fps="$(awk -v n="$frames" -v s="$secs" 'BEGIN { printf "%.1f", (s > 0 ? (n - 1) / s : 0) }')"
  mbit="$(awk -v b="$bytes" -v s="$secs" 'BEGIN { printf "%.1f", (s > 0 ? b * 8 / s / 1e6 : 0) }')"
  gbh="$(awk -v b="$bytes" -v s="$secs" 'BEGIN { printf "%.2f", (s > 0 ? b / s * 3600 / 1e9 : 0) }')"
  view=-
  if [[ "$name" == *view* ]]; then
    view="$(grep -o 'average: [0-9.]*' "$log" | tail -n 1 | cut -d' ' -f2)"
    view="${view:--}"
  fi
  # What jpegdec gave the encoder: I420 needs no conversion, Y42B (4:2:2) does.
  format="$(grep -o 'jpegdec[^ ]*\.GstPad:src: caps = video/x-raw, format=(string)[A-Za-z0-9]*' "$log" | head -n 1 | sed 's/.*(string)//')"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$name" "$cpu1" "$sys" "$(temp_c)" "$tmax" "$fmin" "$fps" "$frames" "$secs" "$mbit" "$gbh" "$view" "${format:--}" |
    tee -a "$RESULTS"
  # The rear camera's MJPEG at 1080p30 was ~66 Mbit/s with a picture
  # (bench-log 2026-11-29); a flat frame from the adapter is ~10.
  if [[ "$name" == mjpeg ]] && awk -v m="$mbit" 'BEGIN { exit !(m < 20) }'; then
    echo "# WARNING: MJPEG at $mbit Mbit/s: the picture is probably dark, still or missing, and the x264 numbers will be too low" |
      tee -a "$RESULTS" >&2
  fi
done

if command -v vcgencmd >/dev/null; then
  echo "# $(vcgencmd get_throttled)" | tee -a "$RESULTS"
fi
echo "# recordings and logs in $OUT; delete it when done" | tee -a "$RESULTS"
