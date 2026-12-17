import sys, re, math
from collections import Counter
try:
    from PIL import Image
except Exception:
    print("contrast=NO_PIL"); sys.exit(0)
xml, png = sys.argv[1], sys.argv[2]
def lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
def L(r, g, b): return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
def ratio(c1, c2):
    a, b = L(*c1), L(*c2)
    hi, lo = (a, b) if a > b else (b, a)
    return (hi + 0.05) / (lo + 0.05)
t = open(xml, encoding="utf-8", errors="replace").read()
nodes = []
for tag in re.findall(r"<node\b[^>]*>", t):
    a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
    lab = ((a.get("text") or "") + " " + (a.get("content-desc") or "")).strip().replace("\n", "/")
    if m: nodes.append((tuple(int(x) for x in m.groups()), lab, a.get("class") or ""))
im = Image.open(png).convert("RGB"); px = im.load(); W, H = im.size
def measure(box, label, thr=100):
    x0, y0, x1, y1 = box
    x0 = max(0, x0); y0 = max(0, y0); x1 = min(W, x1); y1 = min(H, y1)
    reg = [(x, y) for y in range(y0, y1) for x in range(x0, x1)]
    if not reg:
        print("%s=NOREGION" % label); return
    bg = Counter(px[x, y] for x, y in reg).most_common(1)[0][0]
    tp = [(x, y) for x, y in reg if math.dist(px[x, y], bg) > thr]
    if not tp:
        print("%s=NO_TEXT bg=#%02X%02X%02X" % (label, bg[0], bg[1], bg[2])); return
    tm = Counter(px[x, y] for x, y in tp).most_common(1)[0]
    print("%s bg=#%02X%02X%02X text=#%02X%02X%02X textpx=%d/%d ratio=%.2f:1"
          % (label, bg[0], bg[1], bg[2], tm[0][0], tm[0][1], tm[0][2], tm[1], len(tp), ratio(tm[0], bg)))
KW = ("هيرنّ", "إشعارات", "الإشعارات")
cards = []
for b, lab, cls in nodes:
    if not lab: continue
    if any(k in lab for k in KW) and (b[3] - b[1]) >= 120 and (b[2] - b[0]) >= 600:
        cards.append((b, lab))
print("banner_count=%d" % len(cards))
for i, (b, lab) in enumerate(cards, 1):
    print("banner_%d bbox=[%d,%d][%d,%d] h=%d text=%s" % (i, b[0], b[1], b[2], b[3], b[3] - b[1], lab[:70]))
    measure((b[0], b[1], b[2], b[1] + max(60, (b[3] - b[1]) // 2)), "banner_%d_title" % i)
buttons = [(b, lab) for b, lab, cls in nodes if ("اسمح" in lab or "افتح" in lab)]
print("button_count=%d" % len(buttons))
for i, (b, lab) in enumerate(buttons, 1):
    print("button_%d bbox=[%d,%d][%d,%d] text=%s" % (i, b[0], b[1], b[2], b[3], lab[:60]))
    measure(b, "button_%d" % i)
rows = [(b, lab) for b, lab, cls in nodes if "آية" in lab]
if rows and cards:
    for i, (rb, rl) in enumerate(rows[:4]):
        best = None
        for b, lab in cards:
            ov = max(0, min(b[3], rb[3]) - max(b[1], rb[1]))
            if best is None or ov > best[0]: best = (ov, lab)
        h = max(1, rb[3] - rb[1])
        print("row=%s bbox=[%d,%d][%d,%d] covered_px=%d of %d = %d%%" % (rl[:20], rb[0], rb[1], rb[2], rb[3], best[0], h, round(100.0 * best[0] / h)))
else:
    print("rows=NONE")
