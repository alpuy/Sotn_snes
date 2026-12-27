# pair.py n... : SNES frame | nearest NES | difference
import sys,numpy as np,struct,os
from PIL import Image
os.chdir('/tmp/claude-0/s/608120521710/scratchpad/w');out=os.environ.get('OUT','snes.rgb')
L={r[0]:r for r in np.load(out+'.npy')};R=np.memmap('ref.rgb','u1','r').reshape(-1,240,256,3);w,h=struct.unpack('<2i',open(out,'rb').read(8));S=np.memmap(out,'u1','r').reshape(-1,8+h*w*3)
ns=list(map(int,sys.argv[1:]));im=Image.new('RGB',(256*len(ns),224*3))
for i,n in enumerate(ns):
    a=np.array(S[n-1,8:]).reshape(h,w,3)[8:232,::w//256];k=L[n][1];b=np.array(R[k-1])[8:232];print(n,'ref',k,'diff',L[n][2])
    d=((a.astype(int)-b.astype(int)).__abs__().max(2)>12)[...,None]*np.array([255,255,0],'u1')
    for j,x in enumerate((a,b,d)):im.paste(Image.fromarray(x.astype('u1')),(256*i,224*j))
im.save('../pair.png')
