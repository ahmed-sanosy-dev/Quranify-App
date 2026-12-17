import sys, re
summ = open(sys.argv[1], encoding="utf-8", errors="replace").read()
frames = open(sys.argv[2], encoding="utf-8", errors="replace").read()
def grab(pat, label):
    m = re.search(pat, summ)
    print("%s=%s" % (label, m.group(1).strip() if m else "NONE"))
grab(r"Total frames rendered:\s*(\d+)", "total_frames")
grab(r"Janky frames:\s*(\d+)\s*\(([\d.]+)%\)", "janky_frames")
m = re.search(r"Janky frames:\s*(\d+)\s*\(([\d.]+)%\)", summ)
print("janky_pct=%s" % (m.group(2) if m else "NONE"))
for p in (50, 90, 95, 99):
    grab(r"%dth percentile:\s*(\d+)ms" % p, "p%d_ms" % p)
grab(r"Number Slow frames:\s*(\d+)", "slow_frames")
grab(r"Number Frozen frames:\s*(\d+)", "frozen_frames")
grab(r"Number Slow UI thread:\s*(\d+)", "slow_ui_thread")
grab(r"Number Frame deadline missed:\s*(\d+)", "deadline_missed")
rows = []
if "---PROFILEDATA---" in frames:
    body = frames.split("---PROFILEDATA---")[1]
    lines = [l.strip() for l in body.splitlines() if l.strip() and not l.startswith("---")]
    hdr = None
    for l in lines:
        if l.startswith("Flags,"):
            hdr = l.split(","); continue
        if hdr is None: continue
        parts = l.split(",")
        if len(parts) < len(hdr): continue
        d = dict(zip(hdr, parts))
        try:
            dur = (int(d["FrameCompleted"]) - int(d["IntendedVsync"])) / 1e6
        except Exception:
            continue
        if dur > 0: rows.append(dur)
print("framestats_frames=%d" % len(rows))
if rows:
    rows.sort()
    def pct(q):
        i = min(len(rows) - 1, int(q * len(rows)))
        return rows[i]
    print("fs_p50_ms=%.1f" % pct(0.50))
    print("fs_p90_ms=%.1f" % pct(0.90))
    print("fs_p95_ms=%.1f" % pct(0.95))
    print("fs_p99_ms=%.1f" % pct(0.99))
    print("fs_over_16ms=%d" % sum(1 for r in rows if r > 16.67))
    print("fs_over_33ms=%d" % sum(1 for r in rows if r > 33.33))
    print("fs_max_ms=%.1f" % rows[-1])
