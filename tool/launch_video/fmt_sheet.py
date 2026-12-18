"""Contact sheet for a format's check stills: python -E fmt_sheet.py <X> <total> <t1,t2,...> <out.jpg>
Each still is 270x480 with its time labelled (frames read from build/launch_video/format-<X>/frames)."""
import sys
from PIL import Image, ImageDraw, ImageFont
X, total, times, out = sys.argv[1], sys.argv[2], [float(t) for t in sys.argv[3].split(',')], sys.argv[4]
cols = 6
rows = (len(times) + cols - 1) // cols
try:
    font = ImageFont.truetype('arial.ttf', 20)
except OSError:
    font = ImageFont.load_default()
sheet = Image.new('RGB', (cols * 276 + 6, rows * 508 + 6), (30, 30, 30))
d = ImageDraw.Draw(sheet)
for i, t in enumerate(times):
    im = Image.open(f'build/launch_video/format-{X}/frames/{round(t * 30):05d}.jpg').convert('RGB').resize((270, 480), Image.LANCZOS)
    x, y = 6 + (i % cols) * 276, 6 + (i // cols) * 508
    sheet.paste(im, (x, y))
    d.text((x + 4, y + 484), f'{t:.2f}s  (format {X}, total {total}s)' if i == 0 else f'{t:.2f}s', fill=(255, 255, 255), font=font)
sheet.save(out, quality=88)
