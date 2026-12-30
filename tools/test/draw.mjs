// node draw.mjs pad from hold frames : who draws. Plays the pad up to `from`, then holds a button byte (hex) and lists the writes to the
// name tables and to the FPGA RAM of each picture: 8K program bank : address -> how many, first and last address written. RAM changes in RAMOUT
import {start} from './play.mjs';import fs from 'fs';
const [,,padf,from,hold,frames]=process.argv,R=start(padf),{F,o}=R,c=F.cpu,m=F.mmap,p=F.ppu;
let L=null,pc=0;const em=c.emulate;c.emulate=function(){pc=(this.REG_PC+1)&0xffff;return em.call(this)};
const bank=()=>pc<0x6000?'ram':pc<0x8000?'w'+(((m.roomCs&15)<<8)|m.roomBank).toString(16):pc<0xc000?((((m.prg16hi<<8)|m.prg16)<<1)+((pc>>13)&1)).toString(16):pc<0xe000?((m.prg8chi<<8)|m.prg8c).toString(16):((m.prg8ehi<<8)|m.prg8e).toString(16);
const w=c.write;c.write=function(a,v){if(L){let t=null,x=0;if(a===0x2007){t='ppu';x=p.vramAddress}else if(a>=0x5000&&a<0x6000){t='fp';x=(m.fpgaBank<<12)|(a&0xfff)}else if(a===0x4114){t='port';x=m.fpgaAddr??0}else if(a>=0x4200&&a<0x4240){t='lay';x=a}else if(a>=0x4120&&a<0x4180){t='map';x=a}
 if(t){const k=t+' '+bank()+':'+pc.toString(16);const e=L.get(k);if(e){e[0]++;e[2]=x}else L.set(k,[1,x,x])}}return w.call(this,a,v)};
const shot=n=>{const b=Buffer.alloc(256*240*3);for(let j=0;j<61440;j++){const v=o.frame[j];b[j*3]=v;b[j*3+1]=v>>8;b[j*3+2]=v>>16}fs.writeFileSync(n,Buffer.concat([Buffer.from('P6\n256 240\n255\n'),b]))};
for(let i=1;i<=+from;i++)F.frame();shot('draw_a.ppm');
if(hold!=='-')for(let i=R.n*2;i<R.pad.length;i+=2){R.pad[i]=0;R.pad[i+1]=parseInt(hold,16)}
const ram=[];for(let i=1;i<=+frames;i++){L=new Map();F.frame();ram.push(Buffer.from(c.mem.slice(0,2048)));console.log(+from+i,[...L].map(([k,[n,a,b]])=>`${k} x${n} ${a.toString(16)}-${b.toString(16)}`).join(' | '))}
shot('draw_b.ppm');if(process.env.RAMOUT)fs.writeFileSync(process.env.RAMOUT,Buffer.concat(ram));
