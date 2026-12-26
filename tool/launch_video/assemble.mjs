// Cuts the UGC launch video from the Flow clips, the app take and the cards.
// One timeline per hook variant; everything is 1080×1920, 30 fps, −14 LUFS.
//
//   node tool/launch_video/cards.mjs        (captions + end card first)
//   node tool/launch_video/assemble.mjs B   (or C)

import { spawnSync } from 'child_process';
import fs from 'fs';

const R = 'docs/launch-video';
const CARDS = 'build/launch_video/cards';
const pick = (...files) => files.find((f) => fs.existsSync(f));
const SRC = {
  app: `${R}/recordings/app-take-2.mp4`,
  B: pick(`${R}/flow/hooks/B-voice-note-720p.mp4`, `${R}/flow/hooks/B-voice-note.mp4`),
  C: pick(`${R}/flow/hooks/C-sticky-storm-720p.mp4`, `${R}/flow/hooks/C-sticky-storm.mp4`),
  F2: pick(`${R}/flow/shots/F2-say-it-720p.mp4`, `${R}/flow/shots/F2-say-it.mp4`),
  F3: pick(`${R}/flow/shots/F3-carinderia-720p.mp4`, `${R}/flow/shots/F3-carinderia.mp4`),
};

// Music beds from Flow Music (each 67–110 s long). `groove`: when the full
// groove comes in, lined up with the end of her memo (VOICE_END) so the
// music takes over when she stops talking. `end`: where the track's own
// ending finishes; its last TAIL seconds are spliced under the end card.
const BEDS = {
  'sunny-ride-home': { file: 'Sunny Ride Home.wav', groove: 10.0, end: 107.5 },
  'easy-exhale': { file: 'Easy Exhale.wav', groove: 11.0, end: 104.5 },
  'everythings-sorted': { file: "Everything's Sorted.wav", groove: 31.0, end: 102.5 },
  'sunset-on-edsa': { file: 'Sunset on EDSA.wav', groove: 7.0, end: 103.3 },
  'checked-off': { file: 'Checked Off.wav', groove: 9.0, end: 64.4 },
};
const MUSIC_IN = 3.6; // after the hook, so its own audio plays clean
const VOICE_END = 10.6; // her last word (F2 5.35) on the timeline
const CARD_AT = 21.0;
const TAIL = 4.2;
const XF = 0.6;

// The app take is 1236×2628; at 1080 wide it is 2296 tall, so each app shot
// keeps either the top (Home: money line, Up next) or the bottom (the sheet).
const APP_DROP = 2296 - 1920;

// Video: [source, from, to, framing]. The app take's clock is record.mjs's.
// Audio: [source, from, to, at, gain]. Captions: [id, start, end].
// Her memo (F2's audio) always plays over the app, never over her shot: the
// sheet is listening before she speaks, and each word lands on screen ~0.1 s
// after she says it. Sync: the app take shows F2-time t at take time
// 2.35 + t (record.mjs SPEECH_AT + LAG); app 0.7 sits at 3.6, so F2-time t
// is on screen at 5.25 + t, and F2 audio from 0.4 placed at 5.55 is heard at
// 5.15 + t.
const BODY = {
  video: [
    ['app', 0.7, 10.0, 'bottom'], ['app', 10.1, 12.6, 'top'], ['app', 12.7, 14.8, 'top'],
    ['F3', 0.3, 3.8], ['end', 0, 3.0],
  ],
  audio: [['F2', 0.4, 5.9, 5.55, 1.0, 'voice'], ['F3', 0.3, 3.8, 18.0, 0.8]],
  captions: [
    ['say', 3.7, 5.9], ['taglish', 6.0, 9.3], ['sorts', 9.3, 12.8],
    ['peso', 13.0, 15.4], ['tidy', 15.5, 17.9], ['sorted', 18.2, 21.4],
  ],
};
const CUTS = {
  // Mama's voice note: its audio rings out a moment past the cut, gone well
  // before her memo starts (5.75).
  B: {
    video: [['B', 0, 3.6], ...BODY.video],
    audio: [['B', 0, 4.4, 0, 1.0, 'voice'], ...BODY.audio],
    captions: [['hookB', 0.15, 3.5], ...BODY.captions],
  },
  C: {
    video: [['C', 0.2, 3.8], ...BODY.video],
    audio: [['C', 0.2, 3.9, 0, 0.9], ...BODY.audio],
    captions: [['hookC', 0.15, 3.5], ...BODY.captions],
  },
};

const name = process.argv[2] || 'B';
const cut = CUTS[name];
if (!cut) throw new Error(`unknown cut ${name}`);
const total = cut.video.reduce((s, [, a, b]) => s + (b - a), 0);

const args = ['-hide_banner', '-loglevel', 'error', '-y'];
const inputs = new Map();
const input = (key, file, extra = []) => {
  if (!inputs.has(key)) { args.push(...extra, '-i', file); inputs.set(key, inputs.size); }
  return inputs.get(key);
};
const f = [];

// Video segments.
cut.video.forEach(([src, a, b, frame], k) => {
  if (src === 'end') {
    const i = input('end', `${CARDS}/end.png`, ['-loop', '1', '-t', String(b - a)]);
    f.push(`[${i}:v]fps=30,scale=1080:1920,setsar=1,format=yuv420p,trim=duration=${b - a}[v${k}]`);
    return;
  }
  const i = input(src, SRC[src]);
  const fit = src === 'app'
    ? `scale=1080:-2:flags=lanczos,crop=1080:1920:0:${frame === 'bottom' ? APP_DROP : 0}`
    : 'scale=1080:1920:flags=lanczos';
  f.push(`[${i}:v]trim=${a}:${b},setpts=PTS-STARTPTS,fps=30,${fit},setsar=1,format=yuv420p[v${k}]`);
});
f.push(`${cut.video.map((_, k) => `[v${k}]`).join('')}concat=n=${cut.video.length}:v=1:a=0[vcat]`);

// Captions, each fading in and out over 0.15 s.
let last = 'vcat';
cut.captions.forEach(([id, s, e], k) => {
  const i = input(`cap-${id}`, `${CARDS}/cap-${id}.png`, ['-loop', '1', '-t', String(total)]);
  f.push(`[${i}:v]format=rgba,fade=in:st=${s}:d=0.15:alpha=1,fade=out:st=${(e - 0.15).toFixed(2)}:d=0.15:alpha=1[c${k}]`);
  f.push(`[${last}][c${k}]overlay=0:0:enable='between(t,${s},${e})'[o${k}]`);
  last = `o${k}`;
});

// Audio: each piece trimmed, faded at its edges, and placed on the timeline.
// Placed by timestamp, the gap before it filled with silence. (adelay only
// shifts timestamps in this ffmpeg, and amix ignores them: everything played
// from 0.)
const place = (at) => `asetpts=PTS-STARTPTS+${at}/TB,aresample=48000:async=1:first_pts=0`;
const tracks = [];
const keys = [];
cut.audio.forEach(([src, a, b, at, gain, kind], k) => {
  const i = input(src, SRC[src]);
  const d = b - a;
  const chain = `[${i}:a]atrim=${a}:${b},asetpts=PTS-STARTPTS,afade=in:d=0.12,afade=out:st=${(d - 0.3).toFixed(2)}:d=0.3,volume=${gain},${place(at)},apad,atrim=0:${total}`;
  if (kind === 'voice') {
    f.push(`${chain},asplit[a${k}][k${k}]`);
    keys.push(`[k${k}]`);
  } else {
    f.push(`${chain}[a${k}]`);
  }
  tracks.push(`[a${k}]`);
});

// The bed: from MUSIC_IN, its groove landing at VOICE_END, crossfading into
// its own ending under the end card, ducked under the voices.
const bedName = process.argv[3];
if (bedName) {
  const bed = BEDS[bedName];
  if (!bed) throw new Error(`unknown bed ${bedName}: ${Object.keys(BEDS).join(', ')}`);
  const i = input('music', `${R}/audio/${bed.file}`);
  const from = Math.max(0, bed.groove - (VOICE_END - MUSIC_IN));
  const at = bed.groove - from > VOICE_END - MUSIC_IN ? MUSIC_IN : VOICE_END - (bed.groove - from);
  const bodyLen = CARD_AT - at + XF / 2;
  f.push(`[${i}:a]asplit[mb][mt]`);
  f.push(`[mb]atrim=${from}:${from + bodyLen},asetpts=PTS-STARTPTS,afade=in:d=0.8[body]`);
  f.push(`[mt]atrim=${bed.end - TAIL}:${bed.end},asetpts=PTS-STARTPTS[tail]`);
  f.push(`[body][tail]acrossfade=d=${XF},volume=0.32,${place(at)},apad,atrim=0:${total},afade=out:st=${(total - 1.2).toFixed(2)}:d=1.2[mraw]`);
  if (keys.length) {
    f.push(`${keys.join('')}amix=inputs=${keys.length}:normalize=0[key]`);
    f.push(`[mraw][key]sidechaincompress=threshold=0.02:ratio=6:attack=20:release=400:makeup=1[mus]`);
  } else {
    f.push('[mraw]anull[mus]');
  }
  tracks.push('[mus]');
}
f.push(`${tracks.join('')}amix=inputs=${tracks.length}:normalize=0,atrim=0:${total},aresample=48000[aout]`);

const out = `${R}/renders/typed-ugc-${name}${bedName ? `-${bedName}` : ''}.mp4`;
fs.mkdirSync(`${R}/renders`, { recursive: true });
args.push(
  '-filter_complex', f.join(';'), '-map', `[${last}]`, '-map', '[aout]',
  '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-r', '30',
  '-c:a', 'aac', '-b:a', '192k', '-t', String(total), '-movflags', '+faststart', out,
);
const raw = out.replace(/\.mp4$/, '.raw.mp4');
args[args.length - 1] = raw;
if (process.env.SHOW) { console.log(f.join('\n')); process.exit(0); }
const r = spawnSync('ffmpeg', args, { stdio: 'inherit' });
if (r.status !== 0) process.exit(r.status ?? 1);

// Loudness in two passes: measure, then one fixed gain into a true-peak
// limiter, so the mix's dynamics survive (single-pass loudnorm falls back to
// dynamic mode and lands short when music widens the range).
const lufs = () => {
  const m = spawnSync('ffmpeg', ['-hide_banner', '-nostats', '-i', raw, '-af', 'ebur128', '-f', 'null', '-'], { encoding: 'utf8' });
  return Number(/I:\s+(-?[\d.]+) LUFS/.exec(m.stderr.split('Summary:')[1])[1]);
};
const gain = (-13.2 - lufs()).toFixed(2); // the limiter takes ~0.8 LU back
const r2 = spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-i', raw,
  '-af', `volume=${gain}dB,alimiter=limit=0.84:attack=2:release=80:level=false`,
  '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', out], { stdio: 'inherit' });
if (r2.status !== 0) process.exit(r2.status ?? 1);
fs.rmSync(raw);
console.log(`${out} (${total.toFixed(1)} s, +${gain} dB)`);
