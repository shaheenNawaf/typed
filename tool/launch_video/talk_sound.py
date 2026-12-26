"""T4: sound and final MP4 for the "Talk it" reel.

    python -E tool/launch_video/talk_sound.py        (CLIP=<clip.mp4> to override the placeholder)

Voice: the clip's audio. Music: Checked Off, started partway in so track 62.90 s
(final chord, grid beat 94) lands at tL + 0.13; 0.30 s fade-out at the end. Music is
ducked to 12 dB under the voice while she speaks (80 ms attack, 300 ms release) and
sits at -21 dB RMS after. SFX: tap (-22, duck 4) on each Act A chip pop, pop-1 (duck 4) on
each snap landing, whoosh-soft (-22) at tA. Master -14 LUFS, TP <= -1.5.
Writes audio*.wav + timeline.json in build/launch_video/talk, and the MP4 in OUTD.
"""
import json
import os
import re
import subprocess
import sys

import numpy as np
from scipy.io import wavfile

sys.stdout.reconfigure(encoding='utf-8')
SR = 48000
CLIP = os.environ.get('CLIP', 'docs/launch-video/flow/shots/F2c-clean-720p.mp4')
NAME = os.path.splitext(os.path.basename(CLIP))[0]
APP = os.environ.get('MODE') == 'app'  # T1b: no person; her voice starts at reel 0.6 s (SPEECH_AT 1.6 - 1.0 s trim)
TB = 'build/launch_video/talk'
LB = TB + '/app' if APP else TB
VOFF = 0.6 if APP else 0.0
OUTD = 'docs/launch-video/renders/v2/talk'
CHORD = 62.90
rd = lambda p: json.load(open(p, encoding='utf-8'))
beats, ev, words = rd('build/launch_video/beats.json')['checked-off'], rd(f'{LB}/events.json'), rd(f'{TB}/words.json')
LEN = ev['frames'] / 30
N = int(round(LEN * SR))
db = lambda v: 10 ** (v / 20)
tA, tL = (ev['settled'] if APP else ev['tA']), ev['tL']  # tA: whoosh time


def load(src, start, dur):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-ss', f'{start:.4f}', '-t', f'{dur:.4f}', '-i', src,
                          '-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)


def rms_db(x):
    return 10 * np.log10((x ** 2).mean() + 1e-14)


def fit(x):
    out = np.zeros((N, 2))
    out[:min(N, len(x))] = x[:N]
    return out


# ---- voice: speech level -18 dB RMS
voice = fit(np.vstack([np.zeros((int(VOFF * SR), 2)), load(CLIP, 0, LEN)]))
s0, s1 = words[0]['start'] + VOFF, words[-1]['end'] + VOFF
sp = voice[int(s0 * SR):int(s1 * SR)]
voice *= db(-18 - rms_db(sp))
vsp = rms_db(voice[int(s0 * SR):int(s1 * SR)])

# ---- music: start partway in so the chord lands at tL + 0.13
mstart = CHORD - (tL + 0.13) + 0.027  # chord measured 27 ms late; start later in the track
assert mstart >= 0 and mstart + LEN <= beats['end'], (mstart, beats['end'])
music = fit(load(f"docs/launch-video/audio/{beats['file']}", mstart, LEN))
w = [rms_db(music[i:i + SR // 2]) for i in range(0, N - SR // 2 + 1, SR // 2)]
print(f'music start in track {mstart:.3f}s rms-std={np.std(w):.2f} min-vs-median={min(w) - np.median(w):.1f}')
music *= db(-21) / np.sqrt((music ** 2).mean())
f = int(0.02 * SR)
music[:f] *= np.linspace(0, 1, f)[:, None]

# speech duck: voice activity -> 80 ms attack / 300 ms release, depth so music = voice - 12 dB in speech
m0 = rms_db(music[:int(s1 * SR)])  # music level while she speaks, before the duck
duck_db = max(0, m0 - (vsp - 12))
hop = 480
act = np.zeros(N)
vm = voice.mean(1)
for i in range(0, N - hop, hop):
    act[i:i + hop] = float(rms_db(vm[i:i + hop]) > vsp - 25)
sm, a_, r_ = 0.0, 1 - np.exp(-1 / (0.08 * SR)), 1 - np.exp(-1 / (0.30 * SR))
env = np.empty(N)
for i in range(N):
    sm += (act[i] - sm) * (a_ if act[i] > sm else r_)
    env[i] = sm
music *= db(-duck_db * env)[:, None]
g = int(0.30 * SR)
music[-g:] *= np.linspace(1, 0, g)[:, None]

# ---- sfx
cues = []
for c in sorted(ev['chips'], key=lambda c: c['spawn' if APP else 'pop']):
    cues.append({'type': 'sample', 'name': 'tap', 'at': round(c['spawn' if APP else 'pop'], 4), 'db': -22, 'duck': 4,
                 'rate': 1.0 + 0.04 * (c['chip'] % 3)})
for n, c in enumerate(sorted(ev['chips'], key=lambda c: c['land'])):
    pan = (c['to']['cx'] - 540) / 540 * 0.4
    cues.append({'type': 'sample', 'name': 'pop-1', 'at': round(c['land'], 4), 'db': -16,
                 'rate': [0.96, 1.0, 1.04, 1.08][n % 4], 'pan': round(pan, 3), 'duck': 4})
cues.append({'type': 'sample', 'name': 'whoosh-soft', 'at': round(tA, 4), 'db': -22})

_cache = {}


def sample(e):
    if e['name'] not in _cache:
        _cache[e['name']] = load(f"docs/launch-video/audio/sfx/{e['name']}.wav", 0, 30)
    x = _cache[e['name']]
    r = e.get('rate', 1.0)
    if r != 1.0:
        src = np.arange(int(len(x) / r)) * r
        x = np.stack([np.interp(src, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1)
    x = x * db(e['db']) / (np.abs(x).max() + 1e-9)
    p = e.get('pan', 0)
    if p:
        a = (p + 1) * np.pi / 4
        x = x * np.array([np.cos(a), np.sin(a)]) * np.sqrt(2)
    return x


def build_sfx():
    bus = np.zeros((N, 2))
    for e in cues:
        x, i = sample(e), int(round(e['at'] * SR))
        n = min(len(x), N - i)
        bus[i:i + n] += x[:n]
    return bus


def ducked(m):
    depth = np.zeros(N)
    for e in cues:
        if e.get('duck'):
            a, b = int((e['at'] - 0.02) * SR), int((e['at'] + 0.15) * SR)
            depth[a:b] = np.maximum(depth[a:b], e['duck'])
    k = int(0.015 * SR)
    depth = np.convolve(depth, np.ones(k) / k, 'same')
    return m * db(-depth)[:, None]


def run_ff(args):
    return subprocess.run(['ffmpeg', '-hide_banner', '-nostats'] + args, capture_output=True, text=True).stderr


def master(mix):
    wavfile.write(f'{LB}/audio.raw.wav', SR, mix.astype(np.float32))
    m = run_ff(['-i', f'{LB}/audio.raw.wav', '-af', 'ebur128=peak=true', '-f', 'null', '-'])
    lufs = float(re.search(r'I:\s+(-?[\d.]+) LUFS', m.split('Summary:')[1]).group(1))
    lim, gain, T = 0.80, -13.9 - lufs, -13.9  # aim 0.1 LU high: AAC reads ~0.1 low
    for _ in range(8):
        run_ff(['-y', '-i', f'{LB}/audio.raw.wav', '-af',
                f'volume={gain:.2f}dB,alimiter=limit={lim:.4f}:attack=2:release=60:level=false',
                '-c:a', 'pcm_s16le', f'{LB}/audio.wav'])
        m = run_ff(['-i', f'{LB}/audio.wav', '-af', 'ebur128=peak=true', '-f', 'null', '-']).split('Summary:')[1]
        I = float(re.search(r'I:\s+(-?[\d.]+) LUFS', m).group(1))
        tp = float(re.search(r'Peak:\s+(-?[\d.]+) dBFS', m).group(1))
        if tp > -2.0:
            lim *= db(-(tp + 2.05))
        elif abs(I - T) > 0.1:
            gain += T - I  # the limiter eats level: add the deficit before it
        else:
            break
    sr, a = wavfile.read(f'{LB}/audio.wav')
    a = a.astype(np.float64)
    q = int(0.01 * sr)
    a[:q] *= np.linspace(0, 1, q)[:, None]
    a[-q:] *= np.linspace(1, 0, q)[:, None]
    wavfile.write(f'{LB}/audio.wav', sr, a.astype(np.int16))
    return I, tp


for rnd in range(3):
    sfx = build_sfx()
    music_d = ducked(music)
    wavfile.write(f'{LB}/audio.music.wav', SR, music_d.astype(np.float32))
    wavfile.write(f'{LB}/audio.sfx.wav', SR, sfx.astype(np.float32))
    wavfile.write(f'{LB}/audio.voice.wav', SR, voice.astype(np.float32))
    I, tp = master(voice + music_d + sfx)
    json.dump({'total': LEN, 'k': 'partway', 'music_start': mstart, 'sfx': cues}, open(f'{LB}/timeline.json', 'w', encoding='utf-8'), indent=1)
    rep = subprocess.run([sys.executable, '-E', 'tool/launch_video/cue_check.py', f'{LB}/timeline.json', f'{LB}/audio.wav'],
                         capture_output=True, text=True, encoding='utf-8').stdout
    masked = [l for l in rep.splitlines() if 'MASKED' in l and 's ' in l]
    print(f'round {rnd}: {I:.2f} LUFS, TP {tp:.2f}, masked {len(masked)}')
    if not masked or rnd == 2:
        break
    for l in masked:
        t = float(l.split('s ')[0])
        for e in cues:
            if abs(e['at'] - t) < 0.006 and e['name'] == l.split()[1]:
                if e.get('duck', 0) < 8:
                    e['duck'] = min(e.get('duck', 0) + 2, 8)
                else:
                    e['db'] = min(e['db'] + (2 if e['name'] == 'tap' else 3), -20 if e['name'] == 'tap' else -12)
print(rep.split('music rms')[0])

# final chord onset: largest rise of the music stem's RMS within +-0.6 s of tL + 0.13
mm = music_d[:, 0]
e10 = np.array([np.sqrt((mm[i:i + 480] ** 2).mean()) for i in range(0, N - 480, 240)])  # 5 ms
lo, hi = int((tL + 0.13 - 0.6) * 200), int((tL + 0.13 + 0.6) * 200)
d = e10[lo + 4:hi] - e10[lo:hi - 4]
onset = (lo + 4 + int(np.argmax(d))) / 200
print(f'final chord onset {onset:.3f} s vs tL+0.13 = {tL + 0.13:.3f} (diff {onset - tL - 0.13:+.3f})')
a0, a1 = int(s0 * SR), int(s1 * SR)
print(f'voice vs music while speaking: {rms_db(voice[a0:a1]) - rms_db(music_d[a0:a1]):.1f} dB (target >= 10); duck applied {duck_db:.1f} dB')
fm = run_ff(['-i', f'{LB}/audio.wav', '-af', 'ebur128=peak=true', '-f', 'null', '-']).split('Summary:')[1]
print('final: LUFS', re.search(r'I:\s+(-?[\d.]+) LUFS', fm).group(1), 'TP', re.search(r'Peak:\s+(-?[\d.]+) dBFS', fm).group(1))

os.makedirs(OUTD, exist_ok=True)
outs = [(f'{OUTD}/typed-talk-T1b-app-916.mp4', []), (f'{OUTD}/typed-talk-T1b-app-11.mp4', ['-vf', 'crop=1080:1080:0:420'])] if APP \
    else [(f'{OUTD}/typed-talk-T1-{NAME}-916.mp4', [])]
for out, vf in outs:
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', f'{LB}/video.mp4', '-i', f'{LB}/audio.wav'] + vf + ['-c:v', 'libx264', '-preset', 'slow',
                    '-crf', '17', '-pix_fmt', 'yuv420p', '-r', '30', '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart',
                    '-t', f'{LEN:.4f}', out], check=True)
    print(out, subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration,size', '-of', 'csv=p=0', out],
                              capture_output=True, text=True).stdout.strip())
    mm_ = run_ff(['-i', out, '-af', 'ebur128=peak=true', '-f', 'null', '-']).split('Summary:')[1]
    print('MP4: LUFS', re.search(r'I:\s+(-?[\d.]+) LUFS', mm_).group(1), 'TP', re.search(r'Peak:\s+(-?[\d.]+) dBFS', mm_).group(1))
