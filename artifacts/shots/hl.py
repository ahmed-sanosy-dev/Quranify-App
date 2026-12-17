import sys
try:
    from PIL import Image
except Exception:
    print('NO_PIL'); sys.exit(0)
im=Image.open(sys.argv[1]).convert('RGB'); px=im.load(); W,H=im.size
regs=[]
for line in open(sys.argv[2],encoding='utf-8'):
    p=line.split()
    if len(p)==5: regs.append((p[0],int(p[1]),int(p[2]),int(p[3]),int(p[4])))
out=[]
for num,x1,y1,x2,y2 in regs:
    x1=max(0,x1); y1=max(0,y1); x2=min(W,x2); y2=min(H,y2)
    ink=0; rs=gs=bs=0; acc=0
    for y in range(y1,y2,2):
        for x in range(x1,x2,2):
            r,g,b=px[x,y]
            if r+g+b>390:
                ink+=1; rs+=r; gs+=g; bs+=b
                if abs(r-47)<=45 and abs(g-216)<=45 and abs(b-168)<=50: acc+=1
    if ink:
        mr,mg,mb=rs//ink,gs//ink,bs//ink
        out.append('%s:gr=%d,ink=%d,acc=%d,%02X%02X%02X'%(num,mg-mr,ink,acc,mr,mg,mb))
    else:
        out.append('%s:gr=NA,ink=0,acc=0'%num)
print(' '.join(out))
