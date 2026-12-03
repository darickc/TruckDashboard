# What both head unit images have (ADR-0021): AGL's compositor image plus
# the F-250 software and what it needs, and nothing of the demo's.
#
# agl-image-compositor (meta-agl-core) gives the boot and machine packages,
# connman, agl-compositor and
# agl-users (agl-driver). The demo image added on top of it: KUKSA and the
# HVAC, radio and audio-mixer services, Qt and the navigation demo, gpsd,
# oFono, rtl-sdr, mpd, text-to-speech, the CJK fonts, applaunchd and the demo
# apps. None of those is used here; each Phase 6 feature brings what it needs
# (PipeWire came back with the audio manager; gpsd with GPS).
require recipes-platform/images/agl-image-compositor.bb

# No "splash" feature: AGL removes it on the Pi (agl_raspberrypi.inc, "Psplash
# causes crash on first boot on RPi"). The splash is psplash-f250 (ADR-0053,
# recipes-core/psplash): psplash with our image, /usr/bin/psplash. The demo's
# psplash-portrait-config installed only psplash's scripts and drop-ins for a
# rotated screen, never the program, so the panel stayed dark until the
# compositor started [BENCH] (bench-log 2026-11-29).
IMAGE_FEATURES += "ssh-server-openssh"

IMAGE_INSTALL += " \
    weston-ini-conf-flutter \
    psplash-f250 \
    ttf-dejavu-sans \
    ttf-dejavu-sans-mono \
    bluez5 \
    avahi-daemon \
    rsync \
    f250-system \
    f250-services \
    f250-dashboard \
    gstreamer1.0 \
    gstreamer1.0-plugins-good-video4linux2 \
    gstreamer1.0-plugins-good-jpeg \
    gstreamer1.0-plugins-base-videoconvertscale \
    gstreamer1.0-plugins-bad-waylandsink \
    gstreamer1.0-plugins-good-matroska \
    gstreamer1.0-plugins-good-multifile \
    gstreamer1.0-plugins-bad-videoparsersbad \
    gstreamer1.0-libav \
    gstreamer1.0-plugins-base-app \
    gpsd \
    gpsd-conf \
    gpsd-udev \
    valhalla \
    packagegroup-pipewire \
    pipewire-tools \
    wireplumber-config-agl \
    wireplumber-policy-config-agl \
    pipewire-modules-echo-cancel \
    pipewire-spa-plugins-aec-webrtc \
    flite \
    piper \
    piper-voice-en-us-ljspeech \
    curl \
    ca-certificates \
"

# curl and ca-certificates: navigation's requests to Mapbox (ADR-0052), one
# curl per request.
#
# weston-ini-conf-flutter: the compositor's configuration for flutter-auto
# (agl-compositor-init needs some weston-ini; this is the one the Flutter
# demo used). The dashboard has no fonts of its own, so the system's sans
# (DejaVu) draws it. bluez5: the gateway reaches the MX+ over RFCOMM. rsync:
# `make deploy` copies with it. avahi-daemon: the Pi answers as
# raspberrypi5.local (the demo image got avahi only through PipeWire).
#
# GStreamer for the cameras (Phase 6.6, camera-policy.md): v4l2src for UVC
# cameras, jpegdec for their MJPEG, videoconvert/videoscale, and waylandsink:
# camera-manager shows each camera in a window of its own (ADR-0009, accepted
# 2026-11-09). gstreamer1.0 holds gst-launch-1.0, which camera-manager runs
# (ADR-0026); the plugins already pull it in, named here because the service
# depends on the tool itself. appsink, the Flutter-texture option's sink, left with that
# decision. Names from the 22.0.1 demo image's manifest.
#
# gpsd for the GPS receiver (Phase 6.4, ADR-0030): services/navigation is
# its client on 127.0.0.1:2947. gpsd-udev starts it for a USB receiver when
# one is plugged in; gpsd-conf is its /etc/default/gpsd. Names from the 22.0.1
# demo image's manifest, which had all three (and gpsd-machine-conf, left out:
# its contents are UNVERIFIED). UNVERIFIED in a meta-f250 build until the
# next `make agl-build`.
#
# PipeWire for audio (Phase 6.1, ADR-0039): packagegroup-pipewire (pipewire,
# its modules and SPA plugins with bluez5 and the filter-chain, WirePlumber,
# pipewire-alsa) from meta-agl/meta-pipewire, AGL's split WirePlumber
# instances and its role policy (wireplumber-config-agl,
# wireplumber-policy-config-agl: Multimedia ducked under Navigation), and
# pipewire-tools for pw-cli, which audio-manager uses to change the fader
# live. audio-manager runs `pipewire -c` for the speakers' filter-chain.
# Names from the 22.0.1 tree's recipes and build's deploy/rpm; UNVERIFIED in
# a meta-f250 build until the next `make agl-build`.
#
# Echo cancellation for phone calls (ADR-0045 decision 3):
# pipewire-modules-echo-cancel and the WebRTC canceller,
# pipewire-spa-plugins-aec-webrtc, which meta-f250's pipewire bbappend builds
# (AGL's PACKAGECONFIG leaves it out). pipewire-spa-plugins-meta would pull
# both in; they are named so the build fails if the canceller goes missing.
# f250-echo-cancel.service runs it. Built 2026-11-14 (bitbake pipewire:
# pipewire-spa-plugins-aec-webrtc, needing webrtc-audio-processing-2 2.1).
#
# flite: Flite+hts_engine 1.06 from meta-agl-demo (BSD-3-Clause; its
# flite-voicedata voice is CC-BY-3.0), audio-manager's voice for spoken
# directions through /opt/f250/libexec/speak-prompt (ADR-0039 decision 9).
# pw-play, which plays the prompt, is pipewire-tools' pw-cat, built when the
# distro has agl-devel (meta-pipewire's pipewire bbappend), as this build
# configuration does.
#
# piper and piper-voice-en-us-ljspeech (ADR-0048, recipes-multimedia/piper):
# libpiper, onnxruntime and espeak-ng-data in /opt/f250/piper, and the
# owner's voice in /opt/f250/piper/voices, which f250-tts.service keeps
# loaded for speak-prompt; Flite stays as its fallback. About 100 MB.
#
# valhalla: valhalla_service, which services/navigation runs once per route
# (ADR-0035; recipes-navigation/valhalla). Its routing data comes on the map
# stick (ADR-0033 amendment).
#
# Recording front and rear (ADR-0027): matroskamux (matroska) and
# splitmuxsink (multifile), from gst-plugins-good. matroska pulls
# libgstriff-1.0-0 and libgstpbutils-1.0-0. Names from the build's
# deploy/rpm; [BENCH] 2026-11-10 installed by hand on 6114c52, recording.
#
# H.264 cameras (ADR-0027 amendment, 2026-11-29): h264parse
# (gst-plugins-bad's videoparsersbad), which the recording branch needs for
# a camera that sends H.264, and avdec_h264 (gstreamer1.0-libav, FFmpeg's
# decoder) for showing it: the Pi 5 has no hardware H.264 decoder. Both
# recipes carry LICENSE_FLAGS "commercial" (codec patents), which
# agl-build.sh accepts for these two recipes only, as AGL's own
# meta-agl-ic-container does.
#
# The time stamp in each recording (ADR-0027 amendment, 2026-12-03):
# camera-manager writes it as a subtitle track from an appsrc, which is
# gst-plugins-base's app plugin (gstreamer1.0-plugins-base-app, pulling
# libgstapp-1.0-0). The image had neither; without them camera-manager
# records video only and says so. Names from the build's deploy/rpm.

# root's SSH key, from the build host (agl-build.sh puts the file's path in
# site.conf). Root logs in with it; the release image has no other way in
# over the network.
F250_AUTHORIZED_KEYS ??= ""
ROOTFS_POSTPROCESS_COMMAND += "${@'f250_root_authorized_keys ' if d.getVar('F250_AUTHORIZED_KEYS') else ''}"
do_rootfs[file-checksums] += "${@'%s:True' % d.getVar('F250_AUTHORIZED_KEYS') if d.getVar('F250_AUTHORIZED_KEYS') else ''}"

f250_root_authorized_keys() {
    install -d -m 0700 ${IMAGE_ROOTFS}${ROOT_HOME}/.ssh
    install -m 0600 ${F250_AUTHORIZED_KEYS} ${IMAGE_ROOTFS}${ROOT_HOME}/.ssh/authorized_keys
}

# oFono comes with connman (its 3g option) and its package enables it as it
# is installed. OE's own preset step runs in enable-only mode, so the disable
# line in 00-f250.preset can't undo that here: disable it explicitly. Nothing
# D-Bus-activates it, so disabled is off.
ROOTFS_POSTPROCESS_COMMAND += "f250_disable_units "
f250_disable_units() {
    systemctl --root="${IMAGE_ROOTFS}" disable ofono.service
}
