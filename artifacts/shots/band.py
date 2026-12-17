import sys, hashlib
try:
    from PIL import Image
except Exception:
    print('NO_PIL'); sys.exit(0)
im=Image.open(sys.argv[1]).convert('RGB')
W,H=im.size
px=im.load()
y0=int(sys.argv[2]); y1=int(sys.argv[3])
BAND=40
rows=[]
acc=0
for yb in range(y0,y1-BAND,BAND):
    ink=0; rs=gs=0
    for y in range(yb,yb+BAND,3):
        for x in range(0,W,3):
            r,g,b=px[x,y]
            if r+g+b>390:
                ink+=1; rs+=r; gs+=g
                if abs(r-47)<=45 and abs(g-216)<=45 and abs(b-168)<=50: acc+=1
    if ink>=60:
        rows.append(((gs-rs)//ink, yb+BAND//2, ink))
rows.sort(reverse=True)
top=im.crop((0,60,W,300)).resize((W//4,60))
h=hashlib.md5(top.tobytes()).hexdigest()[:8]
best=rows[0] if rows else (0,0,0)
top3=','.join('%d:%d'%(r[1],r[0]) for r in rows[:3])
print('y=%d gr=%d ink=%d acc=%d top=%s t3=%s'%(best[1],best[0],best[2],acc,h,top3))
