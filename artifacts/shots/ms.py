import sys, re
t = open(sys.argv[1], encoding="utf-8", errors="replace").read()
m = re.search(r"Sessions Stack - have (\d+) sessions", t)
print("ms_sessions_total=%s" % (m.group(1) if m else "NONE"))
lines = t.splitlines()
start = None
for i, l in enumerate(lines):
    if "media-session com.tarteel.app" in l:
        start = i; break
if start is None:
    print("ms_tarteel_session=NO")
    sys.exit(0)
print("ms_tarteel_session=YES")
blk = lines[start:start + 16]
def g(pat, label):
    for l in blk:
        mm = re.search(pat, l)
        if mm:
            print("%s=%s" % (label, mm.group(1).strip())); return
    print("%s=NONE" % label)
g(r"ownerPid=(\d+)", "ms_owner_pid")
g(r"active=(\w+)", "ms_active")
g(r"flags=(\d+)", "ms_flags")
g(r"controllers: (\d+)", "ms_controllers")
g(r"state=PlaybackState \{state=([A-Z]+)\((\d+)\)", "ms_state")
g(r"actions=(\d+)", "ms_actions")
g(r"metadata: (\S+)", "ms_metadata")
