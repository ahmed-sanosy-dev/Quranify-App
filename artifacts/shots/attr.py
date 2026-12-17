import re,sys
xml=open(sys.argv[1],encoding='utf-8',errors='replace').read()
needle=sys.argv[2]
for tag in re.findall(r'<node\b[^>]*>',xml):
    a=dict(re.findall(r'([a-zA-Z:_-]+)="([^"]*)"',tag))
    v=(a.get('text') or '')+' '+(a.get('content-desc') or '')
    if needle in v:
        lab=(a.get('text') or a.get('content-desc') or '')[:60]
        print('label=%s|checked=%s|enabled=%s|clickable=%s|bounds=%s'%(lab,a.get('checked'),a.get('enabled'),a.get('clickable'),a.get('bounds')))
        sys.exit(0)
print('label=NONE|checked=NONE|enabled=NONE|clickable=NONE|bounds=NONE')
