# marks.py file.mem0 : last events of the S-CPU loop with their scanline (DEBUG builds)
import sys
m=open(sys.argv[1],'rb').read()[0x1b400:];k=m[0]
N={1:'vblank',2:'uploaded',3:'told',4:'irqs done',5:'convert?',6:'convert sent',7:'sound done',9:'end'}
o='';
for i in range(256):
    e=m[0x100+((k+i)&255)*4:][:4]
    if e[0]==1:print(o);o=f'{e[1]:3d}'
    o+=f' {N.get(e[0],e[0])}@{e[2]|e[3]<<8}'
print(o)
