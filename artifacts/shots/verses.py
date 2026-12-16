import sys, re
xmlp = sys.argv[1]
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
    if len(re.findall(r"[\u0600-\u06FF]", v)) >= 25 and (b[3] - b[1]) > 20:
        rows.append((b, v, a.get("clickable") == "true"))
rows.sort(key=lambda r: (r[0][1], -r[0][0]))
if len(sys.argv) > 2 and sys.argv[2].startswith("tap"):
    i = int(sys.argv[2][3:])
    if i < len(rows):
        b = rows[i][0]
        print("%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2))
    else:
        print("NONE")
else:
    print("verse_nodes=%d" % len(rows))
    for i, (b, v, c) in enumerate(rows):
        print("  v%d %s clk=%s %s" % (i, b, c, v[:46].replace("\n", " ")))
