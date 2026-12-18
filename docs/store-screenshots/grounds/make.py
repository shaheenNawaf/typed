"""Background-style options: the same real frames, with only the ground and
the colours that sit on it changed. Writes grounds/<style>_<frame>.html.

  python -E grounds/make.py && for f in grounds/*.html; do node shoot.js ...; done
"""
from pathlib import Path

HERE = Path(__file__).parent
FRAMES = ['b1', 'c_fan', 'b5', 'c_where']
GRID = ("background-image:linear-gradient({c} 1.5px,transparent 1.5px),linear-gradient(90deg,{c} 1.5px,transparent 1.5px);"
        "background-size:56px 56px;background-color:{g}")

def light(g, grid=None, mark='#1A242E0a'):
    bg = GRID.format(c=grid, g=g) if grid else f'background:{g}'
    return f"""
.f.indigo{{{bg}}}
.hl{{color:#1A242E}}.hl h1 .p,.wm span{{color:#CC4D3C}}.wm{{color:#1A242E}}.mark{{color:{mark}}}
.fade{{background:linear-gradient({g}00 0%,{g}e6 55%,{g} 80%)!important}}
.lift,.pop,.pill{{box-shadow:0 26px 50px #1A242E33,0 0 0 2px #1A242E10!important}}
.phone{{filter:drop-shadow(0 30px 50px #1A242E30)}}
.cs{{stroke:#1A242E!important}}
"""

def dark(g, accent='#FF7A66', text='#fff', grid=None, mark='#ffffff0a'):
    bg = GRID.format(c=grid, g=g) if grid else f'background:{g}'
    return f"""
.f.indigo{{{bg}}}
.hl{{color:{text}}}.hl h1 .p,.wm span{{color:{accent}}}.wm{{color:{text}}}.mark{{color:{mark}}}
.fade{{background:linear-gradient({g}00 0%,{g}e6 55%,{g} 80%)!important}}
"""

# One colour per feature, Tiimo-style: soft fields, charcoal type.
PASTEL = {'b1': '#F6E3B4', 'c_fan': '#D9D3F5', 'b5': '#CDEBD9', 'c_where': '#F7D4C6'}

STYLES = {
    'paper':    lambda f: light('#F3F1EC', grid='#1A242E0f'),
    'pastel':   lambda f: light(PASTEL[f]),
    'coral':    lambda f: dark('#CC4D3C', accent='#1A242E'),
    'charcoal': lambda f: dark('#141A20', grid='#ffffff08'),
    'split':    lambda f: light('#F3F1EC') + """
.f.indigo{background:linear-gradient(#F3F1EC 0 52%,#4646B8 52% 100%)}
.fade{background:linear-gradient(#4646B800 0%,#4646B8e6 55%,#4646B8 80%)!important}
.wm{color:#fff}.wm span{color:#FF7A66}
""",
}

for f in FRAMES:
    src = (HERE.parent / f'{f}.html').read_text(encoding='utf-8')
    for name, css in STYLES.items():
        html = src.replace('<head>', '<head><base href="../">', 1).replace('</style>', css(f) + '</style>', 1)
        (HERE / f'{name}_{f}.html').write_text(html, encoding='utf-8')
print(len(FRAMES) * len(STYLES), 'files')
