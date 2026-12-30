// env NES = path of the NES ROM. Pad word: high byte = buttons, low byte = cheats (see docs/PORTING.md)
// strobe driven pad with the same cheats as the AUTOPLAY builds
import {make} from '../h.mjs';import fs from 'fs';
const NES=process.env.NES; // path of the NES ROM
export function start(padf){const R=make(NES),{F,X}=R,I=X.I,c=F.cpu,m=F.mmap;const S=fs.readFileSync(padf),V63=[...fs.readFileSync(NES).subarray(16+63*8192+8186,16+63*8192+8188)];R.n=0;R.pad=S;
const map=[I.BUTTON_A,I.BUTTON_B,I.BUTTON_SELECT,I.BUTTON_START,I.BUTTON_UP,I.BUTTON_DOWN,I.BUTTON_LEFT,I.BUTTON_RIGHT];
const rr=m.readReg;m.readReg=function(a){if(a>=0x4190&&a<=0x419b)return 0xff;return rr.call(this,a)};const wreg=m.writeReg;m.writeReg=function(a,v,s){if(a>=0x4190&&a<=0x419b)return;return wreg.call(this,a,v,s)};
// $4200-$423F: the unit of three background layers (v0.948). LAYERS=0: as a cartridge without it, which is what the game finds in the port
if(process.env.LAYERS==='0'){const l0=m.load,w0=m.write;m.load=function(a){return (a&0xffc0)===0x4200?0x42:l0.call(this,a)};m.write=function(a,v){if((a&0xffc0)!==0x4200)return w0.call(this,a,v)}}
const w=c.write;let jump=0;c.write=function(a,v){if(a===0x4016&&(v&1)){let x=S[R.n*2+1]||0,q=S[R.n*2]||0,M=c.mem;R.n++;if(q&1&&M[0x74])M[0x74]=50;if(q&2&&M[0x5e1]>=2&&M[0x5e1]<25)M[0x5e1]=1;
 if(q&4&&m.prg8ehi*256+m.prg8e!==undefined&&V63.every((k,i)=>c.load(0xfffa+i)===k))x&=~0x10;if(q&8)jump=1;
 map.forEach((z,k)=>(x>>(7-k)&1)?F.buttonDown(1,z):F.buttonUp(1,z))}return w.call(this,a,v)};
const em=c.emulate;c.emulate=function(){const r=em.call(this);if(jump){jump=0;c.REG_PC=0xffec;c.REG_PC_NEW=0xffec}return r};return R}
