import re, sys


def nodes(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        t = fh.read()
    out = []
    for tag in re.findall(r"<node\b[^>]*>", t, re.S):
        a = dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
        desc = (a.get("content-desc") or "")
        for k, v in (("&#10;", "\n"), ("&amp;", "&"), ("&quot;", '"'),
                     ("&lt;", "<"), ("&gt;", ">"), ("&#39;", "'")):
            desc = desc.replace(k, v)
        text = a.get("text") or ""
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get("bounds") or "")
        box = tuple(int(x) for x in m.groups()) if m else None
        out.append(dict(desc=desc, text=text, box=box,
                        clickable=a.get("clickable") == "true",
                        checked=a.get("checked") == "true",
                        selected=a.get("selected") == "true",
                        cls=a.get("class") or ""))
    return out


def hits(ns, needle, match):
    out = []
    for n in ns:
        vals = (n["desc"], n["text"])
        ok = any(v == needle for v in vals) if match == "exact" else any(needle in v for v in vals)
        if ok and n["box"]:
            out.append(n)
    out.sort(key=lambda n: n["box"][1])
    return out


def main():
    cmd = sys.argv[1]
    path = sys.argv[2]
    ns = nodes(path)
    if cmd == "has":
        needle = sys.argv[3]
        match = sys.argv[4] if len(sys.argv) > 4 else "contains"
        print("YES" if hits(ns, needle, match) else "NO")
        return 0 if hits(ns, needle, match) else 1
    if cmd == "list":
        needle, match = sys.argv[3], sys.argv[4] if len(sys.argv) > 4 else "contains"
        hs = hits(ns, needle, match)
        if not hs:
            print("NONE")
            return 1
        for n in hs:
            print("y=%-5d box=%s checked=%s selected=%s clickable=%s desc=%r"
                  % (n["box"][1], n["box"], n["checked"], n["selected"],
                     n["clickable"], n["desc"][:110]))
        return 0
    if cmd == "tap":
        needle = sys.argv[3]
        match = sys.argv[4] if len(sys.argv) > 4 else "contains"
        where = sys.argv[5] if len(sys.argv) > 5 else "top"
        hs = hits(ns, needle, match)
        if not hs:
            print("NONE")
            return 1
        n = hs[-1] if where == "bottom" else hs[0]
        x1, y1, x2, y2 = n["box"]
        print("%d %d" % ((x1 + x2) // 2, (y1 + y2) // 2))
        return 0
    if cmd == "state":
        needle = sys.argv[3]
        match = sys.argv[4] if len(sys.argv) > 4 else "exact"
        hs = hits(ns, needle, match)
        if not hs:
            print("NONE")
            return 1
        for n in hs:
            print("checked=%s selected=%s box=%s" % (n["checked"], n["selected"], n["box"]))
        return 0
    if cmd == "text":
        needle = sys.argv[3]
        found = False
        for n in ns:
            for v in (n["desc"], n["text"]):
                if v and needle in v:
                    print(repr(v))
                    found = True
        if not found:
            print("NONE")
            return 1
        return 0
    if cmd == "all":
        for n in ns:
            v = (n["desc"] or n["text"] or "").strip()
            if v:
                print("%s | %s" % (n["box"], v[:160]))
        return 0
    print("unknown cmd", cmd, file=sys.stderr)
    return 2


sys.exit(main())
