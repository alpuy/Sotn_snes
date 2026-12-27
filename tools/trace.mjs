// node trace.mjs frames mode game.nes -> trace<mode>.json, pal.json (code, banks and tiles seen while playing)
import {make,png} from './h.mjs';import fs from 'fs';
const p=process.argv[4];
const N=+process.argv[2],S=+process.argv[3];
const {F,o,X}=make(p),I=X.I,m=F.mmap,cpu=F.cpu,ppu=F.ppu;
const rr=m.readReg;m.readReg=function(a){if(a>=0x4190&&a<=0x419b)return 0xff;return rr.call(this,a)};
const wreg=m.writeReg;m.writeReg=function(a,v,s){if(a>=0x4190&&a<=0x419b)return;return wreg.call(this,a,v,s)};
const code=new Uint8Array(8<<20),pairs=new Set(),win=new Set(),ind=new Map(),c4=new Set(),ram=new Map(),songs=[],apu=new Map(),ramu=new Uint8Array(2048);
const phys=a=>{let b;if(a<0x6000)return -1;if(a<0x8000){if(m.sramChip||(m.roomCs&0x80))return -1;b=((m.roomCs&15)<<8)|m.roomBank;return (b*8192+(a&8191))&0x7fffff}
 const md=m.prgMode&3;if(md===2)b=a<0xc000?((((m.prg16hi<<8)|m.prg16)<<1)+((a>>13)&1)):a<0xe000?((m.prg8chi<<8)|m.prg8c):((m.prg8ehi<<8)|m.prg8e);else b=(((m.prgHi[0]<<8)|m.prgLo[0])<<2)+((a>>13)&3);return (b*8192+(a&8191))&0x7fffff};
let pc=0,q=0,pk='0,3';const pu=new Map();const use=a=>{if(a<0x8000||(a>=0xc000&&a<0xe000))return;let u=pu.get(pk);if(!u)pu.set(pk,u=[0,0]);u[a>=0xe000?1:0]++};const em=cpu.emulate;cpu.emulate=function(){pc=(this.REG_PC+1)&0xffff;q=phys(pc);if(q>=0)code[q]=1;else ram.set(pc,[...this.mem.slice(pc,pc+3)]);
 const E=(m.prg8ehi<<8)|m.prg8e,B=(m.prg16hi<<8)|m.prg16;pk=(m.prgMode&3)===2?B+','+E:'0,3';pairs.add(pk);use(pc);return em.call(this)};
const IND=new Set([0x91,0x81,0xb1,0xa1,0x11,0x31,0x51,0x71,0xd1,0xf1,0x01,0x21,0x41,0x61,0xc1,0xe1]);
const hit=a=>{if(a<0x2000)ramu[a&2047]=1;const op=cpu.mem[pc];if(IND.has(op)&&a>=0x2000&&a<0x6000&&q>=0)ind.set(q,op)};
const cw=cpu.write,cl=cpu.load;cpu.write=function(a,v){hit(a);if(a===0x4180)songs.push?.([fr,m.prgLo[0]]);return cw.call(this,a,v)};cpu.load=function(a){if(a!==undefined){hit(a);use(a)}return cl.call(this,a)};
const ex=m.extTile;m.extTile=function(e,i){c4.add(this.extBank4k(e));return ex.call(this,e,i)};
const press=(b,on)=>on?F.buttonDown(1,b):F.buttonUp(1,b);let fr=0,maxPages=0;
for(let i=1;i<=N;i++){fr=i;
 if(S===9){press(I.BUTTON_START,i>200&&i<206)}
 else if(i<1000){press(I.BUTTON_START,i%120<6&&i>200);press(I.BUTTON_A,i>620&&i%120>=60&&i%120<66);if(S>=4)press(I.BUTTON_SELECT,i>260&&i<400&&i%40<5)}
 else{const d=S===1||S===5||(S>=6&&i>4150&&((i/90|0)*3+S)%5<2)||(S>1&&S<6&&((i/250|0)*7+S)%5<2);press(I.BUTTON_START,0);press(I.BUTTON_RIGHT,d);press(I.BUTTON_LEFT,!d);press(I.BUTTON_A,i%70<30);press(I.BUTTON_B,i%23<6);press(I.BUTTON_UP,S>1&&i%190<40);press(I.BUTTON_DOWN,S>1&&i%170>140)}
 F.frame();
 const w=(m.roomCs&0x80)?-1:((m.roomCs&15)<<8)|m.roomBank;win.add(w);
 for(let s=0;s<8;s++)c4.add(((m.chrHi[s]<<8)|m.chrLo[s])>>2);
 const u=new Set();for(let s=0;s<2;s++){const c=m.ntCtrl[s];if((c&3)!==3)continue;const e=((c>>2)&3)<<10,fp=(c&0xc0)===0x80;for(let k=0;k<960;k++)u.add((m.fpga[e+k]&63)<<8|(fp?m.fpga[((m.ntBank[s]&3)<<10)+k]:ppu.vramMem[0x2000+s*0x400+k]))}maxPages=Math.max(maxPages,u.size)}
const sg=[];for(const [f,b] of songs)if(!sg.length||sg.at(-1)[1]!==b)sg.push([f,b]);
fs.writeFileSync(`trace${S}.json`,JSON.stringify({code:[...code.keys()].filter(i=>code[i]),pairs:[...pairs],use:Object.fromEntries(pu),win:[...win],ind:[...ind],c4:[...c4],ram:[...ram],songs:sg,ramfree:[...ramu.keys()].filter(i=>!ramu[i])}));
console.log(S,'code',code.reduce((a,b)=>a+b,0),'pairs',pairs.size,'win',[...win],'ind',ind.size,'c4',c4.size,'songs',JSON.stringify(sg),'unique 2 pages',maxPages);
fs.writeFileSync('pal.json',JSON.stringify([...ppu.palTable.curTable]));
