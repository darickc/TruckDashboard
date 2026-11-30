# The boot splash (ADR-0053): our image instead of meta-raspberrypi's
# raspberry. psplash builds one program per SPLASH_IMAGES entry, packaged as
# psplash-<outsuffix>; agl-f250-base.inc installs psplash-f250, which is
# /usr/bin/psplash through update-alternatives. psplash-start@fb0.service
# (psplash's fb.rules) shows it on the 7" panel's fb0 about 3 s after the
# kernel starts, until the compositor takes the screen.
#
# The PNG comes from tools/splash/make_splash.py (800x480, the panel's size;
# PACKAGECONFIG "fullscreen" centres it on the whole screen). :raspberrypi5
# outranks meta-raspberrypi's :rpi (MACHINE is the last machine override).
#
# No progress bar: AGL's demo colours (psplash_agldemo.inc) draw it black on
# white, which doesn't fit a dark image, and the boot is short.
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SPLASH_IMAGES:raspberrypi5 = "file://psplash-f250-img.png;outsuffix=f250"
PACKAGECONFIG:remove = "progress-bar"
