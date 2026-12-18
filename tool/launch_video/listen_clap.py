"""Listen to instrumentals with CLAP (laion/larger_clap_music).

    C:/Users/shahe/ml/clap-venv/Scripts/python.exe tool/launch_video/listen_clap.py \
        "docs/launch-video/audio/Checked Off.wav@9-60" "other.wav@0-40" ...

Each argument is a WAV path with an optional @start-end (seconds) section to
judge; the section is cut into 10 s windows and their embeddings averaged.
For each track it prints:
  - style match: cosine similarity to the first track (the reference);
  - the top tags per group (instruments, genre, mood), as zero-shot
    probabilities within the group.
Whisper can only say "no vocals"; this says what the music sounds like.
"""
import subprocess
import sys

import numpy as np
import torch
from transformers import ClapModel, ClapProcessor

SR = 48000
NAME = 'laion/larger_clap_music'

GROUPS = {
    'instruments': [
        'pizzicato strings', 'marimba', 'xylophone', 'glockenspiel', 'felt piano', 'Rhodes electric piano',
        'acoustic guitar', 'clean electric guitar', 'ukulele', 'upright bass', 'synth bass', 'synth pad',
        'orchestral strings', 'whistling', 'finger snaps', 'hand claps', 'hi-hats', 'shaker',
        'brushed drums', 'soft kick drum', 'trap 808 drums', 'no drums'],
    'genre': [
        'lo-fi hip hop', 'boom bap', 'upbeat pop', 'acoustic pop', 'cinematic score', 'ambient',
        'corporate advertising music', 'quirky comedic music', 'city pop', 'neo-soul', 'jazz', 'children\'s music'],
    'mood': [
        'playful', 'happy', 'calm', 'tense', 'sad', 'dark', 'hopeful', 'energetic', 'quirky', 'relaxed', 'dreamy'],
}


def load(path, a, b):
    args = ['ffmpeg', '-v', 'error']
    if a is not None:
        args += ['-ss', str(a), '-t', str(b - a)]
    raw = subprocess.run(args + ['-i', path, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32)


def windows(x, n=10 * SR):
    out = [x[i:i + n] for i in range(0, max(1, len(x) - n + 1), n)]
    return [w for w in out if len(w) >= n // 2]


def main():
    proc = ClapProcessor.from_pretrained(NAME)
    model = ClapModel.from_pretrained(NAME).eval()
    with torch.no_grad():
        text = {}
        for g, labels in GROUPS.items():
            t = proc(text=[f'music with {l}' if g == 'instruments' else f'{l} music' for l in labels],
                     return_tensors='pt', padding=True)
            e = model.get_text_features(**t)
            e = getattr(e, 'pooler_output', e)
            text[g] = torch.nn.functional.normalize(e, dim=-1)
        ref = None
        for spec in sys.argv[1:]:
            path, _, sec = spec.partition('@')
            a, b = (float(v) for v in sec.split('-')) if sec else (None, None)
            ws = windows(load(path, a, b))
            inp = proc(audio=ws, sampling_rate=SR, return_tensors='pt')
            e = model.get_audio_features(**inp)
            e = getattr(e, 'pooler_output', e)
            e = torch.nn.functional.normalize(torch.nn.functional.normalize(e, dim=-1).mean(0), dim=-1)
            if ref is None:
                ref = e
            sim = float(e @ ref)
            print(f'\n== {path.split("/")[-1]} [{sec or "all"}]  style match to reference: {sim:.3f}')
            scale = model.logit_scale_a.exp() if hasattr(model, 'logit_scale_a') else 100
            for g, tf in text.items():
                p = torch.softmax(scale * (tf @ e), 0).numpy()
                top = np.argsort(-p)[:5]
                print(f'   {g:12s}' + ', '.join(f'{GROUPS[g][i]} {p[i]:.2f}' for i in top))


if __name__ == '__main__':
    main()
