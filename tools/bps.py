"""bps.py source target patch : BPS patch with block matching, then applied again to verify."""
import sys,zlib
def num(n):
    o=bytearray()
    while 1:
        x=n&127;n>>=7
        if not n:o.append(x|128);return bytes(o)
        o.append(x);n-=1
def make(s,t):
    o=bytearray(b'BPS1'+num(len(s))+num(len(t))+num(0));K=16;ix={}
    for i in range(0,len(s)-K,K):ix.setdefault(s[i:i+K],i)
    i=0;lit=0;sp=tp=0
    def flush(e):
        if e>lit:o.extend(num((e-lit-1)<<2|1)+t[lit:e])
    while i<len(t):
        r=1
        if i and t[i:i+64]==t[i-1:i]*len(t[i:i+64]):
            while i+r<len(t) and t[i+r]==t[i]:r+=1
            flush(i);d=i-1-tp;o.extend(num((r-1)<<2|3)+num(abs(d)<<1|(d<0)));tp=i-1+r;i+=r;lit=i;continue
        q=ix.get(t[i:i+K])
        if q is None:i+=1;continue
        n=K
        while i+n<len(t) and q+n<len(s) and t[i+n]==s[q+n]:n+=1
        while i>lit and q and t[i-1]==s[q-1]:i-=1;q-=1;n+=1
        flush(i);d=q-sp;o.extend(num((n-1)<<2|2)+num(abs(d)<<1|(d<0)));sp=q+n;i+=n;lit=i
    flush(len(t))
    for x in(s,t):o.extend(zlib.crc32(x).to_bytes(4,'little'))
    o.extend(zlib.crc32(o).to_bytes(4,'little'));return bytes(o)
def apply(s,p):
    k=4;out=bytearray()
    def g():
        nonlocal k
        d=0;h=1
        while 1:
            x=p[k];k+=1;d+=(x&127)*h
            if x&128:return d
            h<<=7;d+=h
    g();T=g();m=g();k+=m;sp=tp=0
    while k<len(p)-12:
        a=g();n=(a>>2)+1;a&=3
        if a==0:out+=s[len(out):len(out)+n]
        elif a==1:out+=p[k:k+n];k+=n
        else:
            d=g();d=-(d>>1) if d&1 else d>>1
            if a==2:sp+=d;out+=s[sp:sp+n];sp+=n
            else:
                tp+=d
                for _ in range(n):out.append(out[tp]);tp+=1
    assert len(out)==T;return bytes(out)
s,t=(open(f,'rb').read() for f in sys.argv[1:3]);p=make(s,t);assert apply(s,p)==t
open(sys.argv[3],'wb').write(p);print('patch',len(p),'verified; source crc32 %08X'%zlib.crc32(s))
