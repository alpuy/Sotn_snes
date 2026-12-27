// node music.mjs title|prologue|boss frames out game.nes -> out.f32 (44100 Hz mono), out.json (driver ticks)
import {make} from './h.mjs';import fs from 'fs';
const [,,mode,N,out,p]=process.argv;const {F,o,X,chips}=make(p,44100),I=X.I,m=F.mmap,cpu=F.cpu;
const au=[];let on=false,T0=0;F.opts.onAudioSample=(l,r)=>{let h=0;for(const c of chips)h+=c.sample();if(on)au.push((l+r)/2+h)};
const ticks=[],kept={},drop={};let cur=null,pc=0;const em=cpu.emulate;cpu.emulate=function(){pc=(this.REG_PC+1)&0xffff;return em.call(this)};
const want=mode==='title'?0x10a:mode==='boss'?0x116:0x102;const cw=cpu.write;let song=-1,fr=0;const seen=[];
cpu.write=function(a,v){const B=(m.prg16hi<<8)|m.prg16;const insong=pc>=0x8000&&pc<0xc000&&B>=0x100;
 if(a===0x4180){if(seen.at(-1)?.[1]!==v)seen.push([fr,v,B,pc.toString(16)]);song=(m.prgHi[0]<<8)|m.prgLo[0];if(B===want){if(!on){on=true;}cur=[];ticks.push([au.length,cur])}}
 const apu=a>=0x4000&&a<=0x4017&&a!==0x4014&&a!==0x4016;
 if(apu&&!insong){const k=pc.toString(16)+'/'+B.toString(16)+'>'+a.toString(16);drop[k]=(drop[k]||0)+1;if(on||1)return}
 if(insong&&a>=0x2000&&a!==0x4180&&a<0x6000){cur?.push(a<<8|v);const k=(a&0xfff0).toString(16);kept[k]=(kept[k]||0)+1}
 return cw.call(this,a,v)};
const press=(b,x)=>x?F.buttonDown(1,b):F.buttonUp(1,b);const t=Date.now();
for(let i=1;i<=+N;i++){fr=i;if(mode==='title')press(I.BUTTON_START,(i>=240&&i<246)||(i>=360&&i<366));else if(i<1000){press(I.BUTTON_START,i%120<6&&i>200);press(I.BUTTON_A,i>620&&i%120>=60&&i%120<66)}else{press(I.BUTTON_START,0);if(mode==='boss'){const f=i<4150;press(I.BUTTON_LEFT,f);press(I.BUTTON_A,f&&i%70<30);press(I.BUTTON_B,f&&i%23<6);if(i===4150)for(const b of [I.BUTTON_LEFT,I.BUTTON_A,I.BUTTON_B])press(b,0)}}F.frame()}
console.log(mode,(Date.now()-t)/1000,'s ticks',ticks.length,'samples',au.length,'per tick',ticks.length>1?(ticks.at(-1)[0]-ticks[0][0])/(ticks.length-1):0,'seen',JSON.stringify(seen),'song',song.toString(16),'kept',kept,'drop',drop);
fs.writeFileSync(out+'.f32',Buffer.from(new Float32Array(au).buffer));fs.writeFileSync(out+'.json',JSON.stringify(ticks));
