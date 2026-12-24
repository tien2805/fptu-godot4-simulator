"""Measures the WAV files written by tools/audio/dump_cues.gd (numpy only, reads files, writes nothing).

  python tools/audio/cue_report.py DIR                 one line per cue
  python tools/audio/cue_report.py BEFORE AFTER        only the cues that changed, before -> after

Columns: length (s); rate (kHz); peak (dBFS); clip = samples stuck at the ceiling (runs of 2 or more: a flat top);
loud = K-weighted level of the loudest 50 ms and of the whole cue (dB, about LUFS); centroid = the spectrum's centre of
gravity (Hz); bands = share of the energy in % below 150 Hz / 150-500 / 500-2k / 2k-6k / above 6k (a laptop speaker plays
little below 150-200 Hz); end = the level of the last sample (a click when it is not near 0); seam = the jump from the
last sample to the first, for loops; ms = build time.
"""
import os
import sys
import wave

import numpy as np


def load(path):
    with wave.open(path, "rb") as w:
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(float) / 32768.0
        if w.getnchannels() == 2:   # one ear: the two sides of a stereo bed measure the same
            x = x[::2]
        return x, w.getframerate()


def k_gain(f):
    """The K-weighting curve of BS.1770 as a gain per frequency (a high-pass near 38 Hz and a +4 dB shelf at 1.7 kHz)."""
    f = np.maximum(f, 1e-6)
    hp = (f / 38.1) ** 2 / (1.0 + (f / 38.1) ** 2)
    r = (f / 1682.0) ** 2
    shelf = np.sqrt((1.0 + (1.585 ** 2) * r ** 2) / (1.0 + r ** 2))
    return hp * shelf


def measure(path):
    x, sr = load(path)
    n = len(x)
    if n == 0:
        return None
    spec = np.fft.rfft(x, max(n, 2048))
    fr = np.fft.rfftfreq(max(n, 2048), 1.0 / sr)
    p = np.abs(spec) ** 2
    tot = p.sum() + 1e-20
    k = np.fft.irfft(spec * k_gain(fr), max(n, 2048))[:n]
    win = max(1, min(n, int(0.05 * sr)))
    c = np.concatenate([[0.0], np.cumsum(k ** 2)])
    short = (c[win:] - c[:-win]).max() / win
    top = np.abs(x) >= 0.9755   # 32000 / 32768 is the ceiling of the game's cues
    runs = int(np.sum(top[1:] & top[:-1])) if n > 1 else 0
    edges = [0, 150, 500, 2000, 6000, 1e9]
    return {
        "len": n / sr, "sr": sr / 1000.0, "peak": 20 * np.log10(np.abs(x).max() + 1e-9), "clip": runs,
        "loud": 10 * np.log10(short + 1e-12) - 0.7, "avg": 10 * np.log10((k ** 2).mean() + 1e-12) - 0.7,
        "cent": float((fr * p).sum() / tot), "bands": [100 * p[(fr >= a) & (fr < b)].sum() / tot for a, b in zip(edges, edges[1:])],
        "end": abs(x[-1]), "seam": abs(x[-1] - x[0]),
    }


def times(d):
    t = {}
    f = os.path.join(d, "times.tsv")
    if os.path.exists(f):
        for line in open(f, encoding="utf-8").read().splitlines()[1:]:
            a, b = line.split("\t")
            t[a] = float(b)
    return t


def fmt(m, ms):
    return "%5.2fs %4.1fk pk%6.1f clip%5d loud%6.1f/%6.1f cent%6.0f [%s] end%.2f seam%.2f %6.1fms" % (
        m["len"], m["sr"], m["peak"], m["clip"], m["loud"], m["avg"], m["cent"], " ".join("%3.0f" % b for b in m["bands"]),
        m["end"], m["seam"], ms)


def main():
    a = sys.argv[1]
    b = sys.argv[2] if len(sys.argv) > 2 else None
    ta = times(a)
    tb = times(b) if b else {}
    names = sorted(f for f in os.listdir(b or a) if f.endswith(".wav"))
    same = 0
    for n in names:
        pa = os.path.join(a, n)
        if b is None:
            print("%-34s %s" % (n[:-4], fmt(measure(pa), ta.get(n, 0.0))))
            continue
        pb = os.path.join(b, n)
        if os.path.exists(pa) and open(pa, "rb").read() == open(pb, "rb").read():
            same += 1
            continue
        if os.path.exists(pa):
            print("%-34s %s" % (n[:-4], fmt(measure(pa), ta.get(n, 0.0))))
        print("%-34s %s" % ("   ->" if os.path.exists(pa) else n[:-4] + " (new)", fmt(measure(pb), tb.get(n, 0.0))))
    if b is not None:
        print("unchanged: %d" % same)
    print("build time: %.0f ms%s" % (sum(ta.values()), " -> %.0f ms" % sum(tb.values()) if b else ""))


if __name__ == "__main__":
    main()
