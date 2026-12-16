"""Cut a sprite sheet (one row of equal-width frames) into separate PNG files.

Usage:
    python3 slice_sheet.py walk_sheet.png walk 4
      -> frames/walk_0.png, frames/walk_1.png, frames/walk_2.png, frames/walk_3.png

Needs Pillow:  pip3 install pillow
"""
import os
import sys

from PIL import Image


def main():
    if len(sys.argv) != 4:
        print(__doc__)
        sys.exit(1)

    sheet_path, name, count = sys.argv[1], sys.argv[2], int(sys.argv[3])
    sheet = Image.open(sheet_path).convert("RGBA")
    width = sheet.width // count
    if sheet.width % count:
        print(f"Warning: sheet width {sheet.width} doesn't split evenly into {count}; "
              f"the last {sheet.width % count}px are ignored.")

    os.makedirs("frames", exist_ok=True)
    for i in range(count):
        frame = sheet.crop((i * width, 0, (i + 1) * width, sheet.height))
        out = f"frames/{name}_{i}.png"
        frame.save(out)
        print("saved", out)


if __name__ == "__main__":
    main()
