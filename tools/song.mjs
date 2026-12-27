// node song.mjs game.nes bank(hex, 102..) seconds out : plays one song of the driver banks on the reference emulator
// -> out.f32 (44100 Hz mono) and out.json (driver ticks; pos = [tick, $0277] each time that the position of the song changes). It needs no saved game: the driver is called directly.
import {make} from './h.mjs';import fs from 'fs';
const [,,p,b,sec,out]=process.argv;const {F,X,chips}=make(p,44100),I=X.I,m=F.mmap,cpu=F.cpu,B=parseInt(b,16);
const au=[],ticks=[],pos=[];let on=false;F.opts.onAudioSample=(l,r)=>{let h=0;for(const c of chips)h+=c.sample();if(on)au.push((l+r)/2+h)};
for(let i=1;i<470;i++){(i>=240&&i<246)?F.buttonDown(1,I.BUTTON_START):F.buttonUp(1,I.BUTTON_START);F.frame()}   // title: sound chips are set up
const code=[0x78,0xa9,0,0x8d,0,0x20,0x8d,1,0x20,0x8d,0x53,0x41,0xa9,B&255,0x8d,0x18,0x41,0xa9,B>>8,0x8d,8,0x41,0x20,8,0x80,
 0xad,0xf0,3,0xf0,0xfb,0xce,0xf0,3,0xa9,B&255,0x8d,0x18,0x41,0xa9,B>>8,0x8d,8,0x41,0xa9,0,0x20,0x0b,0x80,0x4c,0x19,3];
code.forEach((x,i)=>cpu.mem[0x300+i]=x);
let go=1;const em=cpu.emulate;cpu.emulate=function(){if(go){go=0;this.REG_PC=0x2ff;this.REG_PC_NEW=0x2ff;this.REG_SP=0x1ff}const pc=(this.REG_PC+1)&0xffff;if(pc===0x32d||pc===0x316){on=true;ticks.push(au.length);H.push(h);h=0;const q=cpu.mem[0x277];if(!pos.length||q!==pos[pos.length-1][1])pos.push([H.length-1,q])}return em.call(this)};
let h=0;const H=[];const wr=cpu.write;cpu.write=function(a,v){if(a>=0x4000)h=(Math.imul(h^(a<<8|v),16777619)+1)|0;return wr.call(this,a,v)};   // what each tick writes
const W=1200,loop=()=>{const n=H.length;if(n<2*W)return null;   // the last 20 s, seen before?
 for(let q=n-W-1;q>=W;q--){let k=0;while(k<W&&H[n-1-k]===H[q-1-k])k++;if(k===W){const P=n-q;let a=q-W;while(a>1&&H[a-1]===H[a-1+P])a--;if(q-a>=Math.max(P,3600))return [a,P]}   // a whole period and a minute at least, or it can be a repeated passage
 }return null};let L=null,next=60;
const t=Date.now();while(au.length<+sec*44100){cpu.mem[0x3f0]=1;F.frame();if(!on&&Date.now()-t>10000){console.log(b,'does not start');process.exit(1)}
 if(au.length>next*44100){next+=10;L=loop();if(L&&L[1]>60)break;if(L){console.log(b,'ends: silence or a held note from tick',L[0]);break}}}
let pk=0,e=0;for(const v of au){pk=Math.max(pk,Math.abs(v));e+=v*v}
console.log(b,'loop',JSON.stringify(L),(Date.now()-t)/1000,'s ticks',ticks.length,'samples',au.length,'peak',pk.toFixed(3),'rms',Math.sqrt(e/au.length).toFixed(4));
fs.writeFileSync(out+'.f32',Buffer.from(new Float32Array(au).buffer));fs.writeFileSync(out+'.json',JSON.stringify({ticks,loop:L,pos}));
