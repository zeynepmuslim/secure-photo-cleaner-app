#!/usr/bin/env python3
"""Generates the photo library fixtures for PurgioUITests.

Run once by hand; its output in PurgioUITests/Fixtures/Media/ is committed, so neither the seed script nor the tests
need Pillow or ffmpeg. Scripts/seed-simulator-photos.sh imports the files into a simulator.

    python3 Scripts/generate-ui-test-fixtures.py        (needs Pillow and ffmpeg)

What it writes (every capture date is in 2025, mid-month at noon so no time zone moves it into another month):
- 2025-12: 4 photos                           the month-complete flow
- 2025-11: 20 photos, 2 screenshots, 1 video  swipe, undo and hub flows
- 2025-10: 40 photos ("fodder")               Delete All removes one per run

2025 holds 66 photos: a year with fewer than 50 items of a media type collapses into one "year-2025" row
(GeneralConstants.BulkYear.sparseYearThreshold), so the month rows need at least 50. Each image is small and distinct
(a color and a big number), with EXIF DateTimeOriginal a few minutes apart. The two "screenshots" carry the EXIF
UserComment "Screenshot" like real ones, but `simctl addmedia` imports them as plain photos (no screenshot subtype, seen
on iOS 27.3), so no test relies on the Screenshots filter finding them.
"""

import colorsys
import os
import shutil
import subprocess
import sys
from datetime import datetime, timedelta

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "PurgioUITests", "Fixtures", "Media")

MONTHS = [
    # (month key, photos, screenshots, videos)
    ("2025-12", 4, 0, 0),
    ("2025-11", 20, 2, 1),
    ("2025-10", 40, 0, 0),
]

EXIF_IFD = 0x8769
TAG_DATETIME = 0x0132
TAG_DATETIME_ORIGINAL = 0x9003
TAG_DATETIME_DIGITIZED = 0x9004
TAG_USER_COMMENT = 0x9286


def font(size):
    for path in ("/System/Library/Fonts/Helvetica.ttc", "/System/Library/Fonts/HelveticaNeue.ttc"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default(size=size)


def exif_for(date, screenshot=False):
    exif = Image.Exif()
    stamp = date.strftime("%Y:%m:%d %H:%M:%S")
    exif[TAG_DATETIME] = stamp
    ifd = exif.get_ifd(EXIF_IFD)
    ifd[TAG_DATETIME_ORIGINAL] = stamp
    ifd[TAG_DATETIME_DIGITIZED] = stamp
    if screenshot:
        ifd[TAG_USER_COMMENT] = b"ASCII\x00\x00\x00Screenshot"
    return exif


def tile(size, hue, label, sublabel):
    r, g, b = colorsys.hsv_to_rgb(hue, 0.55, 0.9)
    image = Image.new("RGB", size, (int(r * 255), int(g * 255), int(b * 255)))
    draw = ImageDraw.Draw(image)
    w, h = size
    draw.text((w / 2, h / 2), label, fill="white", font=font(w // 3), anchor="mm")
    draw.text((w / 2, h - 24), sublabel, fill="white", font=font(16), anchor="mm")
    return image


def main():
    if shutil.which("ffmpeg") is None:
        sys.exit("generate-ui-test-fixtures: ffmpeg not found")
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    os.makedirs(OUT)

    for month_index, (key, photos, screenshots, videos) in enumerate(MONTHS):
        year, month = (int(part) for part in key.split("-"))
        start = datetime(year, month, 14, 12, 0, 0)
        for i in range(photos):
            date = start + timedelta(minutes=5 * i)
            hue = (month_index * 0.31 + i * 0.047) % 1.0
            image = tile((240, 320), hue, str(i + 1), key)
            image.save(os.path.join(OUT, f"{key}-photo-{i + 1:02d}.jpg"), "JPEG", quality=70,
                       exif=exif_for(date))
        for i in range(screenshots):
            date = start + timedelta(hours=3, minutes=5 * i)
            image = tile((240, 520), 0.6, f"S{i + 1}", f"screenshot {key}")
            image.save(os.path.join(OUT, f"{key}-screenshot-{i + 1}.png"), "PNG",
                       exif=exif_for(date, screenshot=True))
        for i in range(videos):
            date = start + timedelta(hours=4, minutes=5 * i)
            iso = date.strftime("%Y-%m-%dT%H:%M:%S")
            path = os.path.join(OUT, f"{key}-video-{i + 1}.mov")
            subprocess.run([
                "ffmpeg", "-loglevel", "error", "-y",
                "-f", "lavfi", "-i", "testsrc=size=240x320:rate=15", "-t", "2",
                "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "35",
                "-metadata", f"creation_time={iso}Z",
                "-metadata", f"com.apple.quicktime.creationdate={iso}+0000",
                "-movflags", "+faststart+use_metadata_tags",
                path,
            ], check=True)

    total = sum(os.path.getsize(os.path.join(OUT, name)) for name in os.listdir(OUT))
    print(f"generate-ui-test-fixtures: {len(os.listdir(OUT))} files, {total // 1024} KB in {OUT}")


if __name__ == "__main__":
    main()
