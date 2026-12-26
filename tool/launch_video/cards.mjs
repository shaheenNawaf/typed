// Renders the launch video's captions (transparent 1080×1920 PNGs) and end
// card, in the store-shot campaign style (docs/store-screenshots/f1.html):
// Outfit 700, white, the red period; the end card on the indigo ground.
//
//   node tool/launch_video/cards.mjs [outDir]

import { createRequire } from 'module';
import fs from 'fs';
import path from 'path';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.APPDATA + '/npm/node_modules/playwright');

const OUT = process.argv[2] || 'build/launch_video/cards';
fs.mkdirSync(OUT, { recursive: true });

import { CAPTIONS } from './captions.mjs';

const FONTS =
  '<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;600;700' +
  '&family=JetBrains+Mono:wght@700&family=Roboto:wght@700&display=block" rel="stylesheet">';

// The final period (or ?/!) in brand red, like the store-shot headlines.
const redStop = (s) => s.replace(/([.?!])$/, '<span class="p">$1</span>');

const caption = (text) => `<!DOCTYPE html><html><head><meta charset="utf-8">${FONTS}<style>
*{margin:0;box-sizing:border-box}
html,body{width:1080px;height:1920px;background:transparent;overflow:hidden}
.c{position:absolute;left:90px;right:90px;top:250px;display:flex;justify-content:center}
.c span.t{display:inline-block;max-width:900px;text-align:center;color:#fff;
  font:700 72px/1.12 Outfit,Roboto,sans-serif;letter-spacing:-.02em;
  background:rgba(14,14,30,.58);border-radius:30px;padding:22px 36px 26px;
  box-shadow:0 18px 40px rgba(0,0,0,.25)}
.p{color:#FF7A66}
</style></head><body><div class="c"><span class="t">${redStop(text)}</span></div></body></html>`;

const endCard = `<!DOCTYPE html><html><head><meta charset="utf-8">${FONTS}<style>
*{margin:0;box-sizing:border-box}
html,body{width:1080px;height:1920px;overflow:hidden}
.f{position:relative;width:1080px;height:1920px;overflow:hidden;
  background:radial-gradient(120% 80% at 80% 10%,#6B6BE0 0%,#5B5BD6 45%,#4646B8 100%)}
.mark{position:absolute;left:-140px;top:560px;font:700 1500px/1 "JetBrains Mono",monospace;color:#ffffff0d;letter-spacing:-.06em}
.mono{position:absolute;left:0;right:0;top:560px;text-align:center;font:700 150px/1 "JetBrains Mono",monospace;color:#fff;letter-spacing:-.22em}
.mono span,.wm span,.p{color:#FF7A66}
.wm{position:absolute;left:0;right:0;top:790px;text-align:center;font:600 170px/1 Outfit,sans-serif;color:#fff;letter-spacing:-.02em}
.line{position:absolute;left:120px;right:120px;top:1030px;text-align:center;font:600 60px/1.2 Outfit,sans-serif;color:#fff;letter-spacing:-.01em}
.cta{position:absolute;left:0;right:0;top:1250px;display:flex;justify-content:center}
.cta b{background:#fff;color:#4646B8;border-radius:999px;padding:24px 54px;font:700 48px/1 Outfit,sans-serif}
</style></head><body><div class="f"><div class="mark">t.</div>
<div class="mono">t<span>.</span></div>
<div class="wm">T<span>y</span>ped</div>
<div class="line">Notes, tasks and money.<br>Just say it<span class="p">.</span></div>
<div class="cta"><b>Link in bio</b></div>
</div></body></html>`;

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1080, height: 1920 } });
async function render(html, file, transparent) {
  await page.setContent(html, { waitUntil: 'networkidle' });
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: path.join(OUT, file), omitBackground: transparent });
}
for (const [id, text] of Object.entries(CAPTIONS)) await render(caption(text), `cap-${id}.png`, true);
await render(endCard, 'end.png', false);
await browser.close();
console.log('cards in', OUT);
