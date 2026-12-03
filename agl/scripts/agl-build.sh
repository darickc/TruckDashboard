#!/usr/bin/env bash
# Build the head unit image from source on the build host (Phase 5.4): the
# pinned AGL release plus this repository's layer, agl/meta-f250.
# Runs on the Linux build host (the Lima VM from `make build-vm`, or a PC);
# prepare it first with agl/scripts/setup-build-host.sh.
#
#   agl-build.sh            fetch the layers (once), configure, bitbake the image
#   agl-build.sh fetch      repo init + sync only
#   agl-build.sh setup      fetch + aglsetup.sh only (prints the config)
#
# Environment:
#   AGL_TOP     where the layers, downloads, sstate and build live ($HOME/agl)
#   FEATURES    aglsetup.sh features ("agl-demo agl-devel")
#   TARGET      bitbake targets ("agl-f250 agl-f250-release", or agl-f250 alone
#               when there is no key; agl-ivi-demo-flutter is AGL's own)
#   F250_AUTHORIZED_KEYS  root's SSH keys for both images ($AGL_TOP/f250-authorized_keys;
#               build-vm.sh copies the Mac's key there). The release image needs it.
#   F250_LAYER=0  leave meta-f250 out (only AGL's images build then)
#   F250_ALLOW_DIRTY=1  build although the checkout has uncommitted changes
#   F250_TIMEZONE  the time zone the dashboard's clock shows (America/Boise,
#               the owner's; a name under /usr/share/zoneinfo)
#   THREADS     BitBake tasks at once (8); JOBS make -j per task (nproc)
#   KEEP_WORK=1 keep each recipe's work directory (no rm_work; much more disk)
#
# meta-f250 builds the head unit's software from this checkout's HEAD commit
# (F250_REPO, F250_SRCREV in site.conf), while BitBake reads the layer's
# recipes from the working tree. Uncommitted changes would mix the two, so
# the build stops unless F250_ALLOW_DIRTY=1.
#
# The release, branch and machine come from agl/configurations/vimba.env.
# The manifest is AGL-repo's vimba_<release>.xml at the release tag; on
# 2026-11-06 it pinned the same layers and revisions as the manifest AGL
# published with the 22.0.1 Pi 5 image (raspberrypi5_repo_default.xml).
#
# Status: [BENCH] built agl-ivi-demo-flutter for raspberrypi5 in the build VM
# on 2026-11-07; the image boots on the Pi and runs Stage 1 (docs/hardware/bench-log.md).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../configurations/vimba.env
. "$HERE/../configurations/vimba.env"

MODE="${1:-build}"
AGL_TOP="${AGL_TOP:-$HOME/agl}"
FEATURES="${FEATURES:-agl-demo agl-devel}"
F250_AUTHORIZED_KEYS="${F250_AUTHORIZED_KEYS:-$AGL_TOP/f250-authorized_keys}"
if [[ -s "$F250_AUTHORIZED_KEYS" ]]; then
  TARGET="${TARGET:-agl-f250 agl-f250-release}"
else
  TARGET="${TARGET:-agl-f250}"
fi
F250_LAYER="${F250_LAYER:-1}"
F250_REPO="$(cd "$HERE/../.." && pwd)"
THREADS="${THREADS:-8}"
F250_TIMEZONE="${F250_TIMEZONE:-America/Boise}"
[[ "$F250_TIMEZONE" =~ ^[A-Za-z0-9_+/-]+$ ]] || { echo "F250_TIMEZONE: not a zone name: $F250_TIMEZONE" >&2; exit 2; }
JOBS="${JOBS:-$(nproc)}"
SRC="$AGL_TOP/$AGL_BRANCH-$AGL_RELEASE"
BUILD="$SRC/build-$AGL_MACHINE"
export PATH="$HOME/bin:$PATH"

say() { printf '\033[1m==> %s\033[0m\n' "$*"; }
die() { printf '\033[31m%s\033[0m\n' "$*" >&2; exit 1; }

[[ "$(uname -s)" == Linux ]] || die "run this on the Linux build host (make agl-build runs it in the VM)"
command -v repo >/dev/null || die "repo not found: run agl/scripts/setup-build-host.sh"

fetch() {
  mkdir -p "$SRC"
  cd "$SRC"
  if [[ ! -d .repo ]]; then
    say "repo init: AGL $AGL_RELEASE ($AGL_BRANCH)"
    repo init -q -u https://gerrit.automotivelinux.org/gerrit/AGL/AGL-repo \
      -b "refs/tags/$AGL_BRANCH/$AGL_RELEASE" -m "${AGL_BRANCH}_${AGL_RELEASE}.xml"
  fi
  # The manifest pins a release tag, so a checkout that is already there is
  # already right. Syncing it again only risks swapping meta-qt6 between
  # servers mid-tree, which repo refuses ("hooks is different").
  if [[ "$MODE" != fetch && -f .repo/project.list && -d meta-agl && -d external/meta-qt6 ]]; then
    say "Layers already fetched (agl-build.sh fetch to sync again)"
    return
  fi
  qt6_fallback
  say "repo sync"
  # --force-sync: replace a checkout whose source changed (the meta-qt6
  # fallback). Nothing in this tree is edited by hand.
  repo sync -q -j8 --no-clone-bundle --force-sync
}

# code.qt.io, meta-qt6's home, stopped answering on 2026-11-06 (from the Mac
# and the VM alike). When it is down, fetch the same pinned commit from a
# GitHub mirror instead. The manifest pins meta-qt6 by commit hash, so the
# files are identical whichever server provides them.
QT6_MIRROR="${QT6_MIRROR:-YoeDistro/meta-qt6}"
qt6_fallback() {
  local lm=.repo/local_manifests/qt6-mirror.xml rev
  if GIT_TERMINAL_PROMPT=0 GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=20 \
       git ls-remote https://code.qt.io/yocto/meta-qt6.git HEAD >/dev/null 2>&1; then
    rm -f "$lm"
    return
  fi
  rev="$(sed -n 's/.*name="yocto\/meta-qt6".*revision="\([0-9a-f]\{40\}\)".*/\1/p' .repo/manifests/"${AGL_BRANCH}_${AGL_RELEASE}.xml")"
  [[ -n "$rev" ]] || die "code.qt.io is unreachable and meta-qt6 is not pinned to a commit in the manifest"
  say "code.qt.io unreachable: meta-qt6 $rev from github.com/$QT6_MIRROR"
  mkdir -p .repo/local_manifests
  cat > "$lm" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!-- Written by agl/scripts/agl-build.sh while code.qt.io is unreachable. -->
<manifest>
  <remove-project name="yocto/meta-qt6"/>
  <project name="$QT6_MIRROR" path="external/meta-qt6" remote="github" revision="$rev"/>
</manifest>
EOF
}

setup() {
  cd "$SRC"
  say "aglsetup.sh -m $AGL_MACHINE: $FEATURES"
  # aglsetup.sh is meant to be sourced; it leaves us in the build directory.
  # shellcheck disable=SC1091
  set +u; source meta-agl/scripts/aglsetup.sh -f -m "$AGL_MACHINE" -b "$BUILD" $FEATURES; set -u

  # Our settings, in their own file so aglsetup.sh can rewrite local.conf.
  # Downloads and sstate sit outside the release tree, so a later release or
  # meta-f250 reuses them.
  cat > conf/site.conf <<EOF
# Written by agl/scripts/agl-build.sh. Edit the script, not this file.
DL_DIR = "$AGL_TOP/downloads"
SSTATE_DIR = "$AGL_TOP/sstate-cache"
# The hash-equivalence database beside the shared sstate, as BitBake's own
# warning recommends, so another build directory (meta-f250) can reuse it.
BB_HASHSERVE_DB_DIR = "\${SSTATE_DIR}"
BB_NUMBER_THREADS = "$THREADS"
PARALLEL_MAKE = "-j $JOBS"
# Fetch sources from AGL's mirror first, as AGL's own release builds do.
PREMIRRORS:prepend = " \\
git://.*/.*   https://download.automotivelinux.org/AGL/mirror/ \\
ftp://.*/.*   https://download.automotivelinux.org/AGL/mirror/ \\
http://.*/.*  https://download.automotivelinux.org/AGL/mirror/ \\
https://.*/.* https://download.automotivelinux.org/AGL/mirror/ \\
"
# FFmpeg's H.264 decoder for the cameras (avdec_h264; meta-f250's
# agl-f250-base.inc). Both recipes carry LICENSE_FLAGS "commercial" (codec
# patents); accepted for these two only, as meta-agl-ic-container does.
LICENSE_FLAGS_ACCEPTED += "commercial_gstreamer1.0-libav commercial_ffmpeg"
# x264enc, a bench tool in the development image (ADR-0027, re-encoding the
# rear camera): gst-plugins-ugly and x264 carry the same flag.
LICENSE_FLAGS_ACCEPTED += "commercial_gstreamer1.0-plugins-ugly commercial_x264"
# No U-Boot (ADR-0053): the Pi's firmware loads the kernel itself, as
# kernel_2712.img, with the same device tree and cmdline.txt. U-Boot took
# about 0.8 s [BENCH] (bench-log 2026-11-29), and without it the firmware can
# boot from the NVMe. AGL's agl_raspberrypi.inc sets it to 1 with "=" in
# local.conf, read after this file, so forcevariable.
RPI_USE_U_BOOT:forcevariable = "0"
# The local time zone (owner, 2026-11-30): tzdata links /etc/localtime to it.
# Only the dashboard shows local time (its clock, "set at"); the services log
# and record in UTC, and the RTC stays in UTC. AGL leaves it at Universal.
DEFAULT_TIMEZONE = "$F250_TIMEZONE"
EOF
  if [[ "$F250_LAYER" == 1 ]]; then
    f250_layer
  fi
  if [[ "${KEEP_WORK:-0}" != 1 ]]; then
    # Delete each recipe's work directory once it is built: the main saving
    # in disk (docs/setup/linux-build-host.md).
    echo 'INHERIT += "rm_work"' >> conf/site.conf
  fi
  say "Configured $BUILD"
  grep -E '^(MACHINE|DISTRO|require)' conf/local.conf || true
}

# meta-f250 and the commit it builds. The repository is the build host's
# checkout (in the VM, the Mac's, mounted read-only at the same path).
f250_layer() {
  local rev n dirty
  command -v git >/dev/null || die "git not found"
  rev="$(git -C "$F250_REPO" rev-parse HEAD)" || die "$F250_REPO is not a git checkout"
  # The commit's number, so its packages' versions order (ADR-0056).
  n="$(git -C "$F250_REPO" rev-list --count HEAD)" || die "can't count the commits in $F250_REPO"
  dirty="$(git -C "$F250_REPO" status --porcelain)"
  if [[ -n "$dirty" ]]; then
    if [[ "${F250_ALLOW_DIRTY:-0}" == 1 ]]; then
      say "WARNING: uncommitted changes; the software is built from $rev, the recipes from the working tree"
    else
      printf '%s\n' "$dirty" >&2
      die "uncommitted changes in $F250_REPO: commit them (the image is built from HEAD), or F250_ALLOW_DIRTY=1"
    fi
  fi
  cat >> conf/site.conf <<EOF
# The head unit's software: agl/meta-f250, built from this commit.
F250_REPO = "$F250_REPO"
F250_SRCREV = "$rev"
F250_BUILD = "$n"
EOF
  if [[ -s "$F250_AUTHORIZED_KEYS" ]]; then
    printf '# Root SSH keys for both images (ADR-0021).\nF250_AUTHORIZED_KEYS = "%s"\n' "$F250_AUTHORIZED_KEYS" >> conf/site.conf
  else
    say "No SSH key at $F250_AUTHORIZED_KEYS: the release image is skipped, and the development image has no key"
  fi
  if ! grep -q "$F250_REPO/agl/meta-f250" conf/bblayers.conf; then
    printf '\n# Added by agl/scripts/agl-build.sh\nBBLAYERS += "%s"\n' "$F250_REPO/agl/meta-f250" >> conf/bblayers.conf
  fi
  say "meta-f250 from $F250_REPO at ${rev:0:12} (build $n)"
}

build() {
  mkdir -p "$AGL_TOP/logs"
  local log
  log="$AGL_TOP/logs/${TARGET// /+}-$(date +%Y%m%d-%H%M%S).log"
  say "bitbake $TARGET (log: $log)"
  local start=$SECONDS rc=0
  # shellcheck disable=SC2086 # TARGET is a list of targets
  bitbake $TARGET 2>&1 | tee "$log" || rc=$?
  # The result goes in the log too, so it survives the terminal or tmux.
  {
    say "bitbake exit $rc after $(( (SECONDS - start) / 60 )) min"
    df -h "$AGL_TOP" | tail -1
    ls -lh "$BUILD/tmp/deploy/images/$AGL_MACHINE/"*.wic* 2>/dev/null || true
  } 2>&1 | tee -a "$log"
  return $rc
}

case "$MODE" in
  fetch) fetch ;;
  setup) fetch; setup ;;
  build) fetch; setup; build ;;
  *) die "usage: $0 [build|fetch|setup]" ;;
esac
