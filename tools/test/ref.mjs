// node ref.mjs frames out pad
import {start} from './play.mjs';import fs from 'fs';
const [,,N,out,scr]=process.argv;const R=start(scr),{F,o}=R;
const f=fs.openSync(out,'w');const b=Buffer.alloc(256*240*3);const st=[];
for(let i=1;i<=+N;i++){F.frame();for(let j=0;j<61440;j++){const c=o.frame[j];b[j*3]=c;b[j*3+1]=c>>8;b[j*3+2]=c>>16}fs.writeSync(f,b);st.push(R.n,[...F.cpu.mem.slice(0,2048)].reduce((a,v,i)=>i<0x700?(a*31+v)>>>0:a,0))}
fs.writeFileSync(out+'.json',JSON.stringify(st));
