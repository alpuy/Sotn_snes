// Whole-object-graph snapshots of the reference emulator (ROM data by reference)
import v8 from 'v8';import fs from 'fs';import z from 'zlib';
const tag=v=>Object.prototype.toString.call(v).slice(8,-1);
function ext(F){const m=new Map(),l=[];const add=o=>{if(o&&typeof o==='object'&&!m.has(o)){m.set(o,l.length);l.push(o)}};
 add(F.rom);add(F.romData);for(const k of['rom','vrom','vromTile']){add(F.rom[k]);for(const x of F.rom[k]){add(x);if(k==='vromTile')for(const t of x)add(t)}}
 for(const c of['_sotnMmc5'])add(F[c].pack);return{m,l}}
export const save=(F,extra,path)=>fs.writeFileSync(path,grab(F,extra));
export const load=(F,path)=>restore(F,v8.deserialize(z.inflateRawSync(fs.readFileSync(path))));
export const put=(F,b)=>restore(F,v8.deserialize(z.inflateRawSync(b))).extra;
export function grab(F,extra){const {m}=ext(F),ids=new Map(),N=[],q=[];
 const ref=v=>{if(typeof v==='function')return{f:1};if(v===null||typeof v!=='object')return{v};if(m.has(v))return{x:m.get(v)};let i=ids.get(v);if(i===undefined){i=N.length;ids.set(v,i);N.push(null);q.push(v)}return{r:i}};
 ref(F);let h=0;while(h<q.length){const o=q[h],i=h++;
  if(ArrayBuffer.isView(o)){N[i]={t:tag(o),b:Buffer.from(o.buffer,o.byteOffset,o.byteLength)};continue}
  const P={};for(const k of Object.keys(o))P[k]=ref(o[k]);N[i]={t:tag(o),n:Array.isArray(o)?o.length:-1,P}}
 return z.deflateRawSync(v8.serialize({N,extra}),{level:1})}
function restore(F,{N,extra}){const {l}=ext(F),L=new Array(N.length),used=new Set();let made=0;
 const TA={Uint8Array,Uint8ClampedArray,Uint16Array,Uint32Array,Int8Array,Int16Array,Int32Array,Float32Array,Float64Array};
 const S=[[0,F]];const get=(i,live)=>{if(L[i])return L[i];const n=N[i];let o=live;
  const ok=o&&typeof o==='object'&&!used.has(o)&&(n.b?ArrayBuffer.isView(o)&&o.byteLength===n.b.length&&tag(o)===n.t:!ArrayBuffer.isView(o)&&Array.isArray(o)===(n.n>=0));
  if(!ok){made++;o=n.b?new TA[n.t](n.b.length/TA[n.t].BYTES_PER_ELEMENT):n.n>=0?[]:Object.create(live&&typeof live==='object'?Object.getPrototypeOf(live):Object.prototype)}
  used.add(o);L[i]=o;S.push([i,o]);return o};L[0]=F;used.add(F);
 while(S.length){const [i,o]=S.shift(),n=N[i];if(n.b){new Uint8Array(o.buffer,o.byteOffset,o.byteLength).set(n.b);continue}
  if(n.n>=0)o.length=n.n;for(const k of Object.keys(o))if(!(k in n.P))delete o[k];
  for(const k in n.P){const e=n.P[k];if(e.f)continue;const v='x'in e?l[e.x]:'r'in e?get(e.r,o[k]):e.v;if(o[k]!==v)o[k]=v}}
 return{extra,made}}
