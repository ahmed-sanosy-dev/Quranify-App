import sys, hashlib
try:
    from PIL import Image, ImageChops
except Exception:
    print('NO_PIL'); sys.exit(0)
t0=Image.open(sys.argv[1]).convert('RGB')
cur=Image.open(sys.argv[2]).convert('RGB')
y0=int(sys.argv[3]); y1=int(sys.argv[4])
W=t0.width
a=t0.crop((0,y0,W,y1)); b=cur.crop((0,y0,W,y1))
d=ImageChops.difference(a,b).convert('L')
mask=d.point(lambda v: 255 if v>28 else 0)
h=mask.histogram()
n=h[255] if len(h)>255 else 0
bbox=mask.getbbox()
box='NONE'
if bbox:
    box='%d,%d,%d,%d'%(bbox[0],bbox[1]+y0,bbox[2],bbox[3]+y0)
top=cur.crop((0,120,W,300)).resize((W//4,45))
th=hashlib.md5(top.tobytes()).hexdigest()[:8]
cnt=cur.crop((350,1980,700,2080))
ch=hashlib.md5(cnt.tobytes()).hexdigest()[:8]
print('changed=%d box=%s top=%s cnt=%s'%(n,box,th,ch))
