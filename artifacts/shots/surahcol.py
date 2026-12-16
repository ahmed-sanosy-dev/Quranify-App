import sys, collections
from PIL import Image
im = Image.open(sys.argv[1]).convert('RGB')
W, H = im.size
cnt = collections.Counter(im.getdata())
bg = cnt.most_common(1)[0][0]
def lum(c):
    def f(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])
def cr(a, b):
    l1, l2 = sorted((lum(a), lum(b)), reverse=True)
    return (l1 + 0.05) / (l2 + 0.05)
def far(c):
    return sum(abs(a - b) for a, b in zip(c, bg)) > 90
def sat(c):
    return max(c) - min(c) > 45
normal = collections.Counter(); marked = collections.Counter()
for c, n in cnt.most_common(600):
    if not far(c) or n < 40:
        continue
    (marked if sat(c) else normal)[c] += n
ncol = normal.most_common(1)[0][0] if normal else None
mcol = marked.most_common(1)[0][0] if marked else None
out = ['bg=#%02X%02X%02X' % bg]
if ncol:
    out.append('text=#%02X%02X%02X cr=%.2f:1' % (ncol[0], ncol[1], ncol[2], cr(ncol, bg)))
if mcol:
    out.append('marked=#%02X%02X%02X cr=%.2f:1' % (mcol[0], mcol[1], mcol[2], cr(mcol, bg)))
# لون القرص/الحلقة: أكتر لون مشبع في الشريط الشمال (الأقراص)
strip = collections.Counter()
for x in range(int(W * 0.04), int(W * 0.17)):
    for y in range(int(H * 0.18), int(H * 0.72)):
        c = im.getpixel((x, y))
        if far(c) and sat(c):
            strip[c] += 1
if strip:
    rc = strip.most_common(1)[0][0]
    out.append('disc=#%02X%02X%02X cr=%.2f:1' % (rc[0], rc[1], rc[2], cr(rc, bg)))
print(' '.join(out))
