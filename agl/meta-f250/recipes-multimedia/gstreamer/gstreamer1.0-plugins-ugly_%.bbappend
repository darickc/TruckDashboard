# x264enc, for measuring a re-encode of the rear camera's MJPEG to H.264 on
# the Pi (ADR-0027 decision 3 and "To measure" item 2): the Pi 5 has no
# hardware H.264 encoder. oe-core's recipe builds no plugin by default
# (PACKAGECONFIG is ORC only); the x264 option builds against oe-core's x264
# (GPL-2.0-only, the plugin GPL with it) and splits it into
# gstreamer1.0-plugins-ugly-x264. Both recipes carry LICENSE_FLAGS
# "commercial" (codec patents), accepted for these two in agl-build.sh.
# Only the development image installs it (agl-f250.bb), as a bench tool.
PACKAGECONFIG:append = " x264"
