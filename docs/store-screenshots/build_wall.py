"""Feature graphic: the phone wall (user's reference, 13 Dec). Flat phones lying on
a diagonal in a staggered grid, bleeding off the edges, on paper with grain
(GCash-style texture). Writes wall_*.html.
  python -E build_wall.py && node shoot.js <html> <png> 1024 500
"""
from build_feature import CSS, lock, page
import math
from build_b import phone

# Grain: SVG fractal noise, multiplied over the ground. Light from the top left.
NOISE = ("data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='240' height='240'>"
         "<filter id='n'><feTurbulence type='fractalNoise' baseFrequency='.9' numOctaves='3' stitchTiles='stitch'/>"
         "<feColorMatrix values='0 0 0 0 .1  0 0 0 0 .14  0 0 0 0 .18  0 0 0 .55 0'/></filter>"
         "<rect width='100%' height='100%' filter='url(%23n)'/></svg>")
WALL_CSS = CSS + f"""
.wall{{position:absolute;transform-origin:0 0;z-index:1}}
.wall .phone{{box-shadow:0 40px 60px #1A242E30,0 10px 20px #1A242E24,0 0 0 3px #ffffff18}}
.night .wall .phone{{box-shadow:0 70px 90px #00000080,0 18px 30px #00000060,0 0 0 3px #ffffff18}}
.plate{{position:absolute;z-index:10;border-radius:28px;background:#F3F1EC;box-shadow:0 30px 60px #1A242E30,0 0 0 1.5px #1A242E12}}
.night .plate{{background:#141A20;box-shadow:0 30px 60px #00000070,0 0 0 1.5px #ffffff10}}
"""
import build_feature
build_feature.CSS = WALL_CSS

SCREENS = ['f1_listening_tasks', 't_tasks', 'n_notes', 'f3_finance', 'home_609pm', 'n_review', 'm_ledger',
           't_swipe_done', 'f2_listening_money', 'f6_list', 'm_categories', 'n_listening', 'f5_logged', 't_swipe_tomorrow',
           'm_simple', 'f4_home_3pm', 'm_advanced', 'm_budgets', 'f7_home_830pm', 'f5_capture']


def wall(cx, cy, rot=-45, s=.19, cols=12, rows=7, gap=150, keep=lambda x, y: True):
    """A grid of upright phones, every other column dropped half a phone,
    centred on (cx, cy) and turned about its centre. keep(x, y) gets each
    phone's centre in frame px and drops the ones that would cross the words."""
    import math
    w, h, g = 750 * s, 1666 * s, gap * s
    W, H = cols * (w + g), rows * (h + g)
    ca, sa = math.cos(math.radians(rot)), math.sin(math.radians(rot))
    out, k = [], 0
    for c in range(cols):
        for r in range(-1, rows):
            x = c * (w + g)
            y = r * (h + g) + (h / 2 if c % 2 else 0)
            px, py = x + w / 2 - W / 2, y + h / 2 - H / 2
            fx, fy = cx + px * ca - py * sa, cy + px * sa + py * ca
            if keep(fx, fy):
                k += 1
                out.append(phone(SCREENS[(k - 1) % len(SCREENS)], x, y, tf=f'transform-origin:0 0;transform:scale({s})'))
    return (f'<div class="wall" style="left:{cx - W / 2}px;top:{cy - H / 2}px;width:{W}px;height:{H}px;'
            f'transform-origin:50% 50%;transform:rotate({rot}deg)">{"".join(out)}</div>')


# Split (13 Dec): the lockup owns the left half on bare paper; the wall owns
# the right half. Only whole phones right of x=500 are kept, so the wall's
# left edge is the stagger itself, not a fade.
S = .205
ROT = -45
GAP, LIM = 170, 470
HALF = 750 * S / 2 * abs(math.cos(math.radians(ROT))) + 1666 * S / 2 * abs(math.sin(math.radians(ROT)))
LOCK = f'<div style="position:relative;z-index:1000">{lock(64, 120)}</div>'
for name, ground in [('wall_split', 'indigo'), ('wall_split_night', 'night')]:
    page(name, wall(700, 230, s=S, gap=GAP, keep=lambda x, y: x - HALF > LIM) + LOCK, ground)
print('ok')
