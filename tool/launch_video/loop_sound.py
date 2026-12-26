"""Sound and final MP4s for a loop: python -E tool/launch_video/loop_sound.py <L1|L2|L3>

Music: a segment of the bed, exactly frames/30 s long, starting on a beat
(beat + 80*period, fixed; 0.30 s fade-out is the final chord's ring-out).
SFX: pop-1 on each snap landing, whoosh-soft (L1, L2) or swish (L3) on the
scatter / raw->rich crossfade. Mastered to -14 LUFS, -1.5 dBTP. Writes
audio.wav, audio.music.wav, audio.sfx.wav and timeline.json in the loop folder.
"""
import json
import subprocess
import sys

from loop_audio import (SR, build_sfx, cue_report, ducked, master, music_bed, print_chord_onset,
                        print_final, rd, write_stems, write_timeline)

sys.stdout.reconfigure(encoding='utf-8')
L = sys.argv[1]
KEY = 'checked-off'
NAME = {'L1': 'say-it', 'L2': 'per-day', 'L3': 'rich-note'}[L]
LB = f'build/launch_video/loops/{L}'
OUTD = 'docs/launch-video/renders/v2/loops'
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
    chips[j['f']] = j['boxes']
cues = []
for n, s in enumerate(sorted(ev['snaps'], key=lambda s: s['land'])):
    fr = min(int(round(s['land'] * 30)), ev['frames'] - 1)
    x, y, w, h = chips[fr][s['chip'] - 1]
    pan = (x + w / 2 - 540) / 540 * 0.4
    cues.append({'type': 'sample', 'name': 'pop-1', 'at': round(s['land'], 4), 'db': -16,
                 'rate': [0.96, 1.0, 1.04, 1.08][n % 4], 'pan': round(pan, 3), 'duck': 4})
if L == 'L3':
    cues.append({'type': 'sample', 'name': 'swish', 'at': round(ev['firstLand'], 4), 'db': -22})
else:
    cues.append({'type': 'sample', 'name': 'whoosh-soft', 'at': round(min(s['leave'] for s in ev['scatter']) - 0.12, 4), 'db': -22})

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
                if e['name'] == 'pop-1' and e.get('duck', 0) < 8:
                    e['duck'] = min(e.get('duck', 0) + 2, 8)
                else:
                    e['db'] = min(e['db'] + 3, -12)
print(rep.split('music rms')[0])
print_chord_onset(music_d, N, 7.5, 8.6)

print_final(LB)

import os
os.makedirs(OUTD, exist_ok=True)
enc = ['-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', '30',
       '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', '-t', f'{LEN:.4f}']
base = ['ffmpeg', '-v', 'error', '-y', '-i', f'{LB}/video.mp4', '-i', f'{LB}/audio.wav']
p916 = f'{OUTD}/typed-loop-{L}-{NAME}-916.mp4'
p11 = f'{OUTD}/typed-loop-{L}-{NAME}-11.mp4'
subprocess.run(base + enc + [p916], check=True)
subprocess.run(base + ['-vf', 'crop=1080:1080:0:420'] + enc + [p11], check=True)
for p in (p916, p11):
    d = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration,size', '-of', 'csv=p=0', p],
                       capture_output=True, text=True).stdout.strip()
    print(p, d)
