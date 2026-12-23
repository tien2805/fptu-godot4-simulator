"""Writes the sound effects of assets/audio (effects only: the game's music is never made in code).

  python generate_audio.py                        every file
  python generate_audio.py engine slipstream      only the named ones (see SOUNDS at the end)

Files go to assets/audio beside this script (AUDIO_OUT=<folder> writes somewhere else, to listen before replacing). The
noise is seeded per sound, so the same script always writes the same bytes.
"""
import wave
import math
import struct
import random
import os
import sys

OUT_DIR = os.environ.get("AUDIO_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets", "audio")
os.makedirs(OUT_DIR, exist_ok=True)
SAMPLE_RATE = 44100

def write_wav(filename, samples, sample_rate=SAMPLE_RATE):
    filepath = os.path.join(OUT_DIR, filename)
    with wave.open(filepath, "w") as wav_file:
        wav_file.setnchannels(1) # Mono
        wav_file.setsampwidth(2) # 16-bit
        wav_file.setframerate(sample_rate)
        packed_data = bytearray()
        for s in samples:
            clamped = max(-1.0, min(1.0, s))
            val = int(clamped * 32760.0)
            packed_data.extend(struct.pack("<h", val))
        wav_file.writeframes(packed_data)
    print(f"Generated {filename} ({len(samples)} samples)")

# 1. The scooter's engine loop: 2 s, 56 firing strokes at 28 Hz (the old loop's pitch: every pitch_scale in the game stays
#    right). Each stroke is a pressure pulse and a puff of noise, a little different from the last one, ringing through the
#    exhaust and the body. The old loop was a 28 Hz hum clipped flat, 99 % of it under 150 Hz: a laptop speaker plays
#    nothing down there. Here about half of the energy sits between 150 Hz and 2 kHz. The ringing is run through the loop
#    twice and the second round is kept, so the end already carries into the start: no seam.
ENGINE_BODY = [   # frequency (Hz), ring time (s), level
    (62.0, 0.012, 0.32), (125.0, 0.014, 0.42), (225.0, 0.012, 1.00), (390.0, 0.009, 1.60),
    (680.0, 0.007, 1.90), (1180.0, 0.004, 1.80), (2050.0, 0.0025, 1.30),
]

def make_engine_loop():
    n = 2 * SAMPLE_RATE
    strokes = 56
    step = n // strokes
    rng = random.Random(2811)
    exc = [0.0] * n
    for k in range(strokes):
        amp = 1.0 + rng.uniform(-0.10, 0.10)
        at = k * step + rng.randint(-14, 14)
        for i in range(int(0.0045 * SAMPLE_RATE)):   # the pressure pulse
            exc[(at + i) % n] += amp * math.sin(math.pi * i / (0.0045 * SAMPLE_RATE)) * 0.55
        for i in range(int(0.016 * SAMPLE_RATE)):    # the puff
            exc[(at + i) % n] += amp * rng.uniform(-1.0, 1.0) * 0.42 * math.exp(-i / (0.0045 * SAMPLE_RATE))
        back = at + step // 2                        # the valves on the way back, much softer
        for i in range(int(0.006 * SAMPLE_RATE)):
            exc[(back + i) % n] += rng.uniform(-1.0, 1.0) * 0.12 * math.exp(-i / (0.002 * SAMPLE_RATE))
    out = [0.0] * n
    for freq, ring, level in ENGINE_BODY:
        r = math.exp(-1.0 / (ring * SAMPLE_RATE))
        a1 = 2.0 * r * math.cos(2.0 * math.pi * freq / SAMPLE_RATE)
        a2 = -r * r
        g = level * (1.0 - r)
        y1 = y2 = 0.0
        for lap in range(2):
            for i in range(n):
                y = g * (exc[i] - exc[i - 2]) + a1 * y1 + a2 * y2
                y2, y1 = y1, y
                if lap == 1:
                    out[i] += y
    mean = sum(out) / n
    peak = max(abs(v - mean) for v in out)
    drive = 1.6
    samples = []
    for v in out:
        x = (v - mean) / peak * drive                # a warm push instead of a flat top
        samples.append(ENGINE_PEAK * x / (1.0 + abs(x)) * (1.0 + drive) / drive)
    write_wav("bike_engine_loop.wav", samples)

ENGINE_PEAK = 0.7

# 2. Dual-Tone Motorcycle Horn (Bim bim!)
def make_horn():
    duration = 0.38
    num_samples = int(duration * SAMPLE_RATE)
    samples = []
    f1 = 425.0
    f2 = 515.0
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        env = 1.0
        if t < 0.02:
            env = t / 0.02
        elif t > duration - 0.04:
            env = (duration - t) / 0.04
            
        s1 = math.sin(2.0 * math.pi * f1 * t) + 0.35 * math.sin(2.0 * math.pi * f1 * 2 * t)
        s2 = math.sin(2.0 * math.pi * f2 * t) + 0.35 * math.sin(2.0 * math.pi * f2 * 2 * t)
        s = (s1 + s2) * 0.45 * env
        samples.append(s)
    write_wav("bike_horn.wav", samples)

# 3. High Speed Wind Rush Loop
def make_wind_loop():
    duration = 1.0
    num_samples = int(duration * SAMPLE_RATE)
    samples = []
    last_val = 0.0
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        white = random.random() * 2.0 - 1.0
        last_val = last_val * 0.94 + white * 0.06
        gust = 0.8 + 0.2 * math.sin(2.0 * math.pi * 3.5 * t)
        samples.append(last_val * 1.8 * gust)
    write_wav("wind_rush_loop.wav", samples)

# 4. Tire Skid / Drift Screech
def make_tire_skid():
    duration = 0.6
    num_samples = int(duration * SAMPLE_RATE)
    samples = []
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * (t / duration)) ** 0.5
        scrub = math.sin(2.0 * math.pi * (780.0 + random.random() * 120.0) * t)
        noise = (random.random() * 2.0 - 1.0) * 0.6
        s = (scrub * 0.5 + noise * 0.5) * env * 0.55
        samples.append(s)
    write_wav("tire_skid.wav", samples)

# 5. Crash / Bump Thud
def make_crash_bump():
    duration = 0.45
    num_samples = int(duration * SAMPLE_RATE)
    samples = []
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        env = math.exp(-12.0 * t)
        thud = math.sin(2.0 * math.pi * (65.0 - 30.0 * t) * t)
        ping = math.sin(2.0 * math.pi * 310.0 * t) * math.exp(-25.0 * t)
        noise = (random.random() * 2.0 - 1.0) * math.exp(-18.0 * t) * 0.6
        s = (thud * 0.7 + ping * 0.3 + noise) * env * 0.85
        samples.append(s)
    write_wav("crash_bump.wav", samples)

# 6. Checkpoint Chime (Zone announcement bell)
def make_checkpoint_chime():
    duration = 0.75
    num_samples = int(duration * SAMPLE_RATE)
    samples = []
    tones = [(0.0, 1046.5), (0.12, 1318.5), (0.24, 1567.9)]
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        s = 0.0
        for start_t, freq in tones:
            if t >= start_t:
                dt = t - start_t
                env = math.exp(-8.0 * dt)
                s += math.sin(2.0 * math.pi * freq * dt) * env * 0.28
        samples.append(s)
    write_wav("checkpoint_bell.wav", samples)

# 7. Absent Alarm (Low ominous bell / warning buzzer)
def make_absent_alarm():
    duration = 1.8
    num_samples = int(duration * SAMPLE_RATE)
    samples = []
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        env = math.exp(-2.2 * t)
        b1 = math.sin(2.0 * math.pi * 130.8 * t)
        b2 = math.sin(2.0 * math.pi * 138.6 * t) * 0.85
        b3 = math.sin(2.0 * math.pi * 261.6 * t) * 0.4
        s = (b1 + b2 + b3) * 0.45 * env
        samples.append(s)
    write_wav("absent_gameover.wav", samples)

# 8. Victory Fanfare (Crossing FPTU finish line)
def make_victory_fanfare():
    duration = 2.4
    num_samples = int(duration * SAMPLE_RATE)
    samples = []
    notes = [
        (0.00, 0.18, 392.0),
        (0.20, 0.18, 523.2),
        (0.40, 0.18, 659.3),
        (0.60, 0.35, 784.0),
        (1.00, 1.20, 1046.5)
    ]
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        s = 0.0
        for start_t, dur, freq in notes:
            if start_t <= t < start_t + dur + 0.4:
                dt = t - start_t
                env = 1.0
                if dt < 0.02:
                    env = dt / 0.02
                else:
                    env = math.exp(-3.5 * (dt - 0.02))
                harm = math.sin(2.0 * math.pi * freq * dt) + 0.4 * math.sin(2.0 * math.pi * freq * 2 * dt)
                s += harm * env * 0.28
        samples.append(s)
    write_wav("victory_fanfare.wav", samples)

# 9. Slipstream Charge & Boost Sound: air rushing past, noise through a band-pass that sweeps up under a sine swell, with the
#    old rising whine kept low inside it.
def make_slipstream_boost():
    duration = 0.8
    n = int(duration * SAMPLE_RATE)
    rng = random.Random(909)
    low = band = 0.0
    phase = 0.0
    out = []
    for i in range(n):
        u = i / n
        env = math.sin(math.pi * u)
        fc = 320.0 * (2600.0 / 320.0) ** u
        f = 2.0 * math.sin(math.pi * fc / SAMPLE_RATE)
        high = rng.uniform(-1.0, 1.0) - low - 0.7 * band
        band += f * high
        low += f * band
        phase += 2.0 * math.pi * (250.0 + 700.0 * u * u) / SAMPLE_RATE
        out.append((band, math.sin(phase), env))
    peak = max(abs(b * e) for b, _, e in out)
    write_wav("slipstream_boost.wav", [(b / peak * 0.62 + s * 0.13) * e for b, s, e in out])

SOUNDS = {
    "engine": make_engine_loop, "horn": make_horn, "wind": make_wind_loop, "skid": make_tire_skid,
    "crash": make_crash_bump, "checkpoint": make_checkpoint_chime, "absent": make_absent_alarm,
    "victory": make_victory_fanfare, "slipstream": make_slipstream_boost,
}

if __name__ == "__main__":
    for name in sys.argv[1:] or list(SOUNDS):
        random.seed(name)
        SOUNDS[name]()
