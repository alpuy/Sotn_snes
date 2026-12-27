# pcm.py recordings_dir out_dir : MSU-1 tracks with loop points (loops are in driver ticks)
import json,struct,sys,os
import numpy as np
G=float(os.environ.get('MUSGAIN','1.0'));IN,OUT=sys.argv[1:3]
R=[('t',900,3456,1),('p',2881,3840,2),('b',2400,3600,3)]
raw={}
for n,a,P,k in R:
    x=np.fromfile(f'{IN}/{n}.f32',dtype='f4').astype('f8');t=[q[0] for q in json.load(open(f'{IN}/{n}.json'))]
    print(n,'n',len(x),'min',x.min(),'max',x.max(),'rms',x.std(),'dc',x.mean())
    y=np.empty_like(x)                       # DC blocker, 10 Hz
    r=1-2*np.pi*10/44100;import itertools
    from math import isfinite
    px=py=0.0;xx=x.tolist();yy=[0.0]*len(xx)
    for i,v in enumerate(xx): py=v-px+r*py;px=v;yy[i]=py
    y=np.array(yy);raw[k]=(y,t[a],t[a+P],a,P)
    # correlation check of the loop
    s,e=t[a],t[a+P];w=min(44100*3,len(y)-e);c=np.corrcoef(y[s:s+w],y[e:e+w])[0,1];print(' loop',s,e,(e-s)/44100,'corr',round(c,4))
pk=max(abs(v[0]).max() for v in raw.values());g=min(G,0.98/pk);print('peak',pk,'gain',g)
for k,(y,s,e,a,P) in raw.items():
    z=y[:e].copy();f=400;w=np.linspace(0,1,f);z[e-f:e]=z[e-f:e]*(1-w)+y[s-f:s]*w if s>=f else z[e-f:e]
    q=np.clip(np.round(z*g*32767),-32768,32767).astype('<i2')
    open(f'{OUT}/sotn-{k}.pcm','wb').write(b'MSU1'+struct.pack('<I',s)+np.repeat(q,2).tobytes())
