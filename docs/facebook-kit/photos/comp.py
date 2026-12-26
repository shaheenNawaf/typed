"""Put a real app screen onto a generated photo's green phone screen.
  python comp.py <photo.jpg> <screen.png> <out.png> [x_max]
The green pixels become the alpha, so fingers, the notch and glare stay on top."""
import sys
import numpy as np
from PIL import Image, ImageFilter

photo, screen, out = sys.argv[1:4]
xmax = int(sys.argv[4]) if len(sys.argv) > 4 else None
P = Image.open(photo).convert('RGB')
a = np.asarray(P).astype(int)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
gm = (g > 110) & (g > r + 40) & (g > b + 40)
if xmax:
    gm[:, xmax:] = False
ys, xs = np.nonzero(gm)
y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()


def fit(pts):
    p = np.array(pts, float)
    return np.polyfit(p[:, 0], p[:, 1], 1)


rows = range(int(y0 + (y1 - y0) * .2), int(y0 + (y1 - y0) * .8), 4)
L = fit([(y, np.nonzero(gm[y])[0].min()) for y in rows])
R = fit([(y, np.nonzero(gm[y])[0].max()) for y in rows])
side = [x for x in range(int(x0 + (x1 - x0) * .12), int(x0 + (x1 - x0) * .3), 2)] + \
       [x for x in range(int(x0 + (x1 - x0) * .7), int(x0 + (x1 - x0) * .88), 2)]
T = fit([(x, np.nonzero(gm[:, x])[0].min()) for x in side])
mid = range(int(x0 + (x1 - x0) * .25), int(x0 + (x1 - x0) * .75), 3)
B = fit([(x, np.nonzero(gm[:, x])[0].max()) for x in mid])


def inter(xf, yf):
    a_, b_ = xf; c, d = yf
    y = (c * b_ + d) / (1 - c * a_)
    return a_ * y + b_, y


quad = [inter(L, T), inter(R, T), inter(R, B), inter(L, B)]
S = Image.open(screen).convert('RGB').crop((14, 14, 736, 1652))
# Keep the screenshot's proportions: crop to the photo screen's aspect, never stretch.
qw = (np.hypot(*np.subtract(quad[1], quad[0])) + np.hypot(*np.subtract(quad[2], quad[3]))) / 2
qh = (np.hypot(*np.subtract(quad[3], quad[0])) + np.hypot(*np.subtract(quad[2], quad[1]))) / 2
sw, sh = S.size
if sw / sh > qw / qh:
    nw = round(sh * qw / qh); S = S.crop(((sw - nw) // 2, 0, (sw - nw) // 2 + nw, sh))
else:
    S = S.crop((0, 0, sw, round(sw * qh / qw)))
print('screen aspect', round(sw / sh, 3), 'photo screen aspect', round(qw / qh, 3))
w, h = S.size
src = [(0, 0), (w, 0), (w, h), (0, h)]
# PIL perspective maps output -> input
A = []
for (X, Y), (u, v) in zip(quad, src):
    A += [[X, Y, 1, 0, 0, 0, -u * X, -u * Y], [0, 0, 0, X, Y, 1, -v * X, -v * Y]]
coef = np.linalg.solve(np.array(A, float), np.array([c for p in src for c in p], float))
warped = S.transform(P.size, Image.PERSPECTIVE, tuple(coef), Image.BICUBIC)
alpha = Image.fromarray((gm * 255).astype('uint8')).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.2))
# keep the photo's light: multiply a little of the green's brightness variation back in
lum = np.asarray(P.convert('L')).astype(float)
gl = lum[gm].mean()
shade = np.clip(lum / gl, .85, 1.12)
wa = np.asarray(warped).astype(float) * shade[..., None]
warped = Image.fromarray(np.clip(wa, 0, 255).astype('uint8'))
P.paste(warped, (0, 0), alpha)
# Despill: the green screen tints the bezel and frame. In a band around the
# screen, pull green down to the brighter of red and blue.
band = np.asarray(Image.fromarray((gm * 255).astype('uint8')).filter(ImageFilter.MaxFilter(61))) > 0
a2 = np.asarray(P).astype(int)
cap = (a2[..., 0] + a2[..., 2]) // 2 + 2
sp = band & ~(np.asarray(alpha) > 250) & (a2[..., 1] > cap)
a2[..., 1] = np.where(sp, cap, a2[..., 1])
P = Image.fromarray(np.clip(a2, 0, 255).astype('uint8'))
P.save(out)
print('quad', [tuple(round(v) for v in q) for q in quad])
