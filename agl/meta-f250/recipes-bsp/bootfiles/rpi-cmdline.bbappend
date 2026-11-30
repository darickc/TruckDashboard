# The kernel command line (cmdline.txt; ADR-0053).
#
# quiet: the serial console (console=serial0,115200, which AGL keeps on) took
# every kernel and systemd message at 115200 baud, and the boot waited for
# it: the dashboard was on screen 13.3 s after the kernel started without
# quiet, 8.8-9.9 s with it [BENCH] (bench-log 2026-11-29). Warnings and
# errors still reach the console; everything is in the journal.
#
# logo.nologo, vt.global_cursor_default=0: no raspberries and no blinking
# cursor on the panel before the splash (psplash, recipes-core/psplash).
CMDLINE:append = " quiet logo.nologo vt.global_cursor_default=0"
