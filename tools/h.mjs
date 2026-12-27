// Headless wrapper for the authors' web emulator. s2.js = its main script, taken from the official
// offline web build (not included here).
import fs from 'fs';import vm from 'vm';
export function make(romPath,rate=48000){
 const mk=()=>new Proxy(function(){}, {get:(t,k)=>k===Symbol.toPrimitive?()=>'' : k===Symbol.iterator?function*(){} : k==='data'?new Uint8ClampedArray(256*240*4): k==='length'?0 : k in t? t[k]: (t[k]=mk()), set:(t,k,v)=>{t[k]=v;return true}, apply:()=>mk(), construct:()=>mk()});
 let src=fs.readFileSync(new URL('./s2.js',import.meta.url),'utf8');
 const tail='H0().catch('; const i=src.lastIndexOf(tail); if(i<0) throw 1;
 src=src.slice(0,i)+'globalThis.X={Ge,Xe,Je,Ke,$e,Qe,ii,I,Ui,Ni};})();';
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
 return {F,o,X,rom,chips:a};
}
import zlib from 'zlib';
export function png(fr,path){const raw=Buffer.alloc(240*(1+768));for(let y=0;y<240;y++)for(let x=0;x<256;x++){const c=fr[y*256+x],p=y*769+1+x*3;raw[p]=c&255;raw[p+1]=c>>8&255;raw[p+2]=c>>16&255}
 const ch=(t,d)=>{const b=Buffer.concat([Buffer.from(t),d]),l=Buffer.alloc(4),c=Buffer.alloc(4);l.writeUInt32BE(d.length);c.writeUInt32BE(zlib.crc32(b));return Buffer.concat([l,b,c])};
 const h=Buffer.alloc(13);h.writeUInt32BE(256,0);h.writeUInt32BE(240,4);h[8]=8;h[9]=2;
 fs.writeFileSync(path,Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),ch('IHDR',h),ch('IDAT',zlib.deflateSync(raw)),ch('IEND',Buffer.alloc(0))]))}
