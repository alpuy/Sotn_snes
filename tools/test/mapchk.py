# mapchk.py state... : does VRAM hold what the nametables of the game ask for? (BG-Ext pages)
import sys,os,collections
d=open(os.environ['NES'],'rb').read()[16:];C=d[8<<20:16<<20]
def tile(t):return bytes(sum(([t[y],t[y+8]] for y in range(8)),[]))
for f in sys.argv[1:]:
    m=open(f+'.mem0','rb').read();v=open(f+'.mem3','rb').read();B=0x10000
    w=lambda b,a:b[a]|b[a+1]<<8
    for pg in(0,1):
        best=None
        for up in range(32):
            bad=[]
            for i in range(960):
                ln=m[B+0x1800+0x400*pg+i];le=m[B+0x2400+0x400*pg+i]
                tm=w(v,(0x2000+0x400*pg+i)*2);t=(tm&0x3ff)*16
                if tile(C[(up*64+(le&63))*4096+ln*16:][:16])!=v[t:t+16] or (tm>>10&3)!=le>>6:bad.append((i//32,i%32,hex(ln),hex(le),hex(tm)))
            if best is None or len(bad)<len(best[1]):best=(up,bad)
        nt=sum(m[B+0x400*pg+i]!=m[B+0x1800+0x400*pg+i] for i in range(960))
        print(f,'page',pg,'upper',best[0],'wrong cells',len(best[1]),best[1][:12],'not converted yet',nt)
