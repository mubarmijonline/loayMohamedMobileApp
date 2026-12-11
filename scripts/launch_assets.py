#!/usr/bin/env python3
"""Put the launch screen's images into the iOS asset catalog.

1. LAUNCH_OUT=<dir> flutter test test/tool/launch_assets_test.dart
2. python3 scripts/launch_assets.py <dir>

LaunchHeader (logo card, name, subjects; light and dark at 2x and 3x),
LaunchGradient (the brand wash, light and dark) and LaunchPortrait (Mr. Loay,
from assets/images/loay-instructor-733.webp). LaunchScreen.storyboard lays
them out as the app's splash does (lib/features/auth/presentation/
splash_screen.dart). Needs Pillow.
"""
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
CAT = ROOT / 'ios/Runner/Assets.xcassets'
DARK = [{'appearance': 'luminosity', 'value': 'dark'}]


def imageset(name, images):
    folder = CAT / f'{name}.imageset'
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)
    entries = []
    for filename, scale, dark, src in images:
        if isinstance(src, Image.Image):
            src.save(folder / filename, optimize=True)
        else:
            shutil.copyfile(src, folder / filename)
        entry = {'idiom': 'universal', 'filename': filename}
        if scale:
            entry['scale'] = scale
        if dark:
            entry['appearances'] = DARK
        entries.append(entry)
    (folder / 'Contents.json').write_text(
        json.dumps({'images': entries, 'info': {'author': 'xcode', 'version': 1}}, indent=2) + '\n')


def main(out):
    out = Path(out)
    imageset('LaunchHeader', [
        (f'LaunchHeader{d}@{s}x.png', f'{s}x', bool(d), out / f'header-{m}@{s}x.png')
        for m, d in (('light', ''), ('dark', '-dark')) for s in (2, 3)
    ])
    # A straight-line wash scales up without loss, so a small image will do.
    def wash(name):
        im = Image.open(out / name).convert('RGB')
        return im.resize((im.width // 6, im.height // 6), Image.LANCZOS)
    imageset('LaunchGradient', [
        ('LaunchGradient.png', None, False, wash('gradient-light.png')),
        ('LaunchGradient-dark.png', None, True, wash('gradient-dark.png')),
    ])
    portrait = Image.open(ROOT / 'assets/images/loay-instructor-733.webp').convert('RGBA')
    imageset('LaunchPortrait', [('LaunchPortrait.png', None, False, portrait)])


if __name__ == '__main__':
    main(sys.argv[1])
