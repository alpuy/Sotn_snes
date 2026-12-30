"""Rooms that are drawn in the way of the SNES (data/native.json, src/native.s): the maps and tiles of the three layers, ready for VRAM.
A family = a layer with one map. It has a base job (what stays while the room is on) and, when the picture of the layer moves, one job
for each picture: "tiles" with more than one entry (another tile set, same map) or "pages" (the scroll chooses one of the pages of a tall map).
"mask": n: a visible pixel of this layer hides the pixels of layer 0 with another palette in its 8x1 strip (the palette rule of the NES; row r
is in front of row r - n of layer 0). Here the holes of such a strip are painted black: palettes 4-7 are copies of the others with one colour that is not used in the tile replaced by black."""
import struct,itertools,collections
rev=[int(f'{i:08b}'[::-1],2) for i in range(256)]
NB=0xd400           # directory in bank $F7
def flips(t):       # t = 8 (low, high) -> the smallest of its four versions and the flip bits that give t back
    h=tuple((rev[a],rev[b]) for a,b in t);return min((t,0),(t[::-1],0x8000),(h,0x4000),(h[::-1],0xc000))
def build(chr_,scenes,where):
    """where(length) -> ROM offset of a new piece (must not cross 64K). Returns directory, [(offset, bytes)]"""
    D=bytearray(256);out=[];pieces={};stats=[]
    def put(b):
        b=bytes(b)
        if b not in pieces:pieces[b]=where(len(b));out.append((pieces[b],b))
        return pieces[b]
    def rec(b):D.extend(b);return NB+len(D)-len(b)
    def job(ch):    # chunks (VRAM word address, bytes)
        r=b''
        for v,b in ch:
            for i in range(0,len(b),1024):
                q=b[i:i+1024];o=put(q);r+=struct.pack('<HHHH',len(q),o&0xffff,0xc0+(o-0x400000>>16),v+i//2)
        return rec(r+b'\0\0')
    def layer(f,m,b,t):
        w=16<<(f&7);l=16<<(f>>3&7);M=chr_[m*256:m*256+w*l];B=chr_[b*256:b*256+2048]
        c=[[struct.unpack_from('<H',B,M[(y>>1)*w+(x>>1)]*8+(y&1)*4+(x&1)*2)[0] for x in range(w*2)] for y in range(l*2)]
        def T(v,t=t):
            a=t*256+(v&4095)*16;d=chr_[a:a+16].ljust(16,b'\0');r=tuple((d[2*i],d[2*i+1]) for i in range(8))
            if v&0x8000:r=r[::-1]
            if v&0x4000:r=tuple((rev[a],rev[b]) for a,b in r)
            return r
        return c,T
    ptr=[]
    for sc in scenes:
        fams=[];pv=[]
        for n,L in enumerate(sc['layers']):
            for F in L:
                f,m,b=F['key'];c,T=layer(f,m,b,F['tiles'][0]);h=len(c);w=len(c[0]);n4=[]
                cell={(x,y):(T(c[y][x]),c[y][x]>>12&3) for y in range(h) for x in range(w)} if len(F['tiles'])==1 else {}
                if F.get('mask'):
                    back=collections.defaultdict(set)
                    for (x,y),(t,p) in fams[0][4].items():
                        if any(a|b for a,b in t):back[y].add(p)
                    hides=lambda y,p:back[(y-F['mask'])%h]-{p}
                    need=[]
                    for (x,y),(t,p) in cell.items():
                        if not hides(y,p):continue
                        al={(a>>k&1)|(b>>k&1)<<1 for a,b in t for k in range(8)}-{0}
                        if any(a|b not in(0,255) for a,b in t):need.append({(p,k) for k in{1,2,3}-al})
                    need=[s for s in need if s];al=sorted(set().union(*need))
                    best=max(itertools.combinations(al,min(4-len(pv),len(al))),key=lambda q:sum(1 for s in need if s&set(q)));base=len(pv);pv+=best;miss=0
                    for q,(t,p) in cell.items():
                        if not hides(q[1],p) or not any(a|b not in(0,255) for a,b in t):continue
                        al={(a>>k&1)|(b>>k&1)<<1 for a,b in t for k in range(8)}-{0};g=[i for i,(pp,k) in enumerate(best) if pp==p and k not in al]
                        if not g:miss+=1;continue
                        k=best[g[0]][1];r=[]
                        for a,b in t:
                            u=~(a|b)&255 if a|b else 0;r.append((a|(u if k&1 else 0),b|(u if k&2 else 0)))
                        cell[q]=(tuple(r),4+base+g[0])
                    stats.append(f'cells whose holes stay open {miss}')
                fams.append((n,F,c,T,cell,w,h))
        # tiles. The families of one layer take turns in the same place
        res=[];size=[0,0,0]
        for n,F,c,T,cell,w,h in fams:
            sets=[];blank=((0,0),)*8
            def words(cs,ids):
                r={}
                for q,(t,p) in cs.items():
                    if t==blank:continue
                    k,fl=flips(t);r[q]=(ids.setdefault(k,len(ids)),fl,p)
                return r
            if len(F['tiles'])>1:       # the same map for every set: the tiles keep their numbers
                ids={}
                for r in c:
                    for v in r:ids.setdefault(v&4095,len(ids))
                sets=[[T(i,t) for i in ids] for t in F['tiles']];W={(x,y):(ids[c[y][x]&4095],c[y][x]&0xc000,c[y][x]>>12&3) for y in range(h) for x in range(w)}
                res.append((n,F,sets,[W],w,h))
            elif F.get('pages'):
                Ws=[]
                for g in range(F['pages']):
                    ids={};Ws.append(words({(x,y-32*g):v for (x,y),v in cell.items() if y>>5==g},ids));sets.append(list(ids))
                res.append((n,F,sets,Ws,w,h))
            else:ids={};W=words(cell,ids);sets=[list(ids)];res.append((n,F,sets,[W],w,h))
            size[n]=max(size[n],max(map(len,sets)))
        first=896-sum(size);start=[first,first+size[0],first+size[0]+size[1]];base=[0x3800,0x3000,0x2800];lists=[[],[],[]]
        for n,F,sets,Ws,w,h in res:
            pr=0 if n==2 else 0x2000
            def mp(W,rows,w):
                o=[0]*(64*len(rows))
                for j,y in enumerate(rows):
                    for x in range(64):
                        q=W.get((x%w,y))
                        if q:o[(j*32+x%32)+(32*len(rows) if x>=32 else 0)]=start[n]+q[0]|q[1]|q[2]<<10|pr
                return struct.pack(f'<{len(o)}H',*o)
            tl=lambda s:b''.join(bytes(x for r in t for x in r) for t in s);tv=0x6000+start[n]*8
            full=lambda W:[(base[n]+k*1024,mp(W,range(32),w)[k*2048:k*2048+2048]) for k in(0,1)]
            f,m,b=F['key'];hd=[f,m,b]
            if len(F['tiles'])>1:
                bj=job(full(Ws[0]));js=[job([(tv,tl(s))]) for s in sets];hd+=[bj,len(js)]+[x for p in zip(F['tiles'],js) for x in p]
            elif F.get('pages'):
                ys=[y for W in Ws for x,y in W];y0,y1=min(ys),max(ys)+1;js=[]
                bj=job([(base[n],bytes(2048)),(base[n]+1024,bytes(2048))])
                for s,W in zip(sets,Ws):
                    q=mp(W,range(y0,y1),64);k=len(q)//2;js.append(job([(tv,tl(s)),(base[n]+y0*32,q[:k]),(base[n]+1024+y0*32,q[k:])]))
                hd+=[bj,0x8000,F['tiles'][0],(len(js)-1)*2]+js
            else:
                assert h==32 and w<=64
                hd+=[job([(tv,tl(sets[0]))]+full(Ws[0])),0,F['tiles'][0]]
            lists[n].append(rec(struct.pack(f'<{len(hd)}H',*hd)))
            stats.append(f'layer {n} tiles {min(map(len,sets))}-{max(map(len,sets))}')
        lp=[rec(struct.pack(f'<{len(q)+1}H',*q,0)) for q in lists]
        pal=[0]*16
        for i,(p,k) in enumerate(pv):
            for j in range(1,4):pal[i*4+j]=0 if j==k else (p*4+j)*2
        ptr.append(rec(struct.pack('<20H',(first+1024)*2,*pal,*lp)));stats.append(f'{sc["name"]}: slots {first}-895')
    D[:2*len(ptr)]=struct.pack(f'<{len(ptr)}H',*ptr);assert len(D)<=0xc00,len(D)
    return bytes(D),out,stats
