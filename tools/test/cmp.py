# cmp.py snes.rgb [first last] : for each SNES picture, the NES picture that is nearest (REF=file from ref.mjs).
# 224 lines, 15-bit colours. The two consoles load at different speeds, so frame numbers do not match.
import numpy as np,sys,struct,os
R=np.memmap(os.environ.get('REF','ref.rgb'),'u1','r').reshape(-1,240,256,3);TOP,H=8,224
def q(a):a=a.astype('i4');return (((a[...,0]*31+127)//255)|((a[...,1]*31+127)//255)<<5|((a[...,2]*31+127)//255)<<10).astype('u2')
out=sys.argv[1];w,h=struct.unpack('<2i',open(out,'rb').read(8));S=np.memmap(out,'u1','r').reshape(-1,8+h*w*3)
a0,a1=(int(sys.argv[2])-1,int(sys.argv[3])) if len(sys.argv)>3 else (0,len(S))
def fr(i,dy=8):
    a=S[i,8:].reshape(h,w,3)[dy:dy+H,::w//256].astype('i4');return ((a[...,0]>>3)|(a[...,1]>>3)<<5|(a[...,2]>>3)<<10).astype('u2')
rq=np.empty((len(R),H,256),'u2')
for i in range(len(R)):rq[i]=q(R[i,TOP:TOP+H])
hs={}
for i in range(len(R)):hs.setdefault(rq[i].tobytes(),[]).append(i)
sm=rq[:,3::9,5::11].reshape(len(R),-1).copy()
DY=int(os.environ.get('DY',8));log=[];last=0
for i in range(a0,min(a1,len(S))):
    a=fr(i,DY);m=hs.get(a.tobytes())
    if m:k=min(m,key=lambda x:(x<last-1,abs(x-last-1)));d=0;last=k if len(m)<60 else last
    else:
        c=np.argsort((sm!=a[3::9,5::11].ravel()).sum(1),kind='stable')[:12];ds=[int((rq[x]!=a).sum()) for x in c];n=int(np.argmin(ds));k,d=int(c[n]),ds[n]
    log.append((i+1,k+1,d,len(set(a.ravel()[::7]))))
L=np.array(log);np.save(out+'.npy',L);b=L[L[:,3]>2]
print('pictures',len(L),'identical',int((L[:,2]==0).sum()),'| not plain',len(b),'identical',int((b[:,2]==0).sum()))
for a in range(0,len(L),100):
    x=L[a:a+100];y=x[x[:,2]>0];print(x[0,0],'ref',x[:,1].min(),x[:,1].max(),'identical',100*0+int((x[:,2]==0).sum()),'/',len(x),'different: median',int(np.median(y[:,2])) if len(y) else 0,'max',int(x[:,2].max()),'at',int(x[x[:,2].argmax(),0]))
