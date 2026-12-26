"""Render one app screen (status bar included) as a flat 750x1666 phone image for comp.py.
  python -E mkscr.py <screen> [airplane] [time]   -> facebook-kit/photos/scr_<screen>[_air].png"""
import sys, subprocess
sys.path.insert(0, 'C:/Users/shahe/personal-projects/typed/docs/store-screenshots')
import os; os.chdir('C:/Users/shahe/personal-projects/typed/docs/store-screenshots')
from build import CSS, FONTS, phone
name = sys.argv[1]; air = len(sys.argv) > 2 and sys.argv[2] == 'air'; t = sys.argv[3] if len(sys.argv) > 3 else '6:09'
css = CSS + '.phone{box-shadow:none!important}.phone::after{display:none}.scr{height:1638px;border-radius:0}html,body{width:750px;height:1666px}'
html = (f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{css}</style></head><body>'
        + phone(name, 0, 0, 0, airplane=air, time=t).replace('src="screens/', 'src="file:///C:/Users/shahe/personal-projects/typed/docs/store-screenshots/screens/') + '</body></html>')
stem = f'scr_{name}' + ('_air' if air else '')
out = 'C:/Users/shahe/personal-projects/typed/docs/facebook-kit/photos/'
open(out + stem + '.html', 'w', encoding='utf-8').write(html)
subprocess.run(['node', 'shoot.js', out + stem + '.html', out + stem + '.png', '750', '1666'], check=True)
os.remove(out + stem + '.html'); print(stem)
