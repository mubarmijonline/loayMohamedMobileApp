#!/usr/bin/env python3
"""Google Play screenshots from the app's own screen previews (1.1.0).

1. flutter test test/preview --dart-define=PREVIEW_OUT=<dir>
2. python3 tool/play_screenshots.py <dir>

Writes store_screenshots/{phone,tablet-7-inch,tablet-10-inch}/NN-name.png:
each screen framed on the brand navy with a caption above it, portrait
all 9:16, which Play requires (phone and 7-inch 1080x1920, 10-inch
1440x2560); the caption and screen are centred as one block, so the wider
tablet layout leaves no empty band. RGB (Play refuses an alpha channel). The previews are the real screens with made-up students, so
no real person's data is shown. Needs Pillow.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "store_screenshots"
FONT = ROOT / "assets/fonts/GoogleSans-Bold.ttf"
SUBFONT = ROOT / "assets/fonts/GoogleSans-Medium.ttf"

# (file stem, preview, theme, caption, line under it)
SHOTS = [
    ("01-home", "home", "light", "Your courses at a glance", "What is new, what is due, how far you have got"),
    ("02-course", "course", "light", "Every lesson in one course", "Videos, PDFs, past papers, homework and exams"),
    ("03-library", "library", "light", "Your whole library", "Every video and PDF, together"),
    ("04-classified", "classified", "light", "Classified question videos", "Scan the QR in your book to watch the solution"),
    ("05-marked", "exam", "light", "Marked papers come back", "Your mark, question by question, with comments"),
    ("06-tasks", "tasks", "light", "Never miss a deadline", "Homework and exams with their due dates"),
    ("07-parents", "parent-page", "light", "For parents too", "Homework, exams and attendance for your child"),
    ("08-dark", "home", "dark", "Easy on the eyes", "Light and dark mode"),
]

TOP, BOTTOM = (27, 59, 104), (11, 26, 52)
SIZES = {"phone": (1080, 1920), "tablet-7-inch": (1080, 1920), "tablet-10-inch": (1440, 2560)}


def wash(w, h):
    col = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / (h - 1)
        col.putpixel((0, y), tuple(int(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3)))
    return col.resize((w, h)).convert("RGBA")


def rounded(img, r):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, img.width - 1, img.height - 1), radius=r, fill=255)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    return out


def wrap(draw, text, font, width):
    lines, line = [], ""
    for word in text.split():
        trial = f"{line} {word}".strip()
        if draw.textlength(trial, font=font) <= width or not line:
            line = trial
        else:
            lines.append(line)
            line = word
    return lines + [line]


def frame(screen, size, caption, sub):
    w, h = size
    k = w / 1080
    tablet = screen.width > screen.height * 0.6
    title = ImageFont.truetype(str(FONT), round(66 * k))
    small = ImageFont.truetype(str(SUBFONT), round(34 * k))
    probe = ImageDraw.Draw(Image.new("RGB", (1, 1)))
    t_lines = wrap(probe, caption, title, w - 160 * k)
    s_lines = wrap(probe, sub, small, w - 180 * k)
    text_h = len(t_lines) * round(80 * k) + round(6 * k) + len(s_lines) * round(46 * k)
    gap = round(54 * k)
    room_w = w - round((90 if tablet else 150) * k)
    room_h = h - round(110 * k) - text_h - gap - round(70 * k)
    scale = min(room_w / screen.width, room_h / screen.height)
    shot = screen.resize((round(screen.width * scale), round(screen.height * scale)), Image.LANCZOS)
    # The caption and the screen as one block, centred (no empty band).
    block = text_h + gap + shot.height
    y = max(round(110 * k), (h - block) // 2)

    canvas = wash(w, h)
    d = ImageDraw.Draw(canvas)
    for line in t_lines:
        d.text(((w - d.textlength(line, font=title)) / 2, y), line, font=title, fill=(255, 255, 255))
        y += round(80 * k)
    y += round(6 * k)
    for line in s_lines:
        d.text(((w - d.textlength(line, font=small)) / 2, y), line, font=small, fill=(190, 210, 235))
        y += round(46 * k)
    top = y + gap
    radius = round(46 * k)
    shot = rounded(shot.convert("RGB"), radius)
    x = (w - shot.width) // 2
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x, top + round(20 * k), x + shot.width, top + shot.height + round(20 * k)),
        radius=radius, fill=(0, 0, 0, 150))
    canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(round(30 * k))))
    canvas.alpha_composite(shot, (x, top))
    return canvas.convert("RGB")


def main(previews):
    src = Path(previews)
    for kind, size in SIZES.items():
        out = OUT / kind
        out.mkdir(parents=True, exist_ok=True)
        for old in out.glob("*.png"):
            old.unlink()
        device = "phone" if kind == "phone" else "tablet"
        for stem, preview, theme, caption, sub in SHOTS:
            screen = Image.open(src / f"{preview}-{device}-{theme}.png")
            frame(screen, size, caption, sub).save(out / f"{stem}.png", optimize=True)
        print(kind, size, len(SHOTS))


if __name__ == "__main__":
    main(sys.argv[1])
