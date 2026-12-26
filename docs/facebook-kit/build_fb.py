"""Typed's Facebook page kit (15 Dec), with Gamatek credited as the developer.

Typed owns the page: paper ground, ink, one coral accent, the "t." mark and
the lowercase "typed." wordmark (the user's call for video; BRANDING.md still
shows "Typed" with a coral y). Gamatek appears only as a small credit: Gami's
icon plus "gamatek" in its own heavy Changa, never mixed into Typed's palette.

Reuses the store-screenshot builders (voice bar, cards, grounds) from the repo.
  LIGHT=lamp python -E build_fb.py      # writes *.html + sizes.txt here
"""
import sys
from pathlib import Path

HERE = Path(__file__).parent
REPO = Path('C:/Users/shahe/personal-projects/typed')
SS = REPO / 'docs' / 'store-screenshots'
sys.path.insert(0, str(SS))
import build_moment as M  # noqa: E402

GAMI = Path('C:/Users/shahe/personal-projects/gamatek-landing-final/public/gami-icon.svg').as_uri()
SCREENS = (SS / 'screens').as_uri()
from build_b import phone  # noqa: E402
MARK = (REPO / 'design' / 'branding' / 'monogram.svg').read_text(encoding='utf-8')

FONTS = ('<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;600;700'
         '&family=DM+Sans:opsz,wght@9..40,400;9..40,500;9..40,600;9..40,700&family=Roboto:wght@400;500;700'
         '&family=Changa:wght@700;800&family=Material+Icons+Round&display=block" rel="stylesheet">')

CSS = M.MO_CSS + """
html,body{margin:0}
.wmk2{font:600 1em/1 Outfit,sans-serif;letter-spacing:-.01em;color:#1A242E}.wmk2 span{color:#CC4D3C}
.night .wmk2{color:#fff}.night .wmk2 span{color:#FF7A66}
.tile{display:grid;place-items:center;background:#F8F9FA;border-radius:22%;box-shadow:0 14px 30px #1A242E26}
.tile svg{width:72%;height:72%}
.night .tile{background:#141A20;box-shadow:0 0 0 3px #CC4D3C}
.tag{font:400 1em/1.15 Outfit,sans-serif;color:#1A242E;letter-spacing:-.01em}.tag b{font-weight:700}.tag .p{color:#CC4D3C}
.night .tag{color:#fff}.night .tag .p{color:#FF7A66}
.credit{position:absolute;z-index:20;display:flex;align-items:center;gap:.45em;font:500 1em/1 "DM Sans",sans-serif;color:#6E7A85}
.credit img{width:1.9em;height:1.9em}
.credit b{font:800 1.25em/1 Changa,sans-serif;color:#8410FA;letter-spacing:-.01em;margin-top:-.12em}
.night .credit{color:#9AA3AB}.night .credit b{color:#fff}
.hl2{position:absolute;left:0;right:0;text-align:center;font:400 1em/1.08 Outfit,sans-serif;color:#1A242E;letter-spacing:-.025em;z-index:10}
.hl2 b{font-weight:700}.hl2 .p{color:#CC4D3C}
.night .hl2{color:#fff}.night .hl2 .p{color:#FF7A66}
.blob{position:absolute;z-index:0;border-radius:50%;background:#CC4D3C}
.plain{background:none}
.mk svg{width:100%;height:100%;display:block}
.credit.oc{color:#ffffffd0}.credit.oc b{color:#fff}
"""

P = '<span class="p">.</span>'
TAG = f'Type it or say it.<br><b>Typed sorts it{P}</b>'
WM = '<span class="wmk2">typed<span>.</span></span>'
SIZES = {}


def mark_svg(night=False, mono=None):
    s = MARK
    if night:
        s = s.replace('#1A242E', '#F8F9FA').replace('#CC4D3C', '#E0634F')
    if mono:
        s = s.replace('#1A242E', mono).replace('#CC4D3C', mono)
    return s


def tile(px, night=False):
    return f'<div class="tile" style="width:{px}px;height:{px}px">{mark_svg(night)}</div>'


def credit(left, top, size, cls=''):
    return (f'<div class="credit {cls}" style="left:{left}px;top:{top}px;font-size:{size}px">'
            f'by <img src="{GAMI}" alt=""><b>gamatek</b></div>')


def scaled(html, s):
    return f'<div style="position:absolute;left:0;top:0;transform-origin:0 0;transform:scale({s});z-index:8">{html}</div>'


def page(name, w, h, body, ground='indigo'):
    SIZES[name] = (w, h)
    (HERE / f'{name}.html').write_text(
        f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{CSS}'
        f'html,body,.f{{width:{w}px;height:{h}px}}</style></head>'
        f'<body><div class="f {ground}">{body}</div></body></html>'.replace('src="screens/', f'src="{SCREENS}/'), encoding='utf-8')


# Profile pictures, 1024 square. Facebook crops to a circle, so the mark sits
# in the middle. Fields from BRANDING.md: cream (flagship), coral, night.
for name, bg, svg in [('profile_cream', '#F8F9FA', mark_svg()),
                      ('profile_coral', '#CC4D3C', mark_svg(mono='#F8F9FA')),
                      ('profile_night', '#141A20', mark_svg(night=True))]:
    page(name, 1024, 1024, f'<div style="position:absolute;inset:0;background:{bg};display:grid;place-items:center">'
                           f'<div class="mk" style="width:600px;height:600px">{svg}</div></div>', 'plain')


# Cover, 1640x856. Desktop and phone crop it differently, so everything that
# matters sits in the middle band (y 130-720), clear of the bottom left where
# the profile picture can overlap on desktop.
def cover(ground):
    lock = (f'<div style="position:absolute;left:140px;top:196px;z-index:10">'
            f'<div style="display:flex;align-items:center;gap:30px">{tile(128, ground == "night")}'
            f'<div style="font-size:150px;margin-top:-20px">{WM}</div></div>'
            f'<div class="tag" style="font-size:54px;margin-top:28px">{TAG}</div></div>')
    shape = '<div class="blob" style="left:990px;top:-190px;width:1040px;height:1040px"></div>' if ground == 'indigo' else ''
    moment = scaled(M.say(615, 108, 440) + M.chips(679, 278), 1.38)
    return shape + lock + moment + credit(142, 566, 26)


page('cover', 1640, 856, cover('indigo'))
page('cover_night', 1640, 856, cover('night'), 'night')


# Launch post, 1080 square.
def post_square(ground):
    shape = '<div class="blob" style="left:330px;top:440px;width:900px;height:900px"></div>' if ground == 'indigo' else ''
    return (f'<div class="hl2" style="top:92px;font-size:84px">{TAG}</div>' + shape
            + scaled(M.say(150, 210, 440) + M.chips(196, 378), 1.5)
            + f'<div style="position:absolute;left:72px;bottom:72px;font-size:58px;z-index:10">{WM}</div>'
            + credit(700, 975, 24, 'oc' if ground == 'indigo' else ''))


page('post_launch', 1080, 1080, post_square('indigo'))
page('post_launch_night', 1080, 1080, post_square('night'), 'night')

# Tip post, 4:5 (takes more of the feed): one habit, one result.
say1 = (f'<div class="say" style="left:96px;top:205px;width:378px"><div class="top"><span class="mic"><span class="i">mic</span></span>'
        f'Listening…<span class="wave">{M.WAVE}</span></div><p>“Grab <span class="m">180</span>”</p></div>')
grab = M.card('', 'left:136px;top:400px;transform-origin:0 0;transform:scale(.62);z-index:9',
              'local_taxi', '#3CA06B', 'Grab', 'Transport · Today', 180)
page('post_tip', 1080, 1350,
     f'<div class="hl2" style="top:96px;font-size:92px">Say “Grab 180.”<br><b>It\'s logged{P}</b></div>'
     + '<div class="blob" style="left:-260px;top:760px;width:1600px;height:1600px"></div>'
     + scaled(say1 + '<div class="arrow" style="left:118px;top:338px">south</div>' + grab, 1.9)
     + f'<div style="position:absolute;left:72px;bottom:72px;font-size:58px;z-index:10;color:#fff">'
       f'<span class="wmk2" style="color:#fff">typed<span style="color:#1A242E">.</span></span></div>'
     + credit(700, 1243, 24, 'oc'))

# The credit on its own, for anywhere the page needs "by gamatek".
page('credit_paper', 900, 240, credit(90, 84, 58))
page('credit_night', 900, 240, credit(90, 84, 58), 'night')

exec(open(HERE / 'v2.py', encoding='utf-8').read())
exec(open(HERE / 'v3.py', encoding='utf-8').read())
exec(open(HERE / 'v4.py', encoding='utf-8').read())
(HERE / 'sizes.txt').write_text('\n'.join(f'{k} {w} {h}' for k, (w, h) in SIZES.items()), encoding='utf-8')
print('ok', len(SIZES))
