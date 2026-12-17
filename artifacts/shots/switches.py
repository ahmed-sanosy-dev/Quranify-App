import sys, re
from collections import Counter
try:
    from PIL import Image
except Exception:
    print("switches=NO_PIL"); sys.exit(0)
xml, png = sys.argv[1], sys.argv[2]
t = open(xml, encoding="utf-8", errors="replace").read()
im = Image.open(png).convert("RGB"); px = im.load(); W, H = im.size
ns = []
for tag in re.findall(r"<node\b[^>]*>", t):
    a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
    lab = ((a.get("text") or "") + " " + (a.get("content-desc") or "")).strip().replace("\n", "/")
    if m: ns.append((tuple(int(x) for x in m.groups()), lab, a.get("class") or "",
                     a.get("checkable"), a.get("checked")))
sw = [n for n in ns if "Switch" in n[2] or n[3] == "true"]
mode = "switch_or_checkable"
if not sw:
    mode = "fallback_row_edge"
    # مسح عام لصفوف المحتوى (المفاتيح في Flutter مش بتتعرض كـSwitch): صفوف بعرض الشاشة ولها نص.
    sw = [n for n in ns if n[1] and (n[0][2] - n[0][0]) >= 600 and 200 <= n[0][1] <= 2100
          and 60 <= (n[0][3] - n[0][1]) <= 260]
print("switch_mode=%s found=%d" % (mode, len(sw)))
for b, lab, cls, chkable, chk in sw[:10]:
    x0, y0, x1, y1 = b
    midy = (y0 + y1) // 2
    strip = [px[x, y] for y in range(max(0, midy - 10), min(H, midy + 10)) for x in range(max(0, x1 - 150), min(W, x1))]
    top = Counter(strip).most_common(3)
    print("row=%s checked=%s bounds=[%d,%d][%d,%d] edge=%s" % (
        lab[:40] or "-", chk, x0, y0, x1, y1,
        " ".join("#%02X%02X%02X:%d" % (c[0][0], c[0][1], c[0][2], c[1]) for c in top)))
if not sw: print("switches=NONE")
