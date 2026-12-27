# cmp.py snes.rgb [top height] : aligns the SNES pictures with those of the NES (REF=file from ref.mjs), counts equal ones
import numpy as np,sys,struct,os
out=sys.argv[1];top,H=(int(sys.argv[2]),int(sys.argv[3])) if len(sys.argv)>3 else (8,224)
R=np.memmap(os.environ.get('REF','ref.rgb'),'u1','r').reshape(-1,240,256,3)
q=lambda a:(a[...,0].astype('i4')*31//255)|((a[...,1].astype('i4')*31+127)//255)<<5|((a[...,2].astype('i4')*31+127)//255)<<10
w,h=struct.unpack('<2i',open(out,'rb').read(8));S=np.memmap(out,'u1','r').reshape(-1,8+h*w*3);n=len(S)
rq=np.empty((len(R),H,256),'u2')
for i in range(len(R)):rq[i]=q(R[i,top:top+H])
def fr(i):
    a=S[i,8:].reshape(h,w,3)[:,::w//256].astype('i4');return ((a[...,0]>>3)|(a[...,1]>>3)<<5|(a[...,2]>>3)<<10).astype('u2')
k=n//8;a=fr(k)
dy=min(range(0,h-H+1),key=lambda o:min(int((rq[j]!=a[o:o+H]).sum()) for j in range(max(0,k-60),min(len(R),k+90),3)))
j=0;log=[]
for i in range(n):
    a=fr(i)[dy:dy+H];c=[]
    for k in range(max(0,j-1),min(len(R),j+60)):
        d=int((rq[k]!=a).sum());c.append((d,abs(k-j-1),k))
        if d==0 and k>=j+1:break
    d,_,k=min(c);log.append((i+1,k+1,d));j=k
L=np.array(log);np.save(out+'.npy',L)
print('dy',dy,'frames',n,'identical',int((L[:,2]==0).sum()),'<=16px',int((L[:,2]<=16).sum()),'>1000px',int((L[:,2]>1000).sum()))
st=np.diff(L[:,1]);print('repeat',int((st==0).sum()),'skip',int((st>1).sum()),'back',int((st<0).sum()))
for a in range(0,n,100):
    x=L[a:a+100];print(a+1,'ref',x[0,1],x[-1,1],'id',int((x[:,2]==0).sum()),'md',int(np.median(x[:,2])),'mx',int(x[:,2].max()),'st',int((np.diff(x[:,1])!=1).sum()))
