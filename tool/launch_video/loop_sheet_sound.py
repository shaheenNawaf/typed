"""Sound and final MP4s for the new L4 (sheet version): python -E tool/launch_video/loop_sheet_sound.py

From loop_type_sound.py (same music and master). RUNBOOK-type.md R4.3.
SFX: pop-1 on each of the five card lifts, rates 0.96 to 1.12. Ducks 6 dB at
most, 4 dB for take 4's two pops (overlapping ducks take the max, they do not
add). A masked pop may rise to -11 dB. -14 LUFS +/- 0.5 and true peak <= -1.0,
both measured on the finished MP4s. Picture and events from loops/L4b.
"""
import sys

from loop_audio import (SR, build_sfx, cue_report, duck_depth, ducked, encode_mp4s, master,
                        music_bed, print_chord_onset, print_final, publish, rd, write_stems,
                        write_timeline)

sys.stdout.reconfigure(encoding='utf-8')
L = 'L4'
KEY = 'checked-off'
NAME = 'type-anything'
LB = 'build/launch_video/loops/L4b'
OUTD = 'docs/launch-video/renders/v3/loops'
beats, ev = rd('build/launch_video/beats.json')[KEY], rd(f'{LB}/events.json')
LEN = ev['frames'] / 30
N = int(round(LEN * SR))

# ---- music: fixed k = 80 (R3.2)
K = 80
START, music = music_bed(beats, K, 16, N)

# ---- sfx
lifts = sorted(ev['lifts'], key=lambda l: l['at'])
assert len(lifts) == 5
cues = []
for n, l in enumerate(lifts):
    x, y, w, h = l['box']
    pan = (x + w / 2 - 540) / 540 * 0.4
    cues.append({'type': 'sample', 'name': 'pop-1', 'at': round(l['at'], 4), 'db': -16,
                 'rate': [0.96, 1.0, 1.04, 1.08, 1.12][n], 'pan': round(pan, 3), 'duck': 4,
                 'maxduck': 6 if n < 3 else 4})
# The next pop starts 0.133 s after this one, inside cue_check's 150 ms window, and
# flatters its reading: measured up to the next pop, -16 dB was masked (-8.3 dB).
cues[3]['db'] = -13


def mix_loop():
    global sfx, music_d, I, tp, rep
    for rnd in range(6):
        sfx = build_sfx(cues, N)
        music_d = ducked(music, cues, N)
        write_stems(LB, music_d, sfx)
        I, tp = master(LB, music_d + sfx)
        write_timeline(LB, LEN, L, K, START, cues)
        rep = cue_report(LB)
        masked = [l for l in rep.splitlines() if 'MASKED' in l and 's ' in l]
        print(f'round {rnd}: {I:.2f} LUFS, TP {tp:.2f}, masked {len(masked)}')
        if not masked:
            break
        for l in masked:
            t = float(l.split('s ')[0])
            for e in cues:
                if abs(e['at'] - t) < 0.006:
                    if e['duck'] < e['maxduck']:
                        e['duck'] = e['maxduck']
                    else:
                        e['db'] = min(e['db'] + 3, -11)


mix_loop()
depth = duck_depth(music, music_d, cues)
a, b = int((cues[3]['at'] - 0.05) * SR), int((cues[4]['at'] + 0.2) * SR)
print(f'deepest duck across the last two pops: {depth[a:b].max():.2f} dB; anywhere: {depth.max():.2f} dB')

print(rep.split('music rms')[0])
print_chord_onset(music_d, N, 7.5, 8.6)

print_final(LB)

tmp916, tmp11 = encode_mp4s(LB, LEN, music_d + sfx)
rep = cue_report(LB)
print(rep)
publish(LB, tmp916, tmp11, OUTD, f'typed-loop-{L}-{NAME}')
