# laytab.py game.nes out/tracelay.json : the background layers ($4200) of every room, from the tables of the game.
# A table entry is flags, map, blocks, tiles; the three lie one after the other in the graphics ROM, so they can be recognised.
import sys,json
R=open(sys.argv[1],'rb').read();h=R[:16];n=((h[9]&15)<<8|h[4])*16384;P=R[16:16+n];C=len(R)-16-n
o={}
for i in range(n-7):
    f=P[i]
    if f<0x80:continue
    m,b,t=(P[i+k]|P[i+k+1]<<8 for k in(1,3,5));s=(16<<(f&7))*(16<<(f>>3&7))>>8
    if s<=128 and b==m+s and t==b+8 and m and (t+16)*256<=C: o.setdefault((f&63,m,b,t),[]).append(i)
for k,v in o.items(): print([hex(x) for x in k],'per line' if P[v[0]]&64 else '',[f'{x//16384:x}:{x%16384+0x8000:x}' for x in v])
json.dump(dict(code=[],pairs=[],use={},win=[],lay=[list(k) for k in o],ind=[],c4=[],fp=[],ram=[],songs=[],ramfree=list(range(2048))),open(sys.argv[2],'w'))
