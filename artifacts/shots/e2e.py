import sys
vals = []
for l in open(sys.argv[1], encoding="utf-8", errors="replace"):
    l = l.strip()
    if l.isdigit():
        vals.append(int(l))
print("e2e_n=%d" % len(vals))
if vals:
    vals.sort()
    def pct(q):
        return vals[min(len(vals) - 1, int(q * len(vals)))]
    print("e2e_median_ms=%d" % pct(0.50))
    print("e2e_p90_ms=%d" % pct(0.90))
    print("e2e_max_ms=%d" % vals[-1])
