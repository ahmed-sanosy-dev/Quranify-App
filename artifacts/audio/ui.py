import re, sys
def nodes(path):
    t = open(path, encoding="utf-8", errors="replace").read()
    out = []
    for tag in re.findall(r"<node\b[^>]*>", t, re.S):
        a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
        desc = a.get("content-desc") or ""
        for k, v in (("&#10;", "\n"), ("&amp;", "&"), ("&quot;", '"'), ("&lt;", "<"), ("&gt;", ">")):
            desc = desc.replace(k, v)
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
        out.append(dict(desc=desc, text=a.get("text") or "",
                        box=tuple(int(x) for x in m.groups()) if m else None,
                        clickable=a.get("clickable") == "true",
                        cls=a.get("class") or ""))
    return out
path, needle = sys.argv[2], sys.argv[3]
ns = [n for n in nodes(path) if n["box"]]
hits = [n for n in ns if needle and (needle in n["text"] or needle in n["desc"])]
def _area(n):
    b = n["box"]; return (b[2]-b[0])*(b[3]-b[1])
hits.sort(key=lambda n: (not n["clickable"], "Button" not in n["cls"], _area(n)))  # الأدق أولًا
if len(sys.argv) > 4 and sys.argv[4] == "all":
    for h in hits:
        b = h["box"]; print("%d %d" % ((b[0]+b[2])//2, (b[1]+b[3])//2))
    sys.exit(0)
if hits:
    b = hits[0]["box"]; print("%d %d" % ((b[0]+b[2])//2, (b[1]+b[3])//2)); sys.exit(0)
print("NONE")
