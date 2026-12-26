"""T2: word times and face for the "Talk it" reel.

    C:/Users/shahe/ml/listen-venv/Scripts/python.exe tool/launch_video/talk_words.py
    CLIP=<clip.mp4> ... same command, for the final clip.

Writes build/launch_video/talk/words.json (the line's 12 words, Whisper times) and
face.json (compose.mjs fallback: cx, cy, size as fractions of the frame).
Exit 1 if the words don't match the line.
"""
import json
import os
import re
import subprocess
import sys

import numpy as np
from faster_whisper import WhisperModel

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
CLIP = os.environ.get('CLIP', os.path.join(ROOT, 'docs/launch-video/flow/shots/F2c-clean-720p.mp4'))
TB = os.path.join(ROOT, 'build/launch_video/talk')
LINE = 'Remind me to pay Meralco bukas, tapos text Mama mamaya. Lunch 250.'
SR = 16000
FALLBACK_FACE = {'cx': 0.43, 'cy': 0.33, 'size': 0.66}  # compose.mjs TALKS.F2c.face


def key(s):
    return re.sub(r'[^a-z0-9]', '', s.lower())


def words():
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', CLIP, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).copy()
    model = WhisperModel('large-v3', device='cpu', compute_type='int8', local_files_only=True)
    segs, _ = model.transcribe(x, language=None, vad_filter=True, beam_size=5, word_timestamps=True,
                               condition_on_previous_text=False, temperature=0.0)
    return [{'w': w.word.strip(), 'start': round(w.start, 3), 'end': round(w.end, 3)}
            for s in segs for w in s.words]


ALIAS = {'meralco': {'myralco', 'meralko', 'meralco'}}


def align(toks):
    """Map Whisper tokens onto the line's words. Returns (words, error)."""
    out, i = [], 0
    for sw in LINE.split():
        k, ok = key(sw), None
        for j in range(i, len(toks)):
            got = ''.join(key(t['w']) for t in toks[i:j + 1])
            if got == k or got in ALIAS.get(k, ()):
                ok = j
                break
            if len(got) > len(k) + 8:
                break
        if ok is None:
            return out, f'cannot align "{sw}" at token {i} ({toks[i]["w"] if i < len(toks) else "end"})'
        out.append({'w': sw, 'start': toks[i]['start'], 'end': toks[ok]['end']})
        i = ok + 1
    return out, (f'{len(toks) - i} extra tokens' if i < len(toks) else None)


def face():
    try:
        import cv2
    except ImportError:
        return None, 'cv2 not installed'
    cap = cv2.VideoCapture(CLIP)
    W, H = cap.get(3), cap.get(4)
    dur = cap.get(7) / (cap.get(5) or 24)
    cas = cv2.CascadeClassifier(cv2.data.haarcascades + 'haarcascade_frontalface_default.xml')
    boxes, t = [], 0.0
    while t < dur:
        cap.set(cv2.CAP_PROP_POS_MSEC, t * 1000)
        ok, f = cap.read()
        if not ok:
            break
        r = cas.detectMultiScale(cv2.cvtColor(f, cv2.COLOR_BGR2GRAY), 1.1, 5, minSize=(int(W * 0.1),) * 2)
        if len(r):
            boxes.append(max(r, key=lambda b: b[2] * b[3]))
        t += 0.25
    if not boxes:
        return None, 'no face found'
    b = np.median(np.array(boxes), axis=0)
    return {'cx': round((b[0] + b[2] / 2) / W, 3), 'cy': round((b[1] + b[3] / 2) / H, 3),
            'size': round(b[2] / W, 3), 'found_in': len(boxes), 'samples': int(dur / 0.25)}, None


def main():
    os.makedirs(TB, exist_ok=True)
    toks = words()
    ws, err = align(toks)
    print('whisper:', json.dumps(toks, ensure_ascii=False))
    if err:
        print('MISMATCH:', err)
        sys.exit(1)
    json.dump(ws, open(os.path.join(TB, 'words.json'), 'w'), ensure_ascii=False, indent=1)
    print(json.dumps(ws, ensure_ascii=False))
    print('MATCH')
    f = dict(FALLBACK_FACE, source='TALKS.F2c')  # no cv2 installs; see RUNBOOK Revision 2
    json.dump(f, open(os.path.join(TB, 'face.json'), 'w'), indent=1)
    print('face', f)


if __name__ == '__main__':
    main()
