// node layregs.mjs pad from to : registers of the layer unit ($4200-$423F) of every picture, one line each time that something but X changes
import {start} from './play.mjs';const [,,padf,a,b]=process.argv,{F}=start(padf);let last='';
for(let n=1;n<=+b;n++){F.frame();if(n<+a)continue;if(!F.mmap.layers)continue;const g=F.mmap.layers.r,w=i=>g[i]|g[i+1]<<8;
 const s=`${g[0].toString(16)} ${g[1]}-${g[2]} `+[16,32,48].map(i=>g[0]&128&&g[i]&128?`| ${g[i]&127},${w(i+1)},${w(i+3)},${w(i+5)} y${w(i+9)}`:'| -').join(' ');
 if(s!==last)console.log(n,s,'x',[16,32,48].map(i=>w(i+7)).join(' '));last=s}
