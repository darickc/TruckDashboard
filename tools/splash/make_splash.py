#!/usr/bin/env python3
"""The boot splash (psplash) image: agl/meta-f250/recipes-core/psplash/files/psplash-f250-img.png.

    python3 tools/splash/make_splash.py            # write it
    python3 tools/splash/make_splash.py --check    # fail if the file differs

800x480, the 7" panel's size (fb0 on the bench Pi, 2026-11-29), so psplash
(built with its fullscreen option) fills the screen with it. The colours are
the dashboard's night palette (apps/infotainment/lib/ui/theme.dart); the font
is the Noto Sans the map already ships (OFL, assets/map/fonts). Needs Pillow.
"""
import argparse
import io
import pathlib
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "agl/meta-f250/recipes-core/psplash/files/psplash-f250-img.png"
FONT = ROOT / "apps/infotainment/assets/map/fonts/NotoSans-Medium.ttf"

W, H = 800, 480
BACKGROUND = (0x0B, 0x0D, 0x10)
TEXT = (0xE8, 0xEA, 0xED)
TEXT_DIM = (0x8C, 0x93, 0x9D)
ACCENT = (0x58, 0xA6, 0xFF)


def render() -> bytes:
    img = Image.new("RGB", (W, H), BACKGROUND)
    d = ImageDraw.Draw(img)
    big = ImageFont.truetype(str(FONT), 132)
    small = ImageFont.truetype(str(FONT), 34)
    d.text((W / 2, H / 2 - 30), "F-250", font=big, fill=TEXT, anchor="ms")
    d.rectangle((W / 2 - 150, H / 2 + 2, W / 2 + 150, H / 2 + 5), fill=ACCENT)
    d.text((W / 2, H / 2 + 60), "6.0L Power Stroke", font=small, fill=TEXT_DIM, anchor="ms")
    buf = io.BytesIO()
    img.save(buf, "PNG", optimize=True)
    return buf.getvalue()


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="fail if the committed image differs")
    args = ap.parse_args()
    png = render()
    if args.check:
        if not OUT.exists() or OUT.read_bytes() != png:
            print(f"{OUT.relative_to(ROOT)} is out of date: python3 tools/splash/make_splash.py", file=sys.stderr)
            return 1
        print(f"{OUT.relative_to(ROOT)} up to date")
        return 0
    OUT.write_bytes(png)
    print(f"wrote {OUT.relative_to(ROOT)} ({len(png)} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
