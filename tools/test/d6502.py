import os,sys,re
exec(open('/home/user/sotn_snes/tools/build.py').read().split('# ---- follow')[0].split('LEN=dict')[0].split('# ---- 6502 opcode table')[1])
LEN=dict(imp=1,acc=1,imm=2,zp=2,zpx=2,zpy=2,izx=2,izy=2,rel=2,abs=3,abx=3,aby=3,ind=3)
N={}
for i,g in enumerate(['brk ora - - bit?','']):pass
al=['ora','and','eor','adc','sta','lda','cmp','sbc'];rm=['asl','rol','lsr','ror','stx','ldx','dec','inc'];yy=['','bit','jmp','jmp','sty','ldy','cpy','cpx']
sp={0:'brk',0x20:'jsr',0x40:'rti',0x60:'rts',0x08:'php',0x28:'plp',0x48:'pha',0x68:'pla',0x88:'dey',0xa8:'tay',0xc8:'iny',0xe8:'inx',0x18:'clc',0x38:'sec',0x58:'cli',0x78:'sei',0x98:'tya',0xb8:'clv',0xd8:'cld',0xf8:'sed',0x8a:'txa',0x9a:'txs',0xaa:'tax',0xba:'tsx',0xca:'dex',0xea:'nop',0x10:'bpl',0x30:'bmi',0x50:'bvc',0x70:'bvs',0x90:'bcc',0xb0:'bcs',0xd0:'bne',0xf0:'beq'}
def nm(o):return sp.get(o) or (al[o>>5] if o&3==1 else rm[o>>5] if o&3==2 else yy[o>>5] if o&3==0 else '???')
import glob
d=open(os.environ['NES'],'rb').read()[16:]
def dis(p,a,n):
    for _ in range(n):
        o=d[p];m=mode(o);l=LEN.get(m,1);v=d[p+1]|d[p+2]<<8 if l==3 else d[p+1]
        if m=='rel':v=a+2+v-256*(v>127)
        print(f'{a:04x} {d[p:p+l].hex():6} {nm(o)} {m} '+(f'{v:x}' if l>1 else ''));p+=l;a+=l
b8,a,n=int(sys.argv[1],16),int(sys.argv[2],16),int(sys.argv[3]);dis(b8*8192+(a&8191),a,n)
