import re, sys
def nodes(path):
    t = open(path, encoding="utf-8", errors="replace").read()
    out = []
    for tag in re.findall(r"<node\b[^>]*>", t, re.S):
        a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
        desc = a.get("content-desc") or ""
        for k, v in (("&#10;", "\n"), ("&amp;", "&"), ("&quot;", '"'), ("&lt;", "<"),
                     ("&gt;", ">"), ("&#39;", "'"), ("&apos;", "'")):
            desc = desc.replace(k, v)
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
        out.append(dict(desc=desc, text=a.get("text") or "", cls=a.get("class") or "",
                        box=tuple(int(x) for x in m.groups()) if m else None,
                        clickable=a.get("clickable") == "true",
                        checked=a.get("checked") == "true"))
    return out
cmd, path = sys.argv[1], sys.argv[2]
ns = nodes(path)
def labels(n): return [v for v in (n["desc"], n["text"]) if v]
def ctr(b): return "%d %d" % ((b[0] + b[2]) // 2, (b[1] + b[3]) // 2)
def hits(needle):
    return [n for n in ns if n["box"] and any(needle in v for v in labels(n))]
if cmd == "count":
    print(len(hits(sys.argv[3])))
elif cmd == "has":
    print("YES" if hits(sys.argv[3]) else "NO")
elif cmd == "tap":
    h = hits(sys.argv[3])
    print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "nav":
    needle, ymin = sys.argv[3], int(sys.argv[4])
    h = [n for n in ns if n["box"] and n["box"][1] >= ymin and any(v.strip() == needle for v in labels(n))]
    h.sort(key=lambda n: n["box"][1])
    print(ctr(h[0]["box"]) if h else "NONE")
elif cmd == "all":
    for n in ns:
        v = (n["desc"] or n["text"] or "").strip()
        if v: print("%s | %s | %s" % (n["box"], v[:150].replace("\n", "/"), n["cls"].split(".")[-1]))
