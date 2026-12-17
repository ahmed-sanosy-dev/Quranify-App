import re,sys
t=open(sys.argv[1],encoding='utf-8',errors='replace').read()
i=t.find('media-session com.tarteel.app')
if i<0:
    print('tarteel=NO state=NONE pos=NONE buf=NONE meta=NONE'); sys.exit(0)
blk=t[i:i+3000]
m=re.search(r'state=PlaybackState \{state=([A-Z]+)\(\d+\), position=(-?\d+), buffered position=(-?\d+)',blk)
md=re.search(r'metadata: size=\d+, description=([^,]+),',blk)
print('tarteel=YES state=%s pos=%s buf=%s meta=%s' % (
    m.group(1) if m else 'NONE', m.group(2) if m else 'NONE',
    m.group(3) if m else 'NONE', (md.group(1).strip() if md else 'NONE')))
