"""Builds the Play Store frames f1..f7 from real app screens.

screens/*.png come from integration_test/store_shots_test.dart (412x876 at
3x). Each frame puts one in a tilted phone under a status bar, on the
indigo (or dark) ground, with real values from that screen popped out.

  python -E build.py            # writes f1.html .. f7.html
  node shoot.js <html> <png>    # renders one at 1080x1920
"""
import math
from pathlib import Path
from PIL import Image

HERE = Path(__file__).parent

# Grounds. Grain (13 Dec) is part of the ground itself, so it sits under the
# phones and words. A fade that sinks phones into the ground is a copy of the
# ground, masked, with background-attachment:fixed so its grid and grain line
# up with the frame's. GRAIN=off|fine|coarse picks the texture (env, for comparing).
import os
_G = os.environ.get('GRAIN', 'off')  # decided 13 Dec: off (invisible at listing size, greys the paper)


def _noise(rgb, a, o, freq):
    r, g, b = rgb
    return ("url(\"data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='300' height='300'>"
            f"<filter id='n'><feTurbulence type='fractalNoise' baseFrequency='{freq}' numOctaves='3' stitchTiles='stitch'/>"
            f"<feColorMatrix values='0 0 0 0 {r}  0 0 0 0 {g}  0 0 0 0 {b}  {a} 0 0 0 {o}'/></filter>"
            "<rect width='100%' height='100%' filter='url(%23n)'/></svg>\")")


_L = os.environ.get('LIGHT', 'off')


def _mottle(rgb, a):
    # Large, soft unevenness (like paper or cloth under a lamp): one 1080x1920
    # sheet of very low-frequency noise, so it reads even at listing size.
    r, g, b = rgb
    return ("url(\"data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='1080' height='1920'>"
            "<filter id='m'><feTurbulence type='fractalNoise' baseFrequency='.0035' numOctaves='3' seed='7'/>"
            f"<feColorMatrix values='0 0 0 0 {r}  0 0 0 0 {g}  0 0 0 0 {b}  {a} 0 0 0 {-a * .42:.3f}'/></filter>"
            "<rect width='100%' height='100%' filter='url(%23m)'/></svg>\")")


def _ground(cls, color, line, speck):
    grid = f'linear-gradient({line} 1.5px,transparent 1.5px),linear-gradient(90deg,{line} 1.5px,transparent 1.5px)'
    if _L in ('on', 'lamp'):
        # GCash-style depth: a lamp at the top left, light falling off to the
        # bottom right, and soft unevenness in the surface. All in the ground,
        # so phones and words sit on it untouched.
        if cls == 'indigo':
            lamp, dusk, mot = '#ffffffc0', '#1A242E24', _mottle((.1, .14, .18), .22)
        else:
            lamp, dusk, mot = '#ffffff1c', '#00000066', _mottle((1, 1, 1), .14)
        if _L == 'lamp':
            mot = 'linear-gradient(#0000,#0000)'  # light only, no surface unevenness
        light = (f'radial-gradient(130% 75% at 12% 0%,{lamp},#fff0 62%),'
                 f'radial-gradient(110% 80% at 100% 100%,{dusk},#0000 68%),{mot}')
        return (f'.{cls}{{background-color:{color};background-image:{light},{grid};'
                f'background-size:100% 100%,100% 100%,1080px 1920px,56px 56px,56px 56px}}')
    if _G == 'off':
        return f'.{cls}{{background-color:{color};background-image:{grid};background-size:56px 56px}}'
    freq, size = {'fine': ('.85', 300), 'coarse': ('.62', 420)}[_G]
    return (f'.{cls}{{background-color:{color};background-image:{speck(freq)},{grid};'
            f'background-size:{size}px {size}px,56px 56px,56px 56px}}')


GROUND_CSS = (_ground('indigo', '#F3F1EC', '#1A242E0f', lambda f: _noise((.1, .14, .18), .75, -.33, f)) + '\n'
              + _ground('night', '#141A20', '#ffffff09', lambda f: _noise((1, 1, 1), .5, -.23, f)) + '\n'
              + '.fade.indigo,.fade.night{background-attachment:fixed}')

FONTS = ('<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;600;700'
         '&family=DM+Sans:opsz,wght@9..40,400;9..40,500;9..40,600;9..40,700'
         '&family=Roboto:wght@400;500;700&family=JetBrains+Mono:wght@700'
         '&family=Material+Icons+Round&display=block" rel="stylesheet">')

CSS = """
*{box-sizing:border-box;margin:0}
html,body{width:1080px;height:1920px;overflow:hidden}
.f{position:relative;width:1080px;height:1920px;overflow:hidden;font-family:"DM Sans",Roboto,sans-serif}
{GROUND_CSS}
.i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga';vertical-align:middle}
.cur{font-family:Roboto,sans-serif}
.mark{position:absolute;left:-140px;top:560px;font:700 1500px/1 "JetBrains Mono",monospace;color:#ffffff0d;letter-spacing:-.06em}
.hl{position:absolute;left:84px;top:150px;right:60px;color:#fff;font-family:Outfit,sans-serif}
.hl h1{font-size:118px;line-height:1.0;font-weight:700;letter-spacing:-.025em}
.hl h1 .lt{font-weight:400}
.hl h1 .p{color:#FF7A66}
.wv{position:absolute;right:-24px;top:118px;display:flex;gap:14px;align-items:center;transform:rotate(8deg)}
.wv i{display:block;width:34px;border-radius:17px;background:#fff}
.phone{position:absolute;width:750px;height:1666px;border-radius:92px;background:#08090a;padding:14px;box-shadow:0 60px 120px #0d0d3a88,0 0 0 3px #ffffff22}
.scr{width:722px;height:1638px;border-radius:80px;overflow:hidden;position:relative}
.scr img{position:absolute;left:0;top:70px;width:722px;height:1535px}
.isl{position:absolute;top:18px;left:50%;width:182px;height:52px;margin-left:-91px;background:#000;border-radius:28px;z-index:9}
.sb{position:absolute;left:0;right:0;top:0;height:70px;display:flex;justify-content:space-between;align-items:center;padding:8px 56px 0;font:600 26px "DM Sans",sans-serif}
.sb .r{display:flex;gap:10px;align-items:center}.sb .r .i{font-size:30px}
.pop{position:absolute;display:flex;align-items:center;gap:22px;background:#fff;color:#1A242E;border-radius:30px;padding:24px 34px 24px 26px;box-shadow:0 30px 60px #0d0d3a88}
.pop.dk{background:#232629;color:#E8EAEC;box-shadow:0 30px 60px #0d0d3a77,0 0 0 2px #ffffff14}
.pop .k{width:74px;height:74px;border-radius:50%;display:grid;place-items:center;color:#fff;flex:none}.pop .k .i{font-size:40px}
.pop b,.pop small{white-space:nowrap}
.pop b{display:block;font-size:34px;font-weight:600;line-height:1.15}.pop small{display:block;font-size:24px;color:#6C7883}
.pop.dk small{color:#8A929A}
.pop .amt{font-size:40px;font-weight:700;margin-left:18px}.pop .amt .cur{font-size:.6em;color:#6C7883;vertical-align:.38em;margin-right:2px}
.cs{position:absolute;width:100px;height:100px;stroke:#fff;stroke-width:8;stroke-linecap:round;fill:none;overflow:visible}
.cs.tl{left:-74px;top:-74px}.cs.tr{right:-74px;top:-74px}
.pill{position:absolute;display:flex;align-items:center;gap:14px;background:#fff;color:#1A242E;border-radius:999px;padding:20px 34px 20px 26px;font-size:32px;font-weight:600;box-shadow:0 24px 50px #0d0d3a88}
.pill .i{font-size:38px;color:#5B5BD6}
.pill.g .i{color:#3CA06B}
.snack{position:absolute;display:flex;align-items:center;gap:40px;background:#1E2124;color:#E8EAEC;border-radius:22px;padding:30px 40px;font-size:32px;font-weight:500;box-shadow:0 30px 60px #0d0d3a88}
.snack u{text-decoration:none;color:#9C9CF0;font-weight:600}
.wm{position:absolute;left:84px;bottom:76px;font:600 64px/1 Outfit,sans-serif;color:#fff;letter-spacing:-.01em}
.wm span{color:#FF7A66}
/* Paper grid ground (2026-12-13): charcoal ink, the brand red period, softer shadows. */
.hl{left:60px;right:60px;text-align:center;color:#1A242E}.hl h1 .p,.wm span{color:#CC4D3C}.wm{color:#1A242E}.mark{color:#1A242E0a}
.cs{stroke:#1A242E}.wv i{background:#1A242E}
.lift{position:absolute;background-repeat:no-repeat;z-index:5}
.pop,.pill,.lift{box-shadow:0 26px 50px #1A242E33,0 0 0 2px #1A242E10}
.night .hl,.night .wm{color:#fff}.night .hl h1 .p,.night .wm span{color:#FF7A66}.night .mark{color:#ffffff0a}.night .cs{stroke:#fff}
.night .pop,.night .pill,.night .lift{box-shadow:0 30px 60px #0008,0 0 0 2px #ffffff14}
/* Real Samsung Galaxy S23 frame (2026-12-15): a keyed studio render, device/s23_frame.png,
   scaled so its screen hole is 722 wide and sits where .scr always sat (14,14). The old
   iPhone-style island is gone; the frame has its own punch-hole. */
.phone{background:transparent;border-radius:84px}
.phone::after{content:"";position:absolute;left:-27.4px;top:-28.3px;width:809.3px;height:1683px;background:url(device/s23_frame.png) 0 0/100% 100% no-repeat;z-index:10;pointer-events:none}
.scr{height:1598px;border-radius:66px}
.isl{display:none}
"""
CSS = CSS.replace('{GROUND_CSS}', GROUND_CSS)

TL = '<svg class="cs tl" viewBox="0 0 100 100"><path d="M70.3 86.5 L38.8 81 M75.9 75.9 L53.2 53.2 M86.5 70.3 L81 38.8"/></svg>'
TR = '<svg class="cs tr" viewBox="0 0 100 100"><path d="M13.5 70.3 L19 38.8 M24.1 75.9 L46.8 53.2 M29.7 86.5 L61.2 81"/></svg>'


def peso(n):
    return f'<span class="amt"><span class="cur">₱</span>{n}</span>'


def card(cls, style, icon, color, title, sub, amount=None, strokes=''):
    amt = peso(amount) if amount is not None else ''
    return (f'<div class="pop {cls}" style="{style}">{strokes}'
            f'<span class="k" style="background:{color}"><span class="i">{icon}</span></span>'
            f'<span><b>{title}</b><small>{sub}</small></span>{amt}</div>')


def pill(style, icon, text, cls=''):
    return f'<div class="pill {cls}" style="{style}"><span class="i">{icon}</span>{text}</div>'


def phone(screen, left, top, rot, airplane=False, scale=1, time='1:20'):
    im = Image.open(HERE / 'screens' / f'{screen}.png').convert('RGB')
    top_px = '#%02x%02x%02x' % im.getpixel((6, 6))
    bot_px = '#%02x%02x%02x' % im.getpixel((6, im.height - 6))
    lum = sum(im.getpixel((6, 6))) / 3
    fg = '#1A242E' if lum > 128 else '#E8EAEC'
    plane = '<span class="i">airplanemode_active</span>' if airplane else '<span class="i">signal_cellular_alt</span>'
    return (f'<div class="phone" style="left:{left}px;top:{top}px;transform-origin:0 0;transform:rotate({rot}deg) scale({scale})">'
            f'<div class="scr" style="background:linear-gradient({top_px} 0 70px,{bot_px} 70px)">'
            f'<div class="isl"></div>'
            f'<div class="sb" style="background:{top_px};color:{fg}"><span>{time}</span>'
            f'<span class="r">{plane}<span class="i">battery_full</span></span></div>'
            f'<img src="screens/{screen}.png"></div></div>')


F = 722 / 1236  # css px per screen-image px, inside an unscaled phone


def lift(screen, box, ph, m=1.12, dx=0, dy=0, rot=0, radius=40, z=5):
    """A real piece of the screen, raised over its own spot in the phone.

    box is (x0, y0, x1, y1) in screen-image px; ph is the phone's
    (left, top, rot, scale); m is how much bigger than in the phone.
    """
    x0, y0, x1, y1 = box
    left, top, prot, s = ph
    lx, ly = 14 + (x0 + x1) / 2 * F, 84 + (y0 + y1) / 2 * F
    a = math.radians(prot)
    cx = left + s * (lx * math.cos(a) - ly * math.sin(a)) + dx
    cy = top + s * (lx * math.sin(a) + ly * math.cos(a)) + dy
    k = F * s * m
    w, h = (x1 - x0) * k, (y1 - y0) * k
    return (f'<div class="lift" style="left:{cx - w / 2:.1f}px;top:{cy - h / 2:.1f}px;'
            f'width:{w:.1f}px;height:{h:.1f}px;border-radius:{radius * k:.1f}px;z-index:{z};'
            f'transform:rotate({prot + rot}deg);'
            f'background-image:url(screens/{screen}.png);background-size:{1236 * k:.1f}px auto;'
            f'background-position:{-x0 * k:.1f}px {-y0 * k:.1f}px"></div>')


def emptied(screen, box, ph, at=None):
    """Paint a lifted piece's own spot in the phone with its background, so
    it doesn't show twice. The colour is read at the pixel
    `at`, or from the box's bottom edge."""
    x0, y0, x1, y1 = box
    c = '#%02x%02x%02x' % Image.open(HERE / 'screens' / f'{screen}.png').convert('RGB').getpixel(at or ((x0 + x1) // 2, y1 - 6))
    return lift(screen, box, ph, m=1, z=1).replace(
        'background-image:', f'box-shadow:none;background-color:{c};background-image:none;--src:')


def wave(heights, style=''):
    return f'<div class="wv" style="{style}">' + ''.join(
        f'<i style="height:{h}px"></i>' for h in heights) + '</div>'


def frame(name, ground, headline, body):
    html = (f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{CSS}</style></head>'
            f'<body><div class="f {ground}"><div class="mark">t.</div>'
            f'<div class="hl"><h1>{headline}</h1></div>{body}'
            f'<div class="wm">typed<span>.</span></div></div></body></html>')
    (HERE / f'{name}.html').write_text(html, encoding='utf-8')


R = '<span class="p">.</span>'
TYPED = 'T<span class="p">y</span>ped'
ARC = ('<svg style="position:absolute;left:0;top:0;pointer-events:none" width="1080" height="1920">'
       '<path d="{d}" stroke="#1A242E" stroke-width="6" stroke-dasharray="4 18" stroke-linecap="round" fill="none"/>'
       '<circle cx="{cx}" cy="{cy}" r="11" fill="#1A242E"/></svg>')

# 1. Voice: the rebuilt sheet, live: one Taglish memo, 1 task and 2 expenses.
frame('f1', 'indigo',
      f'<span class="lt">Say it{R}</span><br>{TYPED} sorts it{R}',
      wave([50, 100, 140, 84, 118, 60])
      + phone('f1_listening_tasks', 230, 490, -7, scale=0.9, time='6:09')
      + card('dk', 'left:80px;top:940px;transform:rotate(-4deg)', 'call', '#7C7CE8',
             'Call Ate Joy', 'Tomorrow · 4:00 PM', None, TL)
      + card('', 'left:590px;top:740px;transform:rotate(-12deg);z-index:2', 'directions_car', '#3CA06B',
             'Grab', 'Transport · Today', 180, TR)
      + card('', 'left:640px;top:905px;transform:rotate(-2deg)', 'restaurant', '#3CA06B',
             'Lunch', 'Food · Today', 250)
      + ARC.format(d='M1021 1562 C 1076 1470, 1078 1250, 1048 1050', cx=1021, cy=1562))

# 2. Privacy: the same sheet on a money memo, with its "On this phone" badge.
frame('f2', 'night',
      f'<span class="lt">Your voice</span><br>stays on<br>your phone{R}',
      wave([60, 120, 170, 100, 140, 70], 'top:430px')
      + phone('f2_listening_money', 400, 520, 5, airplane=True, scale=0.84, time='6:09')
      + pill('left:60px;top:640px;transform:rotate(-5deg)', 'lock', 'Transcribed on this phone')
      + pill('left:100px;top:790px;transform:rotate(-3deg)', 'airplanemode_active', 'Works in airplane mode')
      + pill('left:140px;top:940px;transform:rotate(-1deg)', 'person_off', 'No account'))

# 3. Payday: what's safe to spend each day until the next one.
frame('f3', 'indigo',
      f'<span class="lt">Kinsenas to</span><br>katapusan{R}',
      phone('f3_finance', 250, 560, -7, time='6:09')
      + card('', 'left:60px;top:880px;transform:rotate(-5deg);padding:30px 40px 30px 30px', 'savings', '#3CA06B',
             '<span class="cur" style="font-size:.6em;vertical-align:.38em;color:#6C7883">₱</span>1,228 a day',
             '4 days to payday · ₱4,910 left', None, TL))

# 4. The day at 3 PM: what's next, and everything after it.
frame('f4', 'indigo',
      f'<span class="lt">Your whole day,</span><br>one calm list{R}',
      phone('f4_home_3pm', 250, 560, -7, time='3:00')
      + card('', 'left:60px;top:1250px;transform:rotate(-4deg)', 'directions_car', '#5B5BD6',
             'Pick up Mia from ballet', 'in 2 h 30 min · 5:30 PM', None, TL))

# 5. One line: "grab 180" is an expense, logged. Home after saving, with the
#    typed words lifted from the typing sheet.
frame('f5', 'indigo',
      f'<span class="lt">Type “grab 180”.</span><br>Logged{R}',
      phone('f5_logged', 250, 560, -7, time='6:09')
      + emptied('f5_logged', (4, 2150, 1232, 2500), (250, 560, -7, 1), at=(10, 1700))
      + lift('f5_capture', (24, 1754, 1212, 2030), (250, 560, -7, 1), m=1.16, dx=-167, dy=-945, rot=3, radius=56)
      + card('', 'left:330px;top:1080px;transform:rotate(-4deg);z-index:2', 'directions_car', '#3CA06B',
             'Grab', 'Transport · Today', 180, TL)
      + '<div class="snack" style="left:300px;top:1330px;transform:rotate(-3deg)">'
        '<span>Expense logged · <span class="cur">₱</span>180.00</span><u>Undo</u></div>')

# 6. A rambling voice memo, now a dated list with subtasks.
frame('f6', 'indigo',
      f'<span class="lt">Ramble on.</span><br>Get a plan{R}',
      phone('f6_list', 250, 560, -7, time='6:09')
      + card('', 'left:60px;top:1330px;transform:rotate(-4deg)', 'event', '#5B5BD6',
             'Call the dentist', 'Today · 2:00 – 2:30 PM', None, TL))

# 7. Offline, at night: 8:30 PM Home winding the day down.
frame('f7', 'night',
      f'<span class="lt">Offline.</span><br>Private{R} Yours{R}',
      phone('f7_home_830pm', 330, 560, 6, airplane=True, time='8:30')
      + pill('left:60px;top:1040px;transform:rotate(-5deg)', 'airplanemode_active', 'Works offline')
      + pill('left:90px;top:1190px;transform:rotate(-3deg)', 'person_off', 'No account')
      + pill('left:120px;top:1340px;transform:rotate(-1deg)', 'phone_android', 'Stays on this phone'))

# Play feature graphic, 1024x500.
fg = (f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{CSS}'
      'html,body{width:1024px;height:500px}.f{width:1024px;height:500px}'
      '.mark{left:420px;top:-120px;font-size:760px}'
      '.phone{transform-origin:0 0}</style></head><body><div class="f indigo"><div class="mark">t.</div>'
      '<div style="position:absolute;left:64px;top:120px;color:#fff;font-family:Outfit,sans-serif">'
      '<div style="font:600 96px/1 Outfit;letter-spacing:-.02em">typed<span style="color:#FF7A66">.</span></div>'
      '<div style="font:400 44px/1.15 Outfit;margin-top:28px">Say it<span style="color:#FF7A66">.</span><br>'
      '<b style="font-weight:700">Typed sorts it<span style="color:#FF7A66">.</span></b></div></div>'
      + phone('home_609pm', 600, 60, -7, scale=0.5, time='6:09').replace('.png">', '.png" style="object-position:0 0">')
      + '</div></body></html>')
(HERE / 'feature.html').write_text(fg, encoding='utf-8')
