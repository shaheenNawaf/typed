"""Beat grid of each music bed, for the edit to cut on.

    python tool/launch_video/beats.py   -> build/launch_video/beats.json

For each track: tempo (spectral-flux autocorrelation), the first beat once
the groove is in, and a beat near the ending (its phase measured there, so the
ending splice stays on the beat even if the track drifts).
"""
import json
import os
import subprocess

import numpy as np

AUDIO = 'docs/launch-video/audio'
OUT = 'build/launch_video/beats.json'
SR = 11025
HOP = 128

# groove: when the full groove is in; end: where the track's own ending finishes.
BEDS = {
    'sunny-ride-home': ('Sunny Ride Home.wav', 10.0, 107.5),
    'easy-exhale': ('Easy Exhale.wav', 11.0, 104.5),
    'everythings-sorted': ("Everything's Sorted.wav", 31.0, 102.5),
    'sunset-on-edsa': ('Sunset on EDSA.wav', 7.0, 103.3),
    'checked-off': ('Checked Off.wav', 9.0, 64.4),
    # Checked Off-style beds, one per reel format (Flow Music, 2026-12-15).
    # day-eleven starts at its uneasy intro: the turn to D major is at 9.5 s.
    'day-eleven': ('Day Eleven.wav', 3.0, 54.5),
    'stopwatch': ('Stopwatch.wav', 0.5, 57.0),
    'long-receipt': ('Long Receipt.wav', 0.5, 97.5),
    'top-three': ('Top Three.wav', 16.5, 173.5),
    'all-done': ('All Done.wav', 4.0, 171.5),
    'manila-sitcom-bounce': ('Manila Sitcom Bounce.wav', 4.5, 157.5),
}
# Tempo search range where the default 70-180 can land on double time.
RANGE = {'all-done': (60, 100)}


def flux(path, start, dur):
    raw = subprocess.run(
        ['ffmpeg', '-v', 'error', '-ss', str(start), '-t', str(dur), '-i', path,
         '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'],
        capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32)
    n = 1024
    frames = np.lib.stride_tricks.sliding_window_view(x, n)[::HOP] * np.hanning(n)
    spec = np.log1p(10 * np.abs(np.fft.rfft(frames, axis=1)))
    f = np.maximum(0, np.diff(spec, axis=0)).sum(1)
    f -= np.convolve(f, np.ones(16) / 16, 'same')
    return np.maximum(f, 0)


def tempo(f, lo=70, hi=180):
    fps = SR / HOP
    ac = np.correlate(f, f, 'full')[len(f) - 1:]
    best = max(
        (sum(np.interp([60 / b * fps * k for k in (1, 2, 4)], np.arange(len(ac)), ac)), b)
        for b in np.arange(lo, hi, 0.05))
    return best[1]


def phase(f, period_frames):
    """Offset (s) of the beat comb that best fits the flux."""
    fps = SR / HOP
    scores = []
    for p in np.arange(0, period_frames, 0.25):
        idx = np.round(np.arange(p, len(f) - 1, period_frames)).astype(int)
        scores.append(f[idx].sum())
    return int(np.argmax(scores)) * 0.25 / fps


out = {}
for key, (file, groove, end) in BEDS.items():
    path = os.path.join(AUDIO, file)
    f = flux(path, groove, 40)
    bpm = tempo(f, *RANGE.get(key, (70, 180)))
    period = 60 / bpm
    first = groove + phase(f, period * SR / HOP)
    tail_from = end - 16
    tail_beat = tail_from + phase(flux(path, tail_from, 16), period * SR / HOP)
    out[key] = {'file': file, 'bpm': round(bpm, 3), 'period': period,
                'beat': round(first, 4), 'tail_beat': round(tail_beat, 4), 'end': end}
    print(f'{key:20s} {bpm:6.2f} bpm  first beat {first:7.3f}  beat near end {tail_beat:7.3f}')

os.makedirs(os.path.dirname(OUT), exist_ok=True)
json.dump(out, open(OUT, 'w'), indent=1)
