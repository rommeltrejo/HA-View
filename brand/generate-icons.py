#!/usr/bin/env python3
"""Generate every HA View app icon from the master design.

The design: a white house (roof + body + arched door cutout) on a
mint-to-deep-teal vertical gradient, drawn at 4x and downscaled for
crisp edges. Full square, no transparency, no rounded corners in the
artwork - each platform applies its own mask.

Run from anywhere: python3 brand/generate-icons.py
Outputs:
  brand/app-icon-1024.png            the master (also the iOS/macOS 1024)
  src/ios/.../AppIcon.appiconset/    15 PNGs (same filenames as Contents.json)
  src/android/.../mipmap-*/          5 legacy launcher PNGs
  src/macos/.../AppIcon.appiconset/  7 PNGs + a written Contents.json
  src/windows/runner/resources/app_icon.ico   16/32/48/256
Linux bundles no icon in this repo (no .desktop file), so nothing there.
"""

import json
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
BRAND = os.path.join(ROOT, "brand")

SIZE = 1024          # master size
SS = 4               # supersample factor for the glyph
TOP = (53, 177, 131)     # mint teal
BOTTOM = (21, 115, 71)   # deep green teal


def gradient(size):
    """Vertical TOP -> BOTTOM gradient, size x size."""
    strip = Image.new("RGB", (1, size))
    px = strip.load()
    for y in range(size):
        t = y / (size - 1)
        px[0, y] = tuple(int(TOP[c] + (BOTTOM[c] - TOP[c]) * t) for c in range(3))
    return strip.resize((size, size))


def house_mask(size):
    """White house glyph as an L mask, drawn at 4x then downscaled.

    Geometry is in 1024-space: roof apex y=285, eaves y=505,
    body x 330-694, y 500-745, door x 462-562 with an arched top.
    """
    w = size * SS
    s = SS  # scale factor from 1024-space to mask-space (size == 1024)
    m = Image.new("L", (w, w), 0)
    d = ImageDraw.Draw(m)
    d.polygon([(512 * s, 285 * s), (245 * s, 505 * s), (779 * s, 505 * s)],
              fill=255)                                   # roof
    d.rectangle([330 * s, 500 * s, 694 * s, 745 * s], fill=255)  # body
    d.rounded_rectangle([462 * s, 615 * s, 562 * s, 760 * s],
                        radius=50 * s, fill=0)            # door cutout
    return m.resize((size, size), Image.LANCZOS)


def master():
    bg = gradient(SIZE)
    white = Image.new("RGB", (SIZE, SIZE), (255, 255, 255))
    bg.paste(white, (0, 0), house_mask(SIZE))
    return bg


def save_png(img, path, size):
    out = img if size == SIZE else img.resize((size, size), Image.LANCZOS)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out.save(path, "PNG")
    return path


def main():
    img = master()
    os.makedirs(BRAND, exist_ok=True)
    img.save(os.path.join(BRAND, "app-icon-1024.png"), "PNG")

    # iOS - filenames must match the existing Contents.json.
    ios = os.path.join(SRC, "ios/Runner/Assets.xcassets/AppIcon.appiconset")
    ios_files = {
        "Icon-App-20x20@1x.png": 20, "Icon-App-20x20@2x.png": 40,
        "Icon-App-20x20@3x.png": 60, "Icon-App-29x29@1x.png": 29,
        "Icon-App-29x29@2x.png": 58, "Icon-App-29x29@3x.png": 87,
        "Icon-App-40x40@1x.png": 40, "Icon-App-40x40@2x.png": 80,
        "Icon-App-40x40@3x.png": 120, "Icon-App-60x60@2x.png": 120,
        "Icon-App-60x60@3x.png": 180, "Icon-App-76x76@1x.png": 76,
        "Icon-App-76x76@2x.png": 152, "Icon-App-83.5x83.5@2x.png": 167,
        "Icon-App-1024x1024@1x.png": 1024,
    }
    for name, px in ios_files.items():
        save_png(img, os.path.join(ios, name), px)

    # Android legacy launchers (no adaptive icon in this project).
    android = os.path.join(SRC, "android/app/src/main/res")
    for folder, px in [("mipmap-mdpi", 48), ("mipmap-hdpi", 72),
                       ("mipmap-xhdpi", 96), ("mipmap-xxhdpi", 144),
                       ("mipmap-xxxhdpi", 192)]:
        save_png(img, os.path.join(android, folder, "ic_launcher.png"), px)

    # macOS - Contents.json is empty today, so write the standard set.
    macos = os.path.join(SRC, "macos/Runner/Assets.xcassets/AppIcon.appiconset")
    mac_files = {"app_icon_16.png": 16, "app_icon_32.png": 32,
                 "app_icon_64.png": 64, "app_icon_128.png": 128,
                 "app_icon_256.png": 256, "app_icon_512.png": 512,
                 "app_icon_1024.png": 1024}
    for name, px in mac_files.items():
        save_png(img, os.path.join(macos, name), px)
    images = []
    for size, scale, name in [
            ("16x16", "1x", "app_icon_16.png"),
            ("16x16", "2x", "app_icon_32.png"),
            ("32x32", "1x", "app_icon_32.png"),
            ("32x32", "2x", "app_icon_64.png"),
            ("128x128", "1x", "app_icon_128.png"),
            ("128x128", "2x", "app_icon_256.png"),
            ("256x256", "1x", "app_icon_256.png"),
            ("256x256", "2x", "app_icon_512.png"),
            ("512x512", "1x", "app_icon_512.png"),
            ("512x512", "2x", "app_icon_1024.png")]:
        images.append({"size": size, "idiom": "mac", "filename": name,
                       "scale": scale})
    with open(os.path.join(macos, "Contents.json"), "w") as f:
        json.dump({"images": images,
                   "info": {"version": 1, "author": "xcode"}}, f, indent=2)
        f.write("\n")

    # Windows .ico (16/32/48/256, matching the current file).
    ico_path = os.path.join(SRC, "windows/runner/resources/app_icon.ico")
    img.save(ico_path, "ICO", sizes=[(16, 16), (32, 32), (48, 48),
                                     (256, 256)])

    print("master + 15 iOS + 5 Android + 7 macOS + Contents.json + .ico done")


if __name__ == "__main__":
    main()
