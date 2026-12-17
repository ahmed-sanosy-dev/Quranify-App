import sys, re
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
blocks = re.split(r"\n\s*NotificationRecord\(", t)
hit = [b for b in blocks if "pkg=com.tarteel.app" in b]
print("notif_tarteel_blocks=%d" % len(hit))
def field(b, pat):
    for line in b.splitlines():
        m = re.search(pat, line)
        if m:
            return m.group(1).strip()
    return "NONE"
def actions(b):
    return re.findall(r"\[(\d+)\]\s*\"([^\"]*)\"", b)
def media_score(b):
    s = 0
    if "android.mediaSession=" in b: s += 4
    if "MediaStyle" in b: s += 3
    if re.search(r"channel=([A-Za-z0-9_]*media[A-Za-z0-9_]*|[A-Za-z0-9_]*playback[A-Za-z0-9_]*)", b): s += 2
    if re.search(r"actions=[1-9]", b): s += 1
    return s
info = []
for i, b in enumerate(hit):
    info.append(dict(i=i, b=b,
                     id=field(b, r"\bid=(-?\d+)"),
                     ch=field(b, r"Notification\(channel=([A-Za-z0-9_]+)"),
                     n=len(actions(b)),
                     style=field(b, r"style=([A-Za-z.$]+)"),
                     media=("YES" if "android.mediaSession=" in b else "NO"),
                     score=media_score(b)))
for d in info:
    print("notif_block_%d=id=%s channel=%s actions=%d style=%s mediaSession=%s score=%d" % (
        d["i"], d["id"], d["ch"], d["n"], d["style"], d["media"], d["score"]))
best = max(info, key=lambda d: d["score"]) if info else None
if not best or best["score"] == 0:
    print("notif_media_block=NONE")
    sys.exit(0)
print("notif_media_block=%d" % best["i"])
b = best["b"]
print("title=%s" % field(b, r"android\.title=String \((.*)\)\s*$"))
print("text=%s" % field(b, r"android\.text=String \((.*)\)\s*$"))
print("channel=%s" % best["ch"])
acts = actions(b)
print("actions_count=%d" % len(acts))
for i, name in acts:
    print("action_%s=%s" % (i, name))
print("actions_field=%s" % (re.search(r"actions=(\d+)", b).group(1) if re.search(r"actions=(\d+)", b) else "NONE"))
print("style=%s" % (re.search(r"style=([A-Za-z.$]+)", b).group(1) if re.search(r"style=([A-Za-z.$]+)", b) else "NONE"))
print("compactActions=%s" % (re.search(r"android\.compactActions=\[[0-9, ]*\]", b).group(0) if re.search(r"android\.compactActions=\[[0-9, ]*\]", b) else "NONE"))
print("mediaSession=%s" % (re.search(r"android\.mediaSession=[^,\n]*", b).group(0) if re.search(r"android\.mediaSession=[^,\n]*", b) else "NONE"))
