import sys
from collections import deque
try:
    from PIL import Image
except Exception:
    print("MEASURE=NO_PIL"); sys.exit(0)
im = Image.open(sys.argv[1]).convert("RGB")
W, H = im.size
px = im.load()
def is_accent(x, y):
    r, g, b = px[x, y]
    return abs(r - 47) <= 26 and abs(g - 216) <= 26 and abs(b - 168) <= 26
S = 4
w, h = W // S, H // S
seen = [[False] * w for _ in range(h)]
comps = []
for y in range(h):
    for x in range(w):
        if seen[y][x] or not is_accent(x * S, y * S): continue
        q = deque([(x, y)]); seen[y][x] = True
        n = 0; minx = maxx = x; miny = maxy = y
        while q:
            cx, cy = q.popleft(); n += 1
            if cx < minx: minx = cx
            if cx > maxx: maxx = cx
            if cy < miny: miny = cy
            if cy > maxy: maxy = cy
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = cx + dx, cy + dy
                if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and is_accent(nx * S, ny * S):
                    seen[ny][nx] = True; q.append((nx, ny))
        comps.append((n, minx * S, miny * S, maxx * S, maxy * S))
# الزرار لازم يبقى دايرة كبيرة (>=60x60 بكسل) — أيقونة التبويب النشط 24x28 فمش بتتحسب.
big = [c for c in comps if (c[3] - c[1]) >= 60 and (c[4] - c[2]) >= 60 and c[2] >= int(H * 0.5)]
big.sort(key=lambda c: -c[0])
if big:
    n, ax1, ay1, ax2, ay2 = big[0]
    print("accent_card_box=%d,%d,%d,%d" % (ax1, ay1, ax2, ay2))
    print("accent_card_center=%d %d" % ((ax1 + ax2) // 2, (ay1 + ay2) // 2))
else:
    print("accent_card_box=NONE"); ax1 = ax2 = ay1 = ay2 = None
def border_run(y):
    n = 0
    for x in range(40, W - 40, 2):
        r, g, b = px[x, y]
        if abs(r - 12) <= 14 and abs(g - 46) <= 14 and abs(b - 36) <= 14: n += 1
    return n
long_rows = [y for y in range(int(H * 0.5), H) if border_run(y) > 200]
if big and long_rows:
    above = [y for y in long_rows if y < ay1]
    below = [y for y in long_rows if y > ay2]
    top = max(above) if above else None
    bot = min(below) if below else None
    print("card_top=%s" % (top if top is not None else "NONE"))
    print("card_bottom=%s" % (bot if bot is not None else "NONE"))
    print("card_height_px=%s" % ((bot - top) if (top is not None and bot is not None) else "NONE"))
else:
    print("card_top=NONE"); print("card_bottom=NONE"); print("card_height_px=NONE"); top = None
def ink(y):
    n = 0
    for x in range(40, W - 40, 2):
        r, g, b = px[x, y]
        if r > 150 and g > 140 and b > 120: n += 1
    return n
limit = top if top is not None else int(H * 0.90)
ink_rows = [y for y in range(200, limit) if ink(y) >= 8]
if ink_rows:
    last = max(ink_rows)
    print("last_ink_y=%d" % last)
    print("gap_px=%s" % ((top - last) if top is not None else "NONE"))
    print("overlap_px=%s" % (max(0, last - top) if top is not None else "NONE"))
else:
    print("last_ink_y=NONE"); print("gap_px=NONE"); print("overlap_px=NONE")
print("card_present=%s" % ("YES" if big else "NO"))
print("screen=%dx%d" % (W, H))
