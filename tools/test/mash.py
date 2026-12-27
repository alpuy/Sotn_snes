# mash.py rom.sfc base.pad from seed out.sfc : fight at random from strobe <from>, boss with 1 of life
# (addresses of v0.874: the strobe byte carries the test bits of the AUTOPLAY build. Use it on a build made with m.pad)
import sys,numpy as np,random
rom,base,fr,seed,out=sys.argv[1:6];fr=int(fr);random.seed(int(seed));d=bytearray(open(rom,'rb').read())
a=np.fromfile(base,'<u2')
i=d.find(a[:400].tobytes());assert i>=0 and d.find(a[:400].tobytes(),i+1)<0
b=list(a[:fr]);n=32000
while len(b)<n:
    k=random.choice([1,1,2,2,0]);q=random.randint(15,70);j=random.random()<.5
    for t in range(q):
        v=[0,1,2][k]            # right / left
        if j and t<24:v|=0x80   # A = jump
        if t%14<3:v|=0x40       # B = whip
        b.append(v<<8|1|(2 if len(b)%900<60 else 0)|4)
b=np.array(b[:min(n,0x7ff0)],'<u2').tobytes();d[i:i+len(b)]=b;open(out,'wb').write(d)
