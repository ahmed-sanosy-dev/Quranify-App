import sys, os
d = sys.argv[1]
def stats(tag):
    v = os.path.join(d, "sf_%s_valid.txt" % tag)
    if os.path.exists(v) and open(v).read().strip() != "YES":
        return None
    p = os.path.join(d, "sf_%s_after.txt" % tag)
    if not os.path.exists(p):
        return None
    lines = [l.strip() for l in open(p, encoding="utf-8", errors="replace").read().splitlines() if l.strip()]
    if not lines or not lines[0].isdigit():
        return None
    refresh = int(lines[0]); ts = []
    for l in lines[1:]:
        q = l.split()
        if len(q) < 3:
            continue
        try:
            a, r = int(q[1]), int(q[2])
        except Exception:
            continue
        LIM = 1 << 62
        cand = [x for x in (a, r) if 0 < x < LIM]
        if not cand:
            continue
        ts.append(cand[0])
    ts.sort()
    if len(ts) < 3:
        return None
    dd = sorted([(ts[i + 1] - ts[i]) / 1e6 for i in range(len(ts) - 1)])
    pct = lambda q: dd[min(len(dd) - 1, int(q * len(dd)))]
    return dict(frames=len(ts), p50=pct(.5), p90=pct(.9), p95=pct(.95), p99=pct(.99),
                over16=sum(1 for x in dd if x > 16.67),
                over33=sum(1 for x in dd if x > 33.33),
                janky=sum(1 for x in dd if x > 1.5 * refresh / 1e6))
KEYS = ("frames", "p50", "p90", "p95", "p99", "over16", "over33", "janky")
got = {}
for tag in ("A1", "A2", "P1", "P2", "R1", "R2"):
    s = stats(tag)
    if s is None:
        print("cmp_%s=NONE" % tag)
        continue
    got[tag] = s
    print("cmp_%s_frames=%d p50=%.1f p90=%.1f p95=%.1f p99=%.1f over16=%d over33=%d janky=%d" % (
        tag, s["frames"], s["p50"], s["p90"], s["p95"], s["p99"], s["over16"], s["over33"], s["janky"]))
def mean(tags, k):
    v = [got[t][k] for t in tags if t in got]
    return (sum(v) / len(v)) if v else None
def pctdelta(a, b):
    if a in (None, 0) or b is None:
        return None
    return (b - a) / a * 100.0
pairs = [("noiseA", ("A1",), ("A2",)),
         ("noiseP", ("P1",), ("P2",)),
         ("noiseR", ("R1",), ("R2",)),
         ("P_vs_A", ("A1", "A2"), ("P1", "P2")),
         ("A_vs_R", ("R1", "R2"), ("A1", "A2")),
         ("P_vs_R", ("R1", "R2"), ("P1", "P2"))]
for name, ref, cmp in pairs:
    for k in KEYS:
        a = mean(ref, k); b = mean(cmp, k)
        dv = pctdelta(a, b)
        if dv is None:
            continue
        print("delta_%s_%s_pct=%+.1f (ref=%.1f cmp=%.1f)" % (name, k, dv, a, b))
