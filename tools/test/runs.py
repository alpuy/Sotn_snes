import numpy as np,struct
out='snes.rgb';A=np.load(out+'.npy');L={r[0]:r for r in A};R=np.memmap('ref.rgb','u1','r').reshape(-1,240,256,3);w,h=struct.unpack('<2i',open(out,'rb').read(8));S=np.memmap(out,'u1','r').reshape(-1,8+h*w*3)
run=[]
for r in A:
    n,k,d=int(r[0]),int(r[1]),int(r[2])
    if d and n<2700:
        if run and n<=run[-1][1]+1:run[-1][1]=n;run[-1][4].append(d)
        else:run.append([n,n,k,d,[d]])
for a,b,k,d,l in run:
    n=(a+b)//2;x=np.array(S[n-1,8:]).reshape(h,w,3)[8:232,::w//256].astype(int);y=np.array(R[L[n][1]-1])[8:232].astype(int);m=abs(x-y).max(2)>12;q=np.nonzero(m)
    if len(q[0]):print(a,b,'ref',L[n][1],'px',min(l),max(l),'box x',q[1].min(),q[1].max(),'y',q[0].min(),q[0].max())
