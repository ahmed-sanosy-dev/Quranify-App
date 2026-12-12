#!/usr/bin/env python3
"""مساعد صغير لقراءة uiautomator XML: كل عناصر Flutter بتظهر كـ content-desc."""
import re
import sys

NODE_RE = re.compile(r"<node\b[^>]*>", re.S)
ATTR_RE = re.compile(r'([a-zA-Z:_-]+)="([^"]*)"')


def nodes(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        raw = fh.read()
    out = []
    for tag in NODE_RE.findall(raw):
        attrs = dict(ATTR_RE.findall(tag))
        desc = (attrs.get("content-desc") or "").replace("&#10;", " | ").replace("&amp;", "&")
        text = attrs.get("text") or ""
        b = attrs.get("bounds") or ""
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", b)
        box = tuple(int(x) for x in m.groups()) if m else None
        out.append({"desc": desc, "text": text, "bounds": box,
                    "clickable": attrs.get("clickable") == "true"})
    return out


def labels(ns):
    for n in ns:
        for v in (n["desc"], n["text"]):
            if v:
                yield v


def main():
    cmd, path = sys.argv[1], sys.argv[2]
    ns = nodes(path)
    if cmd == "descs":
        for n in ns:
            if n["desc"]:
                print(n["desc"])
        return 0
    if cmd == "has":
        needle = sys.argv[3]
        return 0 if any(needle in v for v in labels(ns)) else 1
    if cmd == "count":
        needle = sys.argv[3]
        print(sum(1 for v in labels(ns) if needle in v))
        return 0
    if cmd == "list":
        needle = sys.argv[3]
        for n in ns:
            v = n["desc"] or n["text"]
            if needle in v and n["bounds"]:
                print("%s | %s | clickable=%s" % (v.replace("\n", " "), n["bounds"], n["clickable"]))
        return 0
    if cmd == "centerx":
        needle = sys.argv[3]
        hits = [n for n in ns if (n["desc"] == needle or n["text"] == needle) and n["bounds"]]
        hits.sort(key=lambda n: 0 if n["clickable"] else 1)
        for n in hits:
            x1, y1, x2, y2 = n["bounds"]
            print((x1 + x2) // 2, (y1 + y2) // 2)
            return 0
        return 1
    if cmd == "center":
        needle = sys.argv[3]
        hits = [n for n in ns if (needle in n["desc"] or needle in n["text"]) and n["bounds"]]
        # نفضّل العقدة القابلة للضغط: صفوف السور عندها ليبل غير قابل للضغط بنفس الحدود
        hits.sort(key=lambda n: 0 if n["clickable"] else 1)
        for n in hits:
            x1, y1, x2, y2 = n["bounds"]
            print((x1 + x2) // 2, (y1 + y2) // 2)
            return 0
        return 1
    if cmd == "timepos":
        # موضع التشغيل في المشغّل: «0:39 من 121:04»
        for v in labels(ns):
            m = re.search(r"(\d+):(\d\d)\s*من\s*(\d+):(\d\d)", v)
            if m:
                print(int(m.group(1)) * 60 + int(m.group(2)))
                return 0
        return 1
    if cmd == "progress":
        for v in labels(ns):
            m = re.search(r"(\d[\d,]*)\s*من\s*(\d[\d,]*)", v)
            if m:
                print(m.group(1).replace(",", ""), m.group(2).replace(",", ""))
                return 0
        return 1
    if cmd == "bounds":
        needle = sys.argv[3]
        hits = [n for n in ns if n["bounds"] and (needle in n["desc"] or needle in n["text"])]
        hits.sort(key=lambda n: -(n["bounds"][2]-n["bounds"][0]))
        if not hits:
            return 1
        x1, y1, x2, y2 = hits[0]["bounds"]
        print(x1, y1, x2, y2)
        return 0
    if cmd == "above":
        # الشريط العائم فوق آخر صف؟ bar.top >= lastRow.bottom
        bar, row = sys.argv[3], sys.argv[4]
        bn = [n for n in ns if n["bounds"] and (bar in n["desc"] or bar in n["text"])]
        rn = [n for n in ns if n["bounds"] and (row in n["desc"] or row in n["text"])]
        if not bn or not rn:
            print("bar_nodes=%d row_nodes=%d ok=no missing" % (len(bn), len(rn)))
            return 1
        bar_top = min(n["bounds"][1] for n in bn)
        row_bottom = max(n["bounds"][3] for n in rn)
        print("bar_top=%d row_bottom=%d gap=%d ok=%s bar_nodes=%d row_nodes=%d"
              % (bar_top, row_bottom, bar_top - row_bottom,
                 "yes" if row_bottom <= bar_top else "no", len(bn), len(rn)))
        return 0
    if cmd == "rows":
        print(sum(1 for v in labels(ns) if "جارٍ التنزيل" in v))
        return 0
    print("unknown command", cmd, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())#!/usr/bin/env python3
"""مساعد صغير لقراءة uiautomator XML: كل عناصر Flutter بتظهر كـ content-desc."""
import re
import sys

NODE_RE = re.compile(r"<node\b[^>]*>", re.S)
ATTR_RE = re.compile(r'([a-zA-Z:_-]+)="([^"]*)"')


def nodes(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        raw = fh.read()
    out = []
    for tag in NODE_RE.findall(raw):
        attrs = dict(ATTR_RE.findall(tag))
        desc = (attrs.get("content-desc") or "").replace("&#10;", " | ").replace("&amp;", "&")
        text = attrs.get("text") or ""
        b = attrs.get("bounds") or ""
        m = re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", b)
        box = tuple(int(x) for x in m.groups()) if m else None
        out.append({"desc": desc, "text": text, "bounds": box,
                    "clickable": attrs.get("clickable") == "true"})
    return out


def labels(ns):
    for n in ns:
        for v in (n["desc"], n["text"]):
            if v:
                yield v


def main():
    cmd, path = sys.argv[1], sys.argv[2]
    ns = nodes(path)
    if cmd == "descs":
        for n in ns:
            if n["desc"]:
                print(n["desc"])
        return 0
    if cmd == "has":
        needle = sys.argv[3]
        return 0 if any(needle in v for v in labels(ns)) else 1
    if cmd == "count":
        needle = sys.argv[3]
        print(sum(1 for v in labels(ns) if needle in v))
        return 0
    if cmd == "list":
        needle = sys.argv[3]
        for n in ns:
            v = n["desc"] or n["text"]
            if needle in v and n["bounds"]:
                print("%s | %s | clickable=%s" % (v.replace("\n", " "), n["bounds"], n["clickable"]))
        return 0
    if cmd == "centerx":
        needle = sys.argv[3]
        hits = [n for n in ns if (n["desc"] == needle or n["text"] == needle) and n["bounds"]]
        hits.sort(key=lambda n: 0 if n["clickable"] else 1)
        for n in hits:
            x1, y1, x2, y2 = n["bounds"]
            print((x1 + x2) // 2, (y1 + y2) // 2)
            return 0
        return 1
    if cmd == "center":
        needle = sys.argv[3]
        hits = [n for n in ns if (needle in n["desc"] or needle in n["text"]) and n["bounds"]]
        # نفضّل العقدة القابلة للضغط: صفوف السور عندها ليبل غير قابل للضغط بنفس الحدود
        hits.sort(key=lambda n: 0 if n["clickable"] else 1)
        for n in hits:
            x1, y1, x2, y2 = n["bounds"]
            print((x1 + x2) // 2, (y1 + y2) // 2)
            return 0
        return 1
    if cmd == "timepos":
        # موضع التشغيل في المشغّل: «0:39 من 121:04»
        for v in labels(ns):
            m = re.search(r"(\d+):(\d\d)\s*من\s*(\d+):(\d\d)", v)
            if m:
                print(int(m.group(1)) * 60 + int(m.group(2)))
                return 0
        return 1
    if cmd == "progress":
        for v in labels(ns):
            m = re.search(r"(\d[\d,]*)\s*من\s*(\d[\d,]*)", v)
            if m:
                print(m.group(1).replace(",", ""), m.group(2).replace(",", ""))
                return 0
        return 1
    if cmd == "bounds":
        needle = sys.argv[3]
        hits = [n for n in ns if n["bounds"] and (needle in n["desc"] or needle in n["text"])]
        hits.sort(key=lambda n: -(n["bounds"][2]-n["bounds"][0]))
        if not hits:
            return 1
        x1, y1, x2, y2 = hits[0]["bounds"]
        print(x1, y1, x2, y2)
        return 0
    if cmd == "above":
        # الشريط العائم فوق آخر صف؟ bar.top >= lastRow.bottom
        bar, row = sys.argv[3], sys.argv[4]
        bn = [n for n in ns if n["bounds"] and (bar in n["desc"] or bar in n["text"])]
        rn = [n for n in ns if n["bounds"] and (row in n["desc"] or row in n["text"])]
        if not bn or not rn:
            print("bar_nodes=%d row_nodes=%d ok=no missing" % (len(bn), len(rn)))
            return 1
        bar_top = min(n["bounds"][1] for n in bn)
        row_bottom = max(n["bounds"][3] for n in rn)
        print("bar_top=%d row_bottom=%d gap=%d ok=%s bar_nodes=%d row_nodes=%d"
              % (bar_top, row_bottom, bar_top - row_bottom,
                 "yes" if row_bottom <= bar_top else "no", len(bn), len(rn)))
        return 0
    if cmd == "rows":
        print(sum(1 for v in labels(ns) if "جارٍ التنزيل" in v))
        return 0
    print("unknown command", cmd, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
