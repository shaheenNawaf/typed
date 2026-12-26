# v2 (15 Dec), recalibrated against real app pages (GCash, Todoist, Duolingo,
# Notion, Monzo). Run inside build_fb.py, so page(), credit(), WM, TAG, P, M,
# phone() are in scope.

V2_CSS = """
.huge{position:absolute;font:700 1em/.95 Outfit,sans-serif;letter-spacing:-.035em;color:#fff}
.huge .lt{font-weight:400}
.step{position:absolute;font:600 1em/1 "DM Sans",sans-serif;letter-spacing:.08em;text-transform:uppercase;color:#CC4D3C}
.night .step{color:#FF7A66}
.opt{position:absolute;z-index:9;display:flex;align-items:center;gap:22px;background:#fff;border-radius:26px;padding:22px 30px;
     font:500 40px/1 "DM Sans",sans-serif;color:#1A242E;box-shadow:0 16px 34px #1A242E22,0 0 0 2px #1A242E10}
.opt i{font-style:normal;width:58px;height:58px;border-radius:50%;display:grid;place-items:center;background:#1A242E;color:#fff;font:700 30px/1 Outfit,sans-serif}
.meme{position:absolute;left:80px;right:80px;font:400 58px/1.2 Outfit,sans-serif;color:#1A242E;letter-spacing:-.015em}
.meme b{font-weight:700}
.tagx{position:absolute;z-index:10;font:600 26px/1 "DM Sans",sans-serif;letter-spacing:.1em;text-transform:uppercase;padding:14px 20px;border-radius:14px;background:#1A242E;color:#fff}
.receipt{position:absolute;z-index:9;background:#fff;border-radius:28px;padding:30px 36px;box-shadow:0 20px 44px #1A242E26;font:500 34px/1.5 "DM Sans",sans-serif;color:#1A242E}
.receipt div{display:flex;justify-content:space-between;gap:60px}
.receipt .tot{border-top:2px dashed #1A242E30;margin-top:12px;padding-top:12px;font-weight:700}
"""
CSS = CSS + V2_CSS

# Cover v2: brand, not a demo. Covers on every page we checked are one idea:
# Monzo's giant headline over a photo, Duolingo's logo on its brand colour,
# Todoist and Notion's illustrations. Here: the line, huge, on full coral.
page('cover_v2', 1640, 856,
     '<div style="position:absolute;inset:0;background:#CC4D3C"></div>'
     '<div class="huge" style="left:140px;top:176px;font-size:200px">Type it<br><span class="lt">or say it.</span></div>'
     f'<div style="position:absolute;right:150px;top:236px;font-size:110px;z-index:10;color:#fff">'
     f'<span class="wmk2" style="color:#fff">typed<span style="color:#1A242E">.</span></span></div>'
     + credit(1196, 380, 26, 'oc'), 'plain')
page('cover_v2_paper', 1640, 856,
     '<div class="huge" style="left:140px;top:176px;font-size:200px;color:#1A242E">Type it<br><span class="lt">or say it<span style="color:#CC4D3C">.</span></span></div>'
     f'<div style="position:absolute;right:150px;top:236px;font-size:110px;z-index:10">{WM}</div>'
     + credit(1196, 380, 26))

# Series 1, how-to carousel (GCash's Step 1/2/3, Monzo's numbered explainers):
# one frame, the same for every step, a real screen in a real phone.
STEPS = [('Step 1', 'Tap the mic.', 'home_609pm'),
         ('Step 2', 'Say it like<br>you talk.', 'f1_listening_tasks'),
         ('Step 3', 'Check it,<br>it\'s saved.', 'f5_logged')]
for i, (st, line, scr) in enumerate(STEPS, 1):
    page(f'howto_{i}', 1080, 1350,
         f'<div class="step" style="left:80px;top:90px;font-size:30px">{st} of 3</div>'
         f'<div class="hl2" style="top:140px;left:80px;right:auto;text-align:left;font-size:96px"><b>{line.replace(".", P, 1) if False else line}</b></div>'
         '<div class="blob" style="left:380px;top:420px;width:1100px;height:1100px"></div>'
         + phone(scr, 520, 330, tf='transform-origin:0 0;transform:rotate(4deg) scale(.54)', z=5)
         + f'<div style="position:absolute;left:80px;bottom:72px;font-size:52px;z-index:10">{WM}</div>'
         + credit(80, 1180, 22))

# Series 2, play-along quiz (Duolingo posts its own lesson screens as questions).
# People answer in the comments; the next post shows Typed's answer.
page('quiz', 1080, 1350,
     f'<div class="hl2" style="top:96px;font-size:76px">Ilan ang <b>expenses</b> dito<span class="p">?</span></div>'
     + scaled(f'<div class="say" style="left:62px;top:150px;width:470px"><div class="top"><span class="mic"><span class="i">mic</span></span>'
              f'Listening…<span class="wave">{M.WAVE}</span></div>'
              '<p>“Jollibee <span class="m">199</span>, load <span class="m">50</span>, '
              '<span class="t">bayaran si Kuya bukas</span>”</p></div>', 1.75)
     + ''.join(f'<div class="opt" style="left:270px;width:540px;top:{730 + k * 130}px"><i>{a}</i>{t}</div>'
               for k, (a, t) in enumerate([('A', '1 expense'), ('B', '2 expenses'), ('C', '3 expenses')]))
     + '<div class="tagx" style="left:80px;top:1180px">Comment your answer</div>'
     + f'<div style="position:absolute;right:80px;top:1182px;font-size:52px;z-index:10">{WM}</div>')

# Series 3, relatable (Todoist's and Monzo's meme posts), in Taglish, with the
# app's own numbers as the punchline. Text on paper, no stock photos.
page('relatable', 1080, 1350,
     '<div class="meme" style="top:110px"><b>Sweldo day:</b> ₱15,000.</div>'
     '<div class="meme" style="top:210px"><b>Day 3:</b> “Saan napunta?”</div>'
     '<div class="blob" style="left:-260px;top:700px;width:1600px;height:1600px"></div>'
     '<div class="receipt" style="left:170px;top:430px;width:740px">'
     '<div><span>Grab</span><span>₱180</span></div><div><span>Kape</span><span>₱140</span></div>'
     '<div><span>Lunch</span><span>₱250</span></div><div><span>Shopee</span><span>₱1,299</span></div>'
     '<div><span>Load</span><span>₱50</span></div><div class="tot"><span>Day 3</span><span>₱1,919</span></div></div>'
     f'<div class="hl2" style="top:1050px;font-size:64px;color:#fff;z-index:10">Ngayon, alam mo na<span style="color:#1A242E">.</span></div>'
     + f'<div style="position:absolute;left:80px;bottom:72px;font-size:52px;z-index:10">'
       f'<span class="wmk2" style="color:#fff">typed<span style="color:#1A242E">.</span></span></div>'
     + credit(700, 1250, 22, 'oc'))

# Series 4, what's new (Todoist's "What's new" cards, Notion's feature posts).
page('update', 1080, 1350,
     '<div class="tagx" style="left:80px;top:90px;background:#CC4D3C">Bago sa Typed</div>'
     f'<div class="hl2" style="top:180px;left:80px;right:80px;text-align:left;font-size:88px"><b>Tagalog dates<span class="p">.</span></b><br>'
     '<span style="font-size:56px">“Bukas”, “sa Lunes”, “mamayang gabi”.</span></div>'
     + '<div class="blob" style="left:380px;top:560px;width:1100px;height:1100px;background:#CC4D3C22"></div>' + phone('f1_listening_tasks', 520, 430, tf='transform-origin:0 0;transform:rotate(4deg) scale(.5)', z=5)
     + f'<div style="position:absolute;left:80px;bottom:72px;font-size:52px;z-index:10">{WM}</div>'
     + credit(80, 1180, 22))
