import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='replace').read()
want=sys.argv[2]
for tag in re.findall(r'<node\b[^>]*>',xml):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    m=re.match(r'\[(\d+),(\d+)\]',a.get('bounds') or '')
    if not m: continue
    if int(m.group(2))<2100: continue
    lab=((a.get('text') or '') or (a.get('content-desc') or '')).strip().replace('\n','/')
    if lab==want:
        print('YES' if a.get('selected')=='true' else 'NO'); sys.exit(0)
print('NOTFOUND')
