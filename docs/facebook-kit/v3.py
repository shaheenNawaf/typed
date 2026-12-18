# v3 (15 Dec): three directions to choose from, each grounded in competitors' pages.
#  A "Kwentong Pera": Cleo's editorial colour blocks + GoTyme's quiz/answer; Taglish; Gamatek wordmark only.
#  B "Si Gami":      Finch's mascot memes; Taglish; Gami himself is the host, plus the wordmark.
#  C "Clean":        Todoist/Notion/GoTyme product posts; English; Gami icon + "by gamatek".
# Runs inside build_fb.py (page, credit, WM, P, M, phone, scaled in scope).
GP = 'C:/Users/shahe/personal-projects/gamatek-landing-final/public'
def gami(n):
    return Path(f'{GP}/{n}.svg').as_uri()

V3_CSS = """
.lab{position:absolute;z-index:10;font:600 26px/1 "DM Sans",sans-serif;letter-spacing:.16em;text-transform:uppercase}
.hd{position:absolute;z-index:10;font:700 1em/.98 Outfit,sans-serif;letter-spacing:-.03em}
.hd .lt{font-weight:400}
.gw{position:absolute;z-index:20;font:800 1em/1 Changa,sans-serif;letter-spacing:-.01em}
.gw small{font:500 .55em/1 "DM Sans",sans-serif;letter-spacing:.02em;margin-right:.35em;vertical-align:.18em}
.rc{position:absolute;z-index:9;background:#FBFAF7;border-radius:26px;padding:30px 34px;font:500 32px/1.55 "DM Sans",sans-serif;color:#1A242E;box-shadow:0 26px 60px #0006}
.rc div{display:flex;justify-content:space-between;gap:56px}
.rc .tot{border-top:2px dashed #1A242E33;margin-top:10px;padding-top:10px;font-weight:700}
.rc .hdr{font:600 20px/1 "DM Sans",sans-serif;letter-spacing:.14em;text-transform:uppercase;color:#6E7A85;margin-bottom:12px}
.ab{position:absolute;z-index:9;display:flex;align-items:center;gap:20px;border-radius:24px;padding:20px 28px;font:500 38px/1 "DM Sans",sans-serif}
.ab i{font-style:normal;width:56px;height:56px;border-radius:50%;display:grid;place-items:center;font:700 28px/1 Outfit,sans-serif}
.bub2{position:absolute;z-index:12;background:#fff;color:#1A242E;border-radius:34px;padding:26px 34px;font:700 44px/1.15 Caveat,cursive;box-shadow:0 16px 34px #1A242E22}
.bub2:after{content:"";position:absolute;width:34px;height:34px;background:#fff;transform:rotate(45deg)}
.bub2.l:after{left:-12px;top:50%;margin-top:-17px}
.bub2.b:after{bottom:-12px;left:60px}
.gm2{position:absolute;z-index:11}
.sweat{position:absolute;z-index:13;width:34px;height:48px;background:#7EC8F0;border-radius:50% 50% 50% 50%/60% 60% 40% 40%;transform:rotate(18deg)}
.cap2{position:absolute;z-index:10;font:600 34px/1 Outfit,sans-serif;padding:14px 22px;border-radius:16px}
"""
CSS = CSS + V3_CSS
FONTS = FONTS.replace('&family=Changa:wght@700;800', '&family=Changa:wght@700;800&family=Caveat:wght@700')

def wm(px, col='#1A242E', dot='#CC4D3C'):
    return f'<span class="wmk2" style="font-size:{px}px;color:{col}">typed<span style="color:{dot}">.</span></span>'

def gword(left, top, px, col, pre='a', alpha=1.0):
    return f'<div class="gw" style="left:{left}px;top:{top}px;font-size:{px}px;color:{col};opacity:{alpha}"><small>{pre}</small>gamatek</div>'

def at(left, top, html, z=10):
    return f'<div style="position:absolute;left:{left}px;top:{top}px;z-index:{z}">{html}</div>'

RECEIPT = ('<div class="hdr">3 araw pagkatapos ng sweldo</div>'
           '<div><span>Grab</span><span>₱180</span></div><div><span>Kape</span><span>₱140</span></div>'
           '<div><span>Lunch</span><span>₱250</span></div><div><span>Shopee</span><span>₱1,299</span></div>'
           '<div><span>Load</span><span>₱50</span></div><div class="tot"><span>Total</span><span>₱1,919</span></div>')
QUIZ_SAY = (f'<div class="say" style="left:0;top:0;width:470px"><div class="top"><span class="mic"><span class="i">mic</span></span>'
            f'Listening…<span class="wave">{M.WAVE}</span></div>'
            '<p>“Jollibee <span class="m">199</span>, load <span class="m">50</span>, '
            '<span class="t">bayaran si Kuya bukas</span>”</p></div>')
QUIZ_SAY_EN = QUIZ_SAY.replace('Jollibee', 'Coffee').replace('load', 'cab').replace('bayaran si Kuya bukas', 'pay Sam back tomorrow')

def opts(left, top, bg, fg, ibg, ifg, items=('1 expense', '2 expenses', '3 expenses'), w=520, gap=118):
    return ''.join(f'<div class="ab" style="left:{left}px;top:{top + k * gap}px;width:{w}px;background:{bg};color:{fg}">'
                   f'<i style="background:{ibg};color:{ifg}">{"ABC"[k]}</i>{t}</div>' for k, t in enumerate(items))

INK, CORAL, PAPER = '#1A242E', '#CC4D3C', '#F3F1EC'

# ---------------- A · Kwentong Pera ----------------
page('A_cover', 1640, 856,
     f'<div style="position:absolute;inset:0;background:{INK}"></div>'
     f'<div class="lab" style="left:140px;top:170px;color:#FF7A66">Kwentong pera</div>'
     f'<div class="hd" style="left:136px;top:222px;font-size:136px;color:{PAPER}">Saan napunta<br><span class="lt">ang sweldo mo</span><span style="color:#FF7A66">?</span></div>'
     f'<div class="rc" style="left:1130px;top:150px;width:380px;transform:rotate(4deg);font-size:26px">{RECEIPT}</div>'
     + at(1150, 640, wm(64, '#fff', '#FF7A66')) + gword(1156, 722, 24, '#fff', 'a', .55), 'plain')
page('A_p1', 1080, 1350,
     f'<div style="position:absolute;inset:0;background:{CORAL}"></div>'
     f'<div class="lab" style="left:80px;top:90px;color:#ffffffcc">Kwentong pera · 01</div>'
     f'<div class="hd" style="left:76px;top:140px;font-size:104px;color:#fff">Sweldo day<span style="color:{INK}">:</span> ₱15,000<span style="color:{INK}">.</span><br><span class="lt">Day 3:</span></div>'
     f'<div class="rc" style="left:150px;top:470px;width:780px;transform:rotate(-2deg)">{RECEIPT}</div>'
     + at(80, 1222, wm(54, '#fff', INK)) + gword(780, 1236, 26, '#fff', 'a', .6), 'plain')
page('A_p2', 1080, 1350,
     f'<div style="position:absolute;inset:0;background:{PAPER}"></div>'
     f'<div class="lab" style="left:80px;top:90px;color:{CORAL}">Tanong ng araw</div>'
     f'<div class="hd" style="left:76px;top:140px;font-size:96px;color:{INK}">Ilan ang expenses<br><span class="lt">dito</span><span style="color:{CORAL}">?</span></div>'
     + scaled(f'<div style="position:absolute;left:44px;top:190px">{QUIZ_SAY}</div>', 1.7)
     + opts(80, 780, '#fff', INK, INK, '#fff', gap=124, w=600)
     + f'<div class="cap2" style="left:80px;top:1150px;background:{INK};color:#fff">Sagot bukas.</div>'
     + at(80, 1240, wm(48)) + gword(800, 1252, 24, INK, 'a', .5), 'plain')
page('A_p3', 1080, 1350,
     f'<div style="position:absolute;inset:0;background:{INK}"></div>'
     f'<div class="lab" style="left:80px;top:90px;color:#FF7A66">Paano · 1 / 3</div>'
     f'<div class="hd" style="left:76px;top:140px;font-size:96px;color:{PAPER}">Pindutin ang mic<span style="color:#FF7A66">.</span><br><span class="lt">Sabihin mo lang.</span></div>'
     + phone('f1_listening_tasks', 380, 430, tf='transform-origin:0 0;transform:rotate(-5deg) scale(.6)', z=5)
     + at(80, 1240, wm(48, '#fff', '#FF7A66')) + gword(80, 1180, 24, '#fff', 'a', .5), 'plain')

# ---------------- B · Si Gami ----------------
LAV = '#F1EAFE'
page('B_cover', 1640, 856,
     f'<div style="position:absolute;inset:0;background:{PAPER}"></div>'
     f'<div class="blob" style="left:1010px;top:-160px;width:900px;height:900px;background:{LAV}"></div>'
     f'<img class="gm2" src="{gami("gami-v2/gami-wing-out-blush")}" style="left:1150px;top:250px;height:460px">'
     '<div class="bub2 b" style="left:930px;top:120px;max-width:470px">Kwento mo lang ang gastos mo. Ako na bahala sa ayos!</div>'
     + at(140, 230, wm(150)) + f'<div class="tag" style="position:absolute;left:146px;top:420px;z-index:10;font-size:54px">Type it or say it.<br><b>Typed sorts it{P}</b></div>'
     + gword(150, 600, 30, '#8410FA', 'from'))
page('B_p1', 1080, 1350,
     f'<div style="position:absolute;inset:0;background:{PAPER}"></div>'
     f'<div style="position:absolute;left:0;right:0;top:0;height:640px;background:#FFF4D6"></div>'
     f'<div class="cap2" style="left:80px;top:80px;background:{INK};color:#fff">Sweldo day</div>'
     f'<img class="gm2" src="{gami("gami-excited-head")}" style="left:330px;top:170px;height:400px">'
     f'<div class="cap2" style="left:80px;top:720px;background:{INK};color:#fff">Day 3</div>'
     f'<img class="gm2" src="{gami("gami-v2/gami-front")}" style="left:120px;top:810px;height:420px">'
     '<div class="sweat" style="left:360px;top:850px"></div>'
     '<div class="bub2 l" style="left:520px;top:900px;max-width:420px">Saan napunta?!</div>'
     + at(80, 1262, wm(44)) + gword(820, 1270, 24, '#8410FA', 'a'))
page('B_p2', 1080, 1350,
     f'<div style="position:absolute;inset:0;background:{LAV}"></div>'
     f'<img class="gm2" src="{gami("gami-v2/gami-wings-out")}" style="left:640px;top:40px;height:300px">'
     '<div class="bub2 b" style="left:80px;top:90px;max-width:520px">Hulaan mo! Ilan ang expenses dito?</div>'
     + scaled(f'<div style="position:absolute;left:44px;top:210px">{QUIZ_SAY}</div>', 1.7)
     + opts(80, 820, '#fff', INK, '#8410FA', '#fff', gap=124, w=600)
     + at(80, 1262, wm(44)) + gword(820, 1270, 24, '#8410FA', 'a'))
page('B_p3', 1080, 1350,
     f'<div style="position:absolute;inset:0;background:{PAPER}"></div>'
     f'<div class="cap2" style="left:80px;top:80px;background:#8410FA;color:#fff">Tip ni Gami</div>'
     f'<div class="hd" style="left:76px;top:170px;font-size:88px;color:{INK}">Sabihin mo lang<br><span class="lt">“Grab 180.”</span></div>'
     + scaled(f'<div class="say" style="left:60px;top:250px;width:380px"><div class="top"><span class="mic"><span class="i">mic</span></span>'
              f'Listening…<span class="wave">{M.WAVE}</span></div><p>“Grab <span class="m">180</span>”</p></div>'
              + M.card('', 'left:96px;top:420px;transform-origin:0 0;transform:scale(.62);z-index:9', 'local_taxi', '#3CA06B', 'Grab', 'Transport · Today', 180), 1.7)
     + f'<img class="gm2" src="{gami("gami-wings")}" style="left:640px;top:880px;height:330px">'
     + at(80, 1262, wm(44)) + gword(820, 1270, 24, '#8410FA', 'a'))

# ---------------- C · Clean ----------------
page('C_cover', 1640, 856,
     '<div style="position:absolute;inset:0;background:linear-gradient(120deg,#FBFAF7 0%,#F3F1EC 55%,#F6E3DE 100%)"></div>'
     f'<div class="hd" style="left:140px;top:230px;font-size:124px;color:{INK}">Say it once<span style="color:{CORAL}">.</span><br><span class="lt">It\'s sorted.</span></div>'
     + phone('f1_listening_tasks', 1060, 120, tf='transform-origin:0 0;transform:rotate(8deg) scale(.5)', z=5)
     + at(140, 540, wm(64)) + credit(146, 626, 24))
page('C_p1', 1080, 1350,
     '<div style="position:absolute;inset:0;background:#FBFAF7"></div>'
     f'<div class="lab" style="left:80px;top:90px;color:{CORAL}">New in Typed</div>'
     f'<div class="hd" style="left:76px;top:140px;font-size:96px;color:{INK}">Dates in Tagalog<span style="color:{CORAL}">.</span></div>'
     '<div style="position:absolute;left:80px;top:270px;z-index:10;font:400 40px/1.3 Outfit,sans-serif;color:#5F6B76">“Bukas”, “sa Lunes”, “mamayang gabi”.</div>'
     '<div class="blob" style="left:180px;top:520px;width:1000px;height:1000px;background:#F6E3DE"></div>'
     + phone('f1_listening_tasks', 270, 420, tf='transform-origin:0 0;transform:scale(.6)', z=5)
     + credit(80, 1250, 24))
page('C_p2', 1080, 1350,
     '<div style="position:absolute;inset:0;background:#FBFAF7"></div>'
     f'<div class="lab" style="left:80px;top:90px;color:{CORAL}">Quick quiz</div>'
     f'<div class="hd" style="left:76px;top:140px;font-size:92px;color:{INK}">One sentence.<br><span class="lt">How many entries?</span></div>'
     + scaled(f'<div style="position:absolute;left:44px;top:200px">{QUIZ_SAY_EN}</div>', 1.7)
     + opts(80, 800, '#fff', INK, CORAL, '#fff', items=('One', 'Two', 'Three'), gap=124, w=600)
     + credit(80, 1250, 24))
page('C_p3', 1080, 1350,
     '<div style="position:absolute;inset:0;background:#FBFAF7"></div>'
     f'<div class="lab" style="left:80px;top:90px;color:{CORAL}">Step 1 of 3</div>'
     f'<div class="hd" style="left:76px;top:140px;font-size:96px;color:{INK}">Tap the mic<span style="color:{CORAL}">.</span></div>'
     '<div class="blob" style="left:300px;top:420px;width:1100px;height:1100px;background:#F6E3DE"></div>'
     + phone('home_609pm', 300, 330, tf='transform-origin:0 0;transform:rotate(-4deg) scale(.6)', z=5)
     + credit(80, 1250, 24))

# Profiles per option
page('A_profile', 1024, 1024, f'<div style="position:absolute;inset:0;background:{INK};display:grid;place-items:center"><div class="mk" style="width:600px;height:600px">{mark_svg(night=True)}</div></div>', 'plain')
page('C_profile', 1024, 1024, f'<div style="position:absolute;inset:0;background:{CORAL};display:grid;place-items:center"><div class="mk" style="width:600px;height:600px">{mark_svg(mono="#F8F9FA")}</div></div>', 'plain')
page('B_profile', 1024, 1024, f'<div style="position:absolute;inset:0;background:#F8F9FA;display:grid;place-items:center"><div class="mk" style="width:600px;height:600px">{mark_svg()}</div></div>', 'plain')
