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
import json
import os
import re
import shutil
import subprocess
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

sys.stdout.reconfigure(encoding='utf-8')
SR = 48000
L = 'L5'
KEY = 'checked-off'
NAME = 'on-device'
LB = 'build/launch_video/loops/L5'
OUTD = 'docs/launch-video/renders/v3/loops'
rd = lambda p: json.load(open(p, encoding='utf-8'))
beats, ev = rd('build/launch_video/beats.json')[KEY], rd(f'{LB}/events.json')
LEN = ev['frames'] / 30
N = int(round(LEN * SR))
db = lambda v: 10 ** (v / 20)


def load(src, start, dur):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-ss', f'{start:.4f}', '-t', f'{dur:.4f}', '-i', src,
                          '-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)


def rms_db(x):
    return 10 * np.log10((x ** 2).mean() + 1e-14)


# ---- music: k = 76, 20 beats, ends where the 16-beat loops (k = 80) end
K = 76
START = beats['beat'] + K * beats['period']
dur = 20 * beats['period']
seg = load(f"docs/launch-video/audio/{beats['file']}", START, dur)
assert len(seg) >= int(dur * SR) - 8, 'segment too short'
xs = np.linspace(0, len(seg) - 1, N)
seg = np.stack([np.interp(xs, np.arange(len(seg)), seg[:, c]) for c in (0, 1)], 1)
w = [rms_db(seg[i:i + SR // 2]) for i in range(0, N - SR // 2 + 1, SR // 2)]
med = np.median(w)
print(f'k={K} start={START:.3f}s rms-std={np.std(w):.2f} dB min-vs-median={min(w) - med:.1f} stop={min(w) < med - 12}')
if min(w) < med - 12:
    sys.exit('STOP: k=76 has a stop-time / quiet gap; report it')
music = seg * db(-21) / np.sqrt((seg ** 2).mean())
f = int(0.02 * SR)
music[:f] *= np.linspace(0, 1, f)[:, None]
tail = music[-int(0.60 * SR):-int(0.30 * SR)]
print(f'music level in the 0.30 s before the fade: {rms_db(tail):.1f} dB RMS (segment {rms_db(music):.1f})')
g = int(0.30 * SR)
music[-g:] *= np.linspace(1, 0, g)[:, None]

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
    """Dip the music `duck` dB from 20 ms before each cue to 150 ms after, 15 ms ramps."""
    depth = np.zeros(N)
    for e in cues:
        if e.get('duck') and e['name'] == 'pop-1':
            a, b = int((e['at'] - 0.02) * SR), int((e['at'] + 0.15) * SR)
            depth[a:b] = np.maximum(depth[a:b], e['duck'])
    k = int(0.015 * SR)
    depth = np.convolve(depth, np.ones(k) / k, 'same')
    return m * db(-depth)[:, None]


def run_ff(args):
    return subprocess.run(['ffmpeg', '-hide_banner', '-nostats'] + args, capture_output=True, text=True).stderr


def master(mix, target=-14.0, ceil=-1.5):
    wavfile.write(f'{LB}/audio.raw.wav', SR, mix.astype(np.float32))
    m = run_ff(['-i', f'{LB}/audio.raw.wav', '-af', 'ebur128=peak=true', '-f', 'null', '-'])
    lufs = float(re.search(r'I:\s+(-?[\d.]+) LUFS', m.split('Summary:')[1]).group(1))
    lim = 0.84
    for _ in range(6):
        run_ff(['-y', '-i', f'{LB}/audio.raw.wav', '-af',
                f'volume={target - lufs:.2f}dB,alimiter=limit={lim:.4f}:attack=2:release=60:level=false',
                '-c:a', 'pcm_s16le', f'{LB}/audio.wav'])
        m = run_ff(['-i', f'{LB}/audio.wav', '-af', 'ebur128=peak=true', '-f', 'null', '-']).split('Summary:')[1]
        I = float(re.search(r'I:\s+(-?[\d.]+) LUFS', m).group(1))
        tp = float(re.search(r'Peak:\s+(-?[\d.]+) dBFS', m).group(1))
        if tp <= ceil:
            break
        lim *= db(-(tp - ceil + 0.05))
    sr, a = wavfile.read(f'{LB}/audio.wav')
    a = a.astype(np.float64)
    q = int(0.01 * sr)
    a[:q] *= np.linspace(0, 1, q)[:, None]
    a[-q:] *= np.linspace(1, 0, q)[:, None]
    wavfile.write(f'{LB}/audio.wav', sr, a.astype(np.int16))
    return I, tp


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
        sfx = build_sfx()
        music_d = ducked(music)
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
    wavfile.write(f'{LB}/audio.music.wav', SR, music_d.astype(np.float32))
    wavfile.write(f'{LB}/audio.sfx.wav', SR, sfx.astype(np.float32))
    I, tp = master(music_d + sfx)
    json.dump({'total': LEN, 'loop': L, 'k': K, 'music_start': START, 'sfx': cues}, open(f'{LB}/timeline.json', 'w', encoding='utf-8'), indent=1)


mix_loop()
x = 10 * np.log10(((music[:, None] if music.ndim == 1 else music) ** 2).sum(1) + 1e-20)
y = 10 * np.log10((music_d ** 2).sum(1) + 1e-20)
depth = np.where(x > -100, x - y, 0)
for e in cues:
    a, b = int((e['at'] - 0.02) * SR), int((e['at'] + 0.15) * SR)
    print(f"duck at {e['at']:.3f}s: {depth[a:b].max():.2f} dB")
print(f'deepest duck anywhere: {depth.max():.2f} dB')
for e, (r, w) in zip(cues, res):
    print(f"{e['at']:6.3f}s db {e['db']} duck {e['duck']} rate {e['rate']} {r:+.1f} dB over {w * 1000:.0f} ms "
          f"{'MASKED' if r < -6 else 'heard'}  {e['what']}")

mm = music_d[:, 0]
e = np.array([np.sqrt((mm[i:i + 960] ** 2).mean()) for i in range(0, N - 960, 480)])
lo, hi = int(9.8 * 100), int(10.9 * 100)
d = e[lo + 2:hi] - e[lo:hi - 2]
print(f"final chord onset ~ {(lo + 2 + int(np.argmax(d))) * 0.01:.2f} s (largest rise in 9.8-10.9 s); logo back {ev['logoBack']}")
fm = run_ff(['-i', f'{LB}/audio.wav', '-af', 'ebur128=peak=true', '-f', 'null', '-']).split('Summary:')[1]
print('final (after fades): LUFS', re.search(r'I:\s+(-?[\d.]+) LUFS', fm).group(1), 'TP', re.search(r'Peak:\s+(-?[\d.]+) dBFS', fm).group(1))
sr, a = wavfile.read(f'{LB}/audio.wav')
a = a.astype(np.float64) / 32768
print(f'seam jump: {np.abs(a[0] - a[-1]).max():.5f} FS ({len(a)} samples, {len(a)/sr:.4f}s)')

enc = ['-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', '30',
       '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', '-t', f'{LEN:.4f}']
base = ['ffmpeg', '-v', 'error', '-y', '-i', f'{LB}/video.mp4', '-i', f'{LB}/audio.wav']
tmp916, tmp11 = f'{LB}/check-916.mp4', f'{LB}/check-11.mp4'


def measure(p):
    m = run_ff(['-i', p, '-map', '0:a', '-af', 'ebur128=peak=true', '-f', 'null', '-']).split('Summary:')[1]
    return (float(re.search(r'I:\s+(-?[\d.]+) LUFS', m).group(1)),
            float(re.search(r'Peak:\s+(-?[\d.]+) dBFS', m).group(1)))


# AAC moves loudness and true peak, so the targets are checked on the MP4s and
# the master is redone (limiter ceiling down, gain trimmed) until both pass.
target, ceil = -14.0, -1.5
for attempt in range(6):
    subprocess.run(base + enc + [tmp916], check=True)
    subprocess.run(base + ['-vf', 'crop=1080:1080:0:420'] + enc + [tmp11], check=True)
    got = [measure(tmp916), measure(tmp11)]
    print(f'mp4 attempt {attempt}: target {target:.2f}, ceiling {ceil:.2f} -> 916/11 (LUFS, TP) {got}')
    ok = all(abs(i + 14) <= 0.5 and tp <= -1.0 for i, tp in got)
    if ok:
        break
    worst_tp, lufs = max(tp for _, tp in got), got[0][0]
    if worst_tp > -1.0:
        ceil -= worst_tp + 1.1
    if abs(lufs + 14) > 0.4:
        target -= lufs + 14
    master(music_d + sfx, target, ceil)
if not ok:
    sys.exit('STOP: MP4 loudness / true peak targets not met')
sr, a = wavfile.read(f'{LB}/audio.wav')
a = a.astype(np.float64) / 32768
print(f'seam jump, final wav: {np.abs(a[0] - a[-1]).max():.5f} FS ({len(a)} samples)')

os.makedirs(OUTD, exist_ok=True)
p916 = f'{OUTD}/typed-loop-{L}-{NAME}-916.mp4'
p11 = f'{OUTD}/typed-loop-{L}-{NAME}-11.mp4'
shutil.move(tmp916, p916)
shutil.move(tmp11, p11)
for p in (p916, p11):
    y = load(p, 0, 30)
    print(f'{p}: LUFS/TP {measure(p)}, decoded audio {len(y)} samples, seam jump {np.abs(y[0] - y[-1]).max():.5f} FS, '
          f'edge rms first/last 20 ms {rms_db(y[:960]):.1f}/{rms_db(y[-960:]):.1f} dB')
    print(subprocess.run(['ffprobe', '-v', 'error', '-count_frames', '-show_entries',
                          'stream=codec_name,width,height,r_frame_rate,nb_read_frames,duration', '-of', 'compact', p],
                         capture_output=True, text=True).stdout.strip())
    d = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration,size', '-of', 'csv=p=0', p],
                       capture_output=True, text=True).stdout.strip()
    print(p, d)
