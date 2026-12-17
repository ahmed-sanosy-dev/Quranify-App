import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='replace').read()
ymin=int(sys.argv[2])
out=[]
for tag in re.findall(r'<node\b[^>]*>',xml):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]',a.get('bounds') or '')
    if not m: continue
    b=[int(x) for x in m.groups()]
    if b[1]<ymin: continue
    out.append('%s|%s|%s|clk=%s'%((a.get('text') or '-')[:22],(a.get('content-desc') or '-')[:30],a.get('bounds'),a.get('clickable')))
print(' ;; '.join(out) if out else 'NONE')
