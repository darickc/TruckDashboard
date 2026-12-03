SUMMARY = "F-250 head unit system configuration"
DESCRIPTION = "What agl/scripts/stage1-setup.sh does to the prebuilt image, \
done at build time: the vehicle bus safety overrides (ADR-0015), the f250 \
user, the units and drop-ins from agl/rootfs, the persistent journal, and \
the f250-can and f250-storage tools."

require conf/include/f250-source.inc

inherit useradd allarch

# Stage 1 step 3. agl-driver, which runs the dashboard, joins the group in
# agl-users (agl-users_%.bbappend): it is created there.
USERADD_PACKAGES = "${PN}"
GROUPADD_PARAM:${PN} = "--system f250"
USERADD_PARAM:${PN} = "--system -g f250 -d /var/lib/f250 -M -s /bin/false -c 'F-250 head unit services' f250"

SYSD = "${sysconfdir}/systemd/system"

# Files only, nothing to build: the default tasks would run the repository's
# own Makefile.
do_configure[noexec] = "1"
do_compile[noexec] = "1"

# Units go where Stage 1 puts them (/etc/systemd/system), so --check compares
# the same paths on both kinds of image. Enabling and masking are the
# symlinks `systemctl enable` and `systemctl mask` would make.
# f250_wants <target> <unit>
f250_wants() {
    install -d ${D}${SYSD}/$1.wants
    ln -sf ../$2 ${D}${SYSD}/$1.wants/$2
}

do_install() {
    # agl/rootfs, as stage1-setup.sh step 4 installs it: helpers executable,
    # everything else 0644.
    (cd ${S}/agl/rootfs && find . -type f) | sort | while read -r f; do
        mode=0644
        case "$f" in ./opt/f250/libexec/*) mode=0755 ;; esac
        install -D -m $mode ${S}/agl/rootfs/$f ${D}/$f
    done

    # Stage 1 step 1, vehicle bus safety (ADR-0015): the demo's KUKSA CAN
    # provider and its vcan helper are masked. The networkd override that
    # leaves can* unmanaged is in agl/rootfs.
    for u in kuksa-can-provider.service can-dev-helper.service; do
        ln -sf /dev/null ${D}${SYSD}/$u
    done

    # BlueZ's mpris-proxy opens its own cover art session to the phone once
    # bluetoothd shows ObexPort, and a phone allows one per device
    # (ADR-0042). Nothing enables it but the image's
    # `systemctl --global preset-all`, so a user preset leaves it off. (Not
    # masked as Stage 1 does: preset-all reports a masked unit as "Failed to
    # preset", which fails do_rootfs's log check.)
    install -d ${D}${nonarch_libdir}/systemd/user-preset
    echo 'disable mpris-proxy.service' >${D}${nonarch_libdir}/systemd/user-preset/10-f250.preset

    # Stage 1 step 7. The demo homescreen is left out of the image (agl-f250.bb).
    f250_wants multi-user.target f250-gateway.service
    f250_wants multi-user.target f250-recorder.service
    f250_wants multi-user.target f250-power-manager.service
    f250_wants multi-user.target f250-navigation.service
    f250_wants multi-user.target f250-usb-export.service
    f250_wants multi-user.target f250-audio-manager.service
    f250_wants multi-user.target f250-knob-link.service
    # The clock from GPS while there is no network time (ADR-0049).
    f250_wants multi-user.target f250-gps-clock.service
    # Wi-Fi from the dashboard (ADR-0052).
    f250_wants multi-user.target f250-network.service
    f250_wants multi-user.target f250-can-auto.service
    # Hands-free on or off from AUDIO_CALL_MIC, before WirePlumber (ADR-0045).
    f250_wants multi-user.target f250-calls-config.service
    f250_wants graphical.target f250-camera-manager.service
    f250_wants graphical.target f250-dashboard.service
    f250_wants agl-compositor.service f250-dashboard.service

    # Root fills the card on the first boot (ADR-0022). Only in the images:
    # stage1-setup.sh installs the unit but doesn't enable it.
    f250_wants multi-user.target f250-grow-root.service

    # The settings backed up to the data drive daily, and put back early in
    # the boot after `f250-backup restore` (ADR-0056).
    f250_wants timers.target f250-backup.timer
    f250_wants sysinit.target f250-backup-restore.service

    # Persistent journal (step 4): /var/lib/journal, bind-mounted over the
    # tmpfs journal directory. Its group is set in pkg_postinst.
    f250_wants local-fs.target var-volatile-log-journal.mount
    install -d -m 2755 ${D}${localstatedir}/lib/journal

    # The tools `make deploy` installs, and agl/ for `stage1-setup.sh --check`.
    install -d ${D}/opt/f250/bin
    install -m 0755 ${S}/tools/pi/can.sh ${D}/opt/f250/bin/f250-can
    install -m 0755 ${S}/agl/scripts/storage.sh ${D}/opt/f250/bin/f250-storage
    install -m 0755 ${S}/agl/scripts/backup.sh ${D}/opt/f250/bin/f250-backup
    install -d ${D}/opt/f250/share/agl
    for d in boot flutter rootfs scripts configurations; do
        cp -R --no-preserve=ownership ${S}/agl/$d ${D}/opt/f250/share/agl/
    done

    # Which commit this image's head unit software was built from.
    echo "F250_SRCREV=${F250_SRCREV}" >${D}${sysconfdir}/f250-release
    echo "F250_BUILD=${F250_BUILD}" >>${D}${sysconfdir}/f250-release
}

# Your settings: an upgrade keeps them. Yocto's rpm packaging marks CONFFILES
# plain %config, never %config(noreplace), so rpm -U installs the new
# defaults over a changed /etc/default/f250 and moves yours to .rpmsave
# (bench-log 2026-12-03). The copy taken before the upgrade goes back after
# it, and the new defaults go beside it as .rpmnew (ADR-0056). Nothing to do
# when the image is built: there is no file yet.
pkg_preinst:${PN}() {
    cf=$D${sysconfdir}/default/f250
    if [ -f $cf ]; then
        cp -p $cf $cf.f250-upgrade
    fi
}

pkg_postinst:${PN}() {
    chgrp systemd-journal $D${localstatedir}/lib/journal
    cf=$D${sysconfdir}/default/f250
    if [ -f $cf.f250-upgrade ]; then
        if cmp -s $cf.f250-upgrade $cf; then
            rm -f $cf.f250-upgrade
        else
            mv -f $cf $cf.rpmnew
            mv -f $cf.f250-upgrade $cf
            echo "f250-system: kept your /etc/default/f250; the new defaults are in /etc/default/f250.rpmnew"
        fi
        if [ -f $cf.rpmsave ] && cmp -s $cf.rpmsave $cf; then
            rm -f $cf.rpmsave
        fi
    fi
}

CONFFILES:${PN} = "${sysconfdir}/default/f250"

FILES:${PN} = "${sysconfdir} /opt/f250 ${localstatedir}/lib/journal \
    ${nonarch_libdir}/systemd/user-preset /usr/local/share/wireplumber"

# What the scripts call, so the image needn't happen to carry it: bash;
# f250-can: ip (iproute2), candump (can-utils), lsusb (usbutils), timeout
# (coreutils); f250-storage: sfdisk, blkid, lsblk, findmnt (util-linux),
# mkfs.ext4 (e2fsprogs-mke2fs), smartctl (smartmontools: the drive's health;
# the stock AGL image has it, ours didn't, bench-log 2026-11-11); grow-root:
# sfdisk, partx, findmnt, blkid (util-linux), systemd-growfs (systemd);
# f250-backup: tar (BusyBox's), stat, cmp (diffutils);
# --check: cmp (diffutils). gps-clock's hwclock is BusyBox's, always in the
# image; util-linux-hwclock would replace it with one that writes /etc/adjtime
# (ADR-0049).
RDEPENDS:${PN} = "bash systemd iproute2 can-utils usbutils coreutils \
    util-linux-blkid util-linux-lsblk util-linux-findmnt e2fsprogs-mke2fs diffutils \
    util-linux-sfdisk util-linux-partx util-linux-mount util-linux-umount kmod \
    kernel-module-exfat smartmontools"
