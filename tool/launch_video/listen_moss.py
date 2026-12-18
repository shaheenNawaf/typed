"""Run MOSS-Music-8B-Instruct over a list of audio jobs.

usage: listen_moss.py <jobs.json> <out.json>
jobs: [{id, wav, start, dur, prompt}]
Env LISTEN_MODE=A (8-bit LLM, default) or B (bf16 with CPU offload).
"""
import json, os, subprocess, sys, tempfile, time

MOSS_DIR = "C:/Users/shahe/ml/moss-music"
MODEL_PATH = "C:/Users/shahe/ml/models/moss-music-8b-instruct"
sys.path.insert(0, MOSS_DIR)

import torch
import librosa
from src.modeling_moss_music import MossMusicModel
from src.processing_moss_music import MossMusicProcessor

SKIP = ["audio_encoder", "audio_adapter", "deepstack_audio_merger_list", "lm_head"]


def load_model(mode):
    if mode == "A":
        from transformers import BitsAndBytesConfig
        q = BitsAndBytesConfig(load_in_8bit=True, llm_int8_skip_modules=SKIP)
        m = MossMusicModel.from_pretrained(
            MODEL_PATH, trust_remote_code=True, torch_dtype=torch.bfloat16,
            device_map="cuda:0", quantization_config=q)
    else:
        m = MossMusicModel.from_pretrained(
            MODEL_PATH, trust_remote_code=True, torch_dtype=torch.bfloat16,
            device_map="auto", max_memory={0: "14GiB", "cpu": "48GiB"})
    m.eval()
    print("children:", [n for n, _ in m.named_children()], flush=True)
    return m


def cut(wav, start, dur, out):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", str(start), "-t", str(dur),
                    "-i", wav, "-ac", "1", "-ar", "16000", out], check=True)


def ask(model, proc, wav_path, prompt):
    # torchaudio.load needs shared-ffmpeg DLLs (torchcodec); the clip is already a 16 kHz mono WAV
    audio, _ = librosa.load(wav_path, sr=proc.config.mel_sr, mono=True)
    inputs = proc(text=prompt, audios=[audio], return_tensors="pt")
    inputs = inputs.to(model.device)
    if inputs.get("audio_data") is not None:
        inputs["audio_data"] = inputs["audio_data"].to(model.dtype)
    inputs["audio_input_mask"] = inputs["input_ids"] == proc.audio_token_id
    with torch.no_grad():
        ids = model.generate(**inputs, max_new_tokens=400, do_sample=False,
                             num_beams=1, use_cache=True)
    n = inputs["input_ids"].shape[1]
    return proc.decode(ids[0, n:], skip_special_tokens=True).strip()


def main():
    jobs = json.load(open(sys.argv[1], encoding="utf-8"))
    out_path = sys.argv[2]
    mode = os.environ.get("LISTEN_MODE", "A")
    model = load_model(mode)
    proc = MossMusicProcessor.from_pretrained(MODEL_PATH, trust_remote_code=True,
                                              enable_time_marker=True)
    results, times = [], []
    tmp = tempfile.mkdtemp()
    for j in jobs:
        t0 = time.time()
        p = os.path.join(tmp, "clip.wav")
        cut(j["wav"], j["start"], j["dur"], p)
        ans = ask(model, proc, p, j["prompt"])
        dt = time.time() - t0
        times.append(dt)
        results.append({"id": j["id"], "answer": ans, "seconds": round(dt, 1)})
        print(f"[{j['id']}] ({dt:.1f}s) {ans}\n", flush=True)
        json.dump({"mode": mode, "results": results}, open(out_path, "w", encoding="utf-8"),
                  ensure_ascii=False, indent=1)
    peak = torch.cuda.max_memory_allocated() / 2**30
    json.dump({"mode": mode, "peak_gpu_gib": round(peak, 2),
               "mean_seconds_per_job": round(sum(times) / max(1, len(times)), 1),
               "results": results}, open(out_path, "w", encoding="utf-8"),
              ensure_ascii=False, indent=1)
    print(f"mode={mode} peak_gpu_gib={peak:.2f} mean_s={sum(times)/max(1,len(times)):.1f}")


if __name__ == "__main__":
    main()
