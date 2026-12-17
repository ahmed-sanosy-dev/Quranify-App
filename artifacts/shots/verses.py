import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
nodes=[]
for tag in re.findall(r'<node\b[^>]*>',t):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    m=re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]',a.get('bounds') or '')
    if not m: continue
    b=[int(x) for x in m.groups()]
    lab=((a.get('text') or '')+' '+(a.get('content-desc') or '')).strip()
    nodes.append((b,lab))
MARK=re.compile('\ufeeb?[\\s\u200f]*([\u0660-\u0669]+)\\s*\ufeee?')
verses=[]; cur=None
for b,lab in nodes:
    w=b[2]-b[0]; h=b[3]-b[1]
    mm=MARK.search(lab)
    if mm and len(lab)<=10:
        if cur:
            cur['num']=mm.group(1); verses.append(cur); cur=None
        continue
    if not lab: continue
    if h>520 or w>=1050 or w*h>900000: continue
    if b[1]<270 or b[3]>1940: continue
    if w*h<3000: continue
    if cur is None:
        cur={'num':'?','box':list(b)}
    else:
        cur['box']=[min(cur['box'][0],b[0]),min(cur['box'][1],b[1]),max(cur['box'][2],b[2]),max(cur['box'][3],b[3])]
if cur: verses.append(cur)
for v in verses:
    if v['num']!='?':
        print('%s %d %d %d %d'%(v['num'],v['box'][0],v['box'][1],v['box'][2],v['box'][3]))
