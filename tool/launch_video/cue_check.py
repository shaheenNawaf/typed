"""Is each sound effect heard over the music? Nobody here can listen, so measure.

Per sample cue: the SFX stem against the music stem in 1.5-8 kHz (where taps,
paper and whooshes live, and what a phone speaker plays), over the cue's first
150 ms. boom and thud are judged in 40-250 Hz instead (they are all low end).
  > 0 dB  on top of the music
  -6..0   blended, still heard
  < -6    MASKED: likely not heard

Render with STEMS=1 so mix.py writes the stems next to mix.wav, then:

    STEMS=1 node tool/launch_video/compose_money.mjs
    python -E tool/launch_video/cue_check.py build/launch_video/compose-<name>/timeline.json build/launch_video/compose-<name>/mix.wav
"""
import json
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

sys.stdout.reconfigure(encoding='utf-8')
tl = json.load(open(sys.argv[1], encoding='utf-8'))
base = sys.argv[2].replace('.wav', '')
SR, sfx = wavfile.read(base + '.sfx.wav')
_, mus = wavfile.read(base + '.music.wav')
sos = butter(4, [1500, 8000], 'bandpass', fs=SR, output='sos')
sb, mb = sosfilt(sos, sfx.mean(1)), sosfilt(sos, mus.mean(1))
# Impacts live low: judge them in 40-250 Hz instead.
low = butter(4, [40, 250], 'bandpass', fs=SR, output='sos')
sl, ml = sosfilt(low, sfx.mean(1)), sosfilt(low, mus.mean(1))
LOW = {'boom', 'thud'}


def e(x, a, b):
    a, b = max(0, int(a * SR)), min(len(x), int(b * SR))
    return (x[a:b] ** 2).mean() + 1e-14


cues = sorted([c for c in tl['sfx'] if c.get('type') == 'sample'], key=lambda c: c['at'])
bad = 0
for c in cues:
    t = c['at']
    a, b = (sl, ml) if c['name'] in LOW else (sb, mb)
    r = 10 * np.log10(e(a, t, t + 0.15) / e(b, t, t + 0.15))
    tag = 'on top' if r > 0 else ('blended' if r > -6 else 'MASKED')
    bad += tag == 'MASKED'
    print(f"{t:6.2f}s {c['name']:12s} {r:+6.1f} dB  {tag}{'  (low band)' if c['name'] in LOW else ''}")
print(f'{bad} masked of {len(cues)}')
# The bed itself, per second, full band, before mastering (hook vs the rest).
m = mus.mean(1)
print('music rms/s:', ' '.join(f'{10*np.log10(e(m, s, s+1)):.0f}' for s in range(int(len(m)/SR))))
