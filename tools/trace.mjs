// node trace.mjs game.nes name lastframe pad [every] : code, banks and tiles seen while a recorded pad stream plays
// pad: one word per controller strobe, high byte = buttons, low byte = cheats (1 Richter health, 2 boss health = 1, 4 no Start in the prologue, 8 jump to the castle)
// env LOAD/SAVE = emulator state files, OUT = output directory
import {make,png} from './h.mjs';import fs from 'fs';import {save,load} from './state.mjs';
const [,,p,S,NN,padf,every]=process.argv,E_=process.env,OUT=(E_.OUT||'.')+'/';
const N=+NN,pad=fs.readFileSync(padf);
const {F,o,X}=make(p),I=X.I,m=F.mmap,cpu=F.cpu,ppu=F.ppu;
const rr=m.readReg;m.readReg=function(a){if(a>=0x4190&&a<=0x419b)return 0xff;return rr.call(this,a)};
const wreg=m.writeReg;m.writeReg=function(a,v,s){if(a>=0x4190&&a<=0x419b)return;return wreg.call(this,a,v,s)};
const code=new Uint8Array(8<<20),pairs=new Set(),win=new Set(),ind=new Map(),c4=new Set(),ram=new Map(),songs=[],apu=new Map(),ramu=new Uint8Array(2048);
const phys=a=>{let b;if(a<0x6000)return -1;if(a<0x8000){if(m.sramChip||(m.roomCs&0x80))return -1;b=((m.roomCs&15)<<8)|m.roomBank;return (b*8192+(a&8191))&0x7fffff}
 const md=m.prgMode&3;if(md===2)b=a<0xc000?((((m.prg16hi<<8)|m.prg16)<<1)+((a>>13)&1)):a<0xe000?((m.prg8chi<<8)|m.prg8c):((m.prg8ehi<<8)|m.prg8e);else b=(((m.prgHi[0]<<8)|m.prgLo[0])<<2)+((a>>13)&3);return (b*8192+(a&8191))&0x7fffff};
let pc=0,q=0,pk='0,3';const pu=new Map();const use=a=>{if(a<0x8000||(a>=0xc000&&a<0xe000))return;let u=pu.get(pk);if(!u)pu.set(pk,u=[0,0]);u[a>=0xe000?1:0]++};const em=cpu.emulate;cpu.emulate=function(){pc=(this.REG_PC+1)&0xffff;q=phys(pc);if(q>=0)code[q]=1;else ram.set(pc,[...this.mem.slice(pc,pc+3)]);
 const E=(m.prg8ehi<<8)|m.prg8e,B=(m.prg16hi<<8)|m.prg16;pk=(m.prgMode&3)===2?B+','+E:'0,3';pairs.add(pk);use(pc);const r=em.call(this);if(jump){jump=0;this.REG_PC=0xffec;this.REG_PC_NEW=0xffec}return r};
const IND=new Set([0x91,0x81,0xb1,0xa1,0x11,0x31,0x51,0x71,0xd1,0xf1,0x01,0x21,0x41,0x61,0xc1,0xe1]);
const fps=new Map();   // instructions that touch $5000-$5FFF: times, halves of the FPGA RAM ($4115) seen
const hit=a=>{if(a<0x2000)ramu[a&2047]=1;else if(a>=0x5000&&a<0x6000&&q>=0){let u=fps.get(q);if(!u)fps.set(q,u=[0,0]);u[0]++;u[1]|=1<<m.fpgaBank}const op=cpu.mem[pc];if(IND.has(op)&&a>=0x2000&&a<0x6000&&q>=0)ind.set(q,op)};
const cw=cpu.write,cl=cpu.load;cpu.write=function(a,v){hit(a);if(a===0x4180)songs.push([fr,(m.prg16hi<<8)|m.prg16]);const r=cw.call(this,a,v);if(a>=0x4130&&a<0x4148)for(let s=0;s<8;s++)c4.add(((m.chrHi[s]<<8)|m.chrLo[s])>>2);return r};cpu.load=function(a){if(a!==undefined){hit(a);use(a);if(a>=0x6000&&a<0x8000&&!m.sramChip&&!(m.roomCs&0x80))win.add(((m.roomCs&15)<<8)|m.roomBank)}return cl.call(this,a)};
const ex=m.extTile;m.extTile=function(e,i){c4.add(this.extBank4k(e));return ex.call(this,e,i)};
let jump=0,fr=0,maxPages=0,n=0,i0=1;const map=[I.BUTTON_A,I.BUTTON_B,I.BUTTON_SELECT,I.BUTTON_START,I.BUTTON_UP,I.BUTTON_DOWN,I.BUTTON_LEFT,I.BUTTON_RIGHT];
if(E_.LOAD){const r=load(F,E_.LOAD);n=r.extra.n;i0=r.extra.i+1}
const sw=cpu.write;cpu.write=function(a,v){if(a===0x4016&&(v&1)){let x=pad[n*2+1]||0,c=pad[n*2]||0,M=this.mem;n++;if((c&4)&&m.load(0xfffa)===0x8b&&m.load(0xfffb)===0xf6)x&=~0x10;if(c&8)jump=1;map.forEach((q,k)=>(x>>(7-k)&1)?F.buttonDown(1,q):F.buttonUp(1,q));
 if((c&1)&&M[0x74])M[0x74]=50;if((c&2)&&M[0x5e1]>1&&M[0x5e1]<25)M[0x5e1]=1}return sw.call(this,a,v)};
for(let i=i0;i<=N;i++){fr=i;
 F.frame();if(every&&i%every===0)png(o.frame,`${OUT}${S}_${String(i).padStart(5,"0")}.png`);
 const w=(m.roomCs&0x80)?-1:((m.roomCs&15)<<8)|m.roomBank;win.add(w);
 for(let s=0;s<8;s++)c4.add(((m.chrHi[s]<<8)|m.chrLo[s])>>2);
 const u=new Set();for(let s=0;s<2;s++){const c=m.ntCtrl[s];if((c&3)!==3)continue;const e=((c>>2)&3)<<10,fp=(c&0xc0)===0x80;for(let k=0;k<960;k++)u.add((m.fpga[e+k]&63)<<8|(fp?m.fpga[((m.ntBank[s]&3)<<10)+k]:ppu.vramMem[0x2000+s*0x400+k]))}maxPages=Math.max(maxPages,u.size)}
const sg=[];for(const [f,b] of songs)if(!sg.length||sg.at(-1)[1]!==b)sg.push([f,b]);
fs.writeFileSync(OUT+`trace${S}.json`,JSON.stringify({code:[...code.keys()].filter(i=>code[i]),pairs:[...pairs],use:Object.fromEntries(pu),win:[...win],ind:[...ind],c4:[...c4],fp:[...fps].map(([a,[n,h]])=>[a,n,h]),ram:[...ram],songs:sg,ramfree:[...ramu.keys()].filter(i=>!ramu[i])}));
console.log(S,'code',code.reduce((a,b)=>a+b,0),'pairs',pairs.size,'win',[...win],'ind',ind.size,'c4',c4.size,'songs',JSON.stringify(sg),'unique 2 pages',maxPages);
fs.writeFileSync(OUT+'pal.json',JSON.stringify([...ppu.palTable.curTable]));
if(E_.SAVE)save(F,{n,song:-1,i:N},E_.SAVE);
