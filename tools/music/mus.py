# Stream C music analysis (read-only on the owner's files).
#   python -I mus.py locate <installed> <original>          -> offset of the installed cut in the original
#   python -I mus.py accents <original> <offset> <len> [n]   -> strongest accents inside the cut (cut-relative times)
#   python -I mus.py tempo <original> <offset> <len>          -> beat period estimate and the beat grid phase
#   python -I mus.py hits <original> <offset> <len> t1 t2 ... -> each hit time: nearest accent, level rel. the cut mean
#   python -I mus.py profile <original> <offset> <len>        -> per-0.5 s level rel. the cut mean
import sys, subprocess
import numpy as np

SR = 22000          # HOP / SR = exactly 10 ms (22050 drifted 0.23 %)
HOP = 220            # 10 ms
NFFT = 2048
C0 = NFFT / 2.0 / SR + 0.015  # a frame's time is its window centre (onsets were reported ~46 ms early)


def load(p, ss=0.0, t=None, sr=SR):
    cmd = ["ffmpeg", "-v", "error", "-ss", "%.3f" % ss] + (["-t", "%.3f" % t] if t else []) + ["-i", p, "-ac", "1", "-ar", str(sr), "-f", "f32le", "-"]
    return np.frombuffer(subprocess.run(cmd, capture_output=True).stdout, dtype=np.float32).copy()


def feats(x):
    n = 1 + max(0, (len(x) - NFFT) // HOP)
    idx = np.arange(NFFT)[None, :] + HOP * np.arange(n)[:, None]
    fr = x[idx] * np.hanning(NFFT)[None, :]
    S = np.abs(np.fft.rfft(fr, axis=1))
    L = np.log1p(1000 * S)
    flux = np.maximum(0, np.diff(L, axis=0, prepend=L[:1])).sum(axis=1)
    lb = int(250 / (SR / NFFT))
    lflux = np.maximum(0, np.diff(L[:, :lb], axis=0, prepend=L[:1, :lb])).sum(axis=1)
    rms = np.sqrt(np.mean(fr ** 2, axis=1)) + 1e-9
    return flux, lflux, 20 * np.log10(rms)


def sm_db(db, w):
    k = np.ones(w) / w
    return 10 * np.log10(np.convolve(10 ** (db / 10), k, "same") + 1e-12)


def locate(inst, orig):
    sr = 8000
    a = load(inst, 8.0, 10.0, sr)
    b = load(orig, 0.0, 240.0, sr)
    n = 1 << int(np.ceil(np.log2(len(a) + len(b))))
    c = np.fft.irfft(np.fft.rfft(b, n) * np.conj(np.fft.rfft(a, n)), n)
    lag = int(np.argmax(c[: len(b)])) / sr
    print("installed t = original t - %.3f  (cut offset %.3f s)" % (lag - 8.0, lag - 8.0))


def cut(orig, off, L):
    x = load(orig, off, L + 0.6)
    flux, lflux, db = feats(x)
    n = min(len(db), int(L * 100))
    return flux[:n], lflux[:n], db[:n]


def accents(orig, off, L, top=40, mind=0.12):
    flux, lflux, db = cut(orig, off, L)
    mean = 10 * np.log10(np.mean(10 ** (db / 10)))
    sdb = sm_db(db, 15)
    thr = np.percentile(flux, 90)
    lthr = np.percentile(lflux, 90)
    pk = []
    for i in range(3, len(flux) - 3):
        if flux[i] == flux[max(0, i - 6): i + 7].max() and flux[i] >= np.percentile(flux, 75):
            pk.append((i / 100.0 + C0, flux[i] / thr, lflux[i] / lthr, sdb[min(len(sdb) - 1, i + 5)] - mean))
    return pk, mean


def cmd_accents(orig, off, L, top):
    pk, mean = accents(orig, off, L)
    print("cut %.3f + %.3f s, mean %.1f dBFS" % (off, L, mean))
    best = sorted(pk, key=lambda a: -(a[1] + 0.5 * a[2] + a[3] / 6.0))[:top]
    for t, f, lf, lv in sorted(best):
        print("  %6.2f  flux x%.2f  low x%.2f  level %+5.1f dB" % (t, f, lf, lv))


def cmd_tempo(orig, off, L):
    flux, lflux, db = cut(orig, off, L)
    o = flux - np.convolve(flux, np.ones(50) / 50, "same")
    o = np.maximum(o, 0)
    ac = np.correlate(o, o, "full")[len(o) - 1:]
    lo, hi = int(60 / 200 * 100), int(60 / 60 * 100)
    lag = lo + int(np.argmax(ac[lo:hi]))
    # refine the period with parabolic interpolation
    y0, y1, y2 = ac[lag - 1], ac[lag], ac[lag + 1]
    per = (lag + 0.5 * (y0 - y2) / (y0 - 2 * y1 + y2)) / 100.0
    best, ph = -1, 0
    for p in np.arange(0, per, 0.005):
        idx = (np.arange(p, L, per) * 100).astype(int)
        idx = idx[idx < len(o)]
        sc = o[idx].sum()
        if sc > best:
            best, ph = sc, p
    print("period %.4f s (%.1f bpm), phase %.3f s; beats: %s" % (per, 60 / per, ph + C0, " ".join("%.2f" % (b + C0) for b in np.arange(ph, L, per))))


def cmd_hits(orig, off, L, ts):
    pk, mean = accents(orig, off, L)
    flux, lflux, db = cut(orig, off, L)
    sdb = sm_db(db, 15)
    thr = np.percentile(flux, 90)
    for t in ts:
        i = int(round((t - C0) * 100))
        near = sorted(pk, key=lambda a: abs(a[0] - t))[:1]
        a = near[0]
        lv = sdb[min(len(sdb) - 1, i + 5)] - mean
        print("  hit %6.2f: level %+5.1f dB, flux here x%.2f | nearest accent %.2f (%+.2f s) x%.2f low x%.2f %+5.1f dB" % (
            t, lv, flux[max(0, i - 3): i + 4].max() / thr, a[0], a[0] - t, a[1], a[2], a[3]))


def cmd_profile(orig, off, L):
    flux, lflux, db = cut(orig, off, L)
    mean = 10 * np.log10(np.mean(10 ** (db / 10)))
    print("mean %.1f dBFS" % mean)
    print(" ".join("%.1f:%+.0f" % (k * 0.5, 10 * np.log10(np.mean(10 ** (db[k * 50:(k + 1) * 50] / 10))) - mean) for k in range(int(L * 2))))


if __name__ == "__main__":
    c = sys.argv[1]
    if c == "locate":
        locate(sys.argv[2], sys.argv[3])
    elif c == "accents":
        cmd_accents(sys.argv[2], float(sys.argv[3]), float(sys.argv[4]), int(sys.argv[5]) if len(sys.argv) > 5 else 40)
    elif c == "tempo":
        cmd_tempo(sys.argv[2], float(sys.argv[3]), float(sys.argv[4]))
    elif c == "hits":
        cmd_hits(sys.argv[2], float(sys.argv[3]), float(sys.argv[4]), [float(v) for v in sys.argv[5:]])
    elif c == "profile":
        cmd_profile(sys.argv[2], float(sys.argv[3]), float(sys.argv[4]))
