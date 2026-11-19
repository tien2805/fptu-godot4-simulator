"""Music levelling table (Wave 8, spec 2026-11-17-waves-8-9-master-design.md 15.2).

Every music slot gets the gain that brings it to TARGET_LUFS, capped so that its true peak stays under CEILING_DBTP.
The game reads the gains through CineAudio.slot_gain_db(slot): the shipped table assets/data/music_gains.json, and over
it the owner's user://music_gains.cfg when he swapped a track. The audio files are only read, never changed.

usage:
  python -I tools/music/gains.py <music folder>                  measure every <slot>.ogg / .mp3 (the .ogg wins, as in
                                                                 the game) with ffmpeg ebur128 and print the table
  python -I tools/music/gains.py <music folder> --write-user     the same, then write user://music_gains.cfg (the owner
                                                                 runs this, or an agent with the owner's word)
  python -I tools/music/gains.py --from-tsv <tsv> --json <out>   build the shipped table from a measurement TSV
                                                                 (columns: slot, format, LUFS, LRA, true peak)
  --json <out> also works after a measurement: it writes the table in the shipped format.
Needs ffmpeg on the PATH for a measurement (the same call style as beatfit.py).
"""
import json
import os
import re
import subprocess
import sys

TARGET_LUFS = -14.0
CEILING_DBTP = -1.0
PROJECT_NAME = "FPTU Student Simulator: Godot 4 Edition"   # project.godot config/name: the user:// folder
EXTS = (".ogg", ".mp3")


def gain_for(lufs, tp):
    return round(min(TARGET_LUFS - lufs, CEILING_DBTP - tp), 1)


def measure(path):
    """(integrated LUFS, loudness range LU, true peak dBTP) of one file, read-only."""
    err = subprocess.run(
        ["ffmpeg", "-nostats", "-hide_banner", "-i", path, "-filter_complex", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True, text=True, encoding="utf-8", errors="replace").stderr
    summary = err[err.rfind("Summary:"):]
    i = re.search(r"I:\s+(-?[\d.]+|-inf) LUFS", summary)
    lra = re.search(r"LRA:\s+(-?[\d.]+) LU", summary)
    tp = re.search(r"Peak:\s+(-?[\d.]+|-inf) dBFS", summary)
    if not i or not tp:
        raise RuntimeError("no ebur128 summary for %s" % path)
    val = lambda m: float("-inf") if m.group(1) == "-inf" else float(m.group(1))
    return val(i), float(lra.group(1)) if lra else 0.0, val(tp)


def scan(folder):
    """slot -> (format, LUFS, LRA, TP) for every music file of the folder (the .ogg when both exist)."""
    picked = {}
    for name in sorted(os.listdir(folder)):
        base, ext = os.path.splitext(name)
        ext = ext.lower()
        if ext not in EXTS or base.startswith("."):
            continue
        if base in picked and picked[base][0] == ".ogg":
            continue
        picked[base] = (ext, os.path.join(folder, name))
    rows = {}
    for slot, (ext, path) in sorted(picked.items()):
        lufs, lra, tp = measure(path)
        rows[slot] = (ext[1:], lufs, lra, tp)
    return rows


def read_tsv(path):
    rows = {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            parts = line.strip().split("\t")
            if len(parts) < 5:
                continue
            try:
                rows[parts[0]] = (parts[1], float(parts[2]), float(parts[3]), float(parts[4]))
            except ValueError:
                continue   # a header row ("slot  ext  LUFS ...") or a damaged line

    return rows


def table(rows):
    return {s: gain_for(r[1], r[3]) for s, r in sorted(rows.items()) if r[1] != float("-inf")}


def write_json(rows, out):
    data = {
        "about": "Music levelling (spec 15.2): slot -> gain in dB to -14 LUFS, true peak under -1 dBTP. Built by "
                 "tools/music/gains.py from loudness measurements; it holds no audio.",
        "target_lufs": TARGET_LUFS,
        "ceiling_dbtp": CEILING_DBTP,
        "gains": table(rows),
        "measured": {s: [r[1], r[2], r[3]] for s, r in sorted(rows.items())},
    }
    text = json.dumps(data, indent=1)
    text = re.sub(r"\[\s+(-?[\d.]+),\s+(-?[\d.]+),\s+(-?[\d.]+)\s+\]", r"[\1, \2, \3]", text)   # one line per slot
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        f.write(text + "\n")


def user_dir():
    appdata = os.environ.get("APPDATA")
    if appdata:
        return os.path.join(appdata, "Godot", "app_userdata", PROJECT_NAME)
    return os.path.join(os.path.expanduser("~"), ".local", "share", "godot", "app_userdata", PROJECT_NAME)


def write_user(rows):
    path = os.path.join(user_dir(), "music_gains.cfg")
    lines = ["; written by tools/music/gains.py (the owner's music levelling); delete it to use the shipped table", "",
             "[gains]", ""]
    for slot, g in table(rows).items():
        lines.append('%s=%s' % (slot, repr(float(g))))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    return path


def main(argv):
    args = list(argv)
    out_json = None
    if "--json" in args:
        k = args.index("--json")
        out_json = args[k + 1]
        del args[k:k + 2]
    want_user = "--write-user" in args
    if want_user:
        args.remove("--write-user")
    if "--from-tsv" in args:
        k = args.index("--from-tsv")
        rows = read_tsv(args[k + 1])
        del args[k:k + 2]
    elif args:
        rows = scan(args[0])
    else:
        print(__doc__)
        return 2
    print("%-26s %-4s %7s %6s %6s %7s" % ("slot", "fmt", "LUFS", "LRA", "TP", "gain"))
    for slot, r in sorted(rows.items()):
        g = gain_for(r[1], r[3]) if r[1] != float("-inf") else 0.0
        print("%-26s %-4s %7.1f %6.1f %6.1f %+7.1f" % (slot, r[0], r[1], r[2], r[3], g))
    if out_json:
        write_json(rows, out_json)
        print("wrote", out_json)
    if want_user:
        print("wrote", write_user(rows))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
