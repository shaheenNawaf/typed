"""Profile picture variants, 1024 square; Facebook crops to a circle."""
import re, subprocess
from pathlib import Path
from PIL import Image, ImageDraw
REPO = Path('C:/Users/shahe/personal-projects/typed')
OUT = Path(__file__).parent / 'kit_out'
paths = re.findall(r'd="([^"]+)"', (REPO / 'design/branding/monogram.svg').read_text())
INK, CORAL, PAPER, CREAM, NIGHT = '#1A242E', '#CC4D3C', '#F3F1EC', '#F8F9FA', '#FF7A66'
FONTS = '<link href="https://fonts.googleapis.com/css2?family=Outfit:wght@600;700&display=block" rel="stylesheet">'

def mark(t, dot, s=11.1):
    # bbox of the mark is x 8-56, y 12-56.6 units; centre it in the 1024 square
    tx, ty = 512 - 32 * s, 512 - 34.3 * s
    return (f'<svg width="1024" height="1024" style="position:absolute;inset:0"><g transform="translate({tx} {ty}) scale({s})">'
            f'<path d="{paths[0]}" fill="{t}"/><path d="{paths[1]}" fill="{dot}"/></g></svg>')

V = {
    'ink':      (INK, mark(CREAM, NIGHT)),
    'paper':    (PAPER, mark(INK, CORAL)),
    'coral_ink':(CORAL, mark(INK, CREAM)),
    'coral_mono':(CORAL, mark(CREAM, CREAM)),
    'tile':     (PAPER, '<div style="position:absolute;left:232px;top:232px;width:560px;height:560px;border-radius:124px;background:#F8F9FA;'
                        'box-shadow:0 18px 44px #1A242E2E,0 0 0 2px #1A242E10;overflow:hidden">'
                        '<div style="position:absolute;left:-232px;top:-232px">' + mark(INK, CORAL, 6.2) + '</div></div>'),
    'word':     (PAPER, f'<div style="position:absolute;inset:0;display:grid;place-items:center;font:700 230px/1 Outfit,sans-serif;'
                        f'letter-spacing:-.02em;color:{INK};padding-bottom:30px"><span>typed<span style="color:{CORAL}">.</span></span></div>'),
}
for k, (bg, body) in ([] if __import__("os").environ.get("SHEET") else V.items()):
    h = OUT / f'profile_{k}.html'
    h.write_text(f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>html,body{{margin:0}}</style></head>'
                 f'<body><div style="position:relative;width:1024px;height:1024px;background:{bg};overflow:hidden">{body}</div></body></html>', encoding='utf-8')
    subprocess.run(['node', str(REPO / 'docs/store-screenshots/shoot.js'), str(h), str(OUT / f'profile_{k}.png'), '1024', '1024'], check=True)

# sheet: each option as a 300 circle, a 96 circle (post), a 40 circle (comment)
names = ['cream', 'coral'] + list(V)
cw, sheet = 380, None
sheet = Image.new('RGB', (cw * 4, 2 * 440), '#FFFFFF')
d = ImageDraw.Draw(sheet)
for i, n in enumerate(names):
    im = Image.open(OUT / f'profile_{n}.png').convert('RGB')
    x0, y0 = (i % 4) * cw + 20, (i // 4) * 440 + 20
    for sz, dx, dy in [(300, 0, 0), (96, 30, 316), (40, 150, 344)]:
        c = im.resize((sz, sz), Image.LANCZOS)
        m = Image.new('L', (sz * 4, sz * 4), 0); ImageDraw.Draw(m).ellipse((0, 0, sz * 4 - 1, sz * 4 - 1), fill=255)
        sheet.paste(c, (x0 + dx, y0 + dy), m.resize((sz, sz), Image.LANCZOS))
    d.ellipse((x0, y0, x0 + 300, y0 + 300), outline='#E3E1DC', width=1)
    d.text((x0 + 210, y0 + 360), f'{chr(65 + i)}  {n}', fill='#1A242E', font_size=26)
sheet.save(OUT / 'profile_options.jpg', quality=90)
