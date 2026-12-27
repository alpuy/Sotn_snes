import sys
f=sys.argv[1];c0,c1=int(sys.argv[2]),int(sys.argv[3]);r=int(sys.argv[4])
m=open(f+'.mem0','rb').read();v=open(f+'.mem3','rb').read();B=0x10000
w=lambda b,a:b[a]|b[a+1]<<8
reg=m[B+0x7100:B+0x7200];print('41xx 20-2f',reg[0x20:0x30].hex(' '),'| 30-47',reg[0x30:0x48].hex(' '),'| 70-78',reg[0x70:0x79].hex(' '))
print('RBN',[w(m,B+0x9980+2*i)-1 for i in range(32)])
for pg in(0,1):
  print('page',pg)
  for rr in(r,r+6,r+12):
    for c in range(c0,c1):
        i=rr*32+c;ln=m[B+0x1800+0x400*pg+i];le=m[B+0x2400+0x400*pg+i];sl=w(m,B+0x3000+0x800*pg+2*i)
        own=w(m,B+0x7800+sl);tm=w(v,(0x2000+0x400*pg+i)*2);t=(tm&0x3ff)*16
        key=own;idx=key>>8
        print(f'r{rr}c{c} nt{ln:02x} ex{le:02x} slot{sl//2:03x} own{own:04x} map{tm:04x} rb{m[B+0x9940+2*idx]:02x}{w(m,B+0x9900+2*idx):04x} v:{v[t:t+16].hex()}')
