"""Phase B masking rule for one format: python -E fmt_tune.py <X> <rounds>
Each round: run cue_check; for every MASKED sample cue, db += 3 (never above -12) and duck += 2 (up to 6);
then re-mix (STEMS=1) and re-mux the mp4 from the frames already rendered. Writes the changes to tune_<X>.log."""
import json, re, subprocess, sys, glob
X, rounds = sys.argv[1], int(sys.argv[2])
d = f'build/launch_video/format-{X}'
log = open(f'{d}/tune.log', 'a')
def check():
    out = subprocess.run(['python', '-E', 'tool/launch_video/cue_check.py', f'{d}/timeline.json', f'{d}/mix.wav'], capture_output=True, text=True).stdout
    return [(float(m.group(1)), m.group(2)) for m in re.finditer(r'^\s*([\d.]+)s (\S+)\s+[-+\d.]+ dB\s+MASKED', out, re.M)]
for r in range(rounds):
    masked = check()
    if not masked: break
    tl = json.load(open(f'{d}/timeline.json', encoding='utf-8'))
    for c in tl['sfx']:
        if c.get('type') == 'sample' and any(abs(c['at'] - t) < 0.006 and c['name'] == n for t, n in masked):
            old = (c['db'], c.get('duck', 0))
            c['db'] = max(c['db'], min(c['db'] + 3, -12)) if c['db'] < -12 else c['db']
            c['duck'] = min(c.get('duck', 0) + 2, 6)
            log.write(f"round {r+1}: {c['name']} @{c['at']}: db {old[0]} -> {c['db']}, duck {old[1]} -> {c['duck']}\n")
    json.dump(tl, open(f'{d}/timeline.json', 'w', encoding='utf-8'), indent=1)
    subprocess.run(['python', '-E', 'tool/launch_video/mix.py', f'{d}/timeline.json', f'{d}/mix.wav'], check=True, env={**__import__('os').environ, 'STEMS': '1'})
log.close()
