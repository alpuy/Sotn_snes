# laychk.py game.nes run/name ... : compares the maps of the three layers ($4200) in VRAM with the graphics ROM of the NES
import struct,sys
R=open(sys.argv[1],'rb').read();h=R[:16];prg=((h[9]&15)<<8|h[4])*16384;C=R[16+prg:]
for n in sys.argv[2:]:
    b=open(n+'.mem0','rb').read();m=b[0x10000:];t=b[0xc000:0x10000];v=open(n+'.mem3','rb').read()
    W=lambda a:struct.unpack_from('<H',m,a)[0]
    r=m[0x7200:0x7240]
    for i in (2,1,0):
        g=r[16+16*i:]
        if not g[0]&128 or not r[0]&128: continue
        q=lambda k:g[k]|g[k+1]<<8
        c=16<<(g[0]&7);l=16<<(g[0]>>3&7);x0,x1,y0,y1=W(0x7276+2*i),W(0x727c+2*i),W(0x7282+2*i),W(0x7288+2*i);bad={};tot=0
        for dy in range((y1-y0)&0x1fff):
            for dx in range((x1-x0)&0x1fff):
                s,y=(x0+dx)&0x1fff,(y0+dy)&0x1fff
                H=C[(q(1)<<8)+(y>>1&l-1)*c+(s>>1&c-1)];w=struct.unpack_from('<H',C,(q(3)<<8)+H*8+(y&1)*4+(s&1)*2)[0]
                a=(q(5)<<4)+(w&4095)
                p=((0x3800,0x3000,0x2800)[i]+(y&31)*32+(s&31)+(0x400 if s&32 else 0))*2;k=v[p]|v[p+1]<<8;tot+=1
                exp=C[a*16:a*16+16];z=0xc000+(k&1023)*16;got=v[z:z+16]
                if k==0 and i==0: continue        # hidden
                if exp!=got or (k^w)&0xc000: bad.setdefault(dx,[]).append(dy)
        print(n,'layer',i,'cells',tot,'lval',W(0x7270+2*i),'wrong',sum(map(len,bad.values())),'columns',{k:len(x) for k,x in bad.items()})
