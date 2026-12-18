# Passes 3 and 4 (15 Dec), from reading real posts:
#   GoTyme quiz carousels (hook -> A/B -> Answer) get 100-370 comments.
#   GCash: Taglish hook caption + Step 1/2/3, phone screen fills each slide.
#   Finch: one-line relatable posts get shared more than commented on.
#   Cleo: polished quote cards without a hook get 1-9 comments.
# Rules for both passes: one subject fills the frame; fixed header; no blobs;
# no mascot; Gamatek as its wordmark only, on the cover and each carousel's last slide.
#   P3 "Resibo": thermal-receipt world, full-bleed coral / ink / paper, JetBrains Mono receipts.
#   P4 "Sinabi mo": a chat with Typed. You talk in big coral bubbles; Typed answers with real cards.
# Runs inside build_fb.py (page, M, phone, mark_svg, P in scope).

FONTS = FONTS.replace('&family=Material+Icons', '&family=JetBrains+Mono:wght@500;700&family=Material+Icons')
V4 = """
.fr{position:absolute;inset:0;overflow:hidden}
.g-paper{background-color:#F3F1EC;background-image:linear-gradient(#1A242E0f 1.5px,transparent 1.5px),linear-gradient(90deg,#1A242E0f 1.5px,transparent 1.5px);background-size:54px 54px}
.g-coral{background:#CC4D3C}.g-ink{background:#1A242E}
.hdr{position:absolute;left:72px;right:72px;top:60px;display:flex;align-items:center;justify-content:space-between;z-index:30}
.ser{font:700 28px/1 "DM Sans",sans-serif;display:flex;align-items:center;gap:14px}
.ser .dot{width:14px;height:14px;border-radius:50%}
.cnt{font:500 26px/1 "JetBrains Mono",monospace;opacity:.7}
.h1{position:absolute;left:72px;right:72px;z-index:20;font:700 1em/1 Outfit,sans-serif;letter-spacing:-.035em}
.h1 .lt{font-weight:400}
.sub{position:absolute;left:72px;right:72px;z-index:20;font:400 1em/1.3 "DM Sans",sans-serif}
.rcpt{position:absolute;z-index:12;background:#FBFAF6;color:#1A242E;font:500 1em/1.75 "JetBrains Mono",monospace;padding:1.4em 1.5em 1.2em;
      box-shadow:0 40px 80px #0005}
.rcpt:after{content:"";position:absolute;left:0;right:0;bottom:-22px;height:22px;
      background:linear-gradient(-45deg,transparent 15px,#FBFAF6 0) 0 0/30px 22px,linear-gradient(45deg,transparent 15px,#FBFAF6 0) 0 0/30px 22px}
.rcpt .rt{text-align:center;font-weight:700;letter-spacing:.06em}
.rcpt .rs{text-align:center;opacity:.6;font-size:.8em;margin-bottom:.4em}
.rcpt .ln{display:flex;justify-content:space-between;gap:1em}
.rcpt .hr{border-top:2px dashed #1A242E55;margin:.45em 0}
.rcpt .tot{font-weight:700;font-size:1.15em}
.rcpt .ft{text-align:center;opacity:.6;font-size:.8em;margin-top:.5em}
.ans{position:absolute;left:72px;right:72px;z-index:20;display:flex;align-items:center;gap:36px;border-radius:30px;padding:30px 40px;
     font:600 52px/1 Outfit,sans-serif}
.ans i{font-style:normal;width:96px;height:96px;border-radius:24px;display:grid;place-items:center;font:700 54px/1 Outfit,sans-serif;flex:none}
.ans small{display:block;font:400 30px/1.2 "DM Sans",sans-serif;opacity:.65;margin-top:8px}
.swipe{position:absolute;right:72px;bottom:64px;z-index:30;font:600 30px/1 "DM Sans",sans-serif;display:flex;gap:12px;align-items:center}
.gam{position:absolute;z-index:30;font:800 1em/1 Changa,sans-serif;letter-spacing:-.01em}
.gam small{font:500 .6em/1 "DM Sans",sans-serif;margin-right:.35em;letter-spacing:0;vertical-align:.15em}
.ring{position:absolute;z-index:25;border-radius:50%;border:8px solid #CC4D3C;box-shadow:0 0 0 14px #CC4D3C33}
.ch{position:absolute;left:0;right:0;top:0;height:150px;display:flex;align-items:center;gap:22px;padding:0 64px;z-index:30;
    border-bottom:2px solid #1A242E14;background:#FBFAF6}
.ch .av{width:84px;height:84px;border-radius:50%;background:#F8F9FA;box-shadow:0 0 0 2px #1A242E14;display:grid;place-items:center}
.ch .av svg{width:62%;height:62%}
.ch b{display:block;font:700 40px/1 Outfit,sans-serif;color:#1A242E}
.ch span{font:400 26px/1.4 "DM Sans",sans-serif;color:#5F6B76}
.ch .gam{position:static;margin-left:auto;font-size:30px;color:#1A242E66}
.ub{position:absolute;right:56px;z-index:20;max-width:860px;background:#CC4D3C;color:#fff;border-radius:52px 52px 14px 52px;
    padding:34px 44px;font:500 1em/1.22 Outfit,sans-serif;letter-spacing:-.015em}
.ub .w{display:flex;gap:6px;align-items:center;margin-bottom:16px;opacity:.85;font:500 26px/1 "DM Sans",sans-serif}
.ub .w i{display:block;width:6px;border-radius:3px;background:#fff}
.tb{position:absolute;left:56px;z-index:20;max-width:860px;background:#fff;color:#1A242E;border-radius:52px 52px 52px 14px;
    padding:30px 40px;font:400 1em/1.3 "DM Sans",sans-serif;box-shadow:0 10px 30px #1A242E14}
.tb b{font-weight:700}
.tcards{position:absolute;left:56px;z-index:20;display:grid;gap:18px}
.tc{display:flex;align-items:center;gap:26px;background:#fff;border-radius:34px;padding:24px 34px 24px 24px;min-width:640px;
    box-shadow:0 10px 30px #1A242E14;font-family:"DM Sans",sans-serif;color:#1A242E}
.tc .k{width:84px;height:84px;border-radius:50%;display:grid;place-items:center;color:#fff;flex:none}
.tc .k .i{font-size:46px}
.tc b{display:block;font:600 40px/1.15 "DM Sans",sans-serif}
.tc small{display:block;font:400 28px/1.3 "DM Sans",sans-serif;color:#6E7A85}
.tc .a{margin-left:auto;font:700 44px/1 "DM Sans",sans-serif}
.qr{position:absolute;left:56px;right:56px;z-index:20;display:flex;gap:18px;flex-wrap:wrap}
.qr span{border:3px solid #CC4D3C;color:#CC4D3C;border-radius:999px;padding:20px 34px;font:600 38px/1 "DM Sans",sans-serif;background:#fff}
.stamp{position:absolute;z-index:20;font:500 24px/1 "DM Sans",sans-serif;color:#5F6B76}
.ib{position:absolute;left:56px;z-index:20;background:#fff;border-radius:40px;box-shadow:0 10px 30px #1A242E14;overflow:hidden}
.ib .phone{z-index:1}
"""
CSS = CSS + V4

TH = {'coral': ('#CC4D3C', '#FFFFFF', '#1A242E'), 'ink': ('#1A242E', '#F3F1EC', '#FF7A66'), 'paper': ('#F3F1EC', '#1A242E', '#CC4D3C')}


def frame(g, body):
    return f'<div class="fr g-{g}"></div>{body}'


def hdr(g, series, cnt=''):
    bg, fg, ac = TH[g]
    return (f'<div class="hdr" style="color:{fg}"><div class="ser"><span class="dot" style="background:{ac}"></span>{series}</div>'
            f'<div style="display:flex;gap:28px;align-items:center"><span class="cnt">{cnt}</span>'
            f'<span class="wmk2" style="font-size:44px;color:{fg}">typed<span style="color:{ac}">.</span></span></div></div>')


def h1(g, html, top, px):
    bg, fg, ac = TH[g]
    html = html.replace('{.}', f'<span style="color:{ac}">.</span>').replace('{?}', f'<span style="color:{ac}">?</span>')
    return f'<div class="h1" style="top:{top}px;font-size:{px}px;color:{fg}">{html}</div>'


def sub(g, html, top, px=40):
    return f'<div class="sub" style="top:{top}px;font-size:{px}px;color:{TH[g][1]};opacity:.85">{html}</div>'


def gam(g, left, top, px=34):
    return (f'<div class="gam" style="left:{left}px;top:{top}px;font-size:{px}px;color:{TH[g][1]}"><small>a</small>gamatek'
            f'<small style="margin-left:.3em;margin-right:0">app</small></div>')


def rcpt(rows, total, left, top, w, px, rot=0, title='RESIBO', subt='3 araw pagkatapos ng sweldo', foot='petsa de peligro na po'):
    lines = ''.join(f'<div class="ln"><span>{a}</span><span>{b}</span></div>' for a, b in rows)
    return (f'<div class="rcpt" style="left:{left}px;top:{top}px;width:{w}px;font-size:{px}px;transform:rotate({rot}deg)">'
            f'<div class="rt">{title}</div><div class="rs">{subt}</div><div class="hr"></div>{lines}<div class="hr"></div>'
            f'<div class="ln tot"><span>TOTAL</span><span>{total}</span></div><div class="ft">{foot}</div></div>')


def bigsay(left, top, w, html, s):
    return (f'<div style="position:absolute;left:0;top:0;transform-origin:0 0;transform:scale({s});z-index:15">'
            f'<div class="say" style="left:{left / s:.0f}px;top:{top / s:.0f}px;width:{w / s:.0f}px"><div class="top"><span class="mic"><span class="i">mic</span></span>'
            f'Listening…<span class="wave">{M.WAVE}</span></div><p>{html}</p></div></div>')


def bleed(screen, left, top, s, rot=0):
    return phone(screen, left, top, tf=f'transform-origin:0 0;transform:rotate({rot}deg) scale({s})', z=10)


def ans(g, top, letter, text, small):
    bg, fg, ac = TH[g]
    return (f'<div class="ans" style="top:{top}px;background:#fff;color:{fg};box-shadow:0 10px 30px #1A242E14">'
            f'<i style="background:{fg};color:{bg}">{letter}</i><div>{text}<small>{small}</small></div></div>')


def bigcards(left, top, cards, gap=22):
    out = ''
    for k, (ic, col, t, sb, a) in enumerate(cards):
        out += (f'<div class="tc" style="position:absolute;left:{left}px;right:{left}px;top:{top + k * (132 + gap)}px;z-index:20">'
                f'<span class="k" style="background:{col}"><span class="i">{ic}</span></span><span><b>{t}</b><small>{sb}</small></span><span class="a">{a}</span></div>')
    return out


SAY_Q = '“Jollibee <span class="m">199</span>, load <span class="m">50</span>, <span class="t">bayaran si Kuya bukas</span>”'
CARDS3 = [('restaurant', '#D98A3C', 'Jollibee', 'Food · Today', '₱199'), ('smartphone', '#3CA06B', 'Load', 'Bills · Today', '₱50'),
          ('event', '#5B5BD6', 'Bayaran si Kuya', 'Task · Bukas', '')]
RCPT_ROWS = [('Grab', '₱180'), ('Kape', '₱140'), ('Lunch', '₱250'), ('Shopee', '₱1,299'), ('Load', '₱50'), ('Milk tea', '₱120'), ('Ambag', '₱300')]
ARROW = '<span style="font-family:Material Icons Round;font-size:40px;line-height:1">arrow_forward</span>'

# ============ PASS 3 · RESIBO ============
P3 = {}
P3['cover'] = (1640, 856, frame('coral',
    '<span class="wmk2" style="position:absolute;left:124px;top:70px;font-size:60px;color:#fff;z-index:20">typed<span style="color:#1A242E">.</span></span>'
    + gam('coral', 360, 92, 26)
    + '<div class="h1" style="left:120px;top:190px;font-size:156px;color:#fff;right:auto">Saan<br>napunta<span style="color:#1A242E">?</span></div>'
    + '<div class="sub" style="left:124px;right:auto;width:720px;top:550px;font-size:44px;color:#fff">Sabihin mo lang ang gastos mo.<br><b>Typed na ang bahala.</b></div>'
    + rcpt(RCPT_ROWS, '₱2,339', 960, 50, 520, 30, rot=4)))
P3['quiz1'] = (1080, 1350, frame('coral', hdr('coral', 'Hulaan mo', '1/3')
    + h1('coral', 'Isang sabi lang<span style="color:#1A242E">.</span><br><span class="lt">Ilan ang na-log</span><span style="color:#1A242E">?</span>', 170, 104)
    + bigsay(60, 430, 960, SAY_Q, 2.05)
    + ''.join(f'<div style="position:absolute;left:72px;right:72px;top:{770 + k * 136}px;height:112px;border:4px dashed #ffffff80;border-radius:30px;z-index:12;display:flex;align-items:center;padding:0 36px;font:600 44px/1 Outfit,sans-serif;color:#ffffffb0">?</div>' for k in range(3))
    + f'<div class="swipe" style="color:#fff">I-swipe ang sagot {ARROW}</div>'))
P3['quiz2'] = (1080, 1350, frame('paper', hdr('paper', 'Hulaan mo', '2/3')
    + h1('paper', 'A, B o C{?}', 170, 120)
    + sub('paper', 'I-comment ang sagot mo bago mag-swipe.', 320, 40)
    + ans('paper', 460, 'A', '1 entry', 'Lahat sa isang gastos')
    + ans('paper', 680, 'B', '2 entries', 'Jollibee at load lang')
    + ans('paper', 900, 'C', '3 entries', 'Dalawang gastos at isang task')
    + f'<div class="swipe" style="color:#1A242E">Sagot {ARROW}</div>'))
P3['quiz3'] = (1080, 1350, frame('ink', hdr('ink', 'Sagot', '3/3')
    + h1('ink', 'C<span style="color:#FF7A66">.</span> <span class="lt">Tatlo.</span>', 170, 140)
    + sub('ink', 'Dalawang gastos at isang task, mula sa isang sabi.', 340, 40)
    + bigsay(72, 450, 936, SAY_Q, 1.45)
    + bigcards(72, 700, CARDS3)
    + '<span class="wmk2" style="position:absolute;left:72px;top:1200px;font-size:64px;color:#fff;z-index:20">typed<span style="color:#FF7A66">.</span></span>'
    + gam('ink', 330, 1224, 28)))
P3['relate'] = (1080, 1350, frame('ink', hdr('ink', 'Petsa de peligro', '')
    + h1('ink', 'Sweldo: ₱15,000<span style="color:#FF7A66">.</span><br><span class="lt">Day 3:</span>', 170, 96)
    + rcpt(RCPT_ROWS, '₱2,339', 150, 420, 780, 40, rot=-2)))
P3['how1'] = (1080, 1350, frame('paper', hdr('paper', 'Paano', '1/3')
    + h1('paper', 'Pindutin ang mic{.}', 170, 104)
    + sub('paper', 'Nasa baba ng Home. Isang tap lang.', 300, 40)
    + bleed('home_609pm', 165, 420, .99)))
P3['how2'] = (1080, 1350, frame('coral', hdr('coral', 'Paano', '2/3')
    + h1('coral', 'Sabihin mo lang<span style="color:#1A242E">.</span>', 170, 104)
    + sub('coral', 'Taglish okay. Parang kausap mo lang ang tropa.', 300, 40)
    + bleed('f1_listening_tasks', 165, 420, .99)))
P3['how3'] = (1080, 1350, frame('ink', hdr('ink', 'Paano', '3/3')
    + h1('ink', 'Ayos na<span style="color:#FF7A66">.</span>', 170, 104)
    + sub('ink', 'Hiwalay na ang gastos at task. Wala kang tina-type.', 300, 40)
    + bleed('f5_logged', 165, 420, .99)))

# ============ PASS 4 · SINABI MO (chat) ============
AV = mark_svg()
WAVE = '<div class="w">' + ''.join(f'<i style="height:{h}px"></i>' for h in (10, 20, 30, 16, 26, 12, 22, 10)) + '&nbsp;0:04</div>'


def chat_hdr(status='Nakikinig'):
    return (f'<div class="ch"><div class="av">{AV}</div><div><b>Typed</b><span>{status}</span></div>'
            f'<span class="gam"><small>a</small>gamatek<small style="margin-left:.3em;margin-right:0">app</small></span></div>')


def ub(top, html, px=60, wave=True):
    return f'<div class="ub" style="top:{top}px;font-size:{px}px">{WAVE if wave else ""}{html}</div>'


def tb(top, html, px=40):
    return f'<div class="tb" style="top:{top}px;font-size:{px}px">{html}</div>'


def tcards(top, cards):
    return f'<div class="tcards" style="top:{top}px;right:56px">' + ''.join(
        f'<div class="tc"><span class="k" style="background:{col}"><span class="i">{ic}</span></span><span><b>{t}</b><small>{sb}</small></span><span class="a">{a}</span></div>'
        for ic, col, t, sb, a in cards) + '</div>'


def stamp(top, txt, where='c'):
    pos = {'c': 'left:0;right:0;text-align:center', 'r': 'right:60px', 'l': 'left:60px'}[where]
    return f'<div class="stamp" style="top:{top}px;{pos}">{txt}</div>'


SAYQ = '“Jollibee 199, load 50, bayaran si Kuya bukas.”'
P4 = {}
P4['cover'] = (1640, 856, frame('paper',
    '<span class="wmk2" style="position:absolute;left:124px;top:70px;font-size:60px;z-index:20">typed<span>.</span></span>'
    + gam('paper', 360, 92, 26)
    + '<div class="h1" style="left:120px;top:200px;font-size:150px;color:#1A242E;right:auto">Sabihin<br><span class="lt">mo lang</span><span style="color:#CC4D3C">.</span></div>'
    + f'<div class="ub" style="top:150px;right:110px;font-size:48px;max-width:640px">{WAVE}“Grab 180, lunch 250, call Ate Joy bukas.”</div>'
    + '<div class="tb" style="top:480px;left:900px;font-size:40px">Got it: <b>2 gastos, 1 task.</b></div>'
    + '<div class="stamp" style="top:610px;left:920px">Na-save · 6:09 PM</div>'))
P4['quiz1'] = (1080, 1350, frame('paper', chat_hdr()
    + stamp(196, 'Ngayon · 12:14 PM')
    + ub(250, SAYQ, 84)
    + tb(800, 'Hulaan mo: <b>ilan ang na-log ko?</b>', 48)
    + '<div class="qr" style="top:990px"><span>A · Isa</span><span>B · Dalawa</span><span>C · Tatlo</span></div>'
    + stamp(1150, 'I-comment ang sagot mo, tapos i-swipe.', 'l')))
P4['quiz2'] = (1080, 1350, frame('paper', chat_hdr('Na-save na')
    + ub(190, SAYQ, 40, wave=False)
    + tb(400, 'Tatlo. <b>Dalawang gastos at isang task:</b>', 42)
    + tcards(560, CARDS3)
    + stamp(1110, 'Na-save · 12:14 PM', 'r')
    + '<div class="ub" style="top:1170px;font-size:44px;padding:22px 36px">Ay, galing.</div>'))
P4['relate'] = (1080, 1350, frame('paper', chat_hdr()
    + stamp(196, 'Ika-18 · 9:41 PM')
    + ub(250, 'Saan napunta ang sweldo ko??', 72)
    + tb(560, 'Eto, simula noong 15:', 42)
    + tcards(690, [('local_taxi', '#3CA06B', 'Grab', '24 beses', '₱4,320'), ('local_cafe', '#9A6B4F', 'Kape', '19 beses', '₱2,660'),
                   ('shopping_bag', '#D98A3C', 'Shopee', '6 beses', '₱5,940')])
    + '<div class="ub" style="top:1180px;font-size:54px;padding:24px 40px">…ay.</div>'))
P4['how1'] = (1080, 1350, frame('paper', chat_hdr()
    + ub(200, 'Paano ka gamitin?', 60, wave=False)
    + tb(400, '<b>1.</b> Pindutin ang mic sa baba ng Home.', 42)
    + '<div class="ib" style="top:540px;width:640px;height:810px">' + phone('home_609pm', -40, -790, tf='transform-origin:0 0;transform:scale(.96)', z=1) + '</div>'))
P4['how2'] = (1080, 1350, frame('paper', chat_hdr()
    + tb(196, '<b>2.</b> Sabihin mo lang, parang kausap mo ang tropa.', 42)
    + ub(400, '“Grab 180, tapos lunch 250 sa office. Remind mo ako tawagan si Ate Joy bukas.”', 50)
    + tb(830, '<b>3.</b> Ako na bahala: <b>2 gastos, 1 task.</b>', 42)
    + tcards(980, [('local_taxi', '#3CA06B', 'Grab', 'Transport · Today', '₱180'), ('event', '#5B5BD6', 'Tawagan si Ate Joy', 'Task · Bukas', '')])))
P4['how3'] = (1080, 1350, frame('coral',
    '<div class="h1" style="top:280px;font-size:136px;color:#fff">Ikaw naman<span style="color:#1A242E">.</span></div>'
    + '<div class="sub" style="top:460px;font-size:46px;color:#fff">I-download ang Typed sa Play Store.<br>Libre. Walang account. Gumagana offline.</div>'
    + f'<div style="position:absolute;left:72px;top:800px;width:200px;height:200px;border-radius:46px;background:#F8F9FA;display:grid;place-items:center;z-index:20" class="mk"><div style="width:70%;height:70%">{AV}</div></div>'
    + '<span class="wmk2" style="position:absolute;left:310px;top:830px;font-size:120px;color:#fff;z-index:20">typed<span style="color:#1A242E">.</span></span>'
    + gam('coral', 318, 970, 34)))

for nm, (w, h, body) in P3.items():
    page(f'P3_{nm}', w, h, body, 'plain')
for nm, (w, h, body) in P4.items():
    page(f'P4_{nm}', w, h, body, 'plain')
