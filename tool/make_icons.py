#!/usr/bin/env python3
"""The app icons with depth: the Loay mark lifted off its ground by a soft
shadow, the ground fading slightly toward the bottom (owner, 2026-12-11:
"the one that has shadow ... make this changes to all icons").

Inputs are the flat icons from the website logo (tool/icon_src/, commit
0cd86d0). Outputs are the sources flutter_launcher_icons reads (pubspec.yaml):

  assets/images/app_icon.png             light, iOS and Android legacy
  assets/images/app_icon_dark.png        iOS dark mode
  assets/images/app_icon_foreground.png  Android adaptive foreground
  assets/images/app_icon_background.png  Android adaptive background
  assets/images/app_icon_monochrome.png  Android 13+ themed icon (no shadow)
  docs/store/play/play-icon-512.png      the Play Store listing icon

Then: dart run flutter_launcher_icons. Needs Pillow.
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tool/icon_src"
OUT = ROOT / "assets/images"
NAVY = (20, 56, 100)


def fade(size, top, bottom):
    """A vertical wash from top to bottom, eased so most of it stays top."""
    w, h = size
    col = Image.new("RGB", (1, h))
    for y in range(h):
        t = (y / (h - 1)) ** 1.6
        col.putpixel((0, y), tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    return col.resize((w, h)).convert("RGBA")


def shadow_of(mask, colour, strength, blur, drop):
    a = mask.point(lambda v: int(v * strength)).filter(ImageFilter.GaussianBlur(blur))
    layer = Image.new("RGBA", mask.size, colour + (0,))
    layer.putalpha(ImageChops.offset(a, 0, drop))
    return layer


def lift(mark, mask, ground, colour, deep=1.0):
    """The mark over [ground] with a wide soft shadow and a tight contact one,
    sized to the image (the numbers are for 1024 px)."""
    k = mark.size[0] / 1024
    out = Image.alpha_composite(ground, shadow_of(mask, colour, 0.30 * deep, 22 * k, round(18 * k)))
    out = Image.alpha_composite(out, shadow_of(mask, colour, 0.18 * deep, 5 * k, round(5 * k)))
    return Image.alpha_composite(out, mark)


def mark_on(src, is_mark):
    """The mark cut from a square icon: pixels [is_mark] says are not ground."""
    rgb = src.convert("RGB")
    mask = Image.eval(rgb.convert("L"), lambda v: 0).copy()
    px, mp = rgb.load(), mask.load()
    for y in range(rgb.height):
        for x in range(rgb.width):
            if is_mark(px[x, y]):
                mp[x, y] = 255
    mask = mask.filter(ImageFilter.GaussianBlur(0.6))
    mark = Image.new("RGBA", rgb.size, (0, 0, 0, 0))
    mark.paste(rgb, (0, 0), mask)
    return mark, mask


def main():
    light = Image.open(SRC / "light_flat.png")
    mark, mask = mark_on(light, lambda p: sum(p) < 3 * 235)
    icon = lift(mark, mask, fade(light.size, (255, 255, 255), (234, 241, 250)), NAVY)
    icon.convert("RGB").save(OUT / "app_icon.png", optimize=True)
    play = ROOT / "docs/store/play"
    play.mkdir(parents=True, exist_ok=True)
    icon.convert("RGB").resize((512, 512), Image.LANCZOS).save(play / "play-icon-512.png", optimize=True)

    dark = Image.open(SRC / "dark_flat.png")
    ground = dark.convert("RGB").getpixel((4, 4))
    dmark, dmask = mark_on(dark, lambda p: max(abs(p[i] - ground[i]) for i in range(3)) > 40)
    lighter = tuple(min(255, c + 14) for c in ground)
    deeper = tuple(max(0, c - 10) for c in ground)
    dicon = lift(dmark, dmask, fade(dark.size, lighter, deeper), (0, 0, 0), deep=1.6)
    dicon.convert("RGB").save(OUT / "app_icon_dark.png", optimize=True)

    fg = Image.open(SRC / "foreground_flat.png").convert("RGBA")
    fmask = fg.getchannel("A")
    clear = Image.new("RGBA", fg.size, (0, 0, 0, 0))
    lift(fg, fmask, clear, NAVY).save(OUT / "app_icon_foreground.png", optimize=True)
    fade(fg.size, (255, 255, 255), (234, 241, 250)).convert("RGB").save(
        OUT / "app_icon_background.png", optimize=True)
    mono = Image.new("RGBA", fg.size, (255, 255, 255, 0))
    mono.putalpha(fmask)
    mono.save(OUT / "app_icon_monochrome.png", optimize=True)
    print("icons written")


if __name__ == "__main__":
    main()
