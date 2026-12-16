import sys, collections
from PIL import Image
im = Image.open(sys.argv[1]).convert('RGB')
W, H = im.size
cnt = collections.Counter(im.getdata())
bg = cnt.most_common(1)[0][0]
pts = []
for c, n in cnt.most_common(400):
    if n < 200: continue
    if sum(abs(a - b) for a, b in zip(c, bg)) < 100: continue
    if max(c) - min(c) < 45: continue
    for y in range(0, H, 3):
        for x in range(0, W, 3):
            if im.getpixel((x, y)) == c:
                pts.append(y)
                break
if not pts:
    print('mark=NONE'); sys.exit(0)
pts.sort()
print('mark_y_min=%d mark_y_max=%d mark_y_centre=%d px=%d' % (pts[0], pts[-1], pts[len(pts)//2], len(pts)))
