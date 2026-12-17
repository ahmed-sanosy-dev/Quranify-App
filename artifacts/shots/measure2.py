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
    return abs(r - 47) <= 34 and abs(g - 216) <= 34 and abs(b - 168) <= 34
S = 4
w, h = W // S, H // S
seen = [[False] * w for _ in range(h)]
boxes = []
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
        boxes.append((n, minx * S, miny * S, maxx * S, maxy * S))
# الزرار ممكن يبقى دايرة مليانة أو إطار مفرّغ: بنقبل أي كتلة >= 40x40 في نطاق الكارت.
btn = [b for b in boxes if (b[3] - b[1]) >= 40 and (b[4] - b[2]) >= 40 and b[2] >= int(H * 0.5)]
btn.sort(key=lambda b: -b[0])
if btn:
    n, ax1, ay1, ax2, ay2 = btn[0]
    print("button_box=%d,%d,%d,%d" % (ax1, ay1, ax2, ay2))
    print("button_center=%d %d" % ((ax1 + ax2) // 2, (ay1 + ay2) // 2))
else:
    print("button_box=NONE")
def border(y):
    n = 0
    for x in range(40, W - 40, 2):
        r, g, b = px[x, y]
        if abs(r - 12) <= 14 and abs(g - 46) <= 14 and abs(b - 36) <= 14: n += 1
    return n
long_rows = [y for y in range(int(H * 0.45), H) if border(y) > 200]
card_top = card_bottom = bar_top = None
if long_rows:
    groups = []
    cur = [long_rows[0]]
    for y in long_rows[1:]:
        if y - cur[-1] <= 4: cur.append(y)
        else: groups.append(cur); cur = [y]
    groups.append(cur)
    # كل حد = مجموعة صفوف متلاصقة. الكارت = أول مجموعتين (حد علوي وحد سفلي)،
    # والمجموعة اللي بعدها = حد شريط الصفحة السفلي.
    if len(groups) >= 3:
        card_top = groups[0][0]; card_bottom = groups[1][-1]; bar_top = groups[2][0]
    elif len(groups) == 2:
        card_top = groups[0][0]; card_bottom = groups[1][-1]; bar_top = None
    elif len(groups) == 1:
        card_top = None; card_bottom = None; bar_top = groups[0][0]
print("card_top=%s" % (card_top if card_top is not None else "NONE"))
print("card_bottom=%s" % (card_bottom if card_bottom is not None else "NONE"))
print("card_height_px=%s" % ((card_bottom - card_top) if (card_top is not None and card_bottom is not None) else "NONE"))
print("bar_top=%s" % (bar_top if bar_top is not None else "NONE"))
print("gap_card_to_bar=%s" % ((bar_top - card_bottom) if (bar_top is not None and card_bottom is not None) else "NONE"))
def ink(y):
    n = 0
    for x in range(40, W - 40, 2):
        r, g, b = px[x, y]
        if r > 150 and g > 140 and b > 120: n += 1
    return n
limit = card_top if card_top is not None else int(H * 0.90)
ink_rows = [y for y in range(200, limit) if ink(y) >= 8]
if ink_rows:
    last = max(ink_rows)
    print("last_ink_y=%d" % last)
    print("gap_px=%s" % ((card_top - last) if card_top is not None else "NONE"))
    print("overlap_px=%s" % (max(0, last - card_top) if card_top is not None else "NONE"))
else:
    print("last_ink_y=NONE"); print("gap_px=NONE"); print("overlap_px=NONE")
print("card_present=%s" % ("YES" if card_top is not None else "NO"))
# إطار الصفحة: أول خط حدود في النص العلوي، وآخر خط قبل الشريط السفلي
upper = [y for y in range(100, int(H * 0.35)) if border(y) > 200]
print("page_frame_top=%s" % (min(upper) if upper else "NONE"))
frame_bottom = bar_top
print("page_frame_bottom=%s" % (frame_bottom if frame_bottom is not None else "NONE"))
if card_top is not None and frame_bottom is not None and upper:
    ph = frame_bottom - min(upper)
    ch = card_bottom - card_top
    print("page_band_height=%d" % ph)
    print("card_of_page_pct=%.1f" % (100.0 * ch / ph))
# إطار الصفحة بلونه (42,56,52) — لون مختلف عن لون الكارت (12,46,36)
def frame_px(y):
    n = 0
    for x in range(0, W, 2):
        r, g, b = px[x, y]
        if abs(r - 42) <= 12 and abs(g - 56) <= 12 and abs(b - 52) <= 12: n += 1
    return n
frows = [y for y in range(100, H) if frame_px(y) > 200]
frame_top = frame_bottom = None
fgroups = []
if frows:
    cur = [frows[0]]
    for y in frows[1:]:
        if y - cur[-1] <= 4: cur.append(y)
        else: fgroups.append(cur); cur = [y]
    fgroups.append(cur)
    print("frame_row_groups=%s" % ",".join("%d-%d" % (g[0], g[-1]) for g in fgroups[:6]))
    frame_top = fgroups[0][0]; frame_bottom = fgroups[-1][-1]
print("frame_top=%s" % (frame_top if frame_top is not None else "NONE"))
print("frame_bottom=%s" % (frame_bottom if frame_bottom is not None else "NONE"))
if frame_top is not None and frame_bottom is not None and card_top is not None and frame_bottom > frame_top:
    fband = frame_bottom - frame_top
    print("frame_band_px=%d" % fband)
    print("card_of_frame_pct=%.1f" % (100.0 * (card_bottom - card_top) / fband))
else:
    print("frame_band_px=NONE"); print("card_of_frame_pct=NONE")

# ظل تحت الكارت؟ صفوف أغمق من خلفية الصفحة (6,18,15) بين آخر الكارت والشريط
if card_top is not None and frame_bottom is not None:
    shadow_rows = []
    for y in range(card_bottom + 1, frame_bottom):
        n = 0
        for x in range(60, W - 60, 2):
            r, g, b = px[x, y]
            if r <= 3 and g <= 10 and b <= 8: n += 1
        if n > 300: shadow_rows.append(y)
    print("shadow_rows=%d" % len(shadow_rows))
    print("shadow_width_px=%s" % ((max(shadow_rows) - min(shadow_rows)) if shadow_rows else 0))
else:
    print("shadow_rows=NONE"); print("shadow_width_px=NONE")
# آخر سطر مقطوع؟ كتل النص فوق الكارت ومقارنة آخر كتلة بوسيط السطور
def ink_row(y):
    n = 0
    for x in range(40, W - 40, 2):
        r, g, b = px[x, y]
        if r > 150 and g > 140 and b > 120: n += 1
    return n
limit_y = card_top if card_top is not None else int(H * 0.90)
lbands = []
lcur = []
for y in range(200, limit_y):
    if ink_row(y) >= 8: lcur.append(y)
    else:
        if lcur: lbands.append((lcur[0], lcur[-1])); lcur = []
if lcur: lbands.append((lcur[0], lcur[-1]))
lheights = [b[1] - b[0] + 1 for b in lbands]
print("line_bands=%d" % len(lbands))
if len(lbands) >= 3:
    lmed = sorted(lheights[:-1])[len(lheights[:-1]) // 2]
    llast = lheights[-1]
    print("line_band_median_px=%d" % lmed)
    print("last_line_band_px=%d" % llast)
    print("line_band_ratio=%.2f" % (float(llast) / lmed if lmed else 0.0))
else:
    print("line_band_median_px=NONE"); print("last_line_band_px=NONE"); print("line_band_ratio=NONE")

# نص الصفحة بيبان جوه الكارت؟ مش لون — تباين. شريط جوه الكارت بره اللافتات والزرار:
# جدار مصمت = انحراف معياري ~0، ونص شبح = تباين. (v1.0.11: 0.93/1.10 · v1.0.12: 0.00)
gap_for_strip = (card_top - last) if (card_top is not None and 'last' in dir()) else None
if card_top is not None and card_bottom is not None and gap_for_strip is not None and gap_for_strip < 60:
    svals = []
    y_end = min(card_bottom - 39, 2045)
    for y in range(card_top + 12, y_end):
        for x in range(95, 360):
            r, g, b = px[x, y]
            svals.append(max(r, g, b))
    if len(svals) > 100:
        mean = sum(svals) / float(len(svals))
        var = sum((v - mean) ** 2 for v in svals) / float(len(svals))
        print("card_strip_n=%d" % len(svals))
        print("card_strip_mean=%.2f" % mean)
        print("card_strip_stddev=%.2f" % (var ** 0.5))
        print("card_strip_max=%d" % max(svals))
        print("card_strip_applicable=YES")
    else:
        print("card_strip_n=0"); print("card_strip_mean=NONE"); print("card_strip_stddev=NONE"); print("card_strip_max=NONE")
else:
    print("card_strip_applicable=NO")
    print("card_strip_n=0"); print("card_strip_mean=N/A"); print("card_strip_stddev=N/A"); print("card_strip_max=N/A")
print("screen=%dx%d" % (W, H))
