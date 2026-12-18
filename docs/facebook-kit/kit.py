"""Typed social kit (16 Dec). Data-driven: every post is a template + a ground +
its words, so a new post is a dict in POSTS, not new layout code.

Built from how GCash, GoTyme and Monzo build posts (research/ screenshots):
  * Fixed brand frame: logo in one spot every time, a footer row in one spot.
  * One heavy geometric sans, centred, two or three lines, sentence case.
  * A pill above the headline names the series or step ("Step 2", "Sagot").
  * Depth from light, not shapes: a lamp behind the hero, darker edges.
  * The hero is always the real app: phone bleeding off the bottom, a cropped
    phone window in a panel, or a cluster of UI cards.
  * One element always crosses a boundary: a lifted card over the phone edge,
    a letter badge over a panel edge, a sticker into the headline.
  * One series keeps one ground across all its slides.
  python -E kit.py              # writes out/*.html; render with shoot.js
"""
import sys
from pathlib import Path

HERE = Path(__file__).parent
REPO = Path('C:/Users/shahe/personal-projects/typed')
SS = REPO / 'docs' / 'store-screenshots'
sys.path.insert(0, str(SS))
from build_b import phone  # noqa: E402

SCREENS = (SS / 'screens').as_uri()
MARK = (REPO / 'design' / 'branding' / 'monogram.svg').read_text(encoding='utf-8')
OUT = HERE / 'kit_out'
OUT.mkdir(exist_ok=True)

FONTS = ('<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@400;600;700;800'
         '&family=DM+Sans:opsz,wght@9..40,400;9..40,500;9..40,600;9..40,700&family=Roboto:wght@400;500;700'
         '&family=JetBrains+Mono:wght@500;700&family=Changa:wght@800&family=Material+Icons+Round&display=block" rel="stylesheet">')

# ---- tokens ----
INK, CORAL, PAPER, CREAM, NIGHT_ACC = '#1A242E', '#CC4D3C', '#F3F1EC', '#FBF7F2', '#FF7A66'
G = {  # ground: background, text, accent, pill bg, pill text, sub opacity
    'coral': dict(bg=f'radial-gradient(75% 55% at 50% 62%,#DE6553 0%,#CC4D3C 55%,#B03F31 100%)', fg='#FFFFFF', ac=INK,
                  pill='#FFFFFF', pillt=CORAL, line='#ffffff2a', edge='#B44133'),
    'ink': dict(bg='radial-gradient(75% 55% at 50% 62%,#2C3946 0%,#1A242E 55%,#111820 100%)', fg='#F3F1EC', ac=NIGHT_ACC,
                pill=NIGHT_ACC, pillt='#1A242E', line='#ffffff1c', edge='#121921'),
    'paper': dict(bg=('radial-gradient(70% 50% at 50% 58%,#FFFFFFcc 0%,#FFFFFF00 70%),'
                      'linear-gradient(#1A242E0d 1.5px,transparent 1.5px),linear-gradient(90deg,#1A242E0d 1.5px,transparent 1.5px),#F3F1EC'),
                  bgsize='100% 100%,54px 54px,54px 54px,auto', fg=INK, ac=CORAL, pill=INK, pillt=PAPER, line='#1A242E1a', edge='#F3F1EC'),
}
W, H, M = 1080, 1350, 80

CSS = """
*{box-sizing:border-box;margin:0}
html,body{width:WPX;height:HPX;overflow:hidden}
.f{position:relative;width:WPX;height:HPX;overflow:hidden;font-family:"DM Sans",Roboto,sans-serif}
.i{font-family:"Material Icons Round";font-weight:normal;font-style:normal;line-height:1;display:inline-block;white-space:nowrap;font-feature-settings:'liga'}
.phone{position:absolute;width:750px;height:1666px;border-radius:92px;background:#08090a;padding:14px;box-shadow:0 60px 120px #0008,0 0 0 3px #ffffff22}
.scr{width:722px;height:1638px;border-radius:80px;overflow:hidden;position:relative}
.scr img{position:absolute;left:0;top:70px;width:722px;height:1535px}
.isl{position:absolute;top:18px;left:50%;width:182px;height:52px;margin-left:-91px;background:#000;border-radius:28px;z-index:9}
.sb{position:absolute;left:0;right:0;top:0;height:70px;display:flex;justify-content:space-between;align-items:center;padding:8px 56px 0;font:600 26px "DM Sans",sans-serif}
.sb .r{display:flex;gap:10px;align-items:center}.sb .r .i{font-size:30px}
/* frame */
.top{position:absolute;left:80px;right:80px;top:58px;display:flex;align-items:center;justify-content:space-between;z-index:50}
.wm{font:600 46px/1 Outfit,sans-serif;letter-spacing:-.01em}
.cnt{font:500 26px/1 "JetBrains Mono",monospace;opacity:.75}
.foot{position:absolute;left:80px;right:80px;bottom:50px;display:flex;align-items:center;justify-content:space-between;z-index:50}
.gm{font:800 32px/1 Changa,sans-serif;display:flex;align-items:center;height:58px}.gm small{font:500 20px/1 "DM Sans",sans-serif;margin-right:7px;vertical-align:3px}
.cta{font:700 26px/1 "DM Sans",sans-serif;height:58px;padding:0 24px;border-radius:999px;display:flex;gap:8px;align-items:center}
/* type */
.pill{position:absolute;left:0;right:0;display:flex;justify-content:center;z-index:40}
.pill span{font:700 32px/1 "DM Sans",sans-serif;padding:14px 30px;border-radius:999px}
.hl{position:absolute;left:70px;right:70px;text-align:center;z-index:40;font:700 1em/1.02 Outfit,sans-serif;letter-spacing:-.032em}
.hl .lt{font-weight:400}
.sub{position:absolute;left:110px;right:110px;text-align:center;z-index:40;font:500 36px/1.3 "DM Sans",sans-serif}
/* UI pieces */
.card{position:absolute;display:flex;align-items:center;gap:26px;background:#fff;color:#1A242E;border-radius:36px;padding:26px 36px 26px 26px;
      box-shadow:0 36px 70px #0004,0 0 0 2px #1A242E0d;z-index:30}
.card .k{width:88px;height:88px;border-radius:50%;display:grid;place-items:center;color:#fff;flex:none}.card .k .i{font-size:48px}
.card b{display:block;font:600 40px/1.15 "DM Sans",sans-serif;white-space:nowrap}
.card small{display:block;font:400 28px/1.3 "DM Sans",sans-serif;color:#6E7A85;white-space:nowrap}
.card .a{margin-left:auto;padding-left:30px;font:700 44px/1 "DM Sans",sans-serif;white-space:nowrap}
.voice{position:absolute;background:#1C1F22;color:#E8EAEC;border-radius:44px;padding:34px 44px 40px;box-shadow:0 40px 80px #0005,0 0 0 2px #ffffff12;z-index:30}
.voice .t{display:flex;align-items:center;gap:16px;font:500 26px/1 "DM Sans",sans-serif;color:#8A929A;margin-bottom:18px}
.voice .mic{width:48px;height:48px;border-radius:50%;background:#5B5BD6;display:grid;place-items:center;color:#fff}.voice .mic .i{font-size:30px}
.voice .wv{display:flex;gap:6px;align-items:center;margin-left:auto}.voice .wv i{display:block;width:6px;border-radius:3px;background:#8A8CF0}
.voice p{font:500 50px/1.28 "DM Sans",sans-serif;letter-spacing:-.01em}
.voice .m{background:#3CA06B33;color:#7FD3A3;border-radius:12px;padding:0 8px}
.voice .k2{background:#5B5BD640;color:#B5B6FF;border-radius:12px;padding:0 8px}
.panel{position:absolute;left:70px;right:70px;border-radius:52px;overflow:hidden;z-index:20}
.badge{position:absolute;width:104px;height:104px;border-radius:50%;display:grid;place-items:center;font:800 56px/1 Outfit,sans-serif;z-index:35;
       box-shadow:0 14px 30px #0003}
.row{position:absolute;left:150px;right:80px;height:150px;border-radius:40px;background:#fff;display:flex;align-items:center;padding:0 40px 0 90px;
     font:600 48px/1 Outfit,sans-serif;color:#1A242E;z-index:20;box-shadow:0 20px 44px #1A242E14}
.row small{font:400 30px/1 "DM Sans",sans-serif;color:#6E7A85;margin-left:auto}
.stk{position:absolute;width:150px;height:150px;border-radius:50%;display:grid;place-items:center;color:#fff;z-index:45;box-shadow:0 20px 40px #0003}
.stk .i{font-size:80px}
.rcpt{position:absolute;z-index:30;background:#FBFAF6;color:#1A242E;font:500 34px/1.65 "JetBrains Mono",monospace;padding:52px 60px 44px;box-shadow:0 50px 90px #0006}
.rcpt:after{content:"";position:absolute;left:0;right:0;bottom:-24px;height:24px;
  background:linear-gradient(-45deg,transparent 16px,#FBFAF6 0) 0 0/32px 24px,linear-gradient(45deg,transparent 16px,#FBFAF6 0) 0 0/32px 24px}
.rcpt .c{text-align:center}.rcpt .ln{display:flex;justify-content:space-between}.rcpt .hr{border-top:3px dashed #1A242E55;margin:14px 0}
.ring{position:absolute;border-radius:50%;border:9px solid #CC4D3C;box-shadow:0 0 0 18px #CC4D3C33;z-index:35}
.tile{position:absolute;border-radius:24%;background:#F8F9FA;display:grid;place-items:center;box-shadow:0 30px 60px #0004;z-index:30}
.tile svg{width:70%;height:70%}
"""

ICON = {'food': ('restaurant', '#D98A3C'), 'grab': ('local_taxi', '#3CA06B'), 'load': ('smartphone', '#3CA06B'),
        'task': ('event', '#5B5BD6'), 'coffee': ('local_cafe', '#9A6B4F'), 'shop': ('shopping_bag', '#D98A3C'), 'bills': ('receipt_long', '#3CA06B'), 'power': ('bolt', '#D9A23C')}


def esc(s):
    return s


def punct(text, ac):
    """The brand signature: only the closing . or ? takes the accent."""
    if text and text[-1] in '.?!':
        return f'{text[:-1]}<span style="color:{ac}">{text[-1]}</span>'
    return text


# ---- frame ----
def frame(g, counter='', cta='Sabihin mo kay Typed', foot=True, fade_h=300):
    t = G[g]
    top = (f'<div class="top" style="color:{t["fg"]}"><span class="wm">typed<span style="color:{t["ac"]}">.</span></span>'
           f'<span class="cnt">{counter}</span></div>')
    if not foot:
        return top
    ctab = '#FFFFFF' if g != 'paper' else INK
    ctat = CORAL if g == 'coral' else (INK if g == 'ink' else PAPER)
    fade = f'<div style="position:absolute;left:0;right:0;bottom:0;height:{fade_h}px;z-index:44;background:linear-gradient({t["edge"]}00 0%,{t["edge"]}e6 55%,{t["edge"]} 78%)"></div>'
    return top + fade + (f'<div class="foot" style="color:{t["fg"]}"><span class="gm" style="opacity:.8">gamatek</span>'
                  f'<span class="cta" style="background:{ctab};color:{ctat}">{cta}<span class="i" style="font-size:30px">arrow_forward</span></span></div>')


def pill(g, text, top=170):
    t = G[g]
    return f'<div class="pill" style="top:{top}px"><span style="background:{t["pill"]};color:{t["pillt"]}">{text}</span></div>'


def hl(g, lines, top, px=96):
    t = G[g]
    px = min(px, int(930 / (0.5 * max(len(l) for l in lines))))
    html = '<br>'.join(punct(l, t['ac']) if i == len(lines) - 1 else l for i, l in enumerate(lines))
    return f'<div class="hl" style="top:{top}px;font-size:{px}px;color:{t["fg"]}">{html}</div>'


def sub(g, text, top):
    return f'<div class="sub" style="top:{top}px;color:{G[g]["fg"]};opacity:.85">{text}</div>'


# ---- heroes ----
def card(kind, title, meta, amt='', x=0, y=0, w=None, s=1.0, rot=0):
    ic, col = ICON[kind]
    width = f'width:{w}px;' if w else ''
    return (f'<div class="card" style="left:{x}px;top:{y}px;{width}transform-origin:0 0;transform:rotate({rot}deg) scale({s})">'
            f'<span class="k" style="background:{col}"><span class="i">{ic}</span></span><span><b>{title}</b><small>{meta}</small></span>'
            f'<span class="a">{amt}</span></div>')


def voice(html, x, y, w, s=1.0):
    wv = ''.join(f'<i style="height:{h}px"></i>' for h in (10, 22, 32, 16, 28, 12, 24, 10))
    return (f'<div class="voice" style="left:{x}px;top:{y}px;width:{w}px;transform-origin:0 0;transform:scale({s})">'
            f'<div class="t"><span class="mic"><span class="i">mic</span></span>Nakikinig…<span class="wv">{wv}</span></div><p>{html}</p></div>')


def phone_bleed(screen, top, s=.78, x=None):
    pw = 750 * s
    left = (W - pw) / 2 if x is None else x
    return phone(screen, left, top, tf=f'transform-origin:0 0;transform:scale({s})', z=10)


def window(g, screen, y, h, focus, s=.92, letter=None, on=False):
    global LASTWIN
    LASTWIN = (y, focus, s)
    """GoTyme's cropped phone: a panel showing only the part of the screen that matters."""
    t = G[g]
    pbg = '#ffffff' if g == 'paper' else '#ffffff1a'
    pw = 750 * s
    inner = phone(screen, (W - 140 - pw) / 2, -focus * s, tf=f'transform-origin:0 0;transform:scale({s})', z=1)
    out = f'<div class="panel" style="top:{y}px;height:{h}px;background:{pbg};box-shadow:{"0 0 0 6px " + t["ac"] if on else "0 20px 44px #1A242E14"}">{inner}</div>'
    if letter:
        bb, bt = (t['ac'], '#fff') if on or g != 'paper' else (INK, PAPER)
        out += f'<div class="badge" style="left:36px;top:{y + h / 2 - 52}px;background:{bb};color:{bt}">{letter}</div>'
    return out


def rows(g, items, y, gap=180):
    t = G[g]
    out = ''
    for k, (letter, text, small) in enumerate(items):
        yy = y + k * gap
        out += (f'<div class="row" style="top:{yy}px">{text}<small>{small}</small></div>'
                f'<div class="badge" style="left:96px;top:{yy + 23}px;background:{t["pill"]};color:{t["pillt"]}">{letter}</div>')
    return out


def receipt(lines, total, x, y, w, rot=-2, title='RESIBO', subt='3 araw pagkatapos ng sweldo', foot='petsa de peligro na po'):
    body = ''.join(f'<div class="ln"><span>{a}</span><span>{b}</span></div>' for a, b in lines)
    return (f'<div class="rcpt" style="left:{x}px;top:{y}px;width:{w}px;transform:rotate({rot}deg)">'
            f'<div class="c" style="font-weight:700;letter-spacing:.08em">{title}</div><div class="c" style="opacity:.6;font-size:.75em">{subt}</div>'
            f'<div class="hr"></div>{body}<div class="hr"></div><div class="ln" style="font-weight:700;font-size:1.12em"><span>TOTAL</span><span>{total}</span></div>'
            f'<div class="c" style="opacity:.6;font-size:.75em;margin-top:10px">{foot}</div></div>')


def sticker(kind, x, y, rot=0, size=150):
    ic, col = ICON[kind]
    return f'<div class="stk" style="left:{x}px;top:{y}px;width:{size}px;height:{size}px;background:{col};transform:rotate({rot}deg)"><span class="i" style="font-size:{size * .53:.0f}px">{ic}</span></div>'


# ---- templates (each returns body html) ----
def T_hook(p):
    g = p['g']
    b = frame(g, p.get('n', '')) + pill(g, p['pill']) + hl(g, p['hl'], 270, p.get('px', 96))
    if p.get('sub'):
        b += sub(g, p['sub'], 270 + len(p['hl']) * p.get('px', 96) + 30)
    return b + p['hero']


def T_step(p):
    g = p['g']
    return frame(g, p.get('n', '')) + pill(g, p['pill']) + hl(g, p['hl'], 270, 92) + phone_bleed(p['screen'], 520) + p.get('lift', '')


def T_choice(p):
    g = p['g']
    return frame(g, p.get('n', '')) + pill(g, p['pill']) + hl(g, p['hl'], 270, 96) + p['body']


def T_statement(p):
    g = p['g']
    return frame(g, p.get('n', ''), cta=p.get('cta', 'Link sa bio')) + hl(g, p['hl'], p.get('top', 360), p.get('px', 150)) + sub(g, p['sub'], p.get('subtop', 900)) + p.get('stickers', '')


def T_end(p):
    g = p['g']
    t = G[g]
    return (frame(g, p.get('n', ''), foot=False)
            + f'<div class="tile" style="left:{(W - 240) / 2}px;top:300px;width:240px;height:240px">{MARK}</div>'
            + f'<div class="hl" style="top:600px;font-size:150px;color:{t["fg"]};font-weight:600;letter-spacing:-.01em">typed<span style="color:{t["ac"]}">.</span></div>'
            + hl(g, p['hl'], 800, 64)
            + f'<div class="pill" style="top:1020px"><span style="background:{t["pill"]};color:{t["pillt"]};font-size:36px;padding:22px 40px">{p["cta"]}</span></div>'
            + f'<div style="position:absolute;left:0;right:0;top:1230px;text-align:center;color:{t["fg"]};opacity:.75"><span class="gm" style="display:inline-flex">gamatek</span></div>')


TPL = {'hook': T_hook, 'step': T_step, 'choice': T_choice, 'statement': T_statement, 'end': T_end}

SAY = 'Grab <span class="m">180</span>, lunch <span class="m">250</span>, <span class="k2">call Ate Joy bukas</span>'
POSTS = {}
# --- Series: Hulaan mo (quiz) · paper, like GoTyme ---
POSTS['quiz_1'] = dict(t='hook', g='paper', n='1/3', pill='Hulaan mo', hl=['Isang sabi lang.', 'Ilan ang na-log?'],
                       hero=voice(f'“{SAY}”', 100, 560, 880) + ''.join(
                           f'<div style="position:absolute;left:100px;right:100px;top:{870 + k * 118}px;height:96px;border:4px dashed #1A242E40;border-radius:30px;z-index:20;'
                           f'display:flex;align-items:center;padding-left:40px;font:700 44px Outfit;color:#1A242E55">?</div>' for k in range(3)))
POSTS['quiz_2'] = dict(t='choice', g='paper', n='2/3', pill='I-comment ang sagot', hl=['A, B o C?'],
                       body=rows('paper', [('A', '1 entry', 'Isang gastos'), ('B', '2 entries', 'Grab at lunch'), ('C', '3 entries', '2 gastos, 1 task')], 480, 210))
POSTS['quiz_3'] = dict(t='step', g='paper', n='3/3', pill='Sagot: C', hl=['Tatlo.', '2 gastos, 1 task.'], screen='f1_listening_tasks',
                       lift=card('task', 'Call Ate Joy', 'Task · Bukas', '', 110, 860, 860)
                       + card('grab', 'Grab', 'Transport · Today', '₱180', 110, 1012, 860))
# --- Series: Paano (how-to) · coral, like GCash ---
POSTS['how_1'] = dict(t='choice', g='coral', n='1/3', pill='Step 1', hl=['Pindutin ang mic.'],
                      body=window('coral', 'home_609pm', 440, 700, 880, s=.95)
                      + '<div class="ring" style="left:RINGXpx;top:RINGYpx;width:140px;height:140px"></div>')
POSTS['how_2'] = dict(t='step', g='coral', n='2/3', pill='Step 2', hl=['Sabihin mo lang.', 'Taglish okay.'], screen='f1_listening_tasks',
                      lift=voice(f'“{SAY}”', 70, 880, 940))
POSTS['how_3'] = dict(t='step', g='coral', n='3/3', pill='Step 3', hl=['Ayos na.', 'Hiwalay na lahat.'], screen='f5_logged',
                      lift=card('grab', 'Grab', 'Transport · Today', '₱180', 110, 860, 860) + card('task', 'Call Ate Joy', 'Task · Bukas', '', 110, 1012, 860))
POSTS['how_end'] = dict(t='end', g='coral', hl=['Type it or say it.', 'Typed sorts it.'], cta='I-download · Link sa bio')
# --- Single: Petsa de peligro (relatable) · ink ---
POSTS['relate'] = dict(t='hook', g='ink', pill='Petsa de peligro', hl=['Sweldo: ₱15,000.', 'Day 3:'], px=100,
                       hero=receipt([('Grab', '₱180'), ('Kape', '₱140'), ('Lunch', '₱250'), ('Shopee', '₱1,299'), ('Load', '₱50'), ('Milk tea', '₱120')],
                                    '₱2,039', 190, 520, 700))
# --- Single: big statement · coral, like Monzo ---
POSTS['statement'] = dict(t='statement', g='coral', hl=['Taglish', 'okay lang.'], px=176, top=330,
                          sub='Sabihin mo ang gastos mo kung paano mo talaga sinasabi. Si Typed na ang mag-aayos.', subtop=760,
                          stickers=sticker('food', 820, 230, 12))
# --- Series: Bago (feature) · ink, Monzo cluster ---
POSTS['feature'] = dict(t='hook', g='ink', pill='Bago sa Typed', hl=['Tagalog na', 'ang mga petsa.'],
                        sub='“Bukas”, “sa Lunes”, “mamayang gabi”.',
                        hero=card('task', 'Call Ate Joy', 'Bukas · 4:00 PM', '', 110, 660, 860)
                        + card('task', 'Bayaran ang Meralco', 'Sa Lunes', '', 170, 830, 800, rot=-3)
                        + card('task', 'Kunin si Mia', 'Mamayang gabi · 8:00 PM', '', 110, 1010, 860, rot=2))

for name, p in POSTS.items():
    body = TPL[p['t']](p)
    if 'RINGX' in body:
        y, focus, sc = LASTWIN
        pw = 750 * sc
        fx = 14 + 0.885 * 722; fy = 14 + 70 + 0.935 * 1535
        cx = 70 + (W - 140 - pw) / 2 + fx * sc; cy = y + (fy - focus) * sc
        body = body.replace('RINGX', f'{cx - 70:.0f}').replace('RINGY', f'{cy - 70:.0f}')
    g = G[p['g']]
    bgs = f'background:{g["bg"]};' + (f'background-size:{g["bgsize"]};' if 'bgsize' in g else '')
    html = (f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{CSS.replace("WPX", f"{W}px").replace("HPX", f"{H}px")}</style></head>'
            f'<body><div class="f" style="{bgs}">{body}</div></body></html>').replace('src="screens/', f'src="{SCREENS}/')
    (OUT / f'{name}.html').write_text(html, encoding='utf-8')
print('ok', len(POSTS))

# ---- cover, 1640 x 856: brand top-left (the profile picture covers the bottom-left on desktop) ----
def cover(g):
    t = G[g]
    body = (f'<div style="position:absolute;left:110px;top:70px;z-index:50;color:{t["fg"]}"><span class="wm" style="font-size:58px">typed<span style="color:{t["ac"]}">.</span></span>'
            f'<span class="gm" style="margin-left:24px;opacity:.75"><small>a</small>gamatek</span></div>'
            + f'<div class="hl" style="left:106px;right:auto;text-align:left;top:200px;font-size:132px;color:{t["fg"]}">Type it<br><span class="lt">or say it</span><span style="color:{t["ac"]}">.</span></div>'
            + f'<div class="sub" style="left:112px;right:auto;text-align:left;top:500px;width:640px;color:{t["fg"]}">Typed sorts your notes, tasks and money. Taglish okay.</div>'
            + phone('f1_listening_tasks', 1040, 80, tf='transform-origin:0 0;transform:rotate(6deg) scale(.66)', z=10)
            + voice(f'“{SAY}”', 820, 470, 700, .9))
    bgs = f'background:{t["bg"]};' + (f'background-size:{t["bgsize"]};' if 'bgsize' in t else '')
    css = CSS.replace('WPX', '1640px').replace('HPX', '856px')
    (OUT / f'cover_{g}.html').write_text(f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{css}</style></head>'
                                       f'<body><div class="f" style="{bgs}">{body}</div></body></html>'.replace('src="screens/', f'src="{SCREENS}/'), encoding='utf-8')


for g in ('coral', 'ink', 'paper'):
    cover(g)


# Photo cover (2026-12-15): the real S23 in hand on coral, a real light-mode voice sheet.
def cover_photo():
    t = G['coral']
    img = (PHOTOS / 'cover_coral_c.png').as_uri()
    body = (f'<div style="position:absolute;inset:0;background:url({img}) 50% 50%/cover"></div>'
            f'<div style="position:absolute;left:110px;top:70px;z-index:50;color:#fff"><span class="wm" style="font-size:58px">typed<span style="color:{t["ac"]}">.</span></span>'
            f'<span class="gm" style="margin-left:24px;opacity:.8"><small>a</small>gamatek</span></div>'
            + f'<div class="hl" style="left:106px;right:auto;text-align:left;top:200px;font-size:132px;color:#fff">Type it<br><span class="lt">or say it</span><span style="color:{t["ac"]}">.</span></div>'
            + '<div class="sub" style="left:112px;right:auto;text-align:left;top:500px;width:640px;color:#fff">Typed sorts your notes, tasks and money. Taglish okay.</div>')
    css = CSS.replace('WPX', '1640px').replace('HPX', '856px')
    (OUT / 'cover_photo.html').write_text(f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{css}</style></head>'
                                          f'<body><div class="f">{body}</div></body></html>', encoding='utf-8')



# ---- photo template (GoTyme promo / GCash hook): a real photo, full bleed ----
PHOTOS = (HERE.parent.parent / 'personal-projects/typed/docs/facebook-kit/photos') if False else REPO / 'docs' / 'facebook-kit' / 'photos'


def T_photo(p):
    t = G['ink']
    img = (PHOTOS / p['photo']).as_uri()
    shade = p.get('shade') or ('<div style="position:absolute;inset:0;z-index:2;background:'
             'linear-gradient(#0a0e12e0 0%,#0a0e12a0 22%,#0a0e1200 36%,#0a0e1200 72%,#0a0e12cc 100%)"></div>')
    b = (f'<div style="position:absolute;inset:0;z-index:1;background:url({img}) ' + p.get('bg', 'center/cover') + '"></div>' + shade
         + frame(p['g'], p.get('n', ''), fade_h=p.get('fade', 300)).replace(G[p['g']]['edge'], p.get('edge', '#0a0e12')) + hl(p['g'], p['hl'], p.get('top', 150), p.get('px', 100)))
    return b + p.get('lift', '')



def liftimg(src, x, y, w, rot=0):
    """A real UI panel cropped from a screen render, raised over the photo."""
    uri = (PHOTOS / src).as_uri()
    return (f'<div style="position:absolute;z-index:6;left:{x}px;top:{y}px;width:{w}px;transform:rotate({rot}deg);'
            f'border-radius:26px;overflow:hidden;box-shadow:0 30px 60px #000a,0 0 0 2px #ffffff18">'
            f'<img src="{uri}" style="display:block;width:100%"></div>')


def pillx(icon, text, x, y, rot=0):
    return (f'<div style="position:absolute;z-index:6;left:{x}px;top:{y}px;transform:rotate({rot}deg);display:flex;align-items:center;gap:14px;'
            f'background:#fff;color:#1A242E;border-radius:999px;padding:18px 32px 18px 24px;font:600 32px DM Sans,sans-serif;white-space:nowrap;'
            f'box-shadow:0 24px 50px #0007"><span class="i" style="font-size:38px;color:#5B5BD6">{icon}</span>{text}</div>')



def stack(items, top, gap=16):
    """Chips in one centred column on the phone's axis, so neither half gets heavy."""
    return (f'<div style="position:absolute;z-index:7;left:0;right:0;top:{top}px;display:flex;flex-direction:column;'
            f'align-items:center;gap:{gap}px">' + ''.join(items) + '</div>')


def cardz(kind, title, meta, amt='', rot=0, z=.78, w=600):
    ic, col = ICON[kind]
    return (f'<div class="card" style="position:relative;zoom:{z};width:{w}px;transform:rotate({rot}deg)">'
            f'<span class="k" style="background:{col}"><span class="i">{ic}</span></span><span><b>{title}</b><small>{meta}</small></span>'
            f'<span class="a">{amt}</span></div>')


def pillz(icon, text, rot=0):
    return pillx(icon, text, 0, 0, rot).replace('position:absolute;z-index:6;left:0px;top:0px;', 'position:relative;')


TPL['photo'] = T_photo
POSTS_PHOTO = {
    'photo_payday': dict(t='photo', g='ink', pill='Petsa de peligro', photo='payday_s23_ledger.png', hl=['Saan napunta', 'ang sweldo ko?'],
                         lift=card('food', 'Dinner with the barkada', 'Food · Dec 7', '₱1,235', 250, 905, None, s=.82, rot=-3)),
    'photo_jeepney': dict(t='photo', g='ink', photo='jeepney_c.png', hl=['Sa jeep pa lang,', 'bayad na ang Meralco.'],
                          lift=card('power', 'Meralco', 'Kuryente · Today', '₱2,450', 90, 860, None, s=.82, rot=-3)),
    'photo_carinderia': dict(t='photo', g='ink', photo='carinderia_cx.png', hl=['Lunch ₱270?', 'Sabihin mo lang.'], bg='50% 0/100% auto', fade=170),
    'photo_milktea': dict(t='photo', g='ink', photo='milktea_c.png', hl=['Pang-ilang milk tea', 'mo na this week?'],
                          lift=card('coffee', 'Milk tea', 'Food · Today', '₱120', 90, 960, None, s=.82, rot=-3)),
    'photo_product': dict(t='photo', g='coral', photo='product_c.png', hl=['Type it or say it.'], px=96, top=170, edge='#A63B2E',
                          shade='<div style="position:absolute;inset:0;z-index:2;background:linear-gradient(#00000026 0%,#0000 30%)"></div>',
                          lift=card('task', 'Call Ate Joy', 'Task · Bukas 4:00 PM', '', 470, 810, None, s=.82, rot=3)),
    'photo_wfh': dict(t='photo', g='ink', photo='wfh_c.png', bg='50% 100%/116% auto', hl=['Lahat ng gagawin,', 'sinabi mo lang.'],
                      lift=card('task', 'Pay Meralco', 'Task · Bukas', '', 90, 875, None, s=.82, rot=-3)),
    'photo_voice': dict(t='photo', g='ink', photo='mrt_c.png', hl=['Isang sabi,', 'tapos na ang listahan.'],
                        lift=liftimg('lift_voice.png', 200, 500, 680, -1.5)
                        + stack([cardz('task', 'Call Ate Joy', 'Task · Bukas 4:00 PM', '', -2, .72),
                                 cardz('grab', 'Grab', 'Transport · Today', '₱180', 1.5, .72),
                                 cardz('food', 'Lunch', 'Food · Today', '₱250', -1, .72)], 755, 10)),
    'photo_offline': dict(t='photo', g='ink', photo='airplane_c.png', bg='50% 100%/125% auto', hl=['Naka-airplane mode?', 'Gumagana pa rin.'],
                          lift=liftimg('lift_offline.png', 200, 625, 680, -1.5)
                          + stack([pillz('airplanemode_active', 'Works in airplane mode', 1.5)], 860)),
    'photo_private': dict(t='photo', g='ink', photo='bedroom_c.png', bg='50% 56.5%/125% auto', hl=['Boses mo,', 'sa phone mo lang.'],
                          lift=liftimg('lift_private.png', 200, 585, 680, -1.5)
                          + stack([pillz('lock', 'Transcribed on this phone', 1.5), pillz('person_off', 'No account', -1)], 905, 18)),
}
# Light-mode screens (2026-12-15).
# The user chose light on these three (bright scenes); the dark ones stay as _dark.
for _k, _ph in [('photo_carinderia', 'carinderia_lt_cx.png'), ('photo_wfh', 'wfh_lt_c.png'), ('photo_product', 'product_lt_c.png')]:
    POSTS_PHOTO[_k + '_dark'] = dict(POSTS_PHOTO[_k])
    POSTS_PHOTO[_k]['photo'] = _ph
for name, p in POSTS_PHOTO.items():
    body = TPL[p['t']](p)
    html = (f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{CSS.replace("WPX", f"{W}px").replace("HPX", f"{H}px")}</style></head>'
            f'<body><div class="f" style="background:#111">{body}</div></body></html>')
    (OUT / f'{name}.html').write_text(html, encoding='utf-8')

cover_photo()

# Street cover (2026-12-15), after the brands' real covers (GCash, GoTyme, Monzo): a real
# moment, one big line, everything inside Facebook's desktop band (y 116-740 of 856).
def cover_street():
    ac = G['ink']['ac']
    img = (PHOTOS / 'cover_street.jpg').as_uri()
    body = (f'<div style="position:absolute;inset:0;background:url({img}) 50% 40%/cover"></div>'
            '<div style="position:absolute;inset:0;background:linear-gradient(#0000004d 0%,#00000014 34%,#0000 50%)"></div>'
            f'<div style="position:absolute;left:0;right:0;top:190px;text-align:center;font:700 128px/1 Outfit,sans-serif;'
            f'letter-spacing:-.035em;color:#fff;text-shadow:0 4px 40px #0005">Type it or say it<span style="color:{ac}">.</span></div>')
    css = CSS.replace('WPX', '1640px').replace('HPX', '856px')
    (OUT / 'cover_street.html').write_text(f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{css}</style></head>'
                                           f'<body><div class="f">{body}</div></body></html>', encoding='utf-8')


cover_street()

# Cover options (2026-12-16): same formula, different moments and lines.
def cover_scene(name, photo, line, pos='50% 40%', top=190, size=128, shade=.30):
    ac = G['ink']['ac']
    img = (PHOTOS / photo).as_uri()
    *words, last = line
    body = (f'<div style="position:absolute;inset:0;background:url({img}) {pos}/cover"></div>'
            f'<div style="position:absolute;inset:0;background:linear-gradient(rgba(0,0,0,{shade}) 0%,rgba(0,0,0,{shade*.45:.3f}) 36%,#0000 54%)"></div>'
            f'<div style="position:absolute;left:0;right:0;top:{top}px;text-align:center;font:700 {size}px/1 Outfit,sans-serif;'
            f'letter-spacing:-.035em;color:#fff;text-shadow:0 4px 40px #0006">{line[:-1]}<span style="color:{ac}">{line[-1]}</span></div>')
    css = CSS.replace('WPX', '1640px').replace('HPX', '856px')
    (OUT / f'{name}.html').write_text(f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{css}</style></head>'
                                      f'<body><div class="f">{body}</div></body></html>', encoding='utf-8')


COVERS = {  # name: (photo, line, background position, top, size, shade)
    'cover_opt_street': ('cover_street.jpg', 'Type it or say it.', '50% 40%', 190, 128, .30),
    'cover_opt_jeepney': ('cover_jeepney.jpg', 'Sabihin mo lang.', '50% 0%', 150, 116, .38),
    'cover_opt_carinderia': ('cover_carinderia.jpg', 'Isang sabi, tapos na.', '50% 35%', 190, 120, .42),
    'cover_opt_nightmarket': ('cover_nightmarket.jpg', 'Saan napunta ang sweldo?', '50% 40%', 190, 112, .30),
}
for _n, (_ph, _ln, _pos, _top, _sz, _sh) in COVERS.items():
    cover_scene(_n, _ph, _ln, _pos, top=_top, size=_sz, shade=_sh)

# Cover LAYOUTS (2026-12-16): one photo (jeepney), five arrangements after the brands' covers.
PAPER_C, INK_C, CORAL_C = '#F3F1EC', '#1A242E', '#CC4D3C'
def _cov(name, body, bg='#111'):
    css = CSS.replace('WPX', '1640px').replace('HPX', '856px')
    (OUT / f'{name}.html').write_text(f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{css}</style></head>'
                                      f'<body><div class="f" style="background:{bg}">{body}</div></body></html>', encoding='utf-8')

def _uri(f):
    return (PHOTOS / f).as_uri()

def _hl(text, size, color='#fff', ac=None, align='center', extra=''):
    ac = ac or G['ink']['ac']
    return (f'<div style="font:700 {size}px/.98 Outfit,sans-serif;letter-spacing:-.035em;color:{color};text-align:{align};{extra}">'
            f'{text[:-1]}<span style="color:{ac}">{text[-1]}</span></div>')

def _lift(f, w, rot=0, extra=''):
    return (f'<div style="width:{w}px;transform:rotate({rot}deg);border-radius:28px;overflow:hidden;'
            f'box-shadow:0 30px 70px #0008,0 0 0 2px #ffffff22;{extra}"><img src="{_uri(f)}" style="display:block;width:100%"></div>')

def _wm(color='#fff', size=46, ac=None):
    ac = ac or G['ink']['ac']
    return f'<span class="wm" style="font-size:{size}px;color:{color}">typed<span style="color:{ac}">.</span></span>'

def _cta(bg='#fff', fg=INK_C):
    return (f'<span class="cta" style="background:{bg};color:{fg};position:static;display:inline-flex">Sabihin mo kay Typed'
            f'<span class="i" style="font-size:30px">arrow_forward</span></span>')

PH = 'cover_jeepney.jpg'
PHOTO = f'<div style="position:absolute;inset:0;background:url({_uri(PH)}) 50% 0%/cover"></div>'

# 1. Monzo: one huge line over the photo.
_cov('cover_lay1', PHOTO
     + '<div style="position:absolute;inset:0;background:linear-gradient(#00000061,#0000 50%)"></div>'
     + f'<div style="position:absolute;left:0;right:0;top:150px">{_hl("Sabihin mo lang.", 116)}</div>')

# 2. GCash: a text block on one side (wordmark, two-line line, CTA), the moment on the other.
_cov('cover_lay2', PHOTO
     + '<div style="position:absolute;inset:0;background:linear-gradient(270deg,#000000c0 0%,#0000008a 30%,#0000 55%)"></div>'
     + '<div style="position:absolute;right:120px;top:150px;width:620px;display:grid;gap:26px;justify-items:end">'
     + _wm() + _hl('Type it or<br>say it.', 118, align='right')
     + _cta() + '</div>')

# 3. GoTyme: the photo in a rounded panel, a paper strip underneath with the brand, proof points and CTA.
_cov('cover_lay3', f'<div style="position:absolute;left:0;right:0;top:0;height:612px;border-radius:0 0 48px 48px;overflow:hidden">'
     + f'<div style="position:absolute;inset:0;background:url({_uri(PH)}) 50% 10%/cover"></div>'
     + '<div style="position:absolute;inset:0;background:linear-gradient(90deg,#000000a8 0%,#0000005c 32%,#0000 52%)"></div>'
     + f'<div style="position:absolute;left:120px;top:170px">{_hl("Sabihin mo<br>lang.", 112, align="left")}</div></div>'
     + '<div style="position:absolute;left:120px;right:120px;top:612px;height:128px;display:flex;align-items:center;justify-content:space-between;color:'+INK_C+'">'
     + _wm(INK_C, 44, CORAL_C)
     + '<span style="font:500 24px/1.3 DM Sans,sans-serif;color:#5F6B76">Transcribed on this phone · Works in airplane mode · No account</span>'
     + _cta(INK_C, '#fff') + '</div>', bg=PAPER_C)

# 4. Photo + the real app: the line on one side, the real voice sheet lifted beside the woman.
_cov('cover_lay4', PHOTO
     + '<div style="position:absolute;inset:0;background:linear-gradient(270deg,#000000b0 0%,#00000066 38%,#0000 60%)"></div>'
     + f'<div style="position:absolute;left:700px;top:150px;width:520px">{_hl("Isang sabi,<br>tapos na.", 100, align="left")}</div>'
     + '<div style="position:absolute;left:1180px;top:150px">' + _lift('lift_sheet_lt.png', 360, 2.5) + '</div>')

# 5. Split: paper on the left with the words, the photo on the right, the real sheet crossing the seam.
_cov('cover_lay5', '<div style="position:absolute;inset:0;background:'+PAPER_C+';background-image:linear-gradient(#1A242E0d 1.5px,transparent 1.5px),linear-gradient(90deg,#1A242E0d 1.5px,transparent 1.5px);background-size:44px 44px"></div>'
     + f'<div style="position:absolute;left:760px;top:0;right:0;bottom:0;border-radius:56px 0 0 56px;overflow:hidden;background:url({_uri(PH)}) 30% 0%/cover"></div>'
     + '<div style="position:absolute;left:120px;top:150px;width:560px;display:grid;gap:24px">'
     + _wm(INK_C, 46, CORAL_C) + _hl('Type it or<br>say it.', 112, INK_C, CORAL_C, 'left')
     + '<div style="font:500 28px/1.35 DM Sans,sans-serif;color:#5F6B76">Sabihin mo lang. Typed sorts your notes, tasks and gastos.</div></div>'
     + '<div style="position:absolute;left:600px;top:548px">' + _lift('lift_said_lt.png', 450, -2) + '</div>', bg=PAPER_C)

# Layout 3 (GoTyme frame) on the street photo, with tagline options (2026-12-16).
def lay3(name, photo, line, pos='50% 30%', size=104, top=150):
    _cov(name, f'<div style="position:absolute;left:0;right:0;top:0;height:612px;border-radius:0 0 48px 48px;overflow:hidden">'
         + f'<div style="position:absolute;inset:0;background:url({_uri(photo)}) {pos}/cover"></div>'
         + '<div style="position:absolute;inset:0;background:linear-gradient(90deg,#000000b0 0%,#00000066 30%,#0000 50%)"></div>'
         + f'<div style="position:absolute;left:120px;top:{top}px">{_hl(line, size, align="left")}</div></div>'
         + '<div style="position:absolute;left:120px;right:120px;top:612px;height:128px;display:flex;align-items:center;justify-content:space-between;color:'+INK_C+'">'
         + _wm(INK_C, 44, CORAL_C)
         + '<span style="font:500 24px/1.3 DM Sans,sans-serif;color:#5F6B76">Transcribed on this phone · Works in airplane mode · No account</span>'
         + _cta(INK_C, '#fff') + '</div>', bg=PAPER_C)

TAGLINES = [
    ('t1', 'Type it<br>or say it.'),
    ('t2', 'Sabihin mo<br>lang.'),
    ('t3', 'Isang sabi,<br>tapos na.'),
    ('t4', 'Sabihin mo,<br>si Typed na bahala.'),
    ('t5', 'Say it once.<br>Typed sorts it.'),
    ('t6', 'Gastos, gawain,<br>sabihin mo lang.'),
]
for _k, _t in TAGLINES:
    lay3(f'cover_tag_{_k}', 'cover_street.jpg', _t, pos='50% 14%', top=132, size=96 if len(_t) > 26 else 104)

# Final cover direction (2026-12-16): layout 3 frame, photo A, ONE big line, Download now + platform logos.
FA = '<link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.5.1/css/all.min.css">'
def cover_final(name='cover_final', line='Say it once, Typed sorts it.', size=100, top=150, pos='50% 14%'):
    cta = (f'<span style="display:inline-flex;align-items:center;gap:18px;background:{INK_C};color:#fff;border-radius:999px;'
           f'padding:18px 30px 18px 34px;font:600 30px/1 DM Sans,sans-serif">Download now'
           f'<span style="display:inline-flex;align-items:center;gap:12px;padding-left:18px;border-left:1.5px solid #ffffff40;height:34px">'
           f'<span style="width:34px;height:34px;display:grid;place-items:center;font-size:31px;line-height:1"><i class="fa-brands fa-apple" style="display:block;transform:translateY(-1px)"></i></span>'
           f'<span style="width:38px;height:34px;display:grid;place-items:center;font-size:33px;line-height:1"><i class="fa-brands fa-android" style="display:block;color:#3DDC84;transform:translateY(1px)"></i></span></span></span>')
    body = (f'<div style="position:absolute;left:0;right:0;top:0;height:540px;border-radius:0 0 20px 20px;overflow:hidden">'
            f'<div style="position:absolute;inset:0;background:url({_uri("cover_street.jpg")}) {pos}/cover"></div>'
            '<div style="position:absolute;inset:0;background:linear-gradient(#00000070 0%,#00000030 34%,#0000 55%)"></div>'
            f'<div style="position:absolute;left:0;right:0;top:{top}px;white-space:nowrap">{_hl(line, size)}</div></div>'
            + '<div style="position:absolute;left:0;right:0;top:548px;height:128px;display:flex;align-items:center;justify-content:center;gap:52px">'
            + _wm(INK_C, 44, CORAL_C)
            + '<span style="width:1.5px;height:44px;background:#1A242E26"></span>'
            + '<span style="font:500 24px/1.3 DM Sans,sans-serif;color:#5F6B76">Transcribed on this phone · Works in airplane mode · No account</span>'
            + cta + '</div>')
    css = CSS.replace('WPX', '1640px').replace('HPX', '856px')
    (OUT / f'{name}.html').write_text(f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}{FA}<style>{css}</style></head>'
                                      f'<body><div class="f" style="background:{PAPER_C}">{body}</div></body></html>', encoding='utf-8')

def cover_top(name='cover_top', line='Say it once, Typed sorts it.', size=118, ptop=256, htop=64, pos='50% 62%'):
    """The strip on top (inside the band a computer shows, y 116+), the photo below with its corners on top."""
    src = open(OUT / 'cover_final.html', encoding='utf-8').read()
    i = src.index('<div style="position:absolute;left:0;right:0;top:548px')
    strip = src[i:src.rindex('</div></body>')]
    head = src[:src.index('<div style="position:absolute;left:0;right:0;top:0;height:540px')]
    row_top = 116 + (ptop - 116 - 128) // 2
    strip = strip.replace('top:548px', f'top:{row_top}px', 1)
    photo = (f'<div style="position:absolute;left:0;right:0;top:{ptop}px;bottom:0;border-radius:20px 20px 0 0;overflow:hidden">'
             f'<div style="position:absolute;inset:0;background:url({_uri("cover_street.jpg")}) {pos}/cover"></div>'
             '<div style="position:absolute;inset:0;background:linear-gradient(#00000070 0%,#00000030 34%,#0000 55%)"></div>'
             f'<div style="position:absolute;left:0;right:0;top:{htop}px;white-space:nowrap">{_hl(line, size)}</div></div>')
    (OUT / f'{name}.html').write_text(head + strip + photo + '</div></body></html>', encoding='utf-8')

cover_final(size=118, top=146)
cover_top()
