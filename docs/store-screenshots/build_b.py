"""Version B of the Play Store frames: the same story and real screens as
build.py, with the phone placed the way Tiimo and Structured place theirs:
straight and bleeding off an edge, cropped by the top, zoomed in, two
phones, laid back in perspective. Rows are lifted out of the real screen
(a crop of the PNG, raised and spilling past the bezel) instead of drawn.

  python -E build_b.py          # writes b1.html .. b7.html
  node shoot.js <html> <png>    # renders one at 1080x1920
"""
import math

from build import CSS, FONTS, HERE, R, TL, TR, TYPED, card, pill
from PIL import Image

F = 722 / 1236  # css px per screen-image px, inside an unscaled phone

CSS_B = CSS + """
.hl.c{left:60px;right:60px;text-align:center}
.lift{position:absolute;background-repeat:no-repeat;box-shadow:0 36px 70px #0d0d3a99,0 0 0 2px #ffffff12}
.pill{font-size:42px;padding:24px 44px 24px 32px;gap:18px;z-index:6}.pill .i{font-size:50px}
.pop{padding:30px 46px 30px 32px;gap:26px;border-radius:38px;z-index:6}
.pop b{font-size:46px}.pop small{font-size:32px}.pop .k{width:96px;height:96px}.pop .k .i{font-size:52px}
.fade{position:absolute;left:0;right:0;bottom:0;height:360px;z-index:4}
.wm{z-index:20}.wm.r{left:auto;right:84px}
.lift{box-shadow:0 26px 50px #1A242E33,0 0 0 2px #1A242E10}.night .lift{box-shadow:0 30px 60px #0008,0 0 0 2px #ffffff14}
.hl.c{left:60px;right:60px}
"""

GROUND_END = {'indigo': '#F3F1EC', 'night': '#141A20'}
# The fade is the ground itself, masked in (see build.GROUND_CSS).
FADE_MASK = '-webkit-mask-image:linear-gradient(#0000 0%,#000e 55%,#000 80%);mask-image:linear-gradient(#0000 0%,#000e 55%,#000 80%)'


def phone(screen, left, top, rot=0, scale=1, airplane=False, time='6:09', tf=None, z=1):
    im = Image.open(HERE / 'screens' / f'{screen}.png').convert('RGB')
    top_px = '#%02x%02x%02x' % im.getpixel((6, 6))
    bot_px = '#%02x%02x%02x' % im.getpixel((6, im.height - 6))
    fg = '#1A242E' if sum(im.getpixel((6, 6))) / 3 > 128 else '#E8EAEC'
    plane = 'airplanemode_active' if airplane else 'signal_cellular_alt'
    transform = tf or f'transform-origin:0 0;transform:rotate({rot}deg) scale({scale})'
    return (f'<div class="phone" style="left:{left}px;top:{top}px;z-index:{z};{transform}">'
            f'<div class="scr" style="background:linear-gradient({top_px} 0 70px,{bot_px} 70px)">'
            f'<div class="isl"></div>'
            f'<div class="sb" style="background:{top_px};color:{fg}"><span>{time}</span>'
            f'<span class="r"><span class="i">{plane}</span><span class="i">battery_full</span></span></div>'
            f'<img src="screens/{screen}.png"></div></div>')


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


def frame(name, ground, headline, body, hl='', centered=False, logo='l', fade=True):
    """logo: 'l' or 'r' corner. fade: sink phones that run off the bottom
    into the ground, so the logo always sits on clear colour."""
    cls = 'hl c' if centered else 'hl'
    end = GROUND_END[ground]
    sink = (f'<div class="fade {ground}" style="{FADE_MASK}"></div>'
            if fade else '')
    mark = f'<div class="wm{" r" if logo == "r" else ""}">typed<span>.</span></div>'
    html = (f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{CSS_B}</style></head>'
            f'<body><div class="f {ground}"><div class="mark">t.</div>'
            f'<div class="{cls}" style="{hl}"><h1>{headline}</h1></div>{body}{sink}{mark}</div></body></html>')
    (HERE / f'{name}.html').write_text(html, encoding='utf-8')


# 1. Voice. Straight phone, centred, running off the bottom (Tiimo 3); the
#    task and the Grab expense lifted out of the sheet, spilling past it.
P1 = (195, 540, 0, 0.92)
frame('b1', 'indigo',
      f'<span class="lt">Say it{R}</span><br>{TYPED} sorts it{R}',
      phone('f1_listening_tasks', *P1[:2], scale=P1[3])
      + lift('f1_listening_tasks', (60, 1662, 1176, 1842), P1, m=1.14, dx=-52)
      + lift('f1_listening_tasks', (60, 1968, 1176, 2146), P1, m=1.14, dx=52),
      hl='top:140px', centered=True)

# 2. Privacy. Phone cropped by the top edge, headline under it (Tiimo 2/4);
#    the sheet's own "On this phone" badge lifted out.
P2 = (165, -760, 0, 1)
frame('b2', 'night',
      f'<span class="lt">Your voice</span><br>stays on<br>your phone{R}',
      phone('f2_listening_money', *P2[:2], airplane=True)
      + lift('f2_listening_money', (832, 1306, 1176, 1372), P2, m=1.8, dx=40, radius=30)
      + lift('f2_listening_money', (60, 1764, 1176, 1944), P2, m=1.12, dx=-50)
      + pill('left:50%;top:1390px;transform:translateX(-50%);white-space:nowrap', 'lock', 'Transcribed on this phone')
      + pill('left:50%;top:1514px;transform:translateX(-50%);white-space:nowrap', 'airplanemode_active', 'Works in airplane mode')
      + pill('left:50%;top:1638px;transform:translateX(-50%);white-space:nowrap', 'person_off', 'No account'),
      hl='top:980px', logo='r', fade=False)

# 3. Payday. Zoomed in: a big straight phone off the right and bottom
#    edges (Structured 5), the ₱1,228 a day row tipped out of it.
P3 = (110, 450, 0, 1.4)
frame('b3', 'indigo',
      f'<span class="lt">Kinsenas to</span><br>katapusan{R}',
      phone('f3_finance', *P3[:2], scale=P3[3])
      + lift('f3_finance', (48, 450, 1188, 642), P3, m=1.08, dx=-30, dy=10, rot=-3))

# 4. The day at 3 PM. Phone off to the right (Tiimo 1); the Up next card
#    pulled out across the bezel to the left.
P4 = (470, 500, 0, 1)
frame('b4', 'indigo',
      f'<span class="lt">Your whole day,</span><br>one calm list{R}',
      phone('f4_home_3pm', *P4[:2], time='3:00')
      + lift('f4_home_3pm', (56, 1316, 1176, 1700), P4, m=1.2, dx=-150))

# 5. Two phones, before and after: "grab 180" typed, then the real
#    "Expense logged" snackbar on Home. The three pieces that tell the
#    story are lifted out nearly full width, so they read at a glance.
P5a = (40, 500, -5, 0.82)
P5b = (420, 660, 4, 0.82)
frame('b5', 'indigo',
      f'<span class="lt">Type “grab 180”.</span><br>Logged{R}',
      phone('f5_capture', *P5a[:2], rot=P5a[2], scale=P5a[3])
      + phone('f5_logged', *P5b[:2], rot=P5b[2], scale=P5b[3], z=2)
      + lift('f5_capture', (44, 48, 1188, 248), P5a, m=1.75, dx=182, dy=20, rot=2)
      + lift('f5_capture', (60, 279, 608, 381), P5a, m=1.75, dx=80, dy=80, rot=2, radius=51)
      + lift('f5_logged', (32, 2170, 1192, 2302), P5b, m=1.72, dx=-104, dy=-168, rot=-2, radius=44),
      logo='r')

# 6. A list laid back in perspective (Tiimo 7), the dentist call popped out.
frame('b6', 'indigo',
      f'<span class="lt">Ramble on.</span><br>Get a plan{R}',
      phone('f6_list', 250, 700, tf='transform-origin:50% 40%;'
            'transform:perspective(2600px) rotateX(14deg) rotateY(-8deg) rotateZ(-10deg) scale(1.3)')
      + card('', 'left:56px;top:470px;transform:rotate(-6deg)', 'event', '#5B5BD6',
             'Call the dentist', 'Today · 2:00 – 2:30 PM', None, TL))

# 7. Offline at night. A phone rising from the bottom, the claims
#    floating above it (Tiimo 6).
frame('b7', 'night',
      f'<span class="lt">Offline.</span><br>Private{R} Yours{R}',
      phone('f7_home_830pm', 165, 930, airplane=True, time='8:30')
      + pill('left:84px;top:460px;transform:rotate(-4deg)', 'airplanemode_active', 'Works offline')
      + pill('left:580px;top:590px;transform:rotate(3deg)', 'person_off', 'No account')
      + pill('left:150px;top:730px;transform:rotate(-2deg)', 'phone_android', 'Stays on this phone'))
