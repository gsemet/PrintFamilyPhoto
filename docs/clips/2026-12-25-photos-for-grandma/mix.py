"""Score, foley and voice mix of the film "Photos for Grandma".

F major, 108 BPM. Light and playful for the printing and the app, warmer from the gift onwards.
Instruments: CC0 samples (VCSL and VSCO 2 CE). Every sound is placed from events.json.
"""
import json
import os
import sys
import numpy as np
import soundfile as sf
import soxr

LIB = os.environ.get('LIB') or os.path.expanduser('~/lemo-opuscar')
sys.path.insert(0, LIB)
from core.audio import sampler as S
from core.audio.sfx import SR, bp, lp, hp, add, compress, limit, click, whoosh, pop, thump

HERE = os.path.dirname(os.path.abspath(__file__))
D = json.load(open(os.path.join(HERE, 'events.json'), encoding='utf-8'))
DUR = float(D['dur'])
N = int(round(DUR * SR))
EV = D['ev']
rng = np.random.default_rng(2026)

first = lambda typ: [e for e in EV if e['type'] == typ]

# ================= Original Score (F major / D minor, 108 BPM) =================
ev = []
BEAT = 60.0 / 108.0   # 0.5556 s
BAR = BEAT * 4.0      # 2.2222 s

# Chords: F, Dm, Bb, C 
F_ = (41, [65, 69, 72])
Dm = (38, [62, 65, 69])
Bb = (46, [62, 65, 70])
C_ = (48, [64, 67, 72])
Gm = (43, [62, 67, 70])


def bar_groove(t0, root, tri, pat=True, vel=0.22, walk=False, sparse=False):
    if not sparse:
        ev.append((t0, 'contrabass_pizz', root, 0.85, 0.46, -0.05, 0.78))
        if walk:
            for i, st in enumerate([4, 7, 9]):
                ev.append((t0 + (i + 1) * BEAT, 'contrabass_pizz', root + st, 0.5, 0.36, -0.05, 0.65))
        else:
            ev.append((t0 + 2 * BEAT, 'contrabass_pizz', root + 7, 0.8, 0.38, -0.05, 0.70))
    if pat:
        steps = [0, 2, 1, 2] if sparse else [0, 1, 2, 1, 0, 2, 1, 2]
        step_dur = BAR / len(steps)
        for i, k in enumerate(steps):
            octv = 12 if (not sparse and i % 4 == 2) else 0
            ev.append((t0 + i * step_dur, 'marimba', tri[k] + octv, 0.32, vel + (0.04 if i % 2 == 0 else 0), 0.18, 0.44))


# Printer: a light pizzicato walk
bar_groove(0.0, *F_, pat=False)
bar_groove(BAR, *Dm, vel=0.18)
for i, p in enumerate([65, 69, 72, 77]):
    ev.append((0.10 + i * 0.05, 'harp', p, 1.4, 0.36, -0.25 + i * 0.16, 0.50))

# Dates by hand: a small repeated figure; every date adds one note and the notes run faster and faster
for b, ch in enumerate([Gm, C_]):
    bar_groove(4.45 + b * BAR, *ch, vel=0.14, sparse=True)
RUN = [62, 65, 67, 70, 72, 74, 77, 79, 82, 84, 86, 89]
for e in first('flip'):
    k = e['k']
    ev.append((e['t'], 'marimba', RUN[min(11, k // 3)] + (0 if k % 2 else -5), 0.25, 0.20 + 0.004 * k, -0.2 + 0.4 * (k % 2), 0.36))
for i, p in enumerate([65, 62, 57]):
    ev.append((9.45 + i * 0.17, 'cellos_pizz', p - 12, 0.5, 0.34, 0.1, 0.46))

# The idea: vibraphone and harp open up
for i, p in enumerate([65, 69, 72, 77, 81]):
    ev.append((10.78 + i * 0.045, 'vibraphone', p, 2.0, 0.38, -0.3 + i * 0.15, 0.42))
    ev.append((10.80 + i * 0.045, 'harp', p - 12, 2.0, 0.40, 0.3 - i * 0.14, 0.50))

# The app: bright and regular
APP0 = 13.42
for b, ch in enumerate([F_, C_, Dm, Bb]):
    bar_groove(APP0 + b * BAR, *ch, vel=0.18, walk=True)
for e in first('ui_tap'):
    ev.append((e['t'], 'glockenspiel', {'select': 84, 'cat': 86, 'dog': 89, 'print': 91, 'print2': 93}[e['k']], 0.6, 0.26, 0.0, 0.26))
for i, e in enumerate(first('date')):
    ev.append((e['t'], 'glockenspiel', [89, 93, 89, 93][i % 4], 0.9, 0.32, 0.0, 0.30))
    ev.append((e['t'] + 0.05, 'harp', [77, 81, 77, 81][i % 4], 1.0, 0.32, 0.0, 0.34))

# Prints come out, then the walk
bar_groove(22.75, *F_, vel=0.17, walk=True)
bar_groove(22.75 + BAR, *Bb, vel=0.15)

# Grandma: warm strings, harp and vibraphone
for i, p in enumerate([58, 62, 65, 69, 74]):
    ev.append((27.25 + i * 0.06, 'harp', p, 2.2, 0.40, -0.3 + i * 0.14, 0.50))
for e in first('warm'):
    for i, p in enumerate([72, 77, 81]):
        ev.append((e['t'] + i * 0.05, 'vibraphone', p, 1.8, 0.36, -0.2 + i * 0.2, 0.40))
PADS = [(26.9, 2.4, [53, 58, 65, 74]), (29.2, 2.3, [53, 60, 69, 72]), (31.4, 2.3, [50, 57, 65, 74]), (33.6, 1.9, [48, 60, 67, 76]), (35.4, 3.2, [53, 60, 69, 77])]
for t, d, ps in PADS:
    for i, p in enumerate(ps):
        ev.append(dict(t=t, inst='cellos' if p < 62 else 'violins', pitch=p, dur=d, vel=0.28, pan=-0.3 + i * 0.2, gain=0.20, attack=0.5))
for e in first('place'):
    ev.append((e['t'], 'vibraphone', 81, 1.6, 0.38, 0.1, 0.42))
for i, e in enumerate([x for x in first('page') if 31.5 < x['t'] < 34.9]):
    for j, p in enumerate([[62, 65, 69, 74], [58, 65, 70, 77], [60, 67, 72, 79]][i]):
        ev.append((e['t'] + 0.20 + j * 0.10, 'harp', p, 1.5, 0.36, -0.3 + j * 0.2, 0.46))
for e in first('end'):
    for i, p in enumerate([53, 60, 65, 69, 72, 77]):
        ev.append((e['t'] + i * 0.05, 'harp', p, 3.0, 0.44, -0.3 + i * 0.12, 0.56))
    for i, p in enumerate([65, 69, 72, 81]):
        ev.append((e['t'] + 0.12 + i * 0.06, 'vibraphone', p, 3.0, 0.34, -0.2 + i * 0.14, 0.40))
    ev.append((e['t'] + 0.55, 'glockenspiel', 89, 1.4, 0.26, 0.1, 0.24))

S.seed(2026)
music = S.render(ev, dur=DUR + 1.0, master=False)[:N]
music = S.room(music, size=0.34, mix=0.18)

# ================= Procedural Foley =================
fx = np.zeros((N, 2), dtype=np.float32)

def rustle(d, lo, hi, gain, power=2):
    n = int(d * SR)
    return bp(rng.standard_normal(n), lo, hi) * np.sin(np.pi * np.arange(n) / n) ** power * gain


for e in EV:
    t, typ, pan = e['t'], e['type'], float(e.get('pan', 0.0)) * 0.65
    if typ == 'paper_out':
        add(fx, rustle(0.18, 900, 3200, 0.024, 1.6), t, 1.0, pan)
        add(fx, lp(click(pitch=0.42), 1800) * 0.030, t + 0.50, 1.0, pan + 0.1)
    elif typ == 'print_long':
        add(fx, rustle(e['d'] + 0.1, 500, 2600, 0.030, 0.8), t, 1.0, pan)
    elif typ == 'flip':
        add(fx, rustle(0.09, 1000, 2800, 0.020 * e['v']), t, 1.0, pan)
    elif typ == 'pen':  # kept very quiet on purpose
        add(fx, rustle(max(0.05, e['d']), 450, 1400, 0.007), t, 1.0, pan)
    elif typ == 'pen_drop':
        for i, (dt, v) in enumerate([(0, 1.0), (0.11, 0.5), (0.19, 0.28)]):
            add(fx, lp(click(pitch=0.9 + 0.1 * i), 3600) * 0.075 * v, t + dt, 1.0, pan)
    elif typ == 'pop':
        add(fx, lp(pop(1.0), 3200) * 0.075, t, 1.0, pan)
    elif typ == 'whoosh':
        add(fx, lp(whoosh(e['d']), 1700) * 0.040, t, 1.0, 0.0)
    elif typ == 'ui_tap':
        add(fx, lp(click(pitch=0.68), 2800) * 0.075, t, 1.0, pan)
    elif typ == 'step':
        add(fx, lp(thump(1.0, 95), 500) * 0.040, t, 1.0, pan)
    elif typ == 'page':
        add(fx, rustle(e['d'], 700, 3600, 0.034, 1.4), t, 1.0, 0.0)
        add(fx, lp(thump(1.0, 110), 700) * 0.030, t + e['d'] * 0.92, 1.0, 0.0)
    elif typ == 'place':
        add(fx, lp(click(pitch=0.40), 2000) * 0.070, t, 1.0, 0.1)
    elif typ == 'thump':
        add(fx, lp(thump(1.0, 82), 600) * 0.090, t, 1.0, 0.0)

# Gentle warm room tone so silences feel natural, never dead digital zero
room = lp(rng.standard_normal(N), 380, 2) * 0.0022
fx += np.stack([room, np.roll(room, 919)], 1)

# ================= Voice =================
voice = np.zeros((N, 2), dtype=np.float32)
vmask = np.zeros(N, dtype=np.float32)
for e in first('vo'):
    wav_path = os.path.join(HERE, 'voice', e['id'] + '.wav')
    x, sr = sf.read(wav_path, dtype='float32')
    if x.ndim > 1:
        x = x.mean(1)
    if sr != SR:
        x = soxr.resample(x, sr, SR)
    x = hp(x, 80)
    x = compress(x / (np.abs(x).max() + 1e-9) * 0.82, thr=0.24, ratio=3.0, att=0.003, rel=0.12)
    s = int(round(e['t'] * SR))
    if s >= N or s + len(x) <= 0:
        continue
    a0 = max(0, -s)
    s = max(0, s)
    e_ = min(N, s + len(x) - a0)
    voice[s:e_, 0] += x[a0:a0 + e_ - s]
    voice[s:e_, 1] += x[a0:a0 + e_ - s]
    vmask[s:e_] = 1.0

# ================= Master Bus & Voice Ducking =================
bus = music * 0.88 + fx
dip = np.stack([bp(bus[:, 0], 300, 4000), bp(bus[:, 1], 300, 4000)], 1)
k = int(0.28 * SR)
duck = np.convolve(vmask, np.ones(k) / k, 'same')
bus = bus - dip * (0.28 + 0.30 * duck[:, None])
bus = bus * (1.0 - 0.32 * duck[:, None])

if vmask.any():
    rv = np.sqrt(np.mean(voice[vmask > 0] ** 2))
    rm = np.sqrt(np.mean(bus[vmask > 0] ** 2)) + 1e-9
    voice *= (rm * 10 ** (10.5 / 20)) / (rv + 1e-9)  # Voice ~10.5 dB RMS above music bus

mix = bus + voice
tt = np.arange(N) / SR
fade = np.clip((DUR - tt) / 1.6, 0.0, 1.0) ** 1.3
mix *= fade[:, None]
mix = np.stack([compress(mix[:, 0], thr=0.35, ratio=2.2), compress(mix[:, 1], thr=0.35, ratio=2.2)], 1)
mix = np.stack([limit(mix[:, 0]), limit(mix[:, 1])], 1)

os.makedirs(os.path.join(HERE, 'out'), exist_ok=True)
sf.write(os.path.join(HERE, 'out', 'mix.wav'), mix.astype(np.float32), SR)

used = ['contrabass_pizz', 'cellos_pizz', 'marimba', 'glockenspiel', 'harp', 'vibraphone', 'cellos', 'violins']
cr = S.credits(used)
open(os.path.join(HERE, 'out', 'instruments.txt'), 'w', encoding='utf-8').write(
    '\n'.join(cr) if isinstance(cr, list) else str(cr)
)
if vmask.any():
    ratio_db = 20 * np.log10(np.sqrt(np.mean(voice[vmask > 0] ** 2)) / (np.sqrt(np.mean(bus[vmask > 0] ** 2)) + 1e-9))
    print(f"voice over music (RMS, while speaking): {ratio_db:.1f} dB")
print('mix:', mix.shape, 'peak:', round(float(np.abs(mix).max()), 3))
