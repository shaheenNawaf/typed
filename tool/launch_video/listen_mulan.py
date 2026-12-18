"""MuQ-MuLan: audio-text and audio-audio similarity for the launch-video music beds.

usage: listen_mulan.py <clips.json> <texts.json> <out.json>
clips: [{id, wav, start, dur}]   texts: {"A": "...", ...}
Reference for audio-audio similarity is the clip with id "old-checked-off".
"""
import json, subprocess, sys, tempfile, os
import numpy as np
import torch
import librosa
from muq import MuQMuLan

REF = "old-checked-off"


def load(wav, start, dur):
    p = os.path.join(tempfile.mkdtemp(), "c.wav")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", str(start), "-t", str(dur),
                    "-i", wav, "-ac", "1", "-ar", "24000", p], check=True)
    y, _ = librosa.load(p, sr=24000, mono=True)
    return y


def main():
    clips = json.load(open(sys.argv[1], encoding="utf-8"))
    texts = json.load(open(sys.argv[2], encoding="utf-8"))
    dev = "cuda"
    mulan = MuQMuLan.from_pretrained("OpenMuQ/MuQ-MuLan-large").to(dev).eval()
    keys = list(texts.keys())
    with torch.no_grad():
        a = []
        for c in clips:
            w = torch.tensor(load(c["wav"], c["start"], c["dur"])).unsqueeze(0).to(dev)
            a.append(mulan(wavs=w))
        a = torch.cat(a)
        t = mulan(texts=[texts[k] for k in keys])
        at = mulan.calc_similarity(a, t).cpu().numpy()
        an = torch.nn.functional.normalize(a, dim=-1)
        ref = an[[c["id"] for c in clips].index(REF)]
        aa = (an @ ref).cpu().numpy()
    out = {"text_keys": keys,
           "audio_text": {c["id"]: {k: float(at[i, j]) for j, k in enumerate(keys)}
                          for i, c in enumerate(clips)},
           "audio_audio_vs_checked_off": {c["id"]: float(aa[i]) for i, c in enumerate(clips)}}
    json.dump(out, open(sys.argv[3], "w", encoding="utf-8"), indent=1)
    print(json.dumps(out, indent=1))


if __name__ == "__main__":
    main()
