"""Sound data for the SNES side: SPC700 program, 2A03 waveforms and lookup tables."""
import struct
RING=0x1000; CHUNKS=56; CHUNK=162          # voice ring: 56 chunks of 18 BRR blocks
def program():
    """SPC700 machine code at $0200. Port 0 = sequence, 1 = DSP register or command."""
    b=bytearray();lab={};fix=[]
    def e(*x): b.extend(x)
    def l(n): lab[n]=len(b)
    def br(op,n): b.extend((op,0));fix.append((len(b)-1,n))
    e(0x20)                                  # clrp
    e(0xcd,0xef,0xbd)                        # mov x,#$ef / mov sp,x
    e(0x8f,0x00,0xf1)                        # IPL ROM and timers off
    e(0x8f,0x00,0x00,0x8f,0x00,0x01,0x8f,0x00,0xf7)
    e(0x8f,0xee,0xf4)                        # tell the CPU we are running
    l('w');e(0xe4,0xf4);br(0xd0,'w');e(0x8f,0x00,0xf4)
    l('loop');e(0xe4,0xf4,0x64,0x00);br(0xf0,'idle')
    e(0x64,0xf4);br(0xd0,'loop')             # read twice: the port may be changing
    e(0xc4,0x00,0xe4,0xf5);br(0x30,'cmd')
    e(0xc4,0xf2,0xfa,0xf6,0xf3,0xfa,0x00,0xf4);br(0x2f,'loop')
    l('cmd');e(0x68,0xff);br(0xf0,'ptr')
    e(0x68,0xfd);br(0xf0,'bulk')
    e(0x8d,0x00,0xe4,0xf6,0xd7,0x02,0xfc,0xe4,0xf7,0xd7,0x02,0xfa,0x00,0xf4,0x3a,0x02,0x3a,0x02);br(0x2f,'loop')
    l('ptr');e(0xfa,0xf6,0x02,0xfa,0xf7,0x03,0xfa,0x00,0xf4);br(0x2f,'loop')
    l('bulk');e(0x8d,0x00,0xfa,0x00,0xf4)    # a voice chunk: three bytes per handshake
    l('t');e(0xe4,0xf4,0x64,0xf4);br(0xd0,'t');e(0x64,0x00);br(0xf0,'t');e(0xc4,0x00)
    for p_ in(0xf5,0xf6,0xf7):e(0xe4,p_,0xd7,0x02,0xfc)
    e(0xfa,0x00,0xf4,0xad,CHUNK);br(0xd0,'t');br(0x2f,'loop')
    l('idle');e(0x8f,0x7c,0xf2,0xe4,0xf3,0x28,0x10);br(0xf0,'loop')
    e(0xc4,0xf3,0xab,0x01,0xfa,0x01,0xf7);br(0x2f,'loop')  # port 3 counts ring wraps
    for p,n in fix:
        r=lab[n]-p-1;assert -128<=r<128;b[p]=r&255
    return bytes(b)
def block(s,end): # 16 nibbles, filter 0, range 12
    return bytes([0xc0|(3 if end else 0)]+[(s[i]&15)<<4|s[i+1]&15 for i in range(0,16,2)])
def image():
    ram=bytearray(0x200);p=program();assert len(p)<0x100
    ram[0:len(p)]=p
    waves=[block([7]*n+[-7]*(16-n),1) for n in(2,4,8,12)]
    tri=list(range(7,-9,-1))+list(range(-8,8));waves.append(block(tri[:16],0)+block(tri[16:],1))
    a=0x340;o=a
    for i,w in enumerate(waves):
        struct.pack_into('<HH',ram,0x100+4*i,o,o);ram+=bytes(max(0,o-0x200+len(w)-len(ram)));ram[o-0x200:o-0x200+len(w)]=w;o+=len(w)
    struct.pack_into('<HH',ram,0x114,RING,RING)
    return bytes(ram)                        # loaded at $0200
NOISE_HZ=[0,16,21,25,31,42,50,63,83,100,125,167,200,250,333,400,500,667,800,1000,1300,1600,2000,2700,3200,4000,5300,6400,8000,10700,16000,32000]
NP=[4,8,16,32,64,96,128,160,202,254,380,508,762,1016,2034,4068]
LEN=[10,254,20,2,40,4,80,6,160,8,60,10,14,12,26,14,12,16,24,18,48,20,96,22,192,24,72,26,16,28,32,30]
def tables(gain):
    """gain: SNES volume units for a float amplitude of 1.0 in the reference mix."""
    pitch=b''.join(struct.pack('<H',min(0x3fff,round(229091/(p+1))) if p>7 else 0) for p in range(2048))
    # reference mixer: pulse 95.88/(8128/n+100), triangle/noise 159.79/(1/(t/8227+n/12241)+100)
    pv=[95.88/(8128/v+100) if v else 0 for v in range(16)]
    nv=[159.79/(12241/v+100) if v else 0 for v in range(16)]
    q=lambda x:min(127,round(x*gain))
    pvol=bytes(q(v/2/.875) for v in pv)
    tvol=q(159.79/(8227/15+100)/2)
    nrate=[];nvol=b''
    for n in NP:
        f=1789773/n;nrate.append(min(range(1,32),key=lambda i:abs(NOISE_HZ[i]/f-1) if f<32000 else 31-i))
        nvol+=bytes(q(v/2/.577*min(1,(60000/f)**.5)) for v in nv)
    return pitch,pvol,tvol,bytes(nrate),nvol
