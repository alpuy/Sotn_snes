# mk.py state-prefix... : scanline of each event of the S-CPU loop (ring of w_mark)
import sys
for p in sys.argv[1:]:
    m=open(p+'.mem0','rb').read();h=m[0x1b400];o={}
    for k in range(64):
        e,fc,l,hi=m[0x1b500+k*4:0x1b504+k*4];o.setdefault(fc,[]).append((e,l+256*hi))
    n=m[0x1b500+((h-1)&63)*4+1]
    print(p,' | '.join(' '.join(f'{e}@{l}' for e,l in o[f]) for f in sorted(o,key=lambda f:(f-n-1)&255)[-5:]))
