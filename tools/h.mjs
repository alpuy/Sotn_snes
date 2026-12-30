// Headless wrapper for the authors' web emulator. s2.js = its main script, taken from the official
// offline web build (not included here).
import fs from 'fs';import vm from 'vm';
export function make(romPath,rate=48000){
 const mk=()=>new Proxy(function(){}, {get:(t,k)=>k===Symbol.toPrimitive?()=>'' : k===Symbol.iterator?function*(){} : k==='data'?new Uint8ClampedArray(256*240*4): k==='length'?0 : k in t? t[k]: (t[k]=mk()), set:(t,k,v)=>{t[k]=v;return true}, apply:()=>mk(), construct:()=>mk()});
 let src=fs.readFileSync(process.env.S2||new URL('./s2.js',import.meta.url),'utf8');
 // the names in the script are minified and change with every version: find them where the page starts the emulator
 const i=src.search(/[\w$]+\(\)\.catch\([\w$]+=>\{[^{}]*\}\);\}\)\(\);\s*$/); if(i<0) throw Error('start of the page not found');
 const g1=(re)=>{const x=src.match(re);if(!x)throw Error('not found: '+re);return x.slice(1)}, N='([\\w$]+)';
 const [chip,Mm]=g1(RegExp('\\?new '+N+'\\('+N+'\\):null,'+N+'=\\{clock'));
 const vs=g1(RegExp(',([\\w$]+)=new '+N+','+Array(4).fill('[\\w$]+=[\\w$]+===666\\?new '+N+':null').join(',')+',')).slice(1);
 const [Ge]=g1(RegExp('=new '+N+'\\(\\{emulateSound')),[I]=g1(RegExp('Controller:'+N+',audioBox'));
 const [Ui,Ni]=g1(RegExp('mmap\\.mmc5=[\\w$]+\\)\\),'+N+'\\([\\w$]+,[\\w$]+\\),'+N+'\\('));
 const [Xe,Je,Ke,$e,Qe]=vs;
 src=src.slice(0,i)+`globalThis.X={Ge:${Ge},Xe:${Xe},Je:${Je},Ke:${Ke},$e:${$e},Qe:${Qe},ii:${chip},I:${I},Ui:${Ui},Ni:${Ni}};})();`;
 const document=mk(), window=mk();
 const g={document,window,navigator:{},localStorage:{getItem:()=>null,setItem(){}} ,console,setTimeout,clearTimeout,Uint8Array,Uint8ClampedArray,performance,atob,btoa,requestAnimationFrame(){},cancelAnimationFrame(){}};
 g.globalThis=g; vm.createContext(g); vm.runInContext(src,g);
 const X=g.X, rom=new Uint8Array(fs.readFileSync(romPath));
 const a=[new X.Xe,new X.Je,new X.Ke,new X.$e,new X.Qe,new X.ii(rom)];
 const o={frame:null,audio:[],rec:false};
 const F=new X.Ge({emulateSound:true,sampleRate:rate,onBatteryRamWrite(){},onAudioSample(l,r){if(o.rec){let h=0;for(const c of a)h+=c.sample();o.audio.push(l+h)}else for(const c of a)c.sample()},onFrame(s){o.frame=s}});
 const nm=['_sotnVrc6','_sotnFds','_sotnVrc7','_sotnN163','_sotnS5b','_sotnMmc5'];nm.forEach((n,i)=>F[n]=a[i]);
 F.ppu.clipToTvSize=false;F.loadROM(rom);
 ['vrc6','fds','vrc7','n163','s5b','mmc5'].forEach((n,i)=>F.mmap[n]=a[i]);
 X.Ui(F,{clock(s){for(const c of a)c.clock(s)}});X.Ni(F);
 fixRace(F);return {F,o,X,rom,chips:a};
}
// The game's call into another bank (copied to $0700) keeps A in one fixed byte. A vblank interrupt at that moment calls
// other banks too and changes it: the game crashes. build.py uses the stack instead; the reference gets the same result here.
export function fixRace(F){const c=F.cpu,sv=[],e=c.emulate;
 c.emulate=function(){const p=(this.REG_PC+1)&0xffff,M=this.mem;if(p<0x800&&p>=0x700){
   if(M[p]===0x8d&&M[p+2]===6&&M[p+3]===0xa5&&M[p+4]===0xa5&&M[p+5]===0x48)sv[this.REG_SP&255]=this.REG_ACC;
   else if(M[p]===0xad&&M[p+2]===6&&M[p-1]===0x48&&M[p-6]===0x8d)M[M[p+1]|0x600]=sv[(this.REG_SP+1)&255]}
  return e.call(this)}}
import zlib from 'zlib';
export function png(fr,path){const raw=Buffer.alloc(240*(1+768));for(let y=0;y<240;y++)for(let x=0;x<256;x++){const c=fr[y*256+x],p=y*769+1+x*3;raw[p]=c&255;raw[p+1]=c>>8&255;raw[p+2]=c>>16&255}
 const ch=(t,d)=>{const b=Buffer.concat([Buffer.from(t),d]),l=Buffer.alloc(4),c=Buffer.alloc(4);l.writeUInt32BE(d.length);c.writeUInt32BE(zlib.crc32(b));return Buffer.concat([l,b,c])};
 const h=Buffer.alloc(13);h.writeUInt32BE(256,0);h.writeUInt32BE(240,4);h[8]=8;h[9]=2;
 fs.writeFileSync(path,Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),ch('IHDR',h),ch('IDAT',zlib.deflateSync(raw)),ch('IEND',Buffer.alloc(0))]))}
