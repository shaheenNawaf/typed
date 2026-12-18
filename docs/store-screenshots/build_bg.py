"""Background study for the Moment banner (14 Dec). Same layout and copy as
mo_moment; only the ground changes, one per family seen in real App Store
frames. Writes bg_*.html.
  LIGHT=lamp python -E build_bg.py && node shoot.js <html> <png> 1024 500
"""
import build_moment as M
from build_feature import page
import build_feature

BG_CSS = M.MO_CSS + """
/* Bold solid (Monzo, Wise): the brand coral, white words, ink accents. */
.coral{background:#CC4D3C}
.coral .lock{color:#fff}.coral .lock .p,.coral .lock .wmk .p{color:#1A242E}
.coral .pop{box-shadow:0 22px 44px #5a140c55}.coral .say{box-shadow:0 26px 50px #5a140c66}
.coral .arrow{color:#ffffff99}
/* Soft pastel (ChatGPT, TickTick, Todoist): paper under soft colour clouds. */
.aurora{background:#F6F2EC}
.cloud{position:absolute;border-radius:50%;filter:blur(70px);z-index:0}
/* Dark premium (Revolut, Maya): near-black, one soft spotlight on the moment. */
.spot{background:radial-gradient(60% 90% at 72% 45%,#2A3038 0%,#151A1F 60%,#0E1215 100%)}
.spot .lock{color:#fff}.spot .lock .p{color:#FF7A66}.spot .arrow{color:#ffffff55}
.spot .pop{box-shadow:0 24px 50px #000a}.spot .say{box-shadow:0 26px 50px #000a,0 0 0 1.5px #ffffff26}
/* Shape (Spendee, YNAB): paper with one big brand shape behind the moment. */
.shape{background:#F3F1EC}
.blob{position:absolute;z-index:0;border-radius:50%}
/* Floating objects (Tiimo, YNAB): the app's own category icons drifting around. */
.float{background:#F3F1EC}
.bub{position:absolute;z-index:3;width:56px;height:56px;border-radius:50%;display:grid;place-items:center;
     box-shadow:0 14px 28px #1A242E26}
.bub .i{font-size:28px;color:#fff}
"""
build_feature.CSS = BG_CSS

BODY = M.LOCK_L + M.say(536, 52, 440) + '<div class="arrow" style="left:560px;top:204px">south</div>' + M.chips(600, 226)

page('bg_coral', BODY, 'coral')

CLOUDS = ''.join(f'<div class="cloud" style="left:{x}px;top:{y}px;width:{w}px;height:{h}px;background:{c}"></div>'
                 for x, y, w, h, c in [(560, -140, 480, 360, '#A9A9F2aa'), (780, 230, 400, 340, '#F4A898aa'),
                                       (330, 300, 340, 260, '#9FD8B788'), (-80, -60, 380, 280, '#FFFFFF')])
page('bg_aurora', CLOUDS + BODY, 'aurora')

page('bg_spot', BODY, 'spot')

page('bg_shape', '<div class="blob" style="left:590px;top:-110px;width:720px;height:720px;background:#CC4D3C"></div>' + BODY, 'shape')

BUBS = ''.join(f'<div class="bub" style="left:{x}px;top:{y}px;background:{c};transform:rotate({r}deg) scale({s})"><span class="i">{i}</span></div>'
               for x, y, c, i, r, s in [(530, 300, '#5B5BD6', 'event', -10, 1.0), (930, 250, '#3CA06B', 'local_taxi', 10, 1.05),
                                        (930, 400, '#D98A3C', 'restaurant', -8, .9)])
page('bg_float', BUBS + BODY, 'float')
print('ok')
