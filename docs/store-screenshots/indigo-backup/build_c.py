"""Finance, Tasks and Notes frames, plus the all-in-one fan and a two-frame
panorama: version B's look (real screens, lifted rows, glance-sized chips,
the typed. logo on every frame).

Screens come from integration_test/store_shots_test.dart (dark):
  m_simple, m_advanced, m_categories, m_budgets, m_ledger   Finance
  t_tasks, t_swipe_done, t_swipe_tomorrow                   Tasks
  n_notes, n_listening, n_review                            Notes
  home_609pm                                                Home

  python -E build_c.py          # writes c_*.html and pano.html
  node shoot.js <html> <png>    # 1080x1920; pano.html is 2160x1920
"""
from build import FONTS, R, TL, TR, card, pill
from build_b import CSS_B, GROUND_END, HERE, frame, lift, phone

C = '#3CA06B'   # money green
I = '#5B5BD6'   # indigo


def pop(style, icon, color, title, sub, strokes=TL):
    return card('', style, icon, color, title, sub, None, strokes)


# --- All in one ------------------------------------------------------------

# Three phones fanned from the bottom, a label over each.
def fanned(screen, bx, by, rot, scale, z=1, time='6:09'):
    return phone(screen, bx - 375, by - 1666, time=time, z=z,
                 tf=f'transform-origin:50% 100%;transform:rotate({rot}deg) scale({scale})')


frame('c_fan', 'indigo',
      f'<span class="lt">Notes, to-dos,</span><br>money. One app{R}',
      fanned('n_notes', 290, 1980, -10, 0.76)
      + fanned('m_simple', 790, 1980, 10, 0.76)
      + fanned('t_tasks', 540, 1960, 0, 0.88, z=2)
      + pill('left:40px;top:780px;transform:rotate(-6deg)', 'description', 'Notes')
      + pill('left:400px;top:430px;transform:rotate(-2deg)', 'check_circle', 'To-dos')
      + pill('left:760px;top:780px;transform:rotate(5deg)', 'account_balance_wallet', 'Money', 'g'))

# --- Finance ---------------------------------------------------------------

# Where it went: Advanced, Top categories lifted; the delta chip spelled out
# in full (on a phone the app cuts it to "Spending down 38% from last…").
P = (165, 420, 0, 1.0)
frame('c_where', 'indigo',
      f'<span class="lt">See where</span><br>it all went{R}',
      phone('m_categories', *P[:2])
      + lift('m_categories', (49, 1370, 1184, 1864), P, m=1.2, dx=-20)
      + pop('left:48px;top:1000px;transform:rotate(-4deg)', 'trending_down', C,
            'Spending down 38%', 'from last month'))

# Budgets: phone cut by the top edge, both budget cards lifted, headline under.
P = (165, -440, 0, 1.0)
frame('c_budget', 'indigo',
      f'<span class="lt">Set a limit{R}</span><br>Watch it fill{R}',
      phone('m_budgets', *P[:2])
      + lift('m_budgets', (49, 1512, 1183, 1794), P, m=1.38, dx=-30, dy=-20)
      + lift('m_budgets', (49, 1842, 1183, 2124), P, m=1.38, dx=30, dy=20),
      hl='top:1330px', logo='r', fade=False)

# The ledger: a money note, every entry by day; its totals pulled out left.
P = (250, 440, 0, 1.18)
frame('c_ledger', 'indigo',
      f'<span class="lt">Every peso,</span><br>accounted for{R}',
      phone('m_ledger', *P[:2])
      + lift('m_ledger', (118, 650, 1152, 1108), P, m=1.16, dx=-60, radius=50))

# --- Tasks -----------------------------------------------------------------

# Swipe: right is Done, left is Tomorrow, two real mid-swipe rows lifted.
P = (202, 480, 0, 0.9)
frame('c_swipe', 'indigo',
      f'<span class="lt">Swipe{R}</span><br>Done{R}',
      phone('t_tasks', *P[:2], scale=P[3])
      + lift('t_swipe_done', (48, 640, 1188, 850), P, m=1.42, dx=30)
      + lift('t_swipe_tomorrow', (48, 1780, 1188, 1985), P, m=1.42, dx=-30))

# Every list at a glance: zoomed in, off the right edge.
P = (120, 470, 0, 1.3)
frame('c_lists', 'indigo',
      f'<span class="lt">Every list,</span><br>one glance{R}',
      phone('t_tasks', *P[:2], scale=P[3])
      + pop('left:48px;top:1330px;transform:rotate(-4deg)', 'checklist', I,
            '5 open · 2 lists', 'Today · Errands'))

# Nothing slips: the Errands card, with yesterday's bill, tipped out.
P = (150, -330, -6, 1.0)
frame('c_slips', 'indigo',
      f'<span class="lt">Nothing</span><br>slips{R}',
      phone('t_tasks', *P[:2], rot=P[2], scale=P[3])
      + lift('t_tasks', (48, 1679, 1185, 2371), P, m=1.3, dx=-30, rot=4),
      hl='top:1420px', logo='r', fade=False)

# --- Notes -----------------------------------------------------------------

# The Notes page: a list, a voice note and a money note, lifted in turn.
P = (165, 470, 0, 1.0)
frame('c_notes', 'indigo',
      f'<span class="lt">All of it,</span><br>kept in Notes{R}',
      phone('n_notes', *P[:2])
      + lift('n_notes', (48, 417, 1188, 789), P, m=1.3, dx=-40, rot=-2)
      + lift('n_notes', (48, 819, 1188, 1191), P, m=1.3, dx=40, dy=20, rot=2, z=6)
      + lift('n_notes', (48, 1573, 1188, 1947), P, m=1.3, dx=-40, dy=-40, rot=-2, z=7))

# Think out loud: the voice sheet hearing it, then the note it becomes.
P = (240, 430, 0, 0.8)
frame('c_talk', 'indigo',
      f'<span class="lt">Think out loud{R}</span><br>Get a note{R}',
      phone('n_review', *P[:2], scale=P[3])
      + lift('n_listening', (24, 1860, 1212, 2370), P, m=1.62, dy=-660, rot=-3, radius=60)
      + lift('n_review', (24, 1716, 1212, 2240), P, m=1.5, dy=-40, rot=2, radius=60, z=6))

# --- Panorama: one phone across two frames ---------------------------------

PANO_CSS = CSS_B + 'html,body,.f{width:2160px}'
Pp = (600, 470, -8, 1.12)
dock = lift('home_609pm', (150, 2400, 1092, 2604), Pp, m=1.45, radius=96, z=6)
# Re-place the dock lift by hand: centred in the right frame, low.
dk, dw, dh = 0.58414 * 1.12 * 1.45, 942, 204
w, h = dw * dk, dh * dk
dock = (f'<div class="lift" style="left:{1620 - w / 2:.0f}px;top:1330px;width:{w:.0f}px;height:{h:.0f}px;'
        f'border-radius:{h / 2:.0f}px;z-index:6;transform:rotate(-3deg);'
        f'background-image:url(screens/home_609pm.png);background-size:{1236 * dk:.1f}px auto;'
        f'background-position:{-150 * dk:.1f}px {-2400 * dk:.1f}px"></div>')
x0 = 1620 - w / 2
tab = [(255, 'Today'), (422, 'Notes'), (591, 'Money'), (758, 'Tasks')]
labels = ''.join(
    f'<div class="pill" style="left:{x0 + (ix - 150) * dk - 92:.0f}px;top:{1180 if k % 2 == 0 else 1600}px;'
    f'padding:18px 30px;font-size:38px;transform:rotate(-3deg)">{t}</div>'
    for k, (ix, t) in enumerate(tab))
end = GROUND_END['indigo']
pano = (f'<!DOCTYPE html><html><head><meta charset="utf-8">{FONTS}<style>{PANO_CSS}'
        '.f.indigo{background:radial-gradient(120% 80% at 70% 10%,#6B6BE0 0%,#5B5BD6 45%,#4646B8 100%)}'
        '</style></head><body><div class="f indigo"><div class="mark">t.</div>'
        f'<div class="hl"><h1><span class="lt">Your day, notes,</span><br>money and tasks{R}</h1></div>'
        f'<div class="hl" style="left:1164px"><h1><span class="lt">All of it,</span><br>a thumb away{R}</h1></div>'
        + phone('home_609pm', *Pp[:2], rot=Pp[2], scale=Pp[3])
        + dock + labels
        + f'<div class="fade" style="background:linear-gradient({end}00 0%,{end}e6 55%,{end} 80%)"></div>'
        '<div class="wm">typed<span>.</span></div>'
        '<div class="wm r">typed<span>.</span></div>'
        '</div></body></html>')
(HERE / 'pano.html').write_text(pano, encoding='utf-8')
