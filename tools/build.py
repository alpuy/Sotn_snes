#!/usr/bin/env python3
"""build.py game.nes traces_dir out_dir : makes sotn.sfc from the player's own NES ROM."""
import sys,json,glob,os,subprocess,struct,collections
here=os.path.dirname(os.path.abspath(__file__));src=os.path.join(here,'..','src')
nes,trd,out=sys.argv[1:4]; gen=os.path.join(out,'gen'); os.makedirs(gen,exist_ok=True)
CA=os.environ.get('CC65','')
d=open(nes,'rb').read(); assert d[:4]==b'NES\x1a'
PRG=8<<20; prg=bytearray(d[16:16+PRG]); org=bytes(prg); chr_=d[16+PRG:16+PRG+(9<<20)]
T=[json.load(open(f)) for f in sorted(glob.glob(trd+'/trace*.json'))]
code=set(); ind={}; win=[]; c4=set(); pairs=collections.Counter()
for t in T:
    code|=set(t['code']); ind.update({a:b for a,b in t['ind']}); c4|=set(t['c4'])
    for w in t['win']:
        if w>=0 and w not in win: win.append(w)
    for p in t['pairs']: pairs[tuple(map(int,p.split(',')))]+=1
# ---- 6502 opcode table
M='imp izx kil izx zp zp zp zp imp imm acc imm abs abs abs abs rel izy kil izy zpx zpx zpx zpx imp aby imp aby abx abx abx abx'.split()
def mode(op):
    if op==0x20:return 'abs'
    if op==0x6c:return 'ind'
    if op in(0xa0,0xc0,0xe0,0xa2):return 'imm'
    if op==0:return 'imm'
    if op in(0x40,0x60):return 'imp'
    m=M[op&31]
    if op in(0x96,0xb6):return 'zpy'
    if op==0xbe:return 'aby'
    return m
LEN=dict(imp=1,acc=1,imm=2,zp=2,zpx=2,zpy=2,izx=2,izy=2,rel=2,abs=3,abx=3,aby=3,ind=3)
def legal(op): return not(op&3==3 or op in(0x00,0x02,0x12,0x22,0x32,0x42,0x52,0x62,0x72,0x92,0xb2,0xd2,0xf2,0x80,0x82,0x89,0xc2,0xe2,0x04,0x44,0x64,0x0c,0x14,0x34,0x54,0x74,0xd4,0xf4,0x1c,0x3c,0x5c,0x7c,0xdc,0xfc,0x1a,0x3a,0x5a,0x7a,0xda,0xfa,0x9c,0x9e))
# ---- follow branches never taken in the traces
def base(p):
    b=p>>13
    if b==2:return 0xc000
    if b in ES:return 0xe000
    if b in win and (b>>1,) not in Bs:return 0x6000
    return 0x8000+(p&0x2000)
Bs={(b,) for b,_ in pairs}; ES=sorted({e for _,e in pairs})
def target(p,a):
    bs=base(p); 
    if bs==0xe000 and a>=0xe000:return [(p&~0x1fff)|(a&0x1fff)]
    if 0xc000<=a<0xe000:return [2*8192+(a&0x1fff)]
    if a>=0xe000:return [e*8192+(a&0x1fff) for e in ES if e!=3]
    if bs in(0x8000,0xa000) and 0x8000<=a<0xc000:return [(p&~0x3fff)|(a&0x3fff)]
    if bs==0x6000 and 0x6000<=a<0x8000:return [(p&~0x1fff)|(a&0x1fff)]
    return []
def succ(p):
    op=org[p];m=mode(op);l=LEN[m];o=[]
    if m=='rel':
        r=org[p+1];r-=256*(r>127);o.append((p&~0x3fff)|((p+2+r)&0x3fff))
    if op in(0x20,0x4c):o+=target(p,org[p+1]|org[p+2]<<8)
    if op not in(0x4c,0x6c,0x60,0x40):o.append(p+l)
    return o
traced=set(code); todo=[q for p in code for q in succ(p) if q not in code]; bad=set()
for q in todo:
    if q in code or q in bad: continue
    tmp=set();st=[q];ok=True
    while st and ok:
        x=st.pop()
        if x in code or x in tmp or x>=PRG:continue
        if not legal(org[x]) or len(tmp)>6000:ok=False;break
        tmp.add(x);st+=succ(x)
    if ok:code|=tmp
    else:bad.add(q)
# ---- patch
sigs={}
def sig(k):
    return sigs.setdefault(k,len(sigs))
n=0
for p in sorted(code):
    op=org[p];m=mode(op)
    if LEN[m]==3 and op not in(0x20,0x4c,0x6c):
        a=org[p+1]|org[p+2]<<8
        if 0x2000<=a<0x6000:
            prg[p]=0x02;prg[p+1]=sig((op,m,a>>8));prg[p+2]=a&255;n+=1
    elif p in ind:
        prg[p]=0x02;prg[p+1]=sig((op,m,org[p+1]));n+=1
# bank-switch helpers the game copies to RAM $0700
k=0;i=org.find(b'\x8d\x18\x41\xa5\xa5\x60')
while i>=0:
    if i not in code: prg[i:i+3]=bytes([2,sig((0x8d,'abs',0x41)),0x18]);k+=1
    i=org.find(b'\x8d\x18\x41\xa5\xa5\x60',i+1)
i=org.find(b'\x8d\x18\x41\x20\x24\x07')
while i>=0:
    if i not in code: prg[i:i+3]=bytes([2,sig((0x8d,'abs',0x41)),0x18]);k+=1
    i=org.find(b'\x8d\x18\x41\x20\x24\x07',i+1)
print('code',len(traced),'->',len(code),'rejected paths',len(bad),'sites',n,'ram helpers',k,'signatures',len(sigs))
assert len(sigs)<=256
# ---- program banks
# One 32K bank holds {B16K, C, E8K}. Combinations the game only passes through
# share a bank with the right half that it does use.
use=collections.defaultdict(lambda:[0,0])
for t in T:
    for k,v in t.get('use',{}).items():
        k=tuple(map(int,k.split(',')));use[k][0]+=v[0];use[k][1]+=v[1]
slots=[*range(0x01,0x20),*range(0x20,0x40),*range(0x80,0xc0)]
want=[(0,3)]+[k for k,v in use.items() if v[0] and v[1] and k!=(0,3)]
need=len(want)
for k,v in sorted(use.items(),key=lambda q:-sum(q[1])):
    if v[0] and all(w[0]!=k[0] for w in want) or v[1] and all(w[1]!=k[1] for w in want): want.append(k)
xb={p>>14 for p in traced if (p>>13) not in ES and p>>13!=2}
for b in sorted(xb):
    if all(w[0]!=b for w in want): want.append((b,0x3f))
print('pairs seen',len(pairs),'need both halves',need,'with single halves',len(want),'room',len(slots));assert len(want)<=len(slots)
for k,v in sorted(use.items(),key=lambda q:-sum(q[1])):
    if k not in want and len(want)<len(slots): want.append(k)
rom=bytearray(b'\xff'*(8<<20)); pt=bytearray(512*len(ES))
def b8(n):return prg[n*8192:n*8192+8192]
for bk,(b,e) in zip(slots,want):
    o=(bk&0x7f)*0x8000 if bk<0x80 else 0x200000+(bk-0x80)*0x8000
    rom[o:o+0x8000]=b8(b*2)+b8(b*2+1)+b8(2)+b8(e)
    pt[ES.index(e)*512+b]=bk
for i,e in enumerate(ES):                   # the rest: same B half, else same E half
    if e==3: continue
    for b in range(512):
        if pt[i*512+b]: continue
        q=[s for s,w in zip(slots,want) if w[0]==b and w[1]!=3] or [s for s,w in zip(slots,want) if w[1]==e]
        u=use.get((b,e),(1,0))
        if u[1] and not u[0]: q=[s for s,w in zip(slots,want) if w[1]==e]
        if q: pt[i*512+b]=q[0]
# ---- graphics: one 4K bank after another, planes interleaved for the SNES
for x in sorted(c4):
    if x*4096>=len(chr_):c4.discard(x)
c4=sorted(c4);assert len(c4)<64
cmap=bytearray(2304)
for i,x in enumerate(c4,1):
    cmap[x]=i;s=chr_[x*4096:x*4096+4096];t=bytearray(4096)
    for k in range(256):
        for y in range(8):
            t[k*16+2*y]=s[k*16+y];t[k*16+2*y+1]=s[k*16+8+y]
    rom[0x400000+i*4096:0x401000+i*4096]=t
for i,w in enumerate(win[:8]): rom[0x480000+i*8192:0x482000+i*8192]=b8(w)
print('graphic banks',len(c4),'window banks',win)
assert len(win)<=8
# ---- sound data for the S-CPU
sys.path.insert(0,here);import snd
img=snd.image();pit,pv,tv,nr,nv=snd.tables(float(os.environ.get('SFXGAIN','127')))
for o,x in((0,img),(0x1000,pit),(0x2000,pv),(0x2010,nr),(0x2020,nv),(0x2120,bytes(snd.LEN))): rom[0x470000+o:0x470000+o+len(x)]=x
SND=f"SPCLEN={len(img)}\nTRIVOL={tv}\nMSUVOL={os.environ.get('MSUVOL','255')}\nSPVOL={os.environ.get('SPVOL','44')}\n"
# ---- generated assembly
OP={0x8d:'sta',0x8e:'stx',0x8c:'sty',0x9d:'sta',0x99:'sta',0x91:'sta',0x81:'sta'}
def alu(op):
    lo=op&3;hi=op>>5
    if lo==1:return ['ora','and','eor','adc','sta','lda','cmp','sbc'][hi]
    if lo==2:return ['asl','rol','lsr','ror','stx','ldx','dec','inc'][hi]
    return ['','bit','','','sty','ldy','cpy','cpx'][hi]
L=['sigtab:']+[f'  .addr s{i}' for i in range(len(sigs))]
for (op,m,h),i in sigs.items():
    o=alu(op);L+=[f's{i}: ; {o} {m} {h:02x}','  .a16','  .i16']
    if m in('abs','abx','aby'):
        L+=['  lda 3,s','  inc a','  sta 3,s','  lda SIG+1','  and #$ff',f'  ora #${h:02x}00']
    elif m=='izy':L+=[f'  lda a:${h:02x}']
    elif m=='izx':L+=['  lda SVX','  clc',f'  adc #${h:02x}','  and #$ff','  tax','  lda a:$0000,x']
    else: raise SystemExit(f'mode {m}')
    if m=='abx':L+=['  sta EA','  lda SVX','  and #$ff','  clc','  adc EA']
    if m in('aby','izy'):L+=['  sta EA','  lda SVY','  and #$ff','  clc','  adc EA']
    L+=['  sta EA','  A8']
    if o in('sta','stx','sty'):
        if op==0x8d and h==0x41:
            L+=['  lda EA','  cmp #$18','  bne :+','  lda 1,s','  cmp BN','  bne :+','  jmp trap_exit',':']
        L+=[{'sta':'  lda 1,s','stx':'  lda SVX','sty':'  lda SVY'}[o],'  jsr iow','  jmp trap_exit']
    elif o in('asl','rol','lsr','ror','dec','inc'):
        L+=['  jsr ior','  sta VAL','  lda 2,s','  ora #$34','  and #$f7','  pha','  plp',f'  {o} VAL','  php','  pla','  and #$fb','  sta CHG','  lda 2,s','  and #$04','  ora CHG','  sta 2,s','  rep #$10','  lda VAL','  jsr iow','  jmp trap_exit']
    else:
        L+=['  jsr ior','  sta VAL','  sep #$30','  .i8','  ldx SVX','  ldy SVY','  lda 2,s','  ora #$34','  and #$f7','  pha','  lda 2,s','  plp',
            f'  {o} VAL','  php','  sta 2,s','  stx SVX','  sty SVY','  pla','  and #$fb','  sta VAL','  lda 2,s','  and #$04','  ora VAL','  sta 2,s','  jmp trap_exit','  .i16']
open(gen+'/sigs.inc','w').write('\n'.join(L)+'\n')
w={i:'w41_none' for i in range(256)}
for i in [*range(0x20,0x30),*range(0x30,0x48),*range(0x70,0x76)]:w[i]='w41chg'
w.update({0x18:'w4118',0x08:'w4108',0x1e:'w411e',0x0e:'w410e',0x06:'winset',0x16:'winset',0x51:'w4151',0x52:'w4152',0x80:'w4180',0x81:'w4181',0xfe:'w41fe'})
rv={0x60:0x66,0x62:0xff,0x80:0x5e,0x81:1,0x90:0xff,0x91:0xff,0xc2:0xcf,0xc3:0xd6,0xc8:0x6d,0xce:0xa3,0xfe:0xd4,0xfd:0x80,0x57:1,0x51:1}
pal=json.load(open(trd+'/pal.json'))
def c15(c):return (c&255)*31//255|((c>>8&255)*31+127)//255<<5|((c>>16&255)*31+127)//255<<10
def by(n,b):return n+':\n'+'\n'.join('  .byte '+','.join(map(str,b[i:i+32])) for i in range(0,len(b),32))+'\n'
wl=(win+[0xffff]*8)[:8]
open(gen+'/tables.inc','w').write(SND+f'ECOUNT={len(ES)}\nCMAPN=2304\nelist: .word {",".join(map(str,ES))}\nwinlist: .word {",".join(map(str,wl))}\nw41tab: .addr '+'\n .addr '.join(w[i] for i in range(256))+'\n'+by('r41val',[rv.get(i,0) for i in range(256)])+'nespal: .word '+','.join(str(c15(c)) for c in pal)+'\n'+by('cmap',cmap)+by('pairtab',pt))
subprocess.check_call([CA+'ca65',*os.environ.get('ASFLAGS','').split(),'-I',gen,'-I',src,'-o',gen+'/engine.o','-l',gen+'/engine.lst',src+'/engine.s'])
subprocess.check_call([CA+'ld65','-C',src+'/rom.cfg','-o',gen+'/engine.bin','-m',gen+'/map.txt',gen+'/engine.o'])
rom[0:0x8000]=open(gen+'/engine.bin','rb').read()
rom[0x7fdc:0x7fe0]=b'\xff\xff\0\0';c=sum(rom)&0xffff;rom[0x7fdc:0x7fe0]=struct.pack('<HH',c^0xffff,c)
open(out+'/sotn.sfc','wb').write(rom)
