"""Write the recipe of the owner's installed music: for every slot, which original song it was cut from, where the cut
starts, how long it is and roughly how much gain was added. With this table any cut can be re-made from the originals.

usage: python -I tools/music/recipe.py <music dir> <originals dir> <out.md>

Reads both folders, writes only <out.md>. Needs ffmpeg / ffprobe on PATH and numpy.
The game plays <slot>.ogg before <slot>.mp3, so the .ogg is analysed when both exist.
An original is matched to a slot by its file name: "<slot>_<title>.mp3" (the longest slot name wins), or by MANUAL below.
"""
import os
import subprocess
import sys

import numpy as np

SR = 8000
AUDIO = (".mp3", ".ogg", ".m4a", ".wav", ".flac")
# slots whose original is not named "<slot>_..." (title fragments, matched case-insensitively)
MANUAL = {
    "seg_d1_brawl": "Nobody - I've Gotta Be Me - cinema..mp3",
    "seg_d2_boss": "Heartbreaker",
    "seg_d3_boss": "Straighten Up And Fly Right",
    "seg_d4_brawl": "Ain't That A Kick In The Head",
    "seg_d5_boss": "The Good Life",
    "seg_d6_chase": "Ring of Fire",
    "seg_d7_finisher": "What A Wonderful World",
    "seg_d7_phase2": "The Power Of Love",
}


def load(p, ss=0.0, t=None):
    cmd = ["ffmpeg", "-v", "error", "-ss", "%.3f" % ss] + (["-t", "%.3f" % t] if t else [])
    cmd += ["-i", p, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    return np.frombuffer(subprocess.run(cmd, capture_output=True).stdout, dtype=np.float32).copy()


def duration(p):
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", p],
                         capture_output=True, text=True).stdout.strip()
    try:
        return float(out)
    except ValueError:
        return 0.0


def db(x):
    return 10 * np.log10(np.mean(x.astype(np.float64) ** 2) + 1e-12)


def locate(inst, orig_x, skip=-1.0, win=10.0):
    """Offset (s) of the installed file inside the original, and a confidence ratio (peak over the next best peak)."""
    dur = duration(inst)
    if skip < 0.0:
        skip = 3.0 if dur > 16 else 0.5
    a = load(inst, skip, min(win, max(2.0, dur - skip - 0.5)))
    if len(a) < SR or len(orig_x) < len(a):
        return None, 0.0
    a = a - a.mean()
    b = orig_x - orig_x.mean()
    n = 1 << int(np.ceil(np.log2(len(a) + len(b))))
    c = np.fft.irfft(np.fft.rfft(b, n) * np.conj(np.fft.rfft(a, n)), n)[: len(b)]
    k = int(np.argmax(c))
    peak = c[k]
    c2 = c.copy()
    c2[max(0, k - SR // 2): k + SR // 2] = 0
    conf = float(peak / (np.max(c2) + 1e-9))
    return k / SR - skip, conf


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")   # Windows consoles default to cp1252
    music, originals, out = sys.argv[1], sys.argv[2], sys.argv[3]
    slots = {}
    for f in sorted(os.listdir(music)):
        b, e = os.path.splitext(f)
        if e.lower() in (".ogg", ".mp3") and (b not in slots or e.lower() == ".ogg"):
            slots[b] = f
    origs = [f for f in sorted(os.listdir(originals)) if f.lower().endswith(AUDIO)]
    by_slot = {}
    for f in origs:
        best = ""
        for s in slots:
            if f.startswith(s + "_") and len(s) > len(best):
                best = s
        if best and best not in by_slot:
            by_slot[best] = f
    for s, frag in MANUAL.items():
        hit = [f for f in origs if frag.lower() in f.lower()]
        if s in slots and hit:
            by_slot[s] = hit[0]
    rows, missing = [], []
    cache = {}
    for s, f in slots.items():
        inst = os.path.join(music, f)
        d = duration(inst)
        o = by_slot.get(s)
        if not o:
            missing.append((s, f, d))
            continue
        if o not in cache:
            cache = {o: load(os.path.join(originals, o))}
        ox = cache[o]
        off, conf = locate(inst, ox)
        od = len(ox) / SR
        if (off is None or conf < 1.3) and d > 60.0:   # a repetitive song: a longer window further in tells the repeats apart
            off, conf = locate(inst, ox, 20.0, 30.0)
        if off is None:
            rows.append((s, f, o, None, d, od, None, "offset not found: cut by hand or re-encoded"))
            continue
        low = conf < 1.3
        off = max(0.0, off)
        a = load(inst, 2.0, 10.0)
        i0 = int((off + 2.0) * SR)
        seg = ox[i0: i0 + len(a)]
        gain = db(a) - db(seg) if len(seg) > SR else None
        note = "whole song" if off < 0.3 and d > od - 3.0 else ("from the start" if off < 0.3 else "cut")
        if low:
            note += "; LOW CONFIDENCE (match %.2f): the song repeats, check by ear" % conf
        rows.append((s, f, o, off, d, od, gain, note))
        print("%-26s %8.2f s  conf %.1f  %s" % (s, off, conf, o[:60]), flush=True)
    with open(out, "w", encoding="utf-8") as w:
        w.write("| Slot | File the game plays | Original song file | Starts at (s) | Length (s) | Original length (s) | Gain (dB, approx.) | Note |\n")
        w.write("|---|---|---|---|---|---|---|---|\n")
        for s, f, o, off, d, od, gain, note in rows:
            w.write("| `%s` | `%s` | %s | %s | %.1f | %.1f | %s | %s |\n" % (
                s, f, o.replace("|", "/"), "?" if off is None else "%.2f" % off, d, od,
                "?" if gain is None else "%+.1f" % gain, note))
        if missing:
            w.write("\nSlots with no original found in the originals folder:\n\n")
            for s, f, d in missing:
                w.write("- `%s` (`%s`, %.1f s)\n" % (s, f, d))
    print("rows", len(rows), "no original", len(missing))


if __name__ == "__main__":
    main()
