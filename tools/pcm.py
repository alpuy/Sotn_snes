# pcm.py recordings_dir out_dir : MSU-1 tracks from the recordings of song.mjs (NN.f32 + NN.json -> sotn-<NN>.pcm).
# The track number is the low byte of the driver bank. All songs keep the same gain, so their balance is the one of the NES.
import json,struct,sys,os,glob
import numpy as np
G=float(os.environ.get('MUSGAIN','1.0'));IN,OUT=sys.argv[1:3]
for fn in sorted(glob.glob(IN+'/??.json')):
    n=os.path.basename(fn)[:2];j=json.load(open(fn));t=j['ticks'];L=j['loop'];x=np.fromfile(fn[:-4]+'f32','f4').astype('f8')
    r=1-2*np.pi*10/44100;y=[0.0]*len(x);px=py=0.0          # DC blocker, 10 Hz
    for i,v in enumerate(x.tolist()):py=v-px+r*py;px=v;y[i]=py
    y=np.array(y);g=min(G,0.98/abs(y).max());a=0;e=len(y)
    if L and L[1]>60:
        a=t[L[0]+60];e=t[L[0]+60+L[1]]                     # one second into the loop: the echoes are equal too
        w=min(44100*3,len(y)-e);c=np.corrcoef(y[a:a+w],y[e:e+w])[0,1];f=400;q=np.linspace(0,1,f);z=y[:e].copy()
        z[e-f:]=z[e-f:]*(1-q)+y[a-f:a]*q
    else:
        c=0;e=t[L[0]] if L else e;z=np.concatenate([y[:e],np.zeros(44100)]);a=e
    q=np.clip(np.round(z*g*32767),-32768,32767).astype('<i2')
    open(f'{OUT}/sotn-{int(n,16)}.pcm','wb').write(b'MSU1'+struct.pack('<I',a)+np.repeat(q,2).tobytes())
    print(n,'track',int(n,16),'seconds %.1f loop at %.1f match %.4f gain %.3f'%(e/44100,a/44100,c,g))
