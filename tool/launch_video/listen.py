"""The "ears" for Flow clips: a local speech model that prints PASS or FAIL.

Claude can't hear, so clip audio is checked by Whisper large-v3 (faster-whisper,
on the CPU, nothing leaves this PC) and its built-in Silero voice detector.

    C:/Users/shahe/ml/listen-venv/Scripts/python.exe tool/launch_video/listen.py hook  <clip.mp4>
    C:/Users/shahe/ml/listen-venv/Scripts/python.exe tool/launch_video/listen.py mama  <clip.mp4>

hook: PASS only if there is no speech. Detected speech totals under 0.3 s and no
      words are transcribed.
mama: PASS only if the line was said. The transcript contains "meralco" and
      "bukas", there is at least 2 s of speech, and the voice's median pitch is
      140-260 Hz (an adult woman speaking calmly; the protagonist's excited take
      measured ~320 Hz). Pitch can't tell an older woman from a younger one, so
      age and tone stay the user's call.

Prints a JSON report, then a last line "PASS" or "FAIL: <reasons>". Exit code is
0 on PASS and 1 on FAIL.
"""
import argparse
import json
import re
import subprocess
import sys
import unicodedata

import numpy as np
from faster_whisper import WhisperModel
from faster_whisper.vad import VadOptions, get_speech_timestamps

SR = 16000
MODEL = 'large-v3'
# Whisper spells the brand several ways ("meral ko", "my ralco"), so match it on the
# text with spaces removed.
KEYWORDS = {'meralco': r'ral[ck]o', 'bukas': r'bukas'}


def audio(path):
    """Mono 16 kHz samples, or None if the file has no audio track."""
    has = subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'a', '-show_entries', 'stream=index',
                          '-of', 'csv=p=0', path], capture_output=True, text=True, check=True).stdout.strip()
    if not has:
        return None
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).copy()


def speech_spans(x):
    spans = get_speech_timestamps(x, VadOptions(threshold=0.5, min_speech_duration_ms=150))
    return [(s['start'] / SR, s['end'] / SR) for s in spans]


def norm(text):
    text = unicodedata.normalize('NFKD', text.lower())
    text = ''.join(c for c in text if not unicodedata.combining(c))
    return re.sub(r'[^a-z0-9 ]+', ' ', text)


def median_pitch(x, spans):
    """Median f0 (Hz) over the speech spans, by autocorrelation on 40 ms frames."""
    n, hop = 640, 320
    lo, hi = SR // 400, SR // 70
    f0 = []
    for a, b in spans:
        seg = x[int(a * SR):int(b * SR)]
        seg = seg - np.convolve(seg, np.ones(32) / 32, 'same')  # crude high-pass
        for i in range(0, len(seg) - n, hop):
            w = seg[i:i + n] * np.hanning(n)
            if np.sqrt((w ** 2).mean()) < 0.005:
                continue
            ac = np.correlate(w, w, 'full')[n - 1:]
            k = lo + int(np.argmax(ac[lo:hi]))
            if ac[k] > 0.4 * ac[0]:
                f0.append(SR / k)
    return float(np.median(f0)) if f0 else None


def transcribe(model, x, language):
    segs, info = model.transcribe(x, language=language, vad_filter=True, beam_size=5,
                                  condition_on_previous_text=False, temperature=0.0)
    text = ' '.join(s.text.strip() for s in segs).strip()
    return text, info.language


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('kind', choices=['hook', 'mama'])
    ap.add_argument('clip')
    args = ap.parse_args()

    x = audio(args.clip)
    if x is None:
        print(json.dumps({'clip': args.clip, 'kind': args.kind, 'audio': None}))
        # A silent hook is fine; Mama's clip is nothing without sound.
        print('PASS' if args.kind == 'hook' else 'FAIL: no audio track')
        sys.exit(0 if args.kind == 'hook' else 1)
    spans = speech_spans(x)
    speech = sum(b - a for a, b in spans)
    model = WhisperModel(MODEL, device='cpu', compute_type='int8', local_files_only=True)
    report = {'clip': args.clip, 'kind': args.kind, 'duration_s': round(len(x) / SR, 2),
              'speech_s': round(speech, 2), 'speech_spans': [[round(a, 2), round(b, 2)] for a, b in spans]}
    fails = []

    if args.kind == 'hook':
        text, lang = transcribe(model, x, None)
        report.update(transcript=text, language=lang)
        if speech >= 0.3:
            fails.append(f'speech detected ({speech:.2f} s)')
        if norm(text).strip():
            fails.append(f'words transcribed ("{text}")')
    else:
        # Taglish: try auto-detect and Tagalog; either may spell the line best.
        tries = {}
        for lang in (None, 'tl'):
            text, got = transcribe(model, x, lang)
            tries[lang or 'auto'] = {'transcript': text, 'language': got,
                                     'keywords': [k for k, rx in KEYWORDS.items() if re.search(rx, norm(text).replace(' ', ''))]}
        report['transcripts'] = tries
        best = max(tries.values(), key=lambda t: len(t['keywords']))
        missing = [k for k in KEYWORDS if k not in best['keywords']]
        if missing:
            fails.append(f'missing words: {", ".join(missing)}')
        if speech < 2.0:
            fails.append(f'too little speech ({speech:.2f} s)')
        f0 = median_pitch(x, spans)
        report['median_pitch_hz'] = round(f0) if f0 else None
        if f0 is None or not 140 <= f0 <= 260:
            fails.append(f'pitch {round(f0) if f0 else "n/a"} Hz outside 140-260')

    print(json.dumps(report, ensure_ascii=False, indent=1))
    print('PASS' if not fails else 'FAIL: ' + '; '.join(fails))
    sys.exit(0 if not fails else 1)


if __name__ == '__main__':
    main()
