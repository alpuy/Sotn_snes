# prof.py frames gen_folder : where the SA-1 spends its time (run/prof.bin from the patched snes9x, SA1PROF=first,last)
import numpy as np,re,sys,bisect
c=np.fromfile('run/prof.bin','u4').astype('i8');N=float(sys.argv[1]);tot=c.sum();b=c.reshape(256,-1);eng=b[0]
lab=sorted((int(a,16),n) for a,n in re.findall(r'al ([0-9A-F]{6}) \.(\w+)',open(sys.argv[2]+'/labels.txt').read()) if int(a,16)>=0x8000 and int(a,16)<0x10000)
k=[a for a,_ in lab];h={}
for a in np.nonzero(eng)[0]:
    i=bisect.bisect_right(k,a)-1;n=lab[i][1] if i>=0 else 'low%x'%(a>>8);h[n]=h.get(n,0)+int(eng[a])
print('cycles/frame %.0f engine %.1f%%'%(tot/N,100*eng.sum()/tot));print(' '.join(f'{n}={100*v/tot:.1f}' for n,v in sorted(h.items(),key=lambda x:-x[1])[:45]))
g=c.copy();g[:65536]=0;print('game top',' '.join(f'{a:06x}:{100*g[a]/tot:.1f}' for a in np.argsort(-g)[:24]))
s=b[1:];r=s[:,0x700:0x800].sum();print('I-RAM stubs %.1f%%'%(100*r/tot))
