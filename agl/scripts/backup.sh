#!/bin/bash
# The head unit's settings, kept on the data drive so a reflashed card can get
# them back (ADR-0056 part 1). Installed as /opt/f250/bin/f250-backup.
#
#   f250-backup save [--reason WORD]   save the settings now (make update does, first)
#   f250-backup daily                  what f250-backup.timer runs (see below)
#   f250-backup list                   the backups on the drive, newest last
#   f250-backup status                 the drive, the newest backup, a pending restore
#   f250-backup restore NAME [--yes] [--no-reboot]
#                                      put NAME's settings back, on the next boot
#   f250-backup apply-pending          what f250-backup-restore.service runs at boot
#
# What is saved: /etc/default/f250; the services' state directories
# (/var/lib/f250-dashboard, -camera, -power, -audio, -nav); the Wi-Fi networks
# (/var/lib/connman) and Bluetooth pairings (/var/lib/bluetooth); the SSH host
# keys. Not the data (/var/lib/f250: the telemetry database, traffic logs),
# not caches (.cache, and flutter-auto's shader cache in
# .flutter-auto/flutter_engine, rebuilt for each engine) and not files over
# 5 MiB. Each backup is a directory in /var/lib/f250/storage/backup/:
# files.tar, owners (each path's user, group and mode, by name: a new image
# may number its users differently) and the release it came from. Root only (0700); the Wi-Fi passwords and pairing keys
# are in it, as they are on the card.
#
# A backup identical to the newest one is not kept. The newest 60 are kept
# (F250_BACKUP_KEEP).
#
# The daily run never saves a fresh image's settings over a backup it might be
# restored from: until this root has been restored or saved by hand (or `make
# update`), it saves only when the drive has no backups yet, and otherwise
# logs how to restore or keep.
#
# A restore doesn't write over the running services: it stages the backup in
# /var/lib/f250-backup/pending and reboots; f250-backup-restore.service puts
# it in place early in the next boot, before connman, BlueZ and the head
# unit's services start.
#
# Nothing here touches the vehicle bus.
set -euo pipefail

ROOT="${F250_ROOT:-}"                                   # tests: a fake root
STORAGE="${F250_STORAGE:-$ROOT/var/lib/f250/storage}"
REQUIRE_MOUNT="${F250_REQUIRE_MOUNT:-1}"
KEEP="${F250_BACKUP_KEEP:-60}"
BK="$STORAGE/backup"
STATE="$ROOT/var/lib/f250-backup"
PENDING="$STATE/pending"
ADOPTED="$STATE/adopted"
MAX_KB=5120
SETTINGS=(etc/default/f250 var/lib/f250-dashboard var/lib/f250-camera var/lib/f250-power
  var/lib/f250-audio var/lib/f250-nav var/lib/connman var/lib/bluetooth)
NAME_RE='^[0-9]{8}T[0-9]{6}Z-[a-z0-9-]+$'

log() { echo "f250-backup: $*"; }
die() { echo "f250-backup: $*" >&2; exit 1; }

need_root() { [[ -n "$ROOT" || "$(id -u)" == 0 ]] || die "run as root"; }
# The drive is mounted when its directory is on another filesystem than the
# root. Not `mountpoint`: in f250-backup.service's sandbox, ReadWritePaths
# bind-mounts the directory on itself, so it is a mount point either way.
dev_of() { stat -c %d "$1" 2>/dev/null || stat -f %d "$1"; }
drive_ok() { [[ "$REQUIRE_MOUNT" == 0 ]] || { [[ -d "$STORAGE" ]] && [[ "$(dev_of "$STORAGE")" != "$(dev_of "$ROOT/")" ]]; }; }
now() { echo "${F250_NOW:-$(date -u +%Y%m%dT%H%M%SZ)}"; }

# user:group mode, by name (GNU stat on the Pi, BSD stat in the Mac's tests).
# A name with a space (macOS directory groups; never on the Pi) goes by
# number, so each line stays four fields.
owner_of() {
  local o
  o="$(stat -c '%U:%G %a' "$1" 2>/dev/null || stat -f '%Su:%Sg %Lp' "$1")"
  if [[ "${o% *}" =~ [[:space:]] ]]; then
    o="$(stat -c '%u:%g %a' "$1" 2>/dev/null || stat -f '%u:%g %Lp' "$1")"
  fi
  echo "$o"
}

backups() {   # the backups' names, oldest first
  local d
  [[ -d "$BK" ]] || return 0
  for d in "$BK"/*; do
    if [[ -d "$d" && -f "$d/files.tar" && "$(basename "$d")" =~ $NAME_RE ]]; then
      basename "$d"
    fi
  done | sort
}

lock() {
  mkdir -p "$STATE"
  chmod 0700 "$STATE"
  # A lock left by a crash goes after an hour.
  find "$STATE" -maxdepth 1 -name lock -mmin +60 -exec rmdir {} \; 2>/dev/null || true
  mkdir "$STATE/lock" 2>/dev/null || die "another f250-backup is running (else remove $STATE/lock)"
  trap 'rmdir "$STATE/lock" 2>/dev/null || true' EXIT
}

# The files to save, relative to the root, one per line; and their
# directories and files with owner and mode into $1.
collect() {
  local owners="$1" rel p kind
  : >"$owners"
  (
    cd "$ROOT/"
    for rel in "${SETTINGS[@]}" etc/ssh/ssh_host_*; do
      [[ -e "$rel" ]] || continue
      find "$rel" \( -name .cache -o -path '*/.flutter-auto/flutter_engine' \) -prune -o \( -type d -o -type f -o -type l \) -print
    done
  ) | while IFS= read -r rel; do
    p="$ROOT/$rel"
    if [[ -L "$p" ]]; then
      echo "$rel"
    elif [[ -d "$p" ]]; then
      echo "d $(owner_of "$p") $rel" >>"$owners"
    elif [[ -n "$(find "$p" -size +"${MAX_KB}"k)" ]]; then
      log "left out $rel: over $((MAX_KB / 1024)) MiB" >&2
    else
      echo "f $(owner_of "$p") $rel" >>"$owners"
      echo "$rel"
    fi
  done
}

save() {   # save <reason>
  local reason="$1" name part newest n old
  [[ "$reason" =~ ^[a-z0-9-]+$ ]] || die "the reason is one word: letters, digits, -"
  drive_ok || die "the data drive isn't mounted at $STORAGE: nothing saved (f250-storage status)"
  mkdir -p "$BK"
  chmod 0700 "$BK"
  name="$(now)-$reason"
  [[ ! -e "$BK/$name" ]] || die "$name exists already"
  part="$BK/.$name.part"
  rm -rf "$part"
  mkdir "$part"
  collect "$part/owners" >"$part/list"
  if [[ ! -s "$part/owners" ]]; then
    rm -rf "$part"
    die "no settings found to save"
  fi
  # Only the files listed, so nothing excluded slips in with a directory.
  xargs_tar "$part/files.tar" "$part/list"
  rm "$part/list"
  cp "$ROOT/etc/f250-release" "$part/release" 2>/dev/null || echo "unknown" >"$part/release"
  chmod 0600 "$part"/*
  newest="$(backups | tail -1)"
  if [[ -n "$newest" ]] && cmp -s "$part/files.tar" "$BK/$newest/files.tar" && cmp -s "$part/owners" "$BK/$newest/owners"; then
    rm -rf "$part"
    log "unchanged since $newest: nothing new kept"
  else
    mv "$part" "$BK/$name"
    log "saved $name ($(wc -l <"$BK/$name/owners" | tr -d ' ') paths, $(du -k "$BK/$name/files.tar" | cut -f1) KiB) in $BK"
  fi
  mkdir -p "$STATE"
  touch "$ADOPTED"
  n="$(backups | wc -l | tr -d ' ')"
  if (( n > KEEP )); then
    backups | head -n $((n - KEEP)) | while read -r old; do
      rm -rf -- "${BK:?}/$old"
      log "removed the old backup $old (keeping $KEEP)"
    done
  fi
}

xargs_tar() {   # xargs_tar <tar> <list>: tar the listed paths, from the root
  local -a files=()
  local f
  while IFS= read -r f; do files+=("$f"); done <"$2"
  if (( ${#files[@]} )); then
    tar -cf "$1" -C "$ROOT/" "${files[@]}"
  else
    head -c 10240 /dev/zero >"$1"   # an empty archive: directories only
  fi
}

daily() {
  if ! drive_ok; then
    log "the data drive isn't mounted: nothing saved"
    return 0
  fi
  if [[ ! -e "$ADOPTED" && -n "$(backups)" ]]; then
    log "this root's settings are new and the drive has backups (newest $(backups | tail -1)):" \
      "nothing saved, so the daily run can't push them out. To get them back: f250-backup restore NAME." \
      "To keep this root's settings instead: f250-backup save"
    return 0
  fi
  save daily
}

tops() {   # tops <owners>: the saved settings, as listed in SETTINGS, plus host keys
  local s
  for s in "${SETTINGS[@]}"; do
    if awk -v s="$s" '$4 == s { found = 1 } END { exit !found }' "$1"; then echo "  /$s"; fi
  done
  if grep -q ' etc/ssh/ssh_host_' "$1"; then echo "  /etc/ssh/ssh_host_* (the SSH host keys)"; fi
}

list() {
  local b
  [[ -n "$(backups)" ]] || { log "no backups in $BK"; return 0; }
  printf '%-28s %8s  %s\n' NAME KiB RELEASE
  backups | while read -r b; do
    printf '%-28s %8s  %s\n' "$b" "$(du -k "$BK/$b/files.tar" | cut -f1)" \
      "$(sed -n 's/^F250_SRCREV=//p' "$BK/$b/release" 2>/dev/null | cut -c1-10)"
  done
}

status() {
  if drive_ok; then echo "drive: $STORAGE mounted"; else echo "drive: $STORAGE not mounted"; fi
  echo "backups: $(backups | wc -l | tr -d ' '), newest: $(backups | tail -1)"
  if [[ -e "$ADOPTED" ]]; then echo "daily: saving this root's settings"
  else echo "daily: waiting (a fresh root: restore a backup, or f250-backup save to keep these)"; fi
  if [[ -d "$PENDING" ]]; then echo "pending: $(cat "$PENDING/name" 2>/dev/null), on the next boot"; fi
}

restore() {   # restore <name> <yes> <reboot>
  local name="$1" yes="$2" reboot="$3" answer
  [[ "$name" =~ $NAME_RE ]] || die "no backup named '$name' (f250-backup list)"
  drive_ok || die "the data drive isn't mounted at $STORAGE"
  [[ -f "$BK/$name/files.tar" && -f "$BK/$name/owners" ]] || die "no backup named $name in $BK (f250-backup list)"
  tar -tf "$BK/$name/files.tar" >/dev/null || die "$name's files.tar can't be read"
  echo "Restore the settings saved in $name (release $(sed -n 's/^F250_SRCREV=//p' "$BK/$name/release" 2>/dev/null | cut -c1-10)):"
  tops "$BK/$name/owners"
  if [[ "$yes" != 1 ]]; then
    read -r -p "They replace this root's on the next boot$([[ "$reboot" == 1 ]] && echo ', now'). Type yes: " answer
    [[ "$answer" == yes ]] || die "cancelled"
  fi
  rm -rf "$PENDING.part"
  mkdir -p "$PENDING.part"
  cp "$BK/$name/files.tar" "$BK/$name/owners" "$PENDING.part/"
  echo "$name" >"$PENDING.part/name"
  rm -rf "$PENDING"
  mv "$PENDING.part" "$PENDING"
  touch "$ADOPTED"
  log "$name staged in $PENDING: restored early in the next boot"
  if [[ "$reboot" == 1 ]]; then
    log "rebooting"
    ${F250_REBOOT:-systemctl reboot}
  fi
}

apply_pending() {
  local kind owner mode rel p name
  [[ -d "$PENDING" ]] || { log "nothing pending"; return 0; }
  name="$(cat "$PENDING/name" 2>/dev/null || echo '?')"
  # Directories first, so the files land in them, then each path's owner and
  # mode by name.
  while read -r kind owner mode rel; do
    if [[ "$kind" == d ]]; then mkdir -p "$ROOT/$rel"; fi
  done <"$PENDING/owners"
  if ! tar -xof "$PENDING/files.tar" -C "$ROOT/"; then
    rm -rf "$PENDING.failed"
    mv "$PENDING" "$PENDING.failed"
    die "restoring $name failed: kept in $PENDING.failed, settings as they were"
  fi
  while read -r kind owner mode rel; do
    p="$ROOT/$rel"
    if [[ ! -e "$p" ]]; then continue; fi
    chown "$owner" "$p" 2>/dev/null || log "$rel: no $owner on this image, left as is"
    chmod "$mode" "$p" || log "$rel: mode $mode not set"
  done <"$PENDING/owners"
  rm -rf "$PENDING"
  log "restored the settings from $name"
}

cmd="${1:-}"
[[ $# -gt 0 ]] && shift
case "$cmd" in
  save)
    need_root; reason=manual
    while [[ $# -gt 0 ]]; do
      case "$1" in --reason) reason="${2:-}"; shift 2 ;; *) die "usage: f250-backup save [--reason WORD]" ;; esac
    done
    lock; save "$reason" ;;
  daily) need_root; lock; daily ;;
  list) need_root; list ;;
  status) need_root; status ;;
  restore)
    need_root; name=""; yes=0; reboot=1
    while [[ $# -gt 0 ]]; do
      case "$1" in --yes) yes=1 ;; --no-reboot) reboot=0 ;; -*) die "unknown option $1" ;; *) name="$1" ;; esac
      shift
    done
    [[ -n "$name" ]] || die "usage: f250-backup restore NAME [--yes] [--no-reboot] (f250-backup list)"
    lock; restore "$name" "$yes" "$reboot" ;;
  apply-pending) need_root; lock; apply_pending ;;
  -h|--help|"") sed -n '2,36p' "$0" ;;
  *) die "usage: f250-backup save|daily|list|status|restore|apply-pending (f250-backup --help)" ;;
esac
