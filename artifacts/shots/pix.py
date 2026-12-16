import sys, re, hashlib
try:
    from PIL import Image
except Exception as e:
    print("PIX_ERROR: pillow مش متاح (%s)" % e); sys.exit(0)

def bands_from_xml(xmlp):
    t = open(xmlp, encoding="utf-8", errors="replace").read()
    def box(a):
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
        return [int(v) for v in m.groups()] if m else None
    rows = []
    for tag in re.findall(r"<node\b[^>]*>", t, re.S):
        a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
        v = (a.get("text") or a.get("content-desc") or "").strip()
        b = box(a)
        if not b: continue
        if len(re.findall(r"[\u0600-\u06FF]", v)) >= 8 and (b[3] - b[1]) > 12:
            rows.append((b, v))
    rows.sort(key=lambda r: (r[0][1], -r[0][0]))
    return rows

def dist(p, q):
    return abs(p[0]-q[0]) + abs(p[1]-q[1]) + abs(p[2]-q[2])

def modal_colour(px):
    from collections import Counter
    c = Counter(px)
    return c.most_common(1)[0][0]

cmd = sys.argv[1]
if cmd == "bands":
    png, xmlp = sys.argv[2], sys.argv[3]
    img = Image.open(png).convert("RGB"); W, H = img.size
    rows = bands_from_xml(xmlp)
    if not rows:
        print("BANDS_NONE (مفيش عقد نص عربي في الشجرة)"); sys.exit(0)
    print("bands=%d size=%dx%d" % (len(rows), W, H))
    for i, (b, v) in enumerate(rows):
        x0, y0, x1, y1 = max(0, b[0]), max(0, b[1]), min(W, b[2]), min(H, b[3])
        if x1 <= x0 or y1 <= y0: continue
        crop = img.crop((x0, y0, x1, y1))
        px = list(crop.getdata())
        bg = modal_colour(px)
        ink = [p for p in px if dist(p, bg) > 90]
        coloured = [p for p in ink if (max(p) - min(p)) > 45]
        if ink:
            ir = sum(p[0] for p in ink)//len(ink); ig = sum(p[1] for p in ink)//len(ink); ib = sum(p[2] for p in ink)//len(ink)
        else:
            ir = ig = ib = -1
        mask = bytearray(len(px))
        for j, p in enumerate(px):
            mask[j] = 1 if dist(p, bg) > 90 else 0
        h = hashlib.md5(bytes(mask)).hexdigest()[:12]
        print("band%d y=%d..%d x=%d..%d bg=%d,%d,%d ink=%d,%d,%d ink_px=%d coloured_px=%d ink_md5=%s %s"
              % (i, y0, y1, x0, x1, bg[0], bg[1], bg[2], ir, ig, ib, len(ink), len(coloured), h, v[:26].replace("\n", " ")))
elif cmd == "wash":
    png, xmlp = sys.argv[2], sys.argv[3]
    img = Image.open(png).convert("RGB"); W, H = img.size
    rows = bands_from_xml(xmlp)
    if not rows:
        print("WASH_NONE (مفيش آيات في الشجرة)"); sys.exit(0)
    ty0 = min(r[0][1] for r in rows) - 20; ty1 = max(r[0][3] for r in rows) + 20
    ty0 = max(0, ty0); ty1 = min(H, ty1)
    area = img.crop((0, ty0, W, ty1)); apx = list(area.getdata()); aw = W
    bg = modal_colour(apx)
    tint = bytearray(len(apx))
    for j, p in enumerate(apx):
        d = dist(p, bg)
        tint[j] = 1 if 10 <= d <= 80 else 0
    rows_cnt = []
    for yy in range(ty1 - ty0):
        row = tint[yy*aw:(yy+1)*aw]
        rows_cnt.append(sum(row))
    thr = max(4, int(0.02 * aw))
    best = None; cur = None
    for yy, c in enumerate(rows_cnt):
        if c >= thr:
            if cur is None: cur = [yy, yy]
            else: cur[1] = yy
        else:
            if cur is not None:
                if best is None or (cur[1]-cur[0]) > (best[1]-best[0]): best = cur
                cur = None
    if cur is not None and (best is None or (cur[1]-cur[0]) > (best[1]-best[0])): best = cur
    if not best:
        print("WASH_NONE (مفيش مستطيل تلوين في منطقة النص) · bg=%d,%d,%d" % bg); sys.exit(0)
    wy0 = ty0 + best[0]; wy1 = ty0 + best[1]
    cols = []
    for xx in range(aw):
        cnt = 0
        for yy in range(best[0], best[1]+1):
            if tint[yy*aw+xx]: cnt += 1
        cols.append(cnt)
    xs = [xx for xx, c in enumerate(cols) if c >= 2]
    wx0, wx1 = (min(xs), max(xs)) if xs else (0, aw-1)
    print("wash_bbox x=%d..%d y=%d..%d bg=%d,%d,%d" % (wx0, wx1, wy0, wy1, bg[0], bg[1], bg[2]))
    pad = 30
    bx0, by0, bx1, by1 = max(0, wx0-pad), max(0, wy0-pad), min(W, wx1+pad), min(H, wy1+pad)
    box = img.crop((bx0, by0, bx1, by1)); bpx = list(box.getdata()); bw = bx1-bx0
    ink_ys = []
    for yy in range(by1-by0):
        for xx in range(bw):
            if dist(bpx[yy*bw+xx], bg) > 90:
                ink_ys.append(by0+yy); break
    ink_ys2 = []
    for yy in range(by1-by0-1, -1, -1):
        for xx in range(bw):
            if dist(bpx[yy*bw+xx], bg) > 90:
                ink_ys2.append(by0+yy); break
    if ink_ys and ink_ys2:
        top = min(ink_ys); bot = max(ink_ys2)
        print("ink_in_zone y=%d..%d · wash y=%d..%d · above=%d below=%d"
              % (top, bot, wy0, wy1, wy0-top, bot-wy1))
    else:
        print("ink_in_zone=NONE")
elif cmd == "area":
    xmlp = sys.argv[2]
    rows = bands_from_xml(xmlp)
    if not rows:
        print("NONE"); sys.exit(0)
    x0 = min(r[0][0] for r in rows); y0 = min(r[0][1] for r in rows)
    x1 = max(r[0][2] for r in rows); y1 = max(r[0][3] for r in rows)
    print("%d %d %d %d" % (x0, max(0, y0-16), x1, y1+16))
elif cmd == "margin":
    png = sys.argv[2]
    img = Image.open(png).convert("RGB"); W, H = img.size
    def scan(x_from, x_to):
        hits = []
        for x in range(x_from, x_to):
            ys = []
            for y in range(0, H, 2):
                q = img.getpixel((x, y))
                if (max(q) - min(q)) > 30 and max(q) > 60:
                    ys.append(y)
            if len(ys) > 8:
                hits.append((x, len(ys), min(ys), max(ys)))
        return hits
    right = scan(max(0, W - 60), W)
    left = scan(0, min(60, W))
    def rep(tag, hits):
        if not hits:
            print("%s_bar=NONE" % tag); return
        xs = [h[0] for h in hits]
        ys0 = min(h[2] for h in hits); ys1 = max(h[3] for h in hits)
        px = sum(h[1] for h in hits)
        print("%s_bar x=%d..%d (من الحافة اليمين %d..%d) y=%d..%d px=%d"
              % (tag, min(xs), max(xs), W - 1 - max(xs), W - 1 - min(xs), ys0, ys1, px))
    print("size=%dx%d" % (W, H))
    rep("right", right)
    rep("left", left)
elif cmd == "disc":
    png, xmlp, tag = sys.argv[2], sys.argv[3], sys.argv[4]
    img = Image.open(png).convert("RGB"); W, H = img.size
    t = open(xmlp, encoding="utf-8", errors="replace").read()
    found = 0
    for tnode in re.findall(r"<node\b[^>]*>", t, re.S):
        a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tnode))
        v = (a.get("text") or a.get("content-desc") or "").strip()
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
        if not m: continue
        digits = re.findall(r"[\u0660-\u0669\u06F0-\u06F9]", v)
        if not digits or len(digits) > 3 or len(v) > 4: continue
        x0, y0, x1, y1 = (int(z) for z in m.groups())
        if (x1 - x0) > 90 or (y1 - y0) > 90: continue
        found += 1
        pad = 10
        cx0, cy0 = max(0, x0 - pad), max(0, y0 - pad)
        cx1, cy1 = min(W, x1 + pad), min(H, y1 + pad)
        c = img.crop((cx0, cy0, cx1, cy1))
        c.save("disc_%s_%d_1x.png" % (tag, found))
        c3 = c.resize((c.size[0] * 3, c.size[1] * 3), Image.LANCZOS)
        c3.save("disc_%s_%d_3x.png" % (tag, found))
        print("disc%d bbox=%d,%d,%d,%d w=%d h=%d text=%s files=disc_%s_%d_1x.png/3x"
              % (found, x0, y0, x1, y1, x1 - x0, y1 - y0, v, tag, found))
    if found == 0:
        print("discs=NONE (مفيش عقد أرقام صغيرة في الشجرة)")
elif cmd == "navpatch":
    png, tag = sys.argv[2], sys.argv[3]
    img = Image.open(png).convert("RGB"); W, H = img.size
    rect = (440, 2160, 640, 2280)
    x0, y0, x1, y1 = rect[0], rect[1], min(W, rect[2]), min(H, rect[3])
    c = img.crop((x0, y0, x1, y1)); px = list(c.getdata()); n = len(px)
    r = sum(q[0] for q in px)//n; g = sum(q[1] for q in px)//n; b = sum(q[2] for q in px)//n
    c.save("navpatch_%s.png" % tag)
    print("navpatch_%s rect=%d,%d,%d,%d rgb=%d,%d,%d" % (tag, x0, y0, x1, y1, r, g, b))
elif cmd == "crop1":
    png = sys.argv[2]
    x0, y0, x1, y1 = (int(v) for v in sys.argv[3:7])
    out = sys.argv[7]
    img = Image.open(png).convert("RGB")
    x0 = max(0, x0); y0 = max(0, y0); x1 = min(img.size[0], x1); y1 = min(img.size[1], y1)
    c = img.crop((x0, y0, x1, y1))
    c.save(out)
    print("crop1 %s %dx%d" % (out, c.size[0], c.size[1]))
elif cmd == "crop":
    png = sys.argv[2]
    x0, y0, x1, y1 = (int(v) for v in sys.argv[3:7])
    out = sys.argv[7]
    img = Image.open(png).convert("RGB")
    x0 = max(0, x0); y0 = max(0, y0); x1 = min(img.size[0], x1); y1 = min(img.size[1], y1)
    c = img.crop((x0, y0, x1, y1))
    c = c.resize((c.size[0]*2, c.size[1]*2), Image.LANCZOS)
    c.save(out)
    print("crop %s %dx%d" % (out, c.size[0], c.size[1]))

