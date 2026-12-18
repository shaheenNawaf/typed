"""The launch video's sound, from compose.mjs's timeline.json.

    python tool/launch_video/mix.py timeline.json out.wav

Hook audio, then the music on the cut (from a beat, carried under the end
card and closed there with a low-pass sweep and a fade), her memo cleaned up with the music ducked
under it, the carinderia room tone, and UI sounds synthesized here, each on
the event it belongs to. Mastered to -14 LUFS, -1.5 dBTP.

The UI sounds are filtered noise, never a pitched tone: clicks, puffs, a pen
tick for a task done, a soft thud for the logo. The user called the old
sine-and-pluck ones ("MIDI tones") cringe.

A `sample` event plays a recorded sound effect from docs/launch-video/audio/sfx
(CC0 downloads, see CREDITS.md): {"type": "sample", "name": "slip-3", "at": 1.2,
"db": -20, "pan": -0.3, "rate": 1.04, "duck": 4}. db is the peak level; rate > 1
plays it faster (and a touch higher), for variety when one sound repeats; duck
dips the music that many dB under it. The money cut
(compose_money.mjs) uses only these; the older cuts keep their synthesized set.

music.lvl is the track's RMS level (default -19). music.pre (seconds, optional)
starts the track that much before music.at, heard through a wall (low-passed,
music.preDb up) and opening to full on `at`: the money
cut's hook gets a bed, and the beat still drops with the app.

STEMS=1 also writes each bus (before mastering) next to out.wav as out.<bus>.wav.
"""
import json
import os
import re
import subprocess
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

SR = 48000
tl = json.load(open(sys.argv[1], encoding='utf-8'))
OUT = sys.argv[2]
N = int((tl['total'] + 0.5) * SR)
rng = np.random.default_rng(11)


def db(v):
    return 10 ** (v / 20)


def load(src, start, dur, filt=None):
    cmd = ['ffmpeg', '-v', 'error', '-ss', f'{max(0, start):.4f}', '-t', f'{dur:.4f}', '-i', src]
    if filt:
        cmd += ['-af', filt]
    cmd += ['-ac', '2', '-ar', str(SR), '-f', 'f32le', '-']
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).copy()


def fade(x, fin=0.0, fout=0.0):
    n = len(x)
    if fin > 0:
        k = min(n, int(fin * SR))
        x[:k] *= np.linspace(0, 1, k)[:, None]
    if fout > 0:
        k = min(n, int(fout * SR))
        x[n - k:] *= np.linspace(1, 0, k)[:, None]
    return x


def level(x, target, gate=-45):
    """Scale so the RMS of the audible part (50 ms blocks above gate) is target dBFS."""
    m = x.mean(1)
    b = len(m) // 2400 * 2400
    blocks = np.sqrt((m[:b].reshape(-1, 2400) ** 2).mean(1) + 1e-12)
    loud = blocks[20 * np.log10(blocks) > gate]
    r = np.sqrt((loud ** 2).mean()) if len(loud) else 1e-6
    return x * (db(target) / r)


def peak(x, target):
    return x * (db(target) / (np.abs(x).max() + 1e-9))


def place(bus, x, at):
    i = int(round(at * SR))
    j = max(0, -i)
    x = x[j:]
    i = max(0, i)
    n = min(len(x), len(bus) - i)
    if n > 0:
        bus[i:i + n] += x[:n]


def st(m):
    return np.stack([m, m], 1)


def t_(dur):
    return np.arange(int(dur * SR)) / SR


def lowpass_sweep(x, cutoffs, s0=0.0):
    """One-pole low-pass whose cutoff (Hz) follows `cutoffs`, per sample.
    s0 is the filter's starting state (pass x[0] to join a signal mid-flow)."""
    a = 1 - np.exp(-2 * np.pi * cutoffs / SR)
    y = np.zeros_like(x)
    s = s0
    for i in range(len(x)):
        s += a[i] * (x[i] - s)
        y[i] = s
    return y


def noise(dur):
    return rng.normal(0, 1, int(dur * SR))


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], 'bandpass', fs=SR, output='sos'), x)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, 'lowpass', fs=SR, output='sos'), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, 'highpass', fs=SR, output='sos'), x)


def stroke(d, lo, hi, shape=1.5):
    """A pen stroke on paper: band-passed noise, rough with the paper's grain."""
    t = t_(d)
    grain = 1 + 0.6 * lp(rng.normal(0, 1, len(t)), 180, 1) / 0.1
    return bp(noise(d), lo, hi) * np.sin(np.pi * t / d) ** shape * np.clip(grain, 0.2, 2)


# Some sounds peak after they start (a swell into a hit): placed this much early.
LEAD = {'logo': 0.3}

SFX_DIR = 'docs/launch-video/audio/sfx'
_samples = {}


def sample(e):
    """A recorded sound effect, stereo, at peak e['db'] dBFS, panned and sped up/down."""
    name = e['name']
    if name not in _samples:
        _samples[name] = load(f'{SFX_DIR}/{name}.wav', 0, 30)
    x = _samples[name].astype(np.float64)
    r = e.get('rate', 1.0)
    if r != 1.0:
        n = int(len(x) / r)
        src = np.arange(n) * r
        x = np.stack([np.interp(src, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1)
    x = peak(x, e.get('db', -20))
    p = e.get('pan', 0.0)
    if p:
        # Constant-power pan.
        a = (p + 1) * np.pi / 4
        x = x * np.array([np.cos(a), np.sin(a)]) * np.sqrt(2)
    return x


# ---- UI sounds (mono, then placed in stereo).
def sfx(e):
    k = e['type']
    if k == 'tap':
        # A fingertip on glass: a short bright click with a little body under it.
        t = t_(0.03)
        y = bp(noise(0.03), 2500, 9000) * np.exp(-t * 700) + 0.45 * lp(noise(0.03), 700) * np.exp(-t * 220)
        return peak(y, -24)
    if k == 'hold':
        # Holding the mic: air opening up, no tone.
        d = e['dur'] + 0.08
        t = t_(d)
        y = lowpass_sweep(noise(d), 300 + 2200 * (t / d) ** 1.5) * np.minimum(1, t / 0.08) * np.minimum(1, (d - t) / 0.06)
        return peak(y, -33)
    if k == 'whoosh':
        d = 0.42
        t = t_(d)
        cut = 300 + 3800 * np.sin(np.pi * t / d) ** 1.5
        y = lowpass_sweep(rng.normal(0, 1, len(t)), cut) * np.sin(np.pi * t / d) ** 2
        return peak(y, -27 if e.get('soft') else -21)
    if k == 'pop':
        # A card appearing: a soft puff of air, a little brighter for each.
        c = [1300, 1700, 2200][e.get('n', 0)]
        t = t_(0.09)
        y = bp(noise(0.09), c * 0.55, c * 1.8) * np.minimum(1, t / 0.003) * np.exp(-t * 48)
        return peak(y, -25)
    if k == 'drop':
        # Saved: a soft thud.
        t = t_(0.18)
        y = lp(noise(0.18), 260, 4) * np.minimum(1, t / 0.002) * np.exp(-t * 28)
        return peak(y, -21)
    if k == 'check':
        # A task done: a pen ticking a box, a short stroke down and a longer one up.
        out = np.zeros(int(0.16 * SR))
        a = stroke(0.035, 1800, 6500, 1.2) * 0.65
        b = stroke(0.085, 2400, 8000, 1.0)
        out[:len(a)] += a
        i = int(0.04 * SR)
        out[i:i + len(b)] += b
        return peak(out, -22)
    if k == 'ticks':
        # The clock rolling forward: a ratchet, clicks that speed up into the jump.
        out = np.zeros(int(0.45 * SR))
        for i in range(9):
            t = t_(0.008)
            y = hp(noise(0.008), 3000) * np.exp(-t * 1400) * (0.6 + 0.4 * i / 8)
            j = int(0.35 * np.sqrt(i / 8) * SR)
            out[j:j + len(y)] += y
        return peak(out, -27)
    if k == 'logo':
        # The lockup landing: air swelling in for LEAD s, then a soft low thud.
        L = LEAD['logo']
        t = t_(L)
        swell = lowpass_sweep(noise(L), 200 + 4500 * (t / L) ** 2) * (t / L) ** 3
        swell /= np.abs(swell).max() + 1e-9
        t2 = t_(0.35)
        thud = lp(noise(0.35), 150, 4) * np.minimum(1, t2 / 0.002) * np.exp(-t2 * 13)
        thud /= np.abs(thud).max() + 1e-9
        thud += 0.25 * bp(noise(0.35), 1500, 6000) * np.exp(-t2 * 160)
        out = np.zeros(len(t) + len(t2))
        out[:len(t)] += 0.35 * swell
        out[len(t):] += thud
        return peak(out, -17)
    raise ValueError(k)


bus = {k: np.zeros((N, 2), np.float64) for k in ('hook', 'music', 'voice', 'room', 'sfx')}

# Hook: its own audio, played out (B: Mama's whole voice note, under the app opening).
# F has none: its shot's sound is her voice clip, on the voice bus.
h = tl['hook']
if h:
    place(bus['hook'], fade(level(load(h['src'], h['from'], h['len']), h.get('lvl', -21)), 0.01, h['fout']), 0)

# B3: Mama's line as heard from the call (earpiece band, de-noised), its parts
# joined with a short gap.
mm = tl.get('mama')
if mm:
    phone = ('highpass=f=250,lowpass=f=5000,afftdn=nr=10:nf=-40,'
             'acompressor=threshold=-24dB:ratio=3:attack=5:release=120:makeup=2')
    parts = [fade(load(mm['src'], a, b - a, phone), 0.01, 0.04) for a, b in mm['parts']]
    gap = np.zeros((int(mm['gap'] * SR), 2), np.float32)
    joined = np.concatenate([x for p in parts for x in (p, gap)][:-1])
    place(bus['hook'], level(joined, -20), mm['at'])

# Music: from a beat at the first cut, carried on under the end card and
# closed there. From spliceAt (the beat at the card) it holds a moment, then a
# low-pass sweep (20 kHz to 700 Hz) and an S-curve fade take it to silence
# just before the last frame. It used to jump to the track's own last bar:
# a louder, brighter final chorus (+3 to 4 dB) that stops dead, which made the
# outro lurch up and then cut off.
m = tl['music']
pre = m.get('pre', 0.0)
kp = int(round(pre * SR))
k0 = kp + int(round((m['spliceAt'] - m['at']) * SR))
body = load(m['file'], m['from'] - pre, tl['total'] - m['at'] + pre)
body *= db(m.get('lvl', -19)) / np.sqrt((body[kp:k0] ** 2).mean() + 1e-12)
t = np.linspace(0, 1, len(body) - k0)
hold, end = 0.15, 0.95
ramp = np.clip((t - hold) / (end - hold), 0, 1)
cutoff = 20000 * (700 / 20000) ** ramp
# S-curve (half a Hann window): no corner where it starts or ends, and already
# -22 dB with a fifth to go, so a late kick through the low-pass stays soft.
body[k0:] = lowpass_sweep(body[k0:], cutoff, body[k0].astype(np.float64)) * (0.5 + 0.5 * np.cos(ramp * np.pi))[:, None]
if kp:
    # Before `at`: two one-pole passes at 450 Hz (12 dB/octave), opening to full
    # over the last 0.3 s; a 0.25 s fade in from the first frame. music.preDb
    # (default 0) lifts it while muffled, easing back to 0 dB as it opens.
    tt = np.arange(kp) / SR
    op = np.clip((tt - (pre - 0.3)) / 0.3, 0, 1)
    cut = 450 * (20000 / 450) ** op
    body[:kp] = (lowpass_sweep(lowpass_sweep(body[:kp], cut), cut)
                 * (db(m.get('preDb', 0)) + (1 - db(m.get('preDb', 0))) * op)[:, None]
                 * np.minimum(1, tt / 0.25)[:, None])
place(bus['music'], fade(body, 0.004, 0.0), m['at'] - pre)

# Her memo with her clip's own jeepney sound: light de-noise, de-boom, a touch
# of presence, gentle compression. Edges overlap the neighbours, no hard fades.
v = tl['voice']
if v:  # the money cut has none until a memo is recorded
    voice = load(v['src'], v['from'], v['to'] - v['from'],
                 'highpass=f=100,afftdn=nr=8:nf=-42,equalizer=f=260:t=q:w=1:g=-2,'
                 'equalizer=f=3600:t=q:w=1.2:g=2.5,acompressor=threshold=-26dB:ratio=2.5:attack=8:release=150:makeup=2')
    place(bus['voice'], fade(level(voice, -17), v['fin'], v['fout']), v['at'])

# Carinderia room tone, leading the cut and trailing under the card (not in the app-only endings).
f = tl['f3']
if f:
    place(bus['room'], fade(level(load(f['src'], f['from'], f['len']), -26), f['fin'], f['fout']), f['at'])

for e in tl['sfx']:
    if e['type'] == 'sample':
        place(bus['sfx'], sample(e), e['at'])
    else:
        place(bus['sfx'], st(sfx(e)), e['at'] - LEAD.get(e['type'], 0))

# A cue with "duck": dB clears room for itself: the music dips that much from 30 ms
# before it to its end, smoothed over 60 ms (for a swipe over a busy stretch).
depth = np.zeros(N)
for e in tl['sfx']:
    if e.get('duck'):
        i0 = max(0, int((e['at'] - 0.03) * SR))
        i1 = min(N, int(e['at'] * SR) + len(sample(e)))
        depth[i0:i1] = np.maximum(depth[i0:i1], e['duck'])
if depth.any():
    k = np.hanning(int(0.06 * SR))
    bus['music'] *= db(-np.convolve(depth, k / k.sum(), 'same'))[:, None]

# Duck the music under her voice (~-9 dB), 60 ms down, 350 ms back up.
key = bus['voice'] + (bus['hook'] if (tl['hook'] or {}).get('duck') else 0)
env = np.abs(key.mean(1))
w = int(0.03 * SR)
env = np.convolve(env, np.ones(w) / w, 'same')
gate = (env > db(-38)).astype(float)
duck = np.zeros_like(gate)
s = 0.0
up, down = 1 - np.exp(-1 / (0.06 * SR)), 1 - np.exp(-1 / (0.35 * SR))
for i in range(0, len(gate)):
    a = up if gate[i] > s else down
    s += a * (gate[i] - s)
    duck[i] = s
bus['music'] *= (1 - 0.65 * duck)[:, None]

if os.environ.get('STEMS'):
    for k, b in bus.items():
        if np.abs(b).max() > 0:
            wavfile.write(OUT.replace('.wav', f'.{k}.wav'), SR, b[: int(tl['total'] * SR)].astype(np.float32))
mix = sum(bus.values())[: int(tl['total'] * SR)]
raw = OUT.replace('.wav', '.raw.wav')
wavfile.write(raw, SR, mix.astype(np.float32))

# Master: measure, one gain, true-peak limiter.
meas = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', '-i', raw, '-af', 'ebur128', '-f', 'null', '-'],
                      capture_output=True, text=True).stderr
lufs = float(re.search(r'I:\s+(-?[\d.]+) LUFS', meas.split('Summary:')[1]).group(1))
gain = -13.4 - lufs
subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', raw, '-af',
                f'volume={gain:.2f}dB,alimiter=limit=0.84:attack=2:release=60:level=false',
                '-c:a', 'pcm_s16le', OUT], check=True)
print(f'mix: {lufs:.1f} LUFS before, {gain:+.1f} dB')
