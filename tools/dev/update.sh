#!/usr/bin/env bash
# `make update PI=<host>`: install the head unit's packages from the last
# `make agl-build` on a Pi running our image, without reflashing (ADR-0056
# part 1).
#
#   make update PI=<host>                 copy the packages out of the build VM, install, restart
#   make update PI=<host> RPMS=<dir>      install the packages already in <dir> (make build-vm CMD=rpms)
#   make update PI=<host> DRY_RUN=1       check them on the Pi (rpm --test), change nothing
#   make update PI=<host> REBOOT=1        reboot instead of restarting the services
#   make update PI=<host> OLDER=1         allow an older build (going back)
#
# PI is an SSH destination; the user defaults to root. The packages are
# f250-services, f250-dashboard and f250-system. Before installing, the Pi's
# settings are saved to the data drive (f250-backup save --reason update).
# A changed /etc/default/f250 is kept and the new defaults written beside it
# as .rpmnew: by f250-system's own %pre and %post, since rpm on its own would
# replace it (Yocto marks CONFFILES plain %config; bench-log 2026-12-03).
# Packages built before b0ee453 have no such scriptlets (OLDER=1 back to
# one), so this script does the same after rpm: an update never changes the
# settings file.
#
# Keep the ignition on, or the Pi on bench power, until it finishes: after
# ignition off the DCDC-USB cuts the power whatever rpm is doing
# (docs/architecture/power-states.md). A cut mid-install can leave the
# packages half installed; reflashing (and f250-backup restore) is then the
# way back.
#
# Needs an image built with package management: the development image, and
# the release image built after ADR-0056 (rpm and its database; earlier
# release images had none). A Stage 1 card (AGL's own image) has no f250
# packages: use `make deploy` there.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

PI="${PI:-}"
RPMS="${RPMS:-}"
DRY_RUN="${DRY_RUN:-0}"
REBOOT="${REBOOT:-0}"
OLDER="${OLDER:-0}"
REMOTE=/var/tmp/f250-update
PACKAGES=(f250-services f250-dashboard f250-system)

say() { printf '\033[1m==> %s\033[0m\n' "$*"; }
die() { printf '\033[31m%s\033[0m\n' "$*" >&2; exit 1; }

[[ -n "$PI" ]] || die "usage: make update PI=<host> [RPMS=<dir>] [DRY_RUN=1] [REBOOT=1] [OLDER=1]"
[[ "$PI" == *@* ]] || PI="root@$PI"

if [[ -z "$RPMS" ]]; then
  say "Copy the last build's packages out of the build VM"
  tools/dev/build-vm.sh rpms
  RPMS="$(ls -td build/agl/rpm/*/ | head -1)"
  RPMS="${RPMS%/}"
fi
[[ -d "$RPMS" ]] || die "$RPMS: no such directory"
files=()
for p in "${PACKAGES[@]}"; do
  f="$(ls "$RPMS/$p"-[0-9]*.rpm 2>/dev/null | head -1 || true)"
  [[ -n "$f" ]] || die "no $p package in $RPMS"
  files+=("$f")
done
built="$(cat "$RPMS/F250_SRCREV" 2>/dev/null || echo unknown)"
head="$(git rev-parse HEAD)"
if [[ "$built" != "$head" ]]; then
  say "Note: built from ${built:0:10}; this checkout is at ${head:0:10}"
fi

say "Check $PI"
ssh "$PI" 'set -e
  [ "$(uname -m)" = aarch64 ] || { echo "not aarch64: $(uname -m)"; exit 1; }
  command -v rpm >/dev/null || { echo "no rpm on this image: a release image from before ADR-0056 needs reflashing once"; exit 1; }
  rpm -q f250-system >/dev/null || { echo "no f250 packages: not our image (a Stage 1 card takes make deploy)"; exit 1; }
  echo "installed:"; rpm -q f250-services f250-dashboard f250-system | sed "s/^/  /"
  sed "s/^/  /" /etc/f250-release
  df -h /usr | tail -1 | awk "{ print \"  free on /: \" \$4 }"' || die "$PI isn't ready for an update (above)"

say "Copy ${#files[@]} packages to $PI:$REMOTE"
ssh "$PI" "rm -rf $REMOTE && mkdir -p $REMOTE"
scp -q "${files[@]}" "$PI:$REMOTE/"

opts=""
[[ "$OLDER" == 1 ]] && opts="--oldpackage"

say "Check them on the Pi (rpm --test)"
if ! out="$(ssh "$PI" "cd $REMOTE && rpm -U --test $opts *.rpm" 2>&1)"; then
  echo "$out" | sed 's/^/  /'
  if grep -q 'is already installed' <<<"$out" && ! grep -q 'which is newer than' <<<"$out"; then
    ssh "$PI" "rm -rf $REMOTE"
    say "Already installed: nothing to do"
    exit 0
  fi
  grep -q 'which is newer than' <<<"$out" && die "the Pi has a newer build. OLDER=1 to go back to this one"
  die "rpm refused the packages (above)"
fi
echo "  ok"
if [[ "$DRY_RUN" == 1 ]]; then
  ssh "$PI" "rm -rf $REMOTE"
  say "DRY_RUN=1: nothing installed"
  exit 0
fi

say "Save the Pi's settings to the data drive"
ssh "$PI" 'if command -v /opt/f250/bin/f250-backup >/dev/null; then
    /opt/f250/bin/f250-backup save --reason update || echo "  not saved (above): carrying on"
  else
    echo "  this image has no f250-backup yet: not saved"
  fi'

say "Install (keep the power on until this finishes)"
ssh "$PI" "cd $REMOTE && cp -p /etc/default/f250 f250.before && rpm -U -v $opts *.rpm" \
  || die "rpm failed: the Pi may be half updated. Run make update again; if it won't boot, reflash"
# The settings as they were before rpm, the new defaults as .rpmnew (above).
ssh "$PI" "cd /etc/default && if ! cmp -s $REMOTE/f250.before f250; then
    mv -f f250 f250.rpmnew && cp -p $REMOTE/f250.before f250 && echo '  /etc/default/f250 put back as it was'
  fi
  if [ -f f250.rpmsave ] && cmp -s f250.rpmsave f250; then rm -f f250.rpmsave; fi
  rm -rf $REMOTE && systemctl daemon-reload"
ssh "$PI" 'ls /etc/default/f250.rpmnew 2>/dev/null && echo "  /etc/default/f250 kept: compare it with the new defaults in /etc/default/f250.rpmnew" || true'

if [[ "$REBOOT" == 1 ]]; then
  say "Reboot"
  ssh "$PI" 'systemctl reboot' || true
  say "Rebooting; check it with: make logs PI=${PI#root@}"
  exit 0
fi

say "Restart the head unit's services"
ssh "$PI" 'set -e
  units="$(systemctl list-units --type=service --state=running --no-legend --plain "f250-*" | cut -d" " -f1 | tr "\n" " ")"
  echo "  $units"
  [ -z "$units" ] || systemctl restart $units
  # Timers the update added (wanted by timers.target) start at the next boot; start them now.
  for t in $(systemctl list-unit-files --type=timer --state=enabled --no-legend "f250-*" | cut -d" " -f1); do
    systemctl start "$t"
  done
  sleep 5
  echo "now:"; rpm -q f250-services f250-dashboard f250-system | sed "s/^/  /"
  sed "s/^/  /" /etc/f250-release
  failed="$(systemctl list-units --state=failed --no-legend --plain "f250-*" | cut -d" " -f1)"
  if [ -n "$failed" ]; then echo "  FAILED: $failed (journalctl -u <unit> -b)"; exit 1; fi
  echo "  no f250 unit failed"'
say "Updated. Units new to this update that run at boot (in sysinit.target) start with the next reboot."
