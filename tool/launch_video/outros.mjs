// End cards for compose.mjs, picked by its fifth argument:
//   node tool/launch_video/compose.mjs S checked-off B recap
//
// Each outro is { len(beats), css, html, draw, sfx(beats) }.
//   beats  the card's beats (seconds from the card's first frame, the first
//          one at least 0.25 s in), so moves land on the music.
//   len    how long the card runs; the music's ending is fitted to it.
//   draw   runs in the page on every frame as draw(e, OB): e is seconds since
//          the card started, OB holds the beats and image URLs. It is sent as
//          source, so it may only use the page's globals (ease, back) and its
//          own code.
//   sfx    sound cues, in card seconds.
// The page is 1080x1920; TikTok and Reels cover the bottom ~400 px and the
// right ~150 px with their own buttons, so every card stays above y 1560.

const LOCK_CSS = `
#end{position:absolute;inset:0;overflow:hidden}
#end .i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga'}
#end .lock{position:absolute;left:0;right:0;display:flex;flex-direction:column;align-items:center}
#end .row{display:flex;align-items:center;gap:34px}
#end .icon{width:168px;height:168px;border-radius:38px;box-shadow:0 26px 54px rgba(10,10,40,.45)}
#end .wm{font:600 168px/1 Outfit,sans-serif;color:#fff;letter-spacing:-.02em;margin-top:-14px}
#end .wm span,#end .p{color:#FF7A66}
#end .tag{margin-top:46px;font:600 62px/1.2 Outfit,sans-serif;color:#fff;letter-spacing:-.01em;text-align:center}
#end .cta{margin-top:46px;background:#fff;color:#4646B8;border-radius:999px;padding:26px 60px;font:700 50px/1 Outfit,sans-serif;box-shadow:0 18px 40px rgba(10,10,40,.3)}
#end .card{position:absolute;display:flex;align-items:center;gap:30px;background:#fff;color:#1A242E;border-radius:40px;padding:30px 44px 30px 32px;box-shadow:0 30px 60px #0d0d3a88}
#end .card .k{width:104px;height:104px;border-radius:50%;display:grid;place-items:center;color:#fff;flex:none}
#end .card .k .i{font-size:58px}
#end .card b{display:block;font:600 54px/1.1 Outfit,sans-serif;white-space:nowrap}
#end .card small{display:block;font:400 38px/1.2 Outfit,sans-serif;color:#6C7883;white-space:nowrap}
`;

const lockup = (top, tag) => `
<div class="lock" style="top:${top}px">
 <div class="row"><img class="icon" src="ICON"><div class="wm">T<span>y</span>ped</div></div>
 <div class="tag">${tag}</div>
 <div class="cta">Link in bio</div>
</div>`;

// The lockup coming in from t0: icon springs, wordmark rises (or drops, with
// fromAbove, when something is arriving under it), tag and CTA follow.
function lockIn(e, t0, fromAbove) {
  const q = (s) => document.querySelector('#end ' + s);
  const k = (d, dur) => Math.max(0, Math.min(1, (e - t0 - d) / dur));
  const ic = back(k(0, 0.42));
  q('.icon').style.transform = 'scale(' + ic + ') rotate(' + (-14 * (1 - ic)) + 'deg)';
  q('.icon').style.opacity = Math.min(1, k(0, 0.1));
  const w = ease(k(0.08, 0.4));
  q('.wm').style.transform = 'translateY(' + (fromAbove ? -60 : 60) * (1 - w) + 'px)';
  q('.wm').style.opacity = Math.min(1, w * 1.5);
  const t = ease(k(0.2, 0.4));
  q('.tag').style.transform = 'translateY(' + 40 * (1 - t) + 'px)';
  q('.tag').style.opacity = Math.min(1, t * 1.5);
  q('.cta').style.transform = 'scale(' + Math.max(0, back(k(0.34, 0.42))) + ')';
}

const card = (cls, icon, color, title, sub) =>
  `<div class="card ${cls}"><span class="k" style="background:${color}"><span class="i">${icon}</span></span><span><b>${title}</b><small>${sub}</small></span></div>`;

// 1. Recap: her sentence, as the app heard it, then the three things it
//    became pop out of it on the beats. One sentence, three things sorted.
const SAID = [
  ['Remind', 'hi', 0], ['me', 'hi', 0], ['to', 'hi', 0], ['pay', '', 1], ['Meralco', '', 1], ['bukas,', 'hi', 1],
  ['tapos', '', 0], ['text', '', 2], ['Mama', '', 2], ['mamaya.', 'hi', 2], ['Lunch,', '', 3], ['250.', '', 3],
];
const recap = {
  len: (B) => B[4] + 1.5,
  css: LOCK_CSS + `
#end .sheet{position:absolute;left:60px;right:60px;top:290px;background:#16161F;border-radius:56px;padding:48px 54px 56px;box-shadow:0 40px 80px #0d0d3a99,0 0 0 2px #ffffff12}
#end .lab{display:flex;align-items:center;gap:16px;font:700 34px/1 "JetBrains Mono",monospace;color:#8E8EA8;letter-spacing:-.02em}
#end .lab i{width:20px;height:20px;border-radius:50%;background:#FF7A66;display:block}
#end .said{margin-top:34px;font:600 70px/1.3 Outfit,sans-serif;color:#fff;letter-spacing:-.01em}
#end .said .w{display:inline-block;border-radius:14px;padding:0 8px;margin:0 -2px}
#end .said .w.hi{background:#5B5BD655;color:#C8C8FF}
#end .card{left:90px;width:900px}
`,
  html: `
<div class="sheet"><div class="lab"><i></i>Listening…</div>
<div class="said">${SAID.map(([w, c, g]) => `<span class="w ${c}" data-g="${g}">${w}</span>`).join(' ')}</div></div>
${card('c1', 'bolt', '#5B5BD6', 'Pay Meralco', 'Tomorrow')}
${card('c2', 'chat_bubble', '#5B5BD6', 'Text Mama', 'Today')}
${card('c3', 'payments', '#3CA06B', '₱250 · Lunch', 'Logged')}
${lockup(930, 'Just say it<span class="p">.</span>')}`,
  draw(e, OB) {
    const B = OB.beats, q = (s) => document.querySelector('#end ' + s), qa = (s) => [...document.querySelectorAll('#end ' + s)];
    const L = B[4];
    const out = ease((e - L + 0.1) / 0.45);
    const sh = q('.sheet'), s0 = ease(e / 0.22);
    sh.style.opacity = Math.min(1, e / 0.12) * (1 - out);
    sh.style.transform = 'translateY(' + (-240 * out) + 'px) scale(' + (0.94 + 0.06 * s0) + ')';
    // Words come in fast, as if still being heard; then each card lights its words.
    const lit = B.slice(1, 4).filter((b) => e >= b).length;
    qa('.said .w').forEach((w, i) => {
      const g = +w.dataset.g;
      w.style.opacity = Math.max(0, Math.min(1, (e - 0.05 - 0.035 * i) / 0.08)) * (lit === 0 || g === lit ? 1 : 0.32);
    });
    [1, 2, 3].forEach((n) => {
      const el = q('.c' + n), k = back((e - B[n]) / 0.42), a = Math.min(1, Math.max(0, (e - B[n]) / 0.1));
      const top0 = 900 + 186 * (n - 1), top1 = 290 + 162 * (n - 1);
      el.style.top = top0 + (top1 - top0) * out + 'px';
      el.style.opacity = a;
      el.style.transform = 'scale(' + Math.max(0, (0.55 + 0.45 * k) * (1 - 0.1 * out)) + ') rotate(' + [-2.5, 2, -1.5][n - 1] * Math.min(1, k) + 'deg)';
    });
    lockIn(e, L + 0.12);
  },
  sfx: (B) => [
    { type: 'pop', at: B[1], n: 0 }, { type: 'pop', at: B[2], n: 1 }, { type: 'pop', at: B[3], n: 2 },
    { type: 'whoosh', at: B[4] - 0.2, soft: true }, { type: 'logo', at: B[4] + 0.12 },
  ],
};

// 2. Checklist: Notes, Tasks, Money as a giant to-do list that ticks itself
//    off on three beats, each with the app's own done burst; then the list
//    gathers into one line of chips under the wordmark.
const TICK = '<svg viewBox="0 0 24 24"><path d="M5.6 12.6l4.1 4.1L18.4 8.2" pathLength="1" fill="none" stroke="#fff" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="1" stroke-dashoffset="1"/></svg>';
const checklist = {
  len: (B) => B[3] + 1.5,
  css: LOCK_CSS + `
#end .it{position:absolute;left:0;top:0;display:flex;align-items:center;gap:46px;height:240px;transform-origin:0 0;white-space:nowrap}
#end .ck{position:relative;width:150px;height:150px;border-radius:50%;flex:none}
#end .ck svg{position:absolute;inset:0;width:100%;height:100%}
#end .it b{font:700 200px/1 Outfit,sans-serif;color:#fff;letter-spacing:-.035em;margin-top:-18px}
#end .dots{position:absolute;left:0;top:0;width:0;height:0}
#end .dots i{position:absolute;border-radius:50%;display:block}
#end .slot{height:128px}
#end .lock .tag{margin-top:18px}
`,
  html: `
${['Notes', 'Tasks', 'Money'].map((w) => `<div class="it"><span class="ck">${TICK}</span><b>${w}</b></div>`).join('')}
<div class="dots"></div>
<div class="lock" style="top:630px">
 <div class="row"><img class="icon" src="ICON"><div class="wm">T<span>y</span>ped</div></div>
 <div class="slot"></div>
 <div class="tag">Just say it<span class="p">.</span></div>
 <div class="cta">Link in bio</div>
</div>`,
  draw(e, OB) {
    const B = OB.beats, q = (s) => document.querySelector('#end ' + s), qa = (s) => [...document.querySelectorAll('#end ' + s)];
    const its = qa('.it'), L = B[3];
    // Layout, measured once: the big list (left-aligned, clear of the app's
    // side rail at x > 930) and the chip row in the lockup's slot.
    if (!window.CK) {
      const w = its.map((it) => it.offsetWidth), sc = 0.3, gap = 46;
      const x0 = Math.max(70, Math.min((1080 - Math.max(...w)) / 2, 930 - Math.max(...w)));
      const r = q('.slot').getBoundingClientRect(), tot = w.reduce((a, b) => a + b * sc, 0) + gap * (w.length - 1);
      let x = 540 - tot / 2;
      const chip = w.map((wi) => { const p = { x, y: r.top + r.height / 2 - 120 * sc }; x += wi * sc + gap; return p; });
      window.CK = { x0, top: 450, sc, chip };
      const d = q('.dots');
      for (let i = 0; i < 36; i++) d.appendChild(document.createElement('i'));
    }
    const C = window.CK, dots = qa('.dots i');
    its.forEach((it, i) => {
      const a = ease((e - 0.05 * i) / 0.28), t = e - B[i], on = t >= 0;
      // Gathering into the chip row: they shrink first, spread sideways, then
      // settle onto one line, so no word runs over another on the way.
      const g0 = L - 0.26, gs = ease((e - g0) / 0.34), gx = ease((e - g0) / 0.4), gy = ease((e - g0 - 0.1) / 0.42);
      const bump = on ? 0.05 * Math.sin(Math.PI * Math.min(1, t / 0.26)) : 0;
      const s = (1 + bump * (1 - gs)) * (1 + (C.sc - 1) * gs);
      const x = C.x0 + (C.chip[i].x - C.x0) * gx, y = C.top + 240 * i + 70 * (1 - a) + (C.chip[i].y - C.top - 240 * i) * gy;
      it.style.transform = 'translate(' + x + 'px,' + y + 'px) scale(' + s + ')';
      it.style.opacity = a;
      const ck = it.querySelector('.ck'), path = it.querySelector('path');
      ck.style.background = on ? '#3CA06B' : 'transparent';
      ck.style.boxShadow = on ? '0 0 0 ' + (28 * Math.max(0, 1 - t / 0.4)).toFixed(1) + 'px #7DE3A140' : 'inset 0 0 0 11px #ffffff70';
      ck.style.transform = 'scale(' + (on ? 0.72 + 0.28 * back(t / 0.3) : 1) + ')';
      path.style.strokeDashoffset = on ? 1 - ease((t - 0.03) / 0.17) : 1;
      it.querySelector('b').style.opacity = on ? 1 : 0.4;
      // The burst the app makes on a done task: coral, green and white dots.
      dots.slice(12 * i, 12 * i + 12).forEach((d, j) => {
        const k = t / 0.6;
        if (!(k >= 0 && k < 1)) { d.style.display = 'none'; return; }
        const cx = C.x0 + 75, cy = C.top + 240 * i + 120, ang = (j / 12) * Math.PI * 2 + 0.3 * i;
        const R = (80 + 150 * ease(k)) * (j % 2 ? 0.78 : 1), sz = (j % 2 ? 14 : 20) * (1 - 0.6 * k);
        Object.assign(d.style, { display: '', left: cx + Math.cos(ang) * R - sz / 2 + 'px', top: cy + Math.sin(ang) * R - sz / 2 + 'px',
          width: sz + 'px', height: sz + 'px', background: j % 3 === 0 ? '#FF7A66' : j % 3 === 1 ? '#7DE3A1' : '#ffffff', opacity: 1 - k * k });
      });
    });
    // After "Notes" has passed down through the wordmark's row on its way to the chips.
    lockIn(e, L + 0.06, true);
  },
  sfx: (B) => [
    { type: 'check', at: B[0] + 0.02 }, { type: 'check', at: B[1] + 0.02 }, { type: 'check', at: B[2] + 0.02 },
    { type: 'whoosh', at: B[3] - 0.3, soft: true }, { type: 'logo', at: B[3] + 0.12 },
  ],
};

// 3. Say it. It's Typed: the app's own voice bar listening as "Say it."
//    lands word by word; a tap on its check and the bar shrinks into a caret,
//    and "It's Typed." types itself out, landing on the next beat.
const LINE2 = 'It’s Typed.'; // draw() keeps its own copy: it runs in the page
const sayit = {
  len: (B) => B[3] + 1.5,
  css: LOCK_CSS + `
#end .l1,#end .l2{position:absolute;left:0;right:0;text-align:center;font:700 170px/1 Outfit,sans-serif;color:#fff;letter-spacing:-.03em;white-space:nowrap}
#end .l1{top:540px}
#end .l1 .w{display:inline-block;transform-origin:50% 80%}
#end .l2{top:770px}
#end .l2 .txt{display:inline-block;transform-origin:50% 60%}
#end .l2 .ty{font-weight:600}
#end .l2 .h{opacity:0}
#end .caret{display:inline-block;width:12px;height:150px;background:#FF7A66;border-radius:6px;vertical-align:-14px;margin:0 -18px 0 6px}
#end .bar{position:absolute;background:#1F1F29;box-shadow:0 30px 60px #0d0d3a88,0 0 0 2px #ffffff12;overflow:hidden}
#end .bar .x,#end .bar .ok{position:absolute;top:50%;border-radius:50%;display:grid;place-items:center;color:#fff}
#end .bar .x{left:30px;width:100px;height:100px;margin-top:-50px;background:#2D2D39}
#end .bar .ok{right:26px;width:120px;height:120px;margin-top:-60px;background:#6C6CE6}
#end .bar .x .i{font-size:54px}
#end .bar .ok .i{font-size:66px}
#end .wv{position:absolute;left:150px;right:166px;top:0;bottom:0;display:flex;align-items:center;justify-content:center;gap:8px}
#end .wv i{display:block;width:10px;border-radius:5px;background:#7B7BEE;flex:none}
#end .tap{position:absolute;border-radius:50%;background:rgba(255,255,255,.42)}
#end .lock .tag{margin-top:0}
`,
  html: `
<div class="l1"><span class="w">Say</span> <span class="w">it<span class="p">.</span></span></div>
<div class="l2"><span class="txt"></span></div>
<div class="bar"><span class="x"><span class="i">close</span></span><span class="wv">${'<i></i>'.repeat(32)}</span><span class="ok"><span class="i">check</span></span></div>
<div class="tap"></div>
<div class="lock" style="top:1010px"><div class="tag">Notes, tasks and money.<br>Taglish is fine<span class="p">.</span></div><div class="cta">Link in bio</div></div>
<div class="lock top" style="top:320px"><img class="icon" src="ICON"></div>`,
  draw(e, OB) {
    const B = OB.beats, q = (s) => document.querySelector('#end ' + s), qa = (s) => [...document.querySelectorAll('#end ' + s)];
    const LINE2 = 'It’s Typed.';
    const k = (t0, dur) => Math.max(0, Math.min(1, (e - t0) / dur));
    // "It’s " in 700; "Typed" in the wordmark's 600 with its coral y; a coral period.
    const chars = (n) => [...LINE2].map((ch, i) => {
      const cls = (i >= 5 ? 'ty' : '') + (i === 6 || i === 10 ? ' p' : '') + (i >= n ? ' h' : '');
      return (cls.trim() ? '<span class="' + cls.trim() + '">' + ch + '</span>' : ch) + (i === n - 1 ? '<span class="caret"></span>' : '');
    }).join('');
    if (!window.SY) {
      q('.l2 .txt').innerHTML = chars(LINE2.length);
      const w = q('.l2 .txt').offsetWidth;
      window.SY = { left: 540 - w / 2, cy: 855 };
    }
    const Y = window.SY;
    // "Say" on the first beat, "it." a syllable later, as if said.
    const W1 = [B[0], B[0] + 0.22];
    qa('.l1 .w').forEach((w, i) => {
      const t = e - W1[i];
      w.style.opacity = t >= 0 ? 1 : 0;
      w.style.transform = 'scale(' + Math.max(0, 0.55 + 0.45 * back(t / 0.32)) + ')';
    });
    // The voice bar: in, listening, louder on each word; then the tap on its
    // check and it shrinks into the caret at the start of the line.
    const P0 = B[1] + 0.06, PL = 0.24, c = ease((e - P0) / PL), cin = ease(e / 0.22);
    const bar = q('.bar');
    bar.style.display = c < 1 ? '' : 'none';
    if (c < 1) {
      const bw = 880 + (12 - 880) * c, bh = 168 + (150 - 168) * c, cx = 540 + (Y.left + 12 - 540) * c;
      const cc = ease((c - 0.6) / 0.4), mix = (a, b) => Math.round(a + (b - a) * cc); // dark until the end, then coral
      Object.assign(bar.style, { left: cx - bw / 2 + 'px', top: Y.cy - bh / 2 + 60 * (1 - cin) + 'px', width: bw + 'px', height: bh + 'px',
        borderRadius: 84 + (6 - 84) * c + 'px', opacity: Math.min(1, e / 0.12), background: 'rgb(' + mix(31, 255) + ',' + mix(31, 122) + ',' + mix(41, 102) + ')' });
      const kids = 1 - ease((e - P0) / 0.08);
      qa('.bar > span').forEach((s) => { s.style.opacity = kids; });
      const bump = (t, d) => (t > 0 && t < d ? Math.sin(Math.PI * t / d) : 0);
      const lvl = 0.16 + 0.84 * Math.max(bump(e - W1[0] + 0.03, 0.2), bump(e - W1[1] + 0.03, 0.17));
      qa('.wv i').forEach((b, i) => {
        const x = i - 15.5, env = Math.exp(-(x * x) / 120);
        const n = Math.abs(Math.sin(i * 1.9 + e * 13.1) * Math.sin(i * 0.7 + e * 7.7)) * 0.75 + 0.25;
        b.style.height = 14 + 118 * env * n * lvl + 'px';
      });
      q('.bar .ok').style.transform = 'scale(' + (1 - 0.12 * Math.max(0, Math.sin(Math.PI * Math.min(1, Math.max(0, (e - B[1] + 0.02) / 0.16))))) + ')';
    }
    // The fingertip on the check, as in the app footage.
    const tp = q('.tap'), tt = e - (B[1] - 0.02), up = 0.09;
    if (tt >= 0 && tt < up + 0.3) {
      const held = tt < up, sc = held ? 0.85 + 0.15 * ease(tt / 0.12) : 1 + 0.9 * ease((tt - up) / 0.3), a = held ? 0.42 : 0.42 * (1 - ease((tt - up) / 0.3));
      Object.assign(tp.style, { display: '', left: 540 + 440 - 26 - 60 - 46 + 'px', top: Y.cy - 46 + 'px', width: '92px', height: '92px',
        transform: 'scale(' + sc + ')', background: 'rgba(255,255,255,' + a + ')', boxShadow: '0 0 0 3px rgba(255,255,255,' + a * 0.9 + ')' });
    } else tp.style.display = 'none';
    // Typing: the last character lands on the next beat; the caret blinks after.
    const T = P0 + PL, step = (B[2] - T) / (LINE2.length - 1);
    const n = e < T ? 0 : Math.min(LINE2.length, Math.floor((e - T) / step) + 1), done = n === LINE2.length;
    const blink = !done || Math.floor((e - B[2]) / 0.4) % 2 === 0;
    const txt = q('.l2 .txt');
    txt.innerHTML = c >= 1 ? chars(n) : '';
    if (c >= 1 && n === 0) txt.innerHTML = '<span class="caret"></span>' + chars(0);
    if (!blink) { const cr = txt.querySelector('.caret'); if (cr) cr.style.opacity = 0; }
    txt.style.transform = 'scale(' + (1 + 0.05 * Math.sin(Math.PI * Math.min(1, Math.max(0, (e - B[2]) / 0.28)))) + ')';
    // The lockup on the fourth beat: the icon above, the line and CTA below.
    const L = B[3], ic = back(k(L, 0.42));
    q('.icon').style.transform = 'scale(' + ic + ') rotate(' + (-14 * (1 - ic)) + 'deg)';
    q('.icon').style.opacity = Math.min(1, k(L, 0.1));
    const t = ease(k(L + 0.15, 0.4));
    q('.tag').style.transform = 'translateY(' + 40 * (1 - t) + 'px)';
    q('.tag').style.opacity = Math.min(1, t * 1.5);
    q('.cta').style.transform = 'scale(' + Math.max(0, back(k(L + 0.3, 0.42))) + ')';
  },
  sfx: (B) => [
    { type: 'tap', at: B[1] - 0.02 },
    { type: 'whoosh', at: B[1] + 0.02, soft: true },
    { type: 'logo', at: B[3] + 0.06 },
  ],
};

// 4. Bookend: back to her on the jeepney, the hook's caption again; the shot
//    shrinks to a photo and her reply pops under it. The story closes.
const bookend = {
  len: (B) => B[3] + 1.5,
  css: LOCK_CSS + `
#end .her{position:absolute;overflow:hidden;box-shadow:0 40px 80px #0d0d3a99}
#end .her img{position:absolute;width:1080px;height:1920px;transform-origin:0 0}
#end .pov{position:absolute;left:90px;right:90px;text-align:center}
#end .pov>span{display:inline-block;max-width:900px;color:#fff;font:700 72px/1.12 Outfit,sans-serif;letter-spacing:-.025em;background:rgba(14,14,30,.58);border-radius:30px;padding:22px 36px 26px;box-shadow:0 18px 40px rgba(0,0,0,.25)}
#end .reply{position:absolute;right:80px;top:850px;transform-origin:85% 100%;background:#fff;color:#1A242E;border-radius:52px 52px 12px 52px;padding:34px 46px 30px;box-shadow:0 30px 60px #0d0d3a88;font:600 64px/1.1 Outfit,sans-serif;letter-spacing:-.015em}
#end .reply small{display:flex;justify-content:flex-end;align-items:center;gap:6px;margin-top:10px;font:500 32px/1 Outfit,sans-serif;color:#5B5BD6}
#end .reply small .i{font-size:38px}
`,
  html: `
<div class="her"><img src="HER"></div>
<div class="pov"><span>POV: Mama’s asking about the bill<span class="p">.</span></span></div>
<div class="reply">Ma, nasa list ko na<span class="p">.</span><small>Seen <span class="i">done_all</span></small></div>
${lockup(1120, 'Just say it<span class="p">.</span>')}`,
  draw(e, OB) {
    const B = OB.beats, q = (s) => document.querySelector('#end ' + s);
    // Full frame, then into a photo: crop and frame both eased.
    const k = ease((e - 0.32) / 0.5), lp = (a, b) => a + (b - a) * k;
    const crop = [lp(0, 100), lp(0, 200), lp(1080, 880), lp(1920, 1000)]; // x, y, w, h in the shot
    const s = lp(1, 0.72), w = crop[2] * s, h = crop[3] * s;
    const cx = 540, cy = lp(960, 300 + h / 2);
    const her = q('.her');
    Object.assign(her.style, { left: cx - w / 2 + 'px', top: cy - h / 2 + 'px', width: w + 'px', height: h + 'px',
      borderRadius: 56 * k + 'px', transform: 'rotate(' + (-3 * k) + 'deg)',
      boxShadow: '0 0 0 ' + 12 * k + 'px #fff, 0 40px 80px #0d0d3a99' });
    const img = q('.her img');
    img.style.transform = 'translate(' + (-crop[0] * s) + 'px,' + (-crop[1] * s) + 'px) scale(' + s * (1 + 0.03 * (1 - k) * Math.min(1, e / 0.32)) + ')';
    const pov = q('.pov');
    pov.style.top = lp(250, 210) + 'px';
    pov.style.transform = 'rotate(' + (-3 * k) + 'deg) scale(' + lp(1, 0.84) + ')';
    const R = B[1], r = back((e - R) / 0.4);
    q('.reply').style.opacity = e >= R ? 1 : 0;
    q('.reply').style.transform = 'scale(' + Math.max(0, r) + ') rotate(' + (2 * Math.min(1, r)) + 'deg)';
    lockIn(e, B[3] - 0.05);
  },
  sfx: (B) => [
    { type: 'whoosh', at: 0.3, soft: true }, { type: 'pop', at: B[1], n: 2 },
    { type: 'logo', at: B[3] - 0.05 },
  ],
};

// The card it had: mark, wordmark, line and CTA, in one beat.
const basic = {
  len: () => 3.0,
  css: `
#end{position:absolute;inset:0}
#end .mono{position:absolute;left:0;right:0;top:560px;text-align:center;font:700 150px/1 "JetBrains Mono",monospace;color:#fff;letter-spacing:-.22em}
#end .mono span,#end .wm span{color:#FF7A66}
#end .wm{position:absolute;left:0;right:0;top:790px;text-align:center;font:600 170px/1 Outfit,sans-serif;color:#fff;letter-spacing:-.02em}
#end .line{position:absolute;left:120px;right:120px;top:1030px;text-align:center;font:600 60px/1.2 Outfit,sans-serif;color:#fff;letter-spacing:-.01em}
#end .cta{position:absolute;left:0;right:0;top:1250px;display:flex;justify-content:center}
#end .cta b{background:#fff;color:#4646B8;border-radius:999px;padding:24px 54px;font:700 48px/1 Outfit,sans-serif}
`,
  html: `
 <div class="mono">t<span>.</span></div>
 <div class="wm">T<span>y</span>ped</div>
 <div class="line">Notes, tasks and money.<br>Just say it<span class="p">.</span></div>
 <div class="cta"><b>Link in bio</b></div>`,
  draw(e) {
    const q = (sel) => document.querySelector('#end ' + sel);
    const set = (el, k, dy) => { el.style.opacity = Math.min(1, Math.max(0, k * 1.4)); el.style.transform = 'translateY(' + (dy * (1 - k)) + 'px)'; };
    const m = back(e / 0.45);
    q('.mono').style.transform = 'scale(' + (0.3 + 0.7 * m) + ')'; q('.mono').style.opacity = Math.min(1, e / 0.12);
    set(q('.wm'), ease((e - 0.12) / 0.45), 50);
    set(q('.line'), ease((e - 0.3) / 0.45), 40);
    const c = back((e - 0.5) / 0.45);
    q('.cta').style.transform = 'scale(' + Math.max(0, c) + ')';
  },
  sfx: () => [{ type: 'logo', at: 0.05 }],
};

export const OUTROS = { basic, recap, checklist, sayit, bookend };
// draw() bodies call these; they are sent to the page with them.
export const OUTRO_HELPERS = [lockIn];
