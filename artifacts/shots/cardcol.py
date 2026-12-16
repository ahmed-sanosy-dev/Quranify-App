import sys, re, collections
from PIL import Image
xml, png = sys.argv[1], sys.argv[2]
try:
    s = open(xml, encoding='utf-8', errors='ignore').read()
except Exception:
    print('CARD_NODE=NONE (مفيش ملف شجرة)'); sys.exit(0)
boxes = []
for m in re.finditer(r'resource-id="com\.tarteel\.app:id/(adhan_card[a-z_]*)"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', s):
    boxes.append(tuple(int(x) for x in m.groups()[1:]))
if not boxes:
    print('CARD_NODE=NONE'); sys.exit(0)
x0 = min(b[0] for b in boxes); y0 = min(b[1] for b in boxes)
x1 = max(b[2] for b in boxes); y1 = max(b[3] for b in boxes)
im = Image.open(png).convert('RGB')
W, H = im.size
sx, sy = W / 1080.0, H / 2400.0
x0, x1 = int(x0 * sx), int(x1 * sx); y0, y1 = int(y0 * sy), int(y1 * sy)
inner = im.crop((x0 + 12, y0 + 12, x1 - 12, y1 - 12))
cnt = collections.Counter(inner.getdata())
bg = cnt.most_common(1)[0][0]
ink = None
for col, n in cnt.most_common(60):
    if sum(abs(a - b) for a, b in zip(col, bg)) > 60 and n > 200:
        ink = col; break
def lum(c):
    def f(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])
cr = 0.0
if ink:
    l1, l2 = sorted((lum(bg), lum(ink)), reverse=True)
    cr = (l1 + 0.05) / (l2 + 0.05)
i = ink or (0, 0, 0)
print('CARD_NODES=%d bbox=%d,%d-%d,%d bg=#%02X%02X%02X ink=#%02X%02X%02X contrast=%.2f:1' % (
    len(boxes), x0, y0, x1, y1, bg[0], bg[1], bg[2], i[0], i[1], i[2], cr))
