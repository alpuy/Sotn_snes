// node irq.mjs pad from to
import {start} from './play.mjs';const [,,padf,from,to]=process.argv;const {F}=start(padf),c=F.cpu,m=F.mmap;
let L=[];const wr=c.write;c.write=function(a,v){const A=a>=0x2000&&a<0x4000?0x2000|a&7:a;if([0x2000,0x2001,0x2005,0x2006,0x4014,0x4150,0x4151,0x4152,0x4153,0x4120].includes(A)||a===0x4016&&v&1)L.push((F.ppu.scanline-21)+':'+A.toString(16)+'='+v.toString(16));return wr.call(this,a,v)};
for(let f=1;f<=+to;f++){L=[];F.frame();if(f>=+from)console.log(f,L.join(' ').slice(0,700))}