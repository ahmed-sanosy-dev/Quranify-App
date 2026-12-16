import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
hits=[]
for tag in re.findall(r'<node\b[^>]*>', t, re.S):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"', tag))
    v=(a.get('text') or a.get('content-desc') or '').strip()
    m=re.match(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", a.get('bounds') or "")
    if not v or not m: continue
    y0=int(m.group(2))
    if y0 < 2100: continue
    if any(k in v for k in ('المواقيت','المصحف','القبلة','الإعدادات','المصح')):
        hits.append("%s w=%d h=%d bounds=%s" % (v, int(m.group(3))-int(m.group(1)), int(m.group(4))-int(m.group(2)), m.group(0)))
print(" | ".join(hits) if hits else "NONE")
