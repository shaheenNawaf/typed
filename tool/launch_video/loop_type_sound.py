"""Sound and final MP4s for loop L4 "type anything": python -E tool/launch_video/loop_type_sound.py

From loop_sound.py (same music and masking loop). RUNBOOK-type.md T3 as changed by
R1.2, R1.4, R2.2 and R3.2.
SFX: pop-1 on each result badge and each snap landing. No lift cue (R1.4: it was
masked, so it was removed). The last four pops (three landings, third badge) duck
the music 4 dB at most: a masked one is raised to -12 dB instead, and a landing
pop still masked there is removed, never the badge pop. The third badge's pop is
the one exception to the -12 dB cap: -11 dB, or -10 dB if still masked.
No typing ticks, no logo sound. -14 LUFS +/- 0.5 and true peak <= -1.0, both
measured on the finished MP4s. Writes audio.wav, audio.music.wav, audio.sfx.wav
and timeline.json in the loop folder.
"""
import json
import sys

from loop_audio import (SR, build_sfx, cue_report, ducked, encode_mp4s, master, music_bed,
                        print_chord_onset, print_final, publish, rd, write_stems, write_timeline)

sys.stdout.reconfigure(encoding='utf-8')
L = 'L4'
KEY = 'checked-off'
NAME = 'type-anything'
LB = f'build/launch_video/loops/{L}'
OUTD = 'docs/launch-video/renders/v3/loops'
beats, ev = rd('build/launch_video/beats.json')[KEY], rd(f'{LB}/events.json')
LEN = ev['frames'] / 30
N = int(round(LEN * SR))

# ---- music: fixed k = 80 (R3.2)
K = 80
START, music = music_bed(beats, K, 16, N)

# ---- sfx
chips = {}
for line in open(f'{LB}/chips.jsonl', encoding='utf-8'):
    j = json.loads(line)
    chips[j['f']] = j
hits = [(b['at'], 'badges', n) for n, b in enumerate(ev['badges'])]
hits += [(s['land'], 'boxes', s['chip'] - 1) for s in ev['snaps']]
cues = []
for n, (at, group, i) in enumerate(sorted(hits)):
    x, y, w, h = chips[min(int(round(at * 30)), ev['frames'] - 1)][group][i]
    pan = (x + w / 2 - 540) / 540 * 0.4
    cues.append({'type': 'sample', 'name': 'pop-1', 'at': round(at, 4), 'db': -16,
                 'rate': [0.96, 1.0, 1.04, 1.08, 1.12, 1.0][n], 'pan': round(pan, 3), 'duck': 4, 'late': n >= 2})
badge3 = next(e for e in cues if abs(e['at'] - ev['badges'][2]['at']) < 0.006)
badge3['db'] = -11


def mix_loop():
    global sfx, music_d, I, tp, rep
    for rnd in range(4):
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
                if abs(e['at'] - t) < 0.006 and e['name'] == l.split()[1]:
                    if e['name'] == 'pop-1' and not e['late'] and e.get('duck', 0) < 8:
                        e['duck'] = min(e.get('duck', 0) + 2, 8)
                    elif e is badge3:
                        e['db'] = -10
                    else:
                        e['db'] = min(e['db'] + 3, -12)


while True:
    mix_loop()
    bad = [float(l.split('s ')[0]) for l in rep.splitlines() if 'MASKED' in l and 's ' in l]
    badge = [b['at'] for b in ev['badges']]
    drop = [e for e in cues if e['late'] and e['db'] >= -12 and any(abs(e['at'] - t) < 0.006 for t in bad)
            and not any(abs(e['at'] - t) < 0.006 for t in badge)]
    if not drop:
        break
    for e in drop:
        print(f"removed landing pop at {e['at']} s: still MASKED at {e['db']} dB")
        cues.remove(e)

print(rep.split('music rms')[0])
print_chord_onset(music_d, N, 7.5, 8.6)

print_final(LB)

tmp916, tmp11 = encode_mp4s(LB, LEN, music_d + sfx)
rep = cue_report(LB)
print(rep)
publish(LB, tmp916, tmp11, OUTD, f'typed-loop-{L}-{NAME}')
