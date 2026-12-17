import sys, re
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
blocks = re.split(r"\n\s*NotificationRecord\(", t)
hit = [b for b in blocks if "com.tarteel.app" in b]
print("notif_tarteel_blocks=%d" % len(hit))
if not hit:
    sys.exit(0)
b = hit[0]
def g(pat, label):
    m = re.search(pat, b)
    print("%s=%s" % (label, m.group(1).strip() if m else "NONE"))
g(r"android\.title=String \(([^)]*)\)", "title")
g(r"android\.text=String \(([^)]*)\)", "text")
g(r"channel=([A-Za-z0-9_]+)", "channel")
acts = re.findall(r"\[(\d+)\]\s*\"([^\"]*)\"", b)
print("actions_count=%d" % len(acts))
for i, name in acts:
    print("action_%s=%s" % (i, name))
m = re.search(r"actions=(\d+)", b)
print("actions_field=%s" % (m.group(1) if m else "NONE"))
m = re.search(r"style=([A-Za-z.]+)", b)
print("style=%s" % (m.group(1) if m else "NONE"))
m = re.search(r"android\.compactActions=\[[^\]]*\]", b)
print("compactActions=%s" % (m.group(0) if m else "NONE"))
m = re.search(r"android\.mediaSession=[^,]*", b)
print("mediaSession=%s" % (m.group(0) if m else "NONE"))
