#!/usr/bin/env python3
# File: tools/shots/contact.py
# Checks a folder of screenshots: prints a sanity line per image (mean brightness, standard deviation, share of
# near-black pixels; "BLANK?" when the frame is black or flat) and builds contact sheets of up to 9 thumbnails so a
# batch can be looked at quickly.
#   python tools/shots/contact.py <folder> [--prefix world_] [--sheets <folder for the sheets>] [--cols 3] [--rows 3]
# Needs Pillow. The sheets are named sheet_<prefix>_<n>.jpg; they are a checking aid, not a deliverable.
import argparse
import glob
import os
import sys

from PIL import Image, ImageDraw, ImageStat


def stats(path):
    im = Image.open(path).convert("L")
    small = im.resize((160, 90))
    st = ImageStat.Stat(small)
    hist = small.histogram()
    dark = sum(hist[:8]) / float(160 * 90)
    return st.mean[0], st.stddev[0], dark


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("folder")
    ap.add_argument("--prefix", default="")
    ap.add_argument("--sheets", default="")
    ap.add_argument("--cols", type=int, default=3)
    ap.add_argument("--rows", type=int, default=3)
    ap.add_argument("--width", type=int, default=1680)
    a = ap.parse_args()
    files = sorted(glob.glob(os.path.join(a.folder, a.prefix + "*.png")))
    if not files:
        print("no images")
        return 1
    for f in files:
        m, s, d = stats(f)
        flag = "  BLANK?" if (m < 6 or s < 4 or d > 0.97) else ""
        print("%-46s mean %6.1f  std %5.1f  black %4.0f%%%s" % (os.path.basename(f), m, s, d * 100, flag))
    if a.sheets:
        os.makedirs(a.sheets, exist_ok=True)
        per = a.cols * a.rows
        tw = a.width // a.cols
        th = tw * 9 // 16
        for i in range(0, len(files), per):
            sheet = Image.new("RGB", (tw * a.cols, (th + 18) * a.rows), (20, 20, 20))
            dr = ImageDraw.Draw(sheet)
            for k, f in enumerate(files[i:i + per]):
                im = Image.open(f).convert("RGB").resize((tw, th), Image.LANCZOS)
                x = (k % a.cols) * tw
                y = (k // a.cols) * (th + 18)
                sheet.paste(im, (x, y))
                dr.text((x + 4, y + th + 3), os.path.basename(f)[:-4], fill=(255, 255, 255))
            out = os.path.join(a.sheets, "sheet_%s%02d.jpg" % (a.prefix, i // per + 1))
            sheet.save(out, quality=82)
            print("sheet:", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
