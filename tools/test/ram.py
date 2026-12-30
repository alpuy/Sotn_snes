import sys
# locate I-RAM in a state by searching engine stub bytes
d=open(sys.argv[1],'rb').read()
k=bytes([0x9c,0xfd,0x07,0xad,0xfe,0x07])
i=d.find(k)
if i<0: print('stub not found');sys.exit()
b=i-0x5f
def w(a):return d[b+a]|d[b+a+1]<<8
n=dict(CURB=0xfc,NMIV=0x49,IRQV=0x4c,CTRL=0xa6,MASK=0xfb,TREG=0xe6,INTR=0xfd,NMIACK=0xe5,PAD=0xb4,B=0xe2,E=0xf4,BN=0xc0,EN=0xc2,TICKS=0xcc,SONGB=0xce,TQW=0xd0,TQR=0xd2,MQW=0xd4,MQR=0xd6,FRDY=0xd8,OMASK=0xd9,OSCRX=0xda,OSCRY=0xdc,OSPLIT=0xde,BUSY=0xe0,SFX=0xe8)
print(' '.join(f'{k}={w(v):04x}' for k,v in n.items()))
z=b-0x700; print('zp',d[z:z+32].hex(' ')); print("stk",d[z+0x1a0:z+0x200].hex(' '))
sp=d[b+0xf6]; print('crash SP',hex(sp),'frame',d[z+0x101+sp:z+0x120+sp].hex(' '))
m=sys.argv[1].replace('state','mem0')
try:
    q=open(m,'rb').read()[0x1b200:0x1b300];print(' '.join(f'{k}={q[a]|q[a+1]<<8:04x}' for k,a in dict(FRAMEC=0x20,MISSC=0x28,MISSB=0x2a,MISSE=0x2c,WMISS=0x2e).items()))
    r=open(m,"rb").read()[0x1b000:0x1b100]; k=d[b+0xf4]
    for i in range(32) if len(r)==256 else []:
        e=r[(k+i*8)%256:][:8]; print(f"{e[1]:02x}{e[0]:02x}/sig{e[2]} {e[3]:02x} bk{e[4]:02x} A{e[6]:02x} P{e[7]:02x}",end=' | ' if i%6<5 else '\n')
except Exception as x: print(x)
