"""Feature graphic options (1024x500) on the paper grid. Writes fg_*.html.

Google Play may lay a play button over the centre (if there's a promo video)
and crops nothing, but keep words away from the edges.
  python -E build_feature.py && node shoot.js <html> <png> 1024 500
"""
from build import FONTS, HERE, R, TYPED, card
from build_b import CSS_B, phone

CSS = CSS_B + """
html,body,.f{width:1024px;height:500px}
.lock{position:absolute;display:flex;flex-direction:column;gap:14px;font-family:Outfit,sans-serif;color:#1A242E}
.lock .row{display:flex;align-items:center;gap:22px}
.lock img{width:96px;height:96px;border-radius:22px;box-shadow:0 14px 30px #1A242E30}
.lock .wmk{font:600 104px/1 Outfit;letter-spacing:-.02em;margin-top:-10px}.lock .wmk .p{color:#CC4D3C}
.lock .tag{font:400 36px/1.15 Outfit;letter-spacing:-.01em}.lock .tag b{font-weight:700}.lock .tag .p{color:#CC4D3C}
.night .lock{color:#fff}.night .lock .p{color:#FF7A66}
.big{position:absolute;left:0;right:0;text-align:center;font:700 76px/1 Outfit;letter-spacing:-.025em;color:#1A242E}.big .lt{font-weight:400}.big .p{color:#CC4D3C}
.pop{transform-origin:0 0}
"""
TAG = f'Notes, tasks and money.<br><b>Just say it{R}</b>'


def lock(left, top, tag=TAG, size=1.0):
    return (f'<div class="lock" style="left:{left}px;top:{top}px;transform:scale({size});transform-origin:0 0">'
            f'<div class="row"><img src="screens/icon.png"><div class="wmk">{TYPED}</div></div>'
            f'<div class="tag">{tag}</div></div>')


def fan(screen, bx, by, rot, s, z=1):
    return phone(screen, bx - 375, by - 1666, z=z, tf=f'transform-origin:50% 100%;transform:rotate({rot}deg) scale({s})')


def page(name, body, ground='indigo'):
    (HERE / f'{name}.html').write_text(
        f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{CSS}</style></head>'
        f'<body><div class="f {ground}">{body}</div></body></html>', encoding='utf-8')


# 1. Lockup left, the three pages fanned up from the bottom right.
FAN = (fan('n_notes', 690, 640, -12, 0.29) + fan('m_simple', 900, 640, 12, 0.29)
       + fan('t_tasks', 795, 600, 0, 0.32, z=2))
page('fg_fan', lock(64, 130) + FAN)

# 2. The promise as a centred headline, a phone tipped in from each side.
page('fg_promise',
     f'<div class="big" style="top:150px"><span class="lt">Say it{R}</span><br>{TYPED} sorts it{R}</div>'
     + phone('f1_listening_tasks', -40, 120, tf='transform-origin:0 0;transform:rotate(-14deg) scale(.3)')
     + phone('m_simple', 820, 80, tf='transform-origin:0 0;transform:rotate(12deg) scale(.3)')
     + card('', 'left:236px;top:356px;transform:rotate(-4deg) scale(.62)', 'event', '#5B5BD6', 'Call Ate Joy', 'Tomorrow · 4:00 PM')
     + card('', 'left:548px;top:364px;transform:rotate(3deg) scale(.62)', 'local_taxi', '#3CA06B', 'Grab · ₱180', 'Transport · Today'))

# 3. Lockup left, one big voice-sheet phone right, the TASK and Grab cards spilling out of it.
page('fg_voice', lock(64, 130)
     + phone('f1_listening_tasks', 600, -120, tf='transform-origin:0 0;transform:rotate(8deg) scale(.42)')
     + card('', 'left:530px;top:250px;transform:rotate(-5deg) scale(.7)', 'event', '#5B5BD6', 'Call Ate Joy', 'Tomorrow · 4:00 PM')
     + card('', 'left:560px;top:360px;transform:rotate(3deg) scale(.7)', 'local_taxi', '#3CA06B', 'Grab · ₱180', 'Transport · Today'))

# 4. The fan at night: charcoal grid, white lockup.
page('fg_night', lock(64, 130) + FAN, ground='night')

# 5. A row of five screens leaning back, the lockup centred over a fade.
ROW = ''.join(phone(s, x, -70 + (abs(i - 2) * 26), tf=f'transform-origin:0 0;transform:rotate({(i - 2) * 4}deg) scale(.27)')
              for i, (s, x) in enumerate([('n_notes', 10), ('home_609pm', 215), ('f1_listening_tasks', 410), ('m_simple', 605), ('t_tasks', 800)]))
page('fg_row', ROW
     + '<div style="position:absolute;left:0;right:0;bottom:0;height:290px;background:linear-gradient(#F3F1EC00,#F3F1EC 45%);z-index:3"></div>'
     + '<div style="position:absolute;left:0;right:0;top:300px;display:flex;justify-content:center;z-index:4">'
     + lock(0, 0, f'Notes, tasks and money. <b>Just say it{R}</b>', 0.82).replace('position:absolute;', 'position:relative;').replace('style="left:0px;top:0px;', 'style="')
     + '</div>')
print('ok')

# 6. Lockup left, three phones leaning the same way from the right edge (user's
#    sketch, 13 Dec): the voice sheet off the top, Tasks and Money off the bottom.
#    Phones are placed by centre; all lean -24deg at 0.27.
def lean(screen, cx, cy, rot=-24, s=0.27, z=1):
    return phone(screen, cx - 375, cy - 833, z=z, tf=f'transform-origin:50% 50%;transform:rotate({rot}deg) scale({s})')


TRIO = lean('f1_listening_tasks', 850, 110) + lean('t_tasks', 722, 470) + lean('m_simple', 1012, 548)
CARDS = (card('', 'left:420px;top:372px;transform:rotate(-6deg) scale(.6);z-index:6', 'event', '#5B5BD6', 'Call Ate Joy', 'Tomorrow · 4:00 PM')
         + card('', 'left:640px;top:250px;transform:rotate(-6deg) scale(.6);z-index:6', 'local_taxi', '#3CA06B', 'Grab · ₱180', 'Transport · Today'))
page('fg_lean', lock(64, 110) + TRIO + CARDS)
page('fg_lean_night', lock(64, 110) + TRIO + CARDS, ground='night')

# 7–9. The leaning trio, cleaned up: even spacing, one tilt, more of each screen.
GRAB = lambda st: card('', st + ';z-index:6', 'local_taxi', '#3CA06B', 'Grab · ₱180', 'Transport · Today')
JOY = lambda st: card('', st + ';z-index:6', 'event', '#5B5BD6', 'Call Ate Joy', 'Tomorrow · 4:00 PM')

# Stagger: three in a row, the middle one raised, tops all on screen.
page('fg_stagger', lock(64, 120)
     + lean('n_notes', 660, 340, -16, .28) + lean('f1_listening_tasks', 830, 262, -16, .28, z=2) + lean('m_simple', 1000, 340, -16, .28)
     + GRAB('left:540px;top:388px;transform:rotate(-6deg) scale(.54)'))

# Cascade: stepping down to the right, like cards dealt from the top.
page('fg_cascade', lock(64, 120)
     + lean('t_tasks', 600, 230, -14, .29) + lean('f1_listening_tasks', 790, 300, -14, .29, z=2) + lean('m_simple', 980, 370, -14, .29, z=3)
     + JOY('left:452px;top:392px;transform:rotate(-5deg) scale(.56)'))

# Hero: the voice sheet whole and in front, Tasks and Money behind it.
page('fg_hero', lock(64, 120)
     + lean('t_tasks', 660, 300, -18, .26) + lean('m_simple', 960, 300, -6, .26)
     + lean('f1_listening_tasks', 810, 262, -12, .29, z=3)
     + GRAB('left:540px;top:380px;transform:rotate(-6deg) scale(.54)'))
page('fg_hero_night', lock(64, 120)
     + lean('t_tasks', 660, 300, -18, .26) + lean('m_simple', 960, 300, -6, .26)
     + lean('f1_listening_tasks', 810, 262, -12, .29, z=3)
     + GRAB('left:540px;top:380px;transform:rotate(-6deg) scale(.54)'), ground='night')

# 10. Trio cascade (mckp.live "trio cascading diagonally"): three phones with the
#     same 3D lean, dealt up and to the right. The front one is whole; the two
#     behind fade out towards their bottoms so only their tops read.
def tilt(screen, cx, cy, s=.3, z=1, fade=None):
    mask = (f'-webkit-mask-image:linear-gradient(#000 {fade}%,#0000 {fade + 30}%);mask-image:linear-gradient(#000 {fade}%,#0000 {fade + 30}%);'
            if fade is not None else '')
    return phone(screen, cx - 375, cy - 833, z=z,
                 tf=f'{mask}transform-origin:50% 50%;transform:perspective(1400px) rotateX(14deg) rotateY(-12deg) rotateZ(-24deg) scale({s})')


def trio(dx=118, dy=-62, x=640, y=330, s=.3, fade=(34, 44)):
    f1, f2 = fade or (None, None)
    return (tilt('m_simple', x + 2 * dx, y + 2 * dy, s, 1, f1)
            + tilt('t_tasks', x + dx, y + dy, s, 2, f2)
            + tilt('f1_listening_tasks', x, y, s, 3))


T = dict(dx=92, dy=-78, x=680, y=330, s=.25, fade=None)
page('fg_trio', lock(64, 120) + trio(**T))
page('fg_trio_night', lock(64, 120) + trio(**T), ground='night')
page('fg_trio_fade_night', lock(64, 120) + trio(**{**T, 'fade': (34, 44)}), ground='night')
