"""Feature graphic, conversion-first (13 Dec): show the one moment that is
Typed's job, one spoken line turning into a task and two expenses, big
enough to read at listing size (~360x176 on a phone). Writes mo_*.html.
  LIGHT=lamp python -E build_moment.py && node shoot.js <html> <png> 1024 500
"""
from build import R, card
from build_feature import CSS, lock, page
import build_feature
from build_wall import LOCK, wall, HALF
import build_wall
from build_b import phone

MO_CSS = build_wall.WALL_CSS + """
.say{position:absolute;z-index:6;background:#1C1F22;color:#E8EAEC;border-radius:28px;padding:22px 28px 24px;
     box-shadow:0 26px 50px #1A242E40,0 0 0 2px #ffffff10;font-family:"DM Sans",sans-serif}
.say .top{display:flex;align-items:center;gap:12px;font-size:17px;color:#8A929A;margin-bottom:10px}
.say .mic{width:30px;height:30px;border-radius:50%;background:#5B5BD6;display:grid;place-items:center;color:#fff}
.say .mic .i{font-size:19px}
.say .wave{display:flex;gap:4px;align-items:center;height:20px;margin-left:auto}
.say .wave i{display:block;width:4px;border-radius:2px;background:#8A8CF0}
.say p{font-size:31px;line-height:1.3;font-weight:500;letter-spacing:-.01em}
.say .m{background:#3CA06B33;color:#7FD3A3;border-radius:8px;padding:0 6px}
.say .t{background:#5B5BD640;color:#B5B6FF;border-radius:8px;padding:0 6px}
.veil{position:absolute;inset:0;z-index:2}
.pop{box-shadow:0 22px 44px #1A242E38,0 0 0 2px #1A242E10}
.arrow{position:absolute;z-index:5;color:#1A242E66;font-family:"Material Icons Round";font-size:44px}
"""
build_feature.CSS = MO_CSS

WAVE = ''.join(f'<i style="height:{h}px"></i>' for h in (6, 12, 18, 10, 16, 8, 14, 6))


def say(left, top, width, scale=1.0):
    return (f'<div class="say" style="left:{left}px;top:{top}px;width:{width}px;transform-origin:0 0;transform:scale({scale})">'
            f'<div class="top"><span class="mic"><span class="i">mic</span></span>Listening…<span class="wave">{WAVE}</span></div>'
            '<p>“Grab <span class="m">180</span>, lunch <span class="m">250</span>,<br>'
            '<span class="t">call Ate Joy bukas</span>”</p></div>')


def chips(x, y, s=.5, dx=30, dy=88):
    rows = [('event', '#5B5BD6', 'Call Ate Joy', 'Task · Tomorrow', None),
            ('local_taxi', '#3CA06B', 'Grab', 'Transport · Today', 180),
            ('restaurant', '#D98A3C', 'Lunch', 'Food · Today', 250)]
    return ''.join(card('', f'left:{x + i * dx}px;top:{y + i * dy}px;transform-origin:0 0;transform:scale({s});z-index:{7 + i}',
                        ic, col, t, sub, amt) for i, (ic, col, t, sub, amt) in enumerate(rows))


TAG = f'Type it or say it.<br><b>Typed sorts it{R}</b>'  # chosen 13 Dec
LOCK_L = f'<div style="position:relative;z-index:1000">{lock(56, 118, TAG)}</div>'

# 1. Moment: the line, then what it became. Nothing else on the right.
page('mo_moment', LOCK_L
     + say(536, 52, 440)
     + '<div class="arrow" style="left:560px;top:204px">south</div>'
     + chips(600, 226))

# 2. Moment over the wall: the wall stays, washed back; the moment floats in front, big.
for name, ground, veil in [('mo_wall', 'indigo', '#F3F1ECc8'), ('mo_wall_night', 'night', '#141A20c0')]:
    page(name, wall(700, 230, s=.205, gap=170, keep=lambda x, y: x - HALF > 470)
         + f'<div class="veil" style="background:linear-gradient(90deg,{veil[:7]}00 30%,{veil} 60%)"></div>'
         + LOCK_L + say(520, 60, 450) + chips(590, 230), ground)

# 3. The real screen: one big phone with the voice sheet, its results lifted out.
page('mo_phone', LOCK_L
     + phone('f1_listening_tasks', 700, -150, tf='transform-origin:0 0;transform:rotate(6deg) scale(.4)')
     + chips(540, 170, s=.52, dx=-6, dy=92))
print('ok')
