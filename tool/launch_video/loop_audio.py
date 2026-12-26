"""Audio and MP4 helpers shared by the loop*_sound.py scripts.

`lb` is the loop's build folder, `n` its length in samples.
"""
import json
import os
import re
import shutil
import subprocess
import sys

import numpy as np
from scipy.io import wavfile

SR = 48000


def rd(p):
    return json.load(open(p, encoding='utf-8'))


def db(v):
    return 10 ** (v / 20)


def load(src, start, dur):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-ss', f'{start:.4f}', '-t', f'{dur:.4f}', '-i', src,
                          '-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)


def rms_db(x):
    return 10 * np.log10((x ** 2).mean() + 1e-14)


def music_bed(beats, k, n_beats, n):
    """`n_beats` of the song from beat `k`, stretched to `n` samples, levelled and faded. Returns (start, music)."""
    start = beats['beat'] + k * beats['period']
    dur = n_beats * beats['period']
    seg = load(f"docs/launch-video/audio/{beats['file']}", start, dur)
    assert len(seg) >= int(dur * SR) - 8, 'segment too short'
    xs = np.linspace(0, len(seg) - 1, n)
    seg = np.stack([np.interp(xs, np.arange(len(seg)), seg[:, c]) for c in (0, 1)], 1)
    w = [rms_db(seg[i:i + SR // 2]) for i in range(0, n - SR // 2 + 1, SR // 2)]
    med = np.median(w)
    print(f'k={k} start={start:.3f}s rms-std={np.std(w):.2f} dB min-vs-median={min(w) - med:.1f} stop={min(w) < med - 12}')
    if min(w) < med - 12:
        sys.exit(f'STOP: k={k} has a stop-time / quiet gap; report it')
    music = seg * db(-21) / np.sqrt((seg ** 2).mean())
    f = int(0.02 * SR)
    music[:f] *= np.linspace(0, 1, f)[:, None]
    tail = music[-int(0.60 * SR):-int(0.30 * SR)]
    print(f'music level in the 0.30 s before the fade: {rms_db(tail):.1f} dB RMS (segment {rms_db(music):.1f})')
    g = int(0.30 * SR)
    music[-g:] *= np.linspace(1, 0, g)[:, None]
    return start, music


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


def build_sfx(cues, n):
    bus = np.zeros((n, 2))
    for e in cues:
        x, i = sample(e), int(round(e['at'] * SR))
        m = min(len(x), n - i)
        bus[i:i + m] += x[:m]
    return bus


def ducked(music, cues, n):
    """Dip the music `duck` dB from 20 ms before each cue to 150 ms after, 15 ms ramps."""
    depth = np.zeros(n)
    for e in cues:
        if e.get('duck') and e['name'] == 'pop-1':
            a, b = int((e['at'] - 0.02) * SR), int((e['at'] + 0.15) * SR)
            depth[a:b] = np.maximum(depth[a:b], e['duck'])
    k = int(0.015 * SR)
    depth = np.convolve(depth, np.ones(k) / k, 'same')
    return music * db(-depth)[:, None]


def duck_depth(music, music_d, cues):
    """The duck as applied, in dB per sample; prints the deepest point at each cue."""
    x = 10 * np.log10(((music[:, None] if music.ndim == 1 else music) ** 2).sum(1) + 1e-20)
    y = 10 * np.log10((music_d ** 2).sum(1) + 1e-20)
    depth = np.where(x > -100, x - y, 0)
    for e in cues:
        a, b = int((e['at'] - 0.02) * SR), int((e['at'] + 0.15) * SR)
        print(f"duck at {e['at']:.3f}s: {depth[a:b].max():.2f} dB")
    return depth


def write_stems(lb, music_d, sfx):
    wavfile.write(f'{lb}/audio.music.wav', SR, music_d.astype(np.float32))
    wavfile.write(f'{lb}/audio.sfx.wav', SR, sfx.astype(np.float32))


def write_timeline(lb, total, loop, k, start, cues):
    json.dump({'total': total, 'loop': loop, 'k': k, 'music_start': start, 'sfx': cues},
              open(f'{lb}/timeline.json', 'w', encoding='utf-8'), indent=1)


def run_ff(args):
    return subprocess.run(['ffmpeg', '-hide_banner', '-nostats'] + args, capture_output=True, text=True).stderr


def measure(p):
    m = run_ff(['-i', p, '-map', '0:a', '-af', 'ebur128=peak=true', '-f', 'null', '-']).split('Summary:')[1]
    return (float(re.search(r'I:\s+(-?[\d.]+) LUFS', m).group(1)),
            float(re.search(r'Peak:\s+(-?[\d.]+) dBFS', m).group(1)))


def master(lb, mix, target=-14.0, ceil=-1.5):
    wavfile.write(f'{lb}/audio.raw.wav', SR, mix.astype(np.float32))
    m = run_ff(['-i', f'{lb}/audio.raw.wav', '-af', 'ebur128=peak=true', '-f', 'null', '-'])
    lufs = float(re.search(r'I:\s+(-?[\d.]+) LUFS', m.split('Summary:')[1]).group(1))
    lim = 0.84
    for _ in range(6):
        run_ff(['-y', '-i', f'{lb}/audio.raw.wav', '-af',
                f'volume={target - lufs:.2f}dB,alimiter=limit={lim:.4f}:attack=2:release=60:level=false',
                '-c:a', 'pcm_s16le', f'{lb}/audio.wav'])
        I, tp = measure(f'{lb}/audio.wav')
        if tp <= ceil:
            break
        lim *= db(-(tp - ceil + 0.05))
    sr, a = wavfile.read(f'{lb}/audio.wav')
    a = a.astype(np.float64)
    q = int(0.01 * sr)
    a[:q] *= np.linspace(0, 1, q)[:, None]
    a[-q:] *= np.linspace(1, 0, q)[:, None]
    wavfile.write(f'{lb}/audio.wav', sr, a.astype(np.int16))
    return I, tp


def cue_report(lb):
    return subprocess.run([sys.executable, '-E', 'tool/launch_video/cue_check.py', f'{lb}/timeline.json', f'{lb}/audio.wav'],
                          capture_output=True, text=True, encoding='utf-8').stdout


def print_chord_onset(music_d, n, start, end, note=''):
    mm = music_d[:, 0]
    e = np.array([np.sqrt((mm[i:i + 960] ** 2).mean()) for i in range(0, n - 960, 480)])
    lo, hi = int(start * 100), int(end * 100)
    d = e[lo + 2:hi] - e[lo:hi - 2]
    print(f'final chord onset ~ {(lo + 2 + int(np.argmax(d))) * 0.01:.2f} s (largest rise in {start}-{end} s){note}')


def read_wav(lb):
    sr, a = wavfile.read(f'{lb}/audio.wav')
    return sr, a.astype(np.float64) / 32768


def print_final(lb):
    i, tp = measure(f'{lb}/audio.wav')
    print('final (after fades): LUFS', i, 'TP', tp)
    sr, a = read_wav(lb)
    print(f'seam jump: {np.abs(a[0] - a[-1]).max():.5f} FS ({len(a)} samples, {len(a)/sr:.4f}s)')


def encode_mp4s(lb, length, mix):
    """Encodes check-916.mp4 and check-11.mp4 in `lb` and returns their paths."""
    enc = ['-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', '30',
           '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', '-t', f'{length:.4f}']
    base = ['ffmpeg', '-v', 'error', '-y', '-i', f'{lb}/video.mp4', '-i', f'{lb}/audio.wav']
    tmp916, tmp11 = f'{lb}/check-916.mp4', f'{lb}/check-11.mp4'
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
        master(lb, mix, target, ceil)
    if not ok:
        sys.exit('STOP: MP4 loudness / true peak targets not met')
    return tmp916, tmp11


def publish(lb, tmp916, tmp11, outd, stem):
    """Moves the checked MP4s to `outd` and prints the closing report."""
    _, a = read_wav(lb)
    print(f'seam jump, final wav: {np.abs(a[0] - a[-1]).max():.5f} FS ({len(a)} samples)')
    os.makedirs(outd, exist_ok=True)
    p916 = f'{outd}/{stem}-916.mp4'
    p11 = f'{outd}/{stem}-11.mp4'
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
