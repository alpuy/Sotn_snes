#!/usr/bin/env python3
"""build.py game.nes traces_dir out_dir : makes sotn.sfc from the player's own NES ROM."""
import sys,json,glob,os,subprocess,struct,collections
here=os.path.dirname(os.path.abspath(__file__));src=os.path.join(here,'..','src')
nes,trd,out=sys.argv[1:4]; gen=os.path.join(out,'gen'); os.makedirs(gen,exist_ok=True)
CA=os.environ.get('CC65','')
d=open(nes,'rb').read(); assert d[:4]==b'NES\x1a'
PRG=8<<20; prg=bytearray(d[16:16+PRG]); org=bytes(prg); chr_=d[16+PRG:16+PRG+(9<<20)]
T=[json.load(open(f)) for f in sorted(glob.glob(trd+'/trace*.json'))]
# The game is two programs: prologue (fixed bank 63, C000 = bank 2) and castle (fixed bank 127,
# C000 = bank 66). Each fixed bank has dozens of copies that differ only in the drum samples at
# E000-EC41; the MSU-1 plays the drums, so one copy of each is enough.
vec=lambda e:org[e*8192+8186:e*8192+8192]
EFAM=[63 if vec(e)==vec(63) else 127 if vec(e)==vec(127) else 0 for e in range(1024)]
EFAM[3]=3
for e in range(1024):
    if EFAM[e]>3: assert org[e*8192+0xc42:e*8192+0x2000]==org[EFAM[e]*8192+0xc42:EFAM[e]*8192+0x2000]
def canon(p): e=EFAM[p>>13]; return e*8192+(p&0x1fff) if e else p
code=set(); ind={}; win=[]; c4=set(); pairs=collections.Counter()
for t in T:
    code|=set(map(canon,t['code'])); ind.update({canon(a):b for a,b in t['ind']}); c4|=set(t['c4'])
    for w in t['win']:
        if w>=0 and w not in win: win.append(w)
    for p in t['pairs']: b,e=map(int,p.split(','));pairs[b,EFAM[e]]+=1
# Banks 256 and up hold one song each with its player. The MSU-1 plays the songs, so
# all of them become one small bank that only reports the song and the free channels.
MUS=256
_es={e for _,e in pairs}
code={p for p in code if not(p>>14>=MUS and p>>13 not in _es)}
pairs=collections.Counter({k:v for k,v in pairs.items() if k[0]<MUS})
songs_e={e for t in T for k in t.get('use',{}) for b,e in [tuple(map(int,k.split(',')))] if b>=MUS}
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
CF=lambda e:66 if e==127 else 2
def base(p):
    b=p>>13
    if b in(2,66):return 0xc000
    if b in ES:return 0xe000
    if b in win and (b>>1,) not in Bs:return 0x6000
    return 0x8000+(p&0x2000)
# program banks no run has opened: they use the mapper or call the fixed bank, and are not an old copy of another one
import re
def alike(a,b): x,y=org[a*8192+0xc42:a*8192+8192],org[b*8192+0xc42:b*8192+8192];return sum(p==q for p,q in zip(x,y))/len(x)
xtra=[]
_have={b for b,_ in pairs}
for b in range(256):
    x=org[b<<14:(b+1)<<14]
    if b in _have or {2*b,2*b+1}&set(win): continue
    if len(re.findall(rb'[\x8d\xad\x8e\x8c][\0-\x7f]\x41',x))+len(re.findall(rb'\x20.[\xc0-\xff]',x))<30: continue
    if max(alike(2*b+1,e) for e in(3,63,127))>.5 or max(alike(2*b,2*h) for h in _have)>.5: continue
    xtra.append(b)
    for e in(63,127):pairs[b,e]+=0
print('program banks never opened, added',xtra)
PB=collections.defaultdict(set)
for _b,_e in pairs: PB[_b].add(_e)
Bs={(b,) for b,_ in pairs}; ES=sorted({e for _,e in pairs})
def target(p,a):
    bs=base(p); 
    b=p>>13
    if bs==0xe000:es=[b]
    elif bs==0xc000:es=[e for e in ES if e!=3 and CF(e)==b]
    else:es=[e for e in PB.get(p>>14,()) if e!=3] or [e for e in ES if e!=3] if bs!=0x6000 else [e for e in ES if e!=3]
    if a>=0xe000:return [e*8192+(a&0x1fff) for e in es]
    if 0xc000<=a<0xe000:return [c*8192+(a&0x1fff) for c in {CF(e) for e in es}]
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
traced=set(code); used={org[p] for p in traced}    # an instruction that no run has executed anywhere (as ORA (zp,X)) means data
print('instructions in use',len(used),'indexed indirect',[hex(o) for o in used if mode(o)=='izx'])
todo=[q for p in code for q in succ(p) if q not in code]; bad=set()
# old copies of banks call addresses of an old fixed bank: never decode across an instruction that has been executed
cut={p+k for p in traced for k in range(1,LEN[mode(org[p])])}
for q in todo:
    if q in code or q in bad: continue
    tmp=set();st=[q];ok=True
    while st and ok:
        x=st.pop()
        if x in code or x in tmp or x>=PRG:continue
        if org[x] not in used or len(tmp)>6000 or x in cut or any(x+k in traced for k in range(1,LEN[mode(org[x])])):ok=False;break
        tmp.add(x);st+=succ(x)
    if ok:code|=tmp
    else:bad.add(q)
# ---- routines no run has reached: they start after the end of another one. Data must not be taken for code, so
# the whole routine has to decode, no path may enter the middle of a known instruction, every hardware address has to be
# a real one, and it has to use the known program (calls into it) or the hardware.
def hw(a): return a in range(0x2000,0x2008) or 0x4000<=a<=0x4017 or 0x4100<=a<=0x41ff or 0x4c00<=a<0x6000 or 0x4800<=a<0x4900 or 0x4200<=a<0x4240
inner={p+k for p in code for k in range(1,LEN[mode(org[p])])}
def guess(q,least):
    tmp=set();st=[q];ev=0
    while st:
        x=st.pop()
        if x in tmp:continue
        if x in code:ev+=1;continue
        if x>=PRG or x in inner or org[x] not in used or len(tmp)>1500:return None
        op=org[x];m=mode(op);l=LEN[m];a=org[x+1]|org[x+2]<<8
        if l==3 and op not in(0x20,0x4c,0x6c) and 0x2000<=a<0x6000:
            if not hw(a):return None
            ev+=1
        if op in(0x20,0x4c):
            if a<0x700 or 0x740<=a<0x6000:return None
            t=target(x,a)
            if t and all(y in code for y in t):ev+=2
        tmp.add(x);st+=succ(x)
    if any(x+k in tmp for x in tmp for k in range(1,LEN[mode(org[x])])):return None
    return tmp if ev>=least and (len(tmp)>=4 or not least) else None
# Calls to another bank: LDA #bank, JSR $0700, then JSR/JMP to an address, or to a JMP (zp) whose pointer the caller filled in.
def run(p,n):       # n instructions from p, by their length
    o=[]
    for _ in range(n):
        o.append(p);p+=LEN[mode(org[p])]
    return o
def banks(p,b):     # the castle sets bit 5 of every bank number
    e=EFAM[p>>13] if base(p)==0xe000 else None
    if e==127:return [b|0x20]
    if e==63:return [b]
    fam={EFAM[x] for x in PB.get(p>>14,())}
    return [b|0x20] if fam=={127} else [b] if fam=={63} else sorted({b,b|0x20})
def farcalls():
    out=set();helper={}
    for p in [p for p in code if org[p]==0x20 and org[p+1]==0 and org[p+2]==7 and org[p-2]==0xa9]:
        for x in run(p+3,6):
            op=org[x];a=org[x+1]|org[x+2]<<8
            if op in(0x20,0x4c):
                if 0x8000<=a<0xc000:out|={b*0x4000+(a&0x3fff) for b in banks(p,org[p-1])}
                else:
                    for t in target(x,a):
                        if org[t]==0x6c and org[t+2]==0:
                            for h in(p-2,p-3):helper[h]=(org[t+1],banks(p,org[p-1]))
                break
            if op in(0x60,0x40,0x6c):break
    for p in [p for p in code if org[p] in(0x20,0x4c)]:
        for t in target(p,org[p+1]|org[p+2]<<8):
            if t in helper:
                z,bs=helper[t];v={}
                for q in range(max(p-40,0),p-3):
                    if q in code and org[q]==0xa9 and org[q+2]==0x85 and org[q+3] in(z,z+1):v[org[q+3]]=org[q+1]
                if len(v)==2 and 0x80<=v[z+1]<0xc0:out|={b*0x4000+((v[z]|v[z+1]<<8)&0x3fff) for b in bs}
    return out
code0=set(code);seen0=len(code);tried=set();progs={p>>14 for p in code}|set(xtra);end={0x60:1,0x40:1,0x4c:3,0x6c:3}
for turn in range(40):
    seeds=[(p+end[org[p]],2) for p in code if org[p] in end]
    if turn==0:seeds+=[(p+1,5) for b in progs for p in range(b<<14,(b+1)<<14) if org[p]==0x60]
    far=farcalls();seeds+=[(q,0) for q in far]
    k=0
    for q,l in sorted(set(seeds)):
        if q in code or (q,l) in tried or q>=PRG:continue
        tried.add((q,l));g=guess(q,l)
        if g:code|=g;inner|={p+k for p in g for k in range(1,LEN[mode(org[p])])};k+=1
    if not k and turn:break
print('calls to other banks',len(far),'not followed',sum(q not in code for q in far))
print('routines never run: instructions added',len(code)-seen0)
print('instructions that overlap',sum(p+k in code for p in code for k in range(1,LEN[mode(org[p])])),'with executed ones',sum(p in cut for p in code))
# ---- accesses through a pointer: a trace says which ones reach the hardware. For the ones no run has executed nobody knows,
# so all of them are converted (the handler takes any address), and the stores that share the pointer with a known one.
byb=collections.defaultdict(set)
for p in ind:
    if p in code:byb[p>>14].add(org[p+1])
def page(p):        # high byte that the code before puts in the pointer
    z=org[p+1]+1
    for q in range(p-2,max(p-200,p&~0x1fff),-1):
        if q in code and org[q]==0x85 and org[q+1]==z:
            for r in range(q-1,q-12,-1):
                if r in code and org[r]==0xa9:return org[r+1]
    return 0
k=0
for p in sorted(code):
    if p in ind or mode(org[p]) not in('izy','izx'):continue
    if p not in traced or org[p] in(0x91,0x81) and (org[p+1] in byb[p>>14] or 0x20<=page(p)<0x60):ind[p]=1;k+=1
print('pointer accesses converted without having seen them reach the hardware',k)
# ---- patch
sigs={}
def sig(k):
    if len(sigs)==252: sigs.update({f'ext{i}':252+i for i in range(4)})
    return sigs.setdefault(k,len(sigs))
sig('tick');sig((0x8d,'abs',0x41));n=0
for p in ind: 
    if p in code: sig((org[p],mode(org[p]),org[p+1]))
exts={}             # signatures 252-255: the low byte is the number of a (signature, low byte) pair. For code no run has reached
def put(k,lo):
    i=sig(k)
    if i<252:return bytes([2,i,lo])
    e=exts.setdefault((i,lo),len(exts));assert e<1000;return bytes([2,252+(e>>8),e&255])
los=collections.defaultdict(set)
for p in code: los[org[p],org[p+2]].add(org[p+1])
for p in sorted(code,key=lambda p:(p not in traced,p not in code0,-len(los[org[p],org[p+2]]),p)):
    op=org[p];m=mode(op)
    if LEN[m]==3 and op not in(0x20,0x4c,0x6c):
        a=org[p+1]|org[p+2]<<8
        if 0x2000<=a<0x6000:
            prg[p:p+3]=put((op,m,a>>8),a&255);n+=1
    elif p in ind:
        prg[p]=0x02;prg[p+1]=sig((op,m,org[p+1]));n+=1
# its call into another bank keeps A in a fixed byte that the vblank handler uses too: on the stack instead
nr=0
for x in re.finditer(rb'\x8d(.\x06)\xa5\xa5\x48\xad\1',org,16):
    prg[x.start():x.end()]=bytes([0x48,0x48,0xa5,0xa5,0x83,2,0x68,0xea,0xea]);nr+=1   # PHA PHA LDA $A5 STA 2,S PLA
assert nr==2,nr
# the boot code of both programs clears $0754-$077F, but the engine lives below $0770 (v0.874 does not do it)
for x in re.finditer(rb'\xa2\x2b\xa9\x00\x9d\x54\x07\xca\x10\xfa',org): prg[x.start():x.end()]=bytes([0xa2,15,0xa9,0,0x9d,0x70,7,0xca,0x10,0xfa]);print('RAM clear',x.start()>>13)
# bank-switch helpers the game copies to RAM $0700
k=0;i=org.find(b'\x8d\x18\x41\xa5\xa5\x60')
while i>=0:
    if i not in code: prg[i:i+3]=bytes([2,sig((0x8d,'abs',0x41)),0x18]);k+=1
    i=org.find(b'\x8d\x18\x41\xa5\xa5\x60',i+1)
import re
for x in re.finditer(rb'\x8d\x18\x41(?=\x20[\x20-\x3f]\x07|\x68\x85\xa5)',org):
    i=x.start()
    if i not in code: prg[i:i+3]=bytes([2,sig((0x8d,'abs',0x41)),0x18]);k+=1
# ---- the busiest accesses to the FPGA RAM call native code instead of COP. It lives in the
# area of the drum samples (E000-EC41 of each fixed bank), which the port does not use.
DIRTY=int(re.search(r'^DIRTY\s*=\s*\$(\w+)',open(src+'/vars.inc').read(),re.M)[1],16)
ROWF=int(re.search(r'^ROWF\s*=\s*\$(\w+)',open(src+'/vars.inc').read(),re.M)[1],16)
z0,z1=max(((m.start(),m.end()) for m in re.finditer(rb'\0+',org[3*8192:3*8192+0xc40])),key=lambda q:q[1]-q[0])
ENTRY=z0+2                                 # the COP entry of the FXPAK, one byte that no program bank may use (engine.s)
zone={(3,63,127):[[z0+3,z1]],(63,):[[0,z0+2]],(127,):[[0,z0+2]],(63,127):[[z1,0xc42]]}   # the boot bank has something else around the zeros
PAD3=z1-z0>1000                            # v0.874: free. v0.948: a short run, blank rows of the title picture, so nothing goes into bank 3
if not PAD3: zone.update({(3,63,127):[],(63,127):[[z0+3,0xc42]]})
def native(st,es):
    for k in sorted((k for k in zone if set(es or (3,63,127))<=set(k)),key=len):
        for z in zone[k]:
            v,end=z
            if v+len(st)<=end:
                z[0]+=len(st)
                for e in k:prg[e*8192+v:e*8192+v+len(st)]=st
                return bytes([0x20,v&255,0xe0+(v>>8)])
def l3(a):return bytes([a&255,a>>8&255,a>>16])
def mark(a):return b'\xa9\x01\x8f'+l3(ROWF+((a&0xffff)>>5))+bytes([0x8d,DIRTY&255,DIRTY>>8])
def markx(a):return bytes([0x8a,0x18,0x69,a&255,0x6a,0x4a,0x4a,0x4a,0x4a,0xaa,0xa9,1,0x9f])+l3(ROWF+((a&0xff00)>>5))+bytes([0x8d,DIRTY&255,DIRTY>>8])
RMW={0xee:0x1a,0xce:0x3a,0x0e:0x0a,0x4e:0x4a,0x2e:0x2a,0x6e:0x6a}
SV=b'\x08\x68\x83\x02'   # after PHA PHA: the flags of the operation, for the last PLP
def stub(op,a):           # E mode, 8 bits. a = address in bank $41
    A=l3(a);t=op&0x1f
    if op==0x8d:b=b'\x8f'+A+mark(a);return b'\x08\x48\xcf'+A+bytes([0xf0,len(b)])+b+b'\x68\x28\x60'
    if op==0x9d:b=b'\x9f'+A+b'\xda'+markx(a)+b'\xfa';return b'\x08\x48\xdf'+A+bytes([0xf0,len(b)])+b+b'\x68\x28\x60'
    if op==0x99:return b'\x08\x48\xda\xbb\x9f'+A+markx(a)+b'\xfa\x68\x28\x60'
    if op in(0x8e,0x8c):return b'\x08\x48'+(b'\x8a' if op==0x8e else b'\x98')+b'\x8f'+A+mark(a)+b'\x68\x28\x60'
    if t in(0x0d,0x1d):return bytes([op|2])+A+b'\x60'
    if op in(0xb9,0x79,0xf9,0x39,0x19,0x59):return b'\xda\xbb'+bytes([(op|6)])+A+b'\xfa\x09\x00\x60'
    if op==0xae:return b'\x48\xaf'+A+b'\xaa\x68\xe8\xca\x60'
    if op==0xac:return b'\x48\xaf'+A+b'\xa8\x68\xc8\x88\x60'
    if op==0xbc:return b'\x48\xbf'+A+b'\xa8\x68\xc8\x88\x60'
    if op in(0xec,0xcc):return b'\x48\x48'+(b'\x8a' if op==0xec else b'\x98')+b'\xcf'+A+SV+b'\x68\x28\x60'
    if op in RMW:return b'\x48\x48\xaf'+A+bytes([RMW[op]])+b'\x8f'+A+SV+mark(a)+b'\x68\x28\x60'
    if op&0xef in RMW:return b'\x48\x48\xbf'+A+bytes([RMW[op&0xef]])+b'\x9f'+A+SV+b'\xda'+markx(a)+b'\xfa\x68\x28\x60'
fps={}
for t in T:
    for a,c,h in t.get('fp',()):u=fps.setdefault(canon(a),[0,0]);u[0]+=c;u[1]|=h
for a in code:                              # the sprite table at $4C00: no half, never a name table
    if org[a] in(0x8d,0x9d) and 0x48<=org[a+2]<0x50:fps[a]=[1<<30,4]
groups={}
for p,(c,h) in fps.items():
    if p not in code or h not in(1,2,4) or LEN[mode(org[p])]!=3:continue
    a=org[p+1]|org[p+2]<<8
    if a<0x4800 or a>=0x6000:continue
    es=(EFAM[p>>13],) if EFAM[p>>13] else tuple(sorted({EFAM[e] for e in PB.get(p>>14,())})) if (p>>13) not in(2,66) else ()
    g=groups.setdefault((org[p],a+(0x410000 if h==1 else 0x411000 if h==2 else 0x412000),h==4,es),[0,[]]);g[0]+=c;g[1].append(p)
nn=nm=0
for (op,a,oam,es),(c,ps) in sorted(groups.items(),key=lambda q:-q[1][0]/8 if q[0][2] else -q[1][0]):
    st=bytes([op|2])+l3(a)+b'\x60' if oam else stub(op,a)
    q=st and native(st,es)
    if not q:nm+=c;continue
    for p in ps:prg[p:p+3]=q;nn+=1
for e in(3,63,127):                         # an interrupt at the COP entry must never mean the program (engine.s, sa1_nmi)
    assert e*8192+ENTRY not in code; prg[e*8192+ENTRY]=0xdb if e!=3 or PAD3 else org[e*8192+ENTRY]
print('native sites',nn,'left to COP',nm,'free',{k:[z[1]-z[0] for z in v] for k,v in zone.items()})
# the helper at $0700
for x in re.finditer(rb'(?<!\x68)\x85\xa5(\x09\x20)?\x8d\x18\x41\xa5\xa5\x60',org):
    prg[x.start():x.start()+7]=bytes([0xee,0xfd,0x07,0x5c,3 if x[1] else 0,0x80,0])   # INC INTRAP must run before leaving the bank: E mode interrupts do not save it
    print('bank helper',x.start()>>13)
print('code',len(traced),'->',len(code),'rejected paths',len(bad),'sites',n,'ram helpers',k,'signatures',len(sigs))
print("pairs of the long signatures",len(exts))
# ---- program banks
# One 32K bank holds {B16K, C, E8K}. Combinations the game only passes through
# share a bank with the right half that it does use.
use=collections.defaultdict(lambda:[0,0])
for t in T:
    for k,v in t.get('use',{}).items():
        k=tuple(map(int,k.split(',')));k=(k[0],EFAM[k[1]])
        if k[0]>=MUS:continue
        use[k][0]+=v[0];use[k][1]+=v[1]
slots=[*range(0x01,0x20),*range(0x20,0x40),*range(0x80,0xc0)]
want=[(0,3)]+[(-1,e) for e in ES if e!=3]+[k for k,v in use.items() if v[0] and v[1] and k!=(0,3)]
need=len(want)
for k,v in sorted(use.items(),key=lambda q:-sum(q[1])):
    if v[0] and all(w[0]!=k[0] for w in want) or v[1] and all(w[1]!=k[1] for w in want): want.append(k)
xb={p>>14 for p in traced if (p>>13) not in ES and p>>13 not in(2,66)}
for b in sorted(xb):
    if all(w[0]!=b for w in want): want.append((b,0x3f))
print('pairs seen',len(pairs),'need both halves',need,'with single halves',len(want),'room',len(slots));assert len(want)<=len(slots)
for k,v in sorted(use.items(),key=lambda q:-sum(q[1])):
    if k not in want and len(want)<len(slots): want.append(k)
want+=[(b,63 if b<32 else 127) for b in xtra if all(w[0]!=b for w in want)];assert len(want)<=len(slots)
STUB=bytearray(b'\x60'*16384);STUB[8:14]=bytes([0x4c,0x10,0x80,0x4c,0x14,0x80]);STUB[0x14:0x16]=bytes([2,sig('tick')])
rom=bytearray(b'\0'*(8<<20)); pt=bytearray(512*len(ES))
def b8(n):return prg[n*8192:n*8192+8192]
for bk,(b,e) in zip(slots,want):
    o=(bk&0x7f)*0x8000 if bk<0x80 else 0x200000+(bk-0x80)*0x8000
    if b<0: rom[o:o+0x8000]=STUB+b8(CF(e))+b8(e);pt[ES.index(e)*512+256:ES.index(e)*512+512]=bytes([bk])*256;continue
    rom[o:o+0x8000]=b8(b*2)+b8(b*2+1)+b8(CF(e))+b8(e)
    pt[ES.index(e)*512+b]=bk
for i,e in enumerate(ES):                   # the rest: same B half, else the fixed bank alone
    if e==3: continue
    for b in range(MUS):
        if pt[i*512+b]: continue
        same=[s for s,w in zip(slots,want) if w==(b,e)] or [s for s,w in zip(slots,want) if w[1]==e and w[0]>=0]
        if same: pt[i*512+b]=same[0]
print('slots used',len(want))
# ---- graphics: one 4K bank after another, planes interleaved for the SNES
c4|=set(json.load(open(trd+'/missed.json'))['c4'])   # banks that a run on the SNES asked for (tools/test/miss.py)
for x in sorted(c4):
    if x*4096>=len(chr_):c4.discard(x)
win+=[w for w in json.load(open(trd+'/missed.json')).get('win',()) if w not in win];win=[w for w in win if w<1024]
# the room that is left holds the banks nearest to the ones that were seen (other animation frames, the next rooms)
def near(seen,n): 
    seen=[x for x in seen if x>=0];return sorted((x for x in range(n) if x not in seen),key=lambda x:min(abs(x-y) for y in seen))
seen4=len(c4);seenw=len(win);wide=[w for w in near(win,1024) if min(abs(w-y) for y in win if y>=0)<=6 and len(set(b8(w)))>1]
win+=wide[:max(0,min(100,0x1ae-(len(c4)+1)//2)-len(win))]
# the banks of the three layers ($4210..: map, blocks, tiles), for the whole of each map that a run has shown
lay={tuple(l) for t in T for l in t.get('lay',())};raw=set()
import native
NAT=json.load(open(here+'/../data/native.json'))['scenes'] if not os.environ.get('NONATIVE') else []
# (their banks stay in the ROM for the general way too: the wolf goes on into a room that is not native)
def cb(a): return chr_[a%len(chr_)]
for q,f,o,u in lay:
    c=16<<(q&7);l=16<<(q>>3&7);ids=set(chr_[f<<8:(f<<8)+c*l]);raw|=set(range(f>>4,((f<<8)+c*l-1>>12)+1))
    for i in ids:
        a=(o<<8)+i*8;raw|={a>>12,a+7>>12}
        for k in range(4): raw.add((u<<8)+((cb(a+2*k)|cb(a+2*k+1)<<8)&4095)*16>>12)
raw={x for x in raw if x<len(chr_)//4096};both=raw&c4
print('layer maps',len(lay),'graphic banks',len(raw),'also seen as normal graphics',sorted(both))
# Their format is another one, and a bank can be used both ways: for the layers it gets another number, one the game leaves alone (LMAP)
free=(y for y in range(2047,0,-1) if y not in c4 and y not in raw);alias={x:next(free) for x in sorted(raw) if x<2048};plain={y:x for x,y in alias.items()}
raw=set(plain);rom[0x77b000:0x77c000]=b''.join(struct.pack('<H',alias.get(x,x)) for x in range(2048))
def gfx(x): x=plain.get(x,x);return chr_[x*4096:x*4096+4096]
c4|=raw;seen4=len(c4);chr_+=b'\0'*4096;zero=len(chr_)//4096-1;c4.add(zero)   # a blank one for what is missing
NATK=22
order=sorted(c4)+near(c4,zero);fslot=[k for k in slots[len(want):] if k>=0x80];big=min(0x330,2*(0x1ae-len(win)))-(NATK if NAT else 0);room=big+8*len(fslot);idx={};c4=[];full={}
for x in order:
    s=gfx(x),x in raw
    if s not in idx:
        if len(c4)>=room:
            assert len(full)>=seen4,'the graphics that were seen do not fit';continue
        idx[s]=len(c4);c4.append(x)
    full[x]=idx[s]
def c4at(i):   # (ROM offset, word for the table) of stored bank i: megabytes 5-8, then the 32K banks without a program
    if i<big:return 0x400000+i*4096,0xc000+(i>>4<<8)|(i&15)<<4
    k,j=fslot[i-big>>3],i-big&7;return 0x200000+(k-0x80)*0x8000+j*4096,k<<8|0x80|j<<4
for x,i in full.items():
    if x<2048: rom[0x773000+x*2:0x773002+x*2]=struct.pack('<H',c4at(i)[1])
for i,x in enumerate(c4):
    s=gfx(x);t=bytearray(s)          # (the layers have the format of the SNES)
    for k in range(256) if x not in raw else ():
        for y in range(8):
            t[k*16+2*y]=s[k*16+y];t[k*16+2*y+1]=s[k*16+8+y]
    o=c4at(i)[0];rom[o:o+4096]=t
for i,w in enumerate(win):                  # 8K window banks fill the space below $F60000 downwards
    q=0x1af-i;rom[0x400000+q*8192:0x402000+q*8192]=b8(w);rom[0x77e000+w*2:0x77e002+w*2]=struct.pack('<H',q|0x8000)
assert min(len(c4),big)/2+len(win)<0x1af
print('graphic banks',seen4,'seen,',len(full),'reachable in',len(c4),'| window banks',seenw,'seen,',len(win),'stored')
# ---- the rooms in the format of the SNES (native.py): above the graphic banks
npos=[0x400000+big*4096]
def nwhere(n):
    if (npos[0]&0xffff)+n>0x10000:npos[0]=(npos[0]|0xffff)+1
    npos[0]+=n;assert npos[0]<=0x400000+(big+NATK)*4096;return npos[0]-n
ndir,npcs,nst=native.build(chr_,NAT,nwhere);assert not any(rom[0x77d400:0x77e000]);rom[0x77d400:0x77d400+len(ndir)]=ndir
for o,b in npcs: rom[o:o+len(b)]=b
print('native rooms',nst,'bytes',npos[0]-0x400000-big*4096)
assert len(ES)<=80
rom[0x774000:0x774000+len(pt)]=pt
rom[0x77d000:0x77d400]=bytes(ES.index(e)*2 if e in ES else 0xff for e in EFAM)
for (i,lo),k in exts.items(): rom[0x77f000+k*4:0x77f004+k*4]=struct.pack('<HH',2*i,lo)
# ---- sound data for the S-CPU
sys.path.insert(0,here);import snd
img=snd.image();pit,pv,tv,nr,nv=snd.tables(float(os.environ.get('SFXGAIN','127')))
for o,x in((0,img),(0x1000,pit),(0x2000,pv),(0x2010,nr),(0x2020,nv),(0x2120,bytes(snd.LEN))): rom[0x770000+o:0x770000+o+len(x)]=x
SND=f"SPCLEN={len(img)}\nTRIVOL={tv}\nMSUVOL={os.environ.get('MSUVOL','255')}\nSPVOL={os.environ.get('SPVOL','44')}\n"
if os.environ.get('AUTOPLAY'): x=open(os.environ['AUTOPLAY'],'rb').read()[:65536];rom[0x760000:0x760000+len(x)]=x
# ---- generated assembly
OP={0x8d:'sta',0x8e:'stx',0x8c:'sty',0x9d:'sta',0x99:'sta',0x91:'sta',0x81:'sta'}
def alu(op):
    lo=op&3;hi=op>>5
    if lo==1:return ['ora','and','eor','adc','sta','lda','cmp','sbc'][hi]
    if lo==2:return ['asl','rol','lsr','ror','stx','ldx','dec','inc'][hi]
    return ['','bit','','','sty','ldy','cpy','cpx'][hi]
L=['sigtab:']+[f'  .addr s{i}' for i in range(len(sigs))]
tails=set()
for k,i in sigs.items():
    if isinstance(k,str) and k[:3]=='ext':
        n=int(k[3]);L+=[f's{252+n}:','  .a16','  .i16',f'  ldx #{n}*1024','  jmp s_ext']
        if n==3:L+=['  .a16','  .i16','s_eax:','  lda SVX','  bra :+','s_eay:','  lda SVY','  bra :+','s_eas:','  lda #0',':','  and #$ff','  stx EA','  clc','  adc EA','  sta EA','  lda 5,s','  inc a','  sta 5,s','  lda SIG+1','  and #$ff','  clc','  adc EA','  sta EA','  A8','  rts','  .a16','s_ext:','  stx EA','  lda SIG+1','  and #$ff','  asl','  asl','  adc EA','  tax','  A8','  lda f:$f7f000+2,x','  sta SIG+1','  A16','  lda f:$f7f000,x','  tax','  jmp (sigtab,x)',]
        continue
    if k=='tick':L+=[f's{i}:','  A8','  lda 1,s','  jsr music_tick','  jmp trap_exit'];continue
    op,m,h=k
    o=alu(op);L+=[f's{i}: ; {o} {m} {h:02x}','  .a16','  .i16']
    if m in('abs','abx','aby'):
        if i>255: L+=[f'  ldx #${h:02x}00','  jsr s_ea'+m[2],'  .a8']    # the rare ones share code
        else: L+=['  lda 3,s','  inc a','  sta 3,s','  lda SIG+1','  and #$ff',f'  ora #${h:02x}00']
    elif m=='izy':L+=[f'  lda a:${h:02x}']
    elif m=='izx':L+=['  lda SVX','  clc',f'  adc #${h:02x}','  and #$ff','  tax','  lda a:$0000,x']
    else: raise SystemExit(f'mode {m}')
    if i<=255 or m not in('abs','abx','aby'):
        if m=='abx':L+=['  sta EA','  lda SVX','  and #$ff','  clc','  adc EA']
        if m in('aby','izy'):L+=['  sta EA','  lda SVY','  and #$ff','  clc','  adc EA']
        L+=['  sta EA','  A8']
    if i>255 and m in('abs','abx','aby') and not(op==0x8d and h==0x41):
        if o in tails: L+=['  jmp t_'+o];continue      # one copy of the rest for each operation
        tails.add(o);L+=[f't_{o}:']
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
w.update({0x10:'w4110',0x11:'w4111',0x12:'w4112',0x14:'w4114',0x18:'w4118',0x08:'w4108',0x1e:'w411e',0x0e:'w410e',0x06:'winset06',0x16:'winset',0x51:'w4151',0x52:'w4152',0x80:'w4180',0x81:'w4181',0xfe:'w41fe'})
rv={0x60:0x66,0x62:0xff,0x80:0x5e,0x81:1,0x90:0xff,0x91:0xff,0xc2:0xcf,0xc3:0xd6,0xce:0xa3,0xfe:0xd4,0xfd:0x80,0x57:1,0x51:1}
pal=json.load(open(trd+'/pal.json'))
def c15(c):return ((c&255)*31+127)//255|((c>>8&255)*31+127)//255<<5|((c>>16&255)*31+127)//255<<10
def by(n,b):return n+':\n'+'\n'.join('  .byte '+','.join(map(str,b[i:i+32])) for i in range(0,len(b),32))+'\n'
open(gen+'/tables.inc','w').write(SND+f'ECOUNT={len(ES)}\nCMAPN=2048\nZPTR={c4at(full[zero])[1]}\nelist: .word {",".join(map(str,ES))}\nw41tab: .addr '+'\n .addr '.join(w[i] for i in range(256))+'\n'+by('r41val',[rv.get(i,0) for i in range(256)])+'nespal: .word '+','.join(str(c15(c)) for c in pal)+'\n')
cfg=open(src+'/rom.cfg').read().replace('@ENTRY',hex(0xe000+ENTRY).replace('0x','$')).replace('@SIZE1',hex(0x6000+ENTRY).replace('0x','$')).replace('@SIZE2',hex(0x1fb0-ENTRY).replace('0x','$'))
cfg=cfg.replace('@OUT',gen+'/engine')
open(gen+'/rom.cfg','w').write(cfg)
subprocess.check_call([CA+'ca65','-g','-D','ENTRYPC=%d'%(0xe000+ENTRY),*os.environ.get('ASFLAGS','').split(),'-I',gen,'-I',src,'-o',gen+'/engine.o','-l',gen+'/engine.lst',src+'/engine.s'])
subprocess.check_call([CA+'ld65','-Ln',gen+'/labels.txt','-C',gen+'/rom.cfg','-o',gen+'/engine.bin','-m',gen+'/map.txt',gen+'/engine.o'])
rom[0:0x8000]=open(gen+'/engine.bin','rb').read()
assert not any(rom[0x77c000:0x77d000]);rom[0x77c000:0x77d000]=open(gen+'/engine.w','rb').read()
rom[0x7fdc:0x7fe0]=b'\xff\xff\0\0';c=sum(rom)&0xffff;rom[0x7fdc:0x7fe0]=struct.pack('<HH',c^0xffff,c)
open(out+'/sotn.sfc','wb').write(rom)
