"""Sound and final MP4s for L5 "on-device": python -E tool/launch_video/loop_llm_sound.py

From loop_sheet_sound.py (same master). RUNBOOK-x.md L5.4. 9:16 and its 1:1 crop;
the X square stays silent. 20 beats of Checked Off: one unbroken stretch of the
song (no join) ending where the 16-beat loops end, so it starts 4 beats earlier
and the final chord keeps its place against the end logo.
SFX: pop-1 on the pill, on the three tasks (a rising three-note, 0.1 s apart from
the first pop-in), and on the two label lifts. Ducks 6 dB at most, 4 dB for pops
closer than 0.4 s. No voice, no typing sounds. Each pop is measured on its own,
only up to the next one. -14 LUFS +/- 0.5 and true peak <= -1.0 on the MP4s.
"""
import sys

import numpy as np
from scipy.signal import butter, sosfilt

from loop_audio import (SR, build_sfx, duck_depth, ducked, encode_mp4s, master, music_bed,
                        print_chord_onset, print_final, publish, rd, sample, write_stems,
                        write_timeline)

sys.stdout.reconfigure(encoding='utf-8')
L = 'L5'
KEY = 'checked-off'
NAME = 'on-device'
LB = 'build/launch_video/loops/L5'
OUTD = 'docs/launch-video/renders/v3/loops'
beats, ev = rd('build/launch_video/beats.json')[KEY], rd(f'{LB}/events.json')
LEN = ev['frames'] / 30
N = int(round(LEN * SR))

# ---- music: k = 76, 20 beats, ends where the 16-beat loops (k = 80) end
K = 76
START, music = music_bed(beats, K, 20, N)

# ---- sfx
lifts = {l['text']: l['up']['s'] for l in ev['lifts']}
t0 = min(t['s'] for t in ev['taskPopIns'])
cues = [{'at': ev['pill']['popsIn']['s'], 'rate': 0.96, 'what': 'pill arrives'},
        {'at': lifts['On this phone'], 'rate': 1.0, 'what': 'On this phone lifts'}]
cues += [{'at': round(t0 + 0.1 * n, 4), 'rate': r, 'what': t['task']}
         for n, (r, t) in enumerate(zip([1.0, 1.122, 1.26], ev['taskPopIns']))]
cues.append({'at': lifts['Shaped on this device'], 'rate': 1.04, 'what': 'Shaped on this device lifts'})
for e in cues:
    near = min(abs(e['at'] - o['at']) for o in cues if o is not e)
    e.update(type='sample', name='pop-1', db=-16, pan=0.0, duck=4, maxduck=4 if near < 0.4 else 6)


SOS = butter(4, [1500, 8000], 'bandpass', fs=SR, output='sos')


def heard():
    """Each cue alone against the ducked music, 1.5-8 kHz, up to the next cue (150 ms at most)."""
    m = sosfilt(SOS, music_d.mean(1))
    out = []
    for n, e in enumerate(cues):
        bus = np.zeros(N)
        v, i = sample(e).mean(1), int(round(e['at'] * SR))
        bus[i:i + len(v)] = v[:N - i]
        b = sosfilt(SOS, bus)
        end = min([e['at'] + 0.15] + [o['at'] for o in cues[n + 1:n + 2]])
        j = int(round(end * SR))
        out.append((10 * np.log10(((b[i:j] ** 2).mean() + 1e-14) / ((m[i:j] ** 2).mean() + 1e-14)), (j - i) / SR))
    return out


def mix_loop():
    global sfx, music_d, I, tp, res
    for rnd in range(12):
        sfx = build_sfx(cues, N)
        music_d = ducked(music, cues, N)
        res = heard()
        low = [e for e, (r, _) in zip(cues, res) if r < -5.5]
        print(f'round {rnd}: below -5.5 dB: {len(low)}')
        todo = [e for e in low if e['duck'] < e['maxduck'] or e['db'] < -11]
        if not todo:
            break
        for e in todo:
            if e['duck'] < e['maxduck']:
                e['duck'] = e['maxduck']
            else:
                e['db'] += 1
    write_stems(LB, music_d, sfx)
    I, tp = master(LB, music_d + sfx)
    write_timeline(LB, LEN, L, K, START, cues)


mix_loop()
depth = duck_depth(music, music_d, cues)
print(f'deepest duck anywhere: {depth.max():.2f} dB')
for e, (r, w) in zip(cues, res):
    print(f"{e['at']:6.3f}s db {e['db']} duck {e['duck']} rate {e['rate']} {r:+.1f} dB over {w * 1000:.0f} ms "
          f"{'MASKED' if r < -6 else 'heard'}  {e['what']}")

print_chord_onset(music_d, N, 9.8, 10.9, f"; logo back {ev['logoBack']}")
print_final(LB)

tmp916, tmp11 = encode_mp4s(LB, LEN, music_d + sfx)
publish(LB, tmp916, tmp11, OUTD, f'typed-loop-{L}-{NAME}')
