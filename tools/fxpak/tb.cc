// tb rom frames : the SA-1 core of the FXPAK with a scripted S-CPU
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include "sa1.cc"
using namespace cxxrtl_design; typedef unsigned U; typedef unsigned char u8;
static p_sa1 *t; static u8 *rom,ram[1<<20]; static long clk; static int rl=0,ml=0; static U ra,ma; static u8 md; static bool mw;
static int lat=8; static U lpc=0; static U ring[64]; static int rp; static long lastchg; static bool tr;
static void tick(){
  t->p_CLK.set<bool>(false);t->step();
  // bus models: request seen at the edge, ready drops, comes back lat clocks later
  bool rr=t->p_ROM__BUS__RRQ.get<bool>(),mr=t->p_RAM__BUS__RRQ.get<bool>(),mW=t->p_RAM__BUS__WRQ.get<bool>();
  U rA=t->p_ROM__BUS__ADDR.get<U>(),mA=t->p_RAM__BUS__ADDR.get<U>();u8 mD=t->p_RAM__BUS__WRDATA.get<u8>();
  t->p_CLK.set<bool>(true);t->step();clk++;
  if(rr){ra=rA&0x7fffff;rl=lat;t->p_ROM__BUS__RDY.set<bool>(false);}
  else if(rl&&!--rl){t->p_ROM__BUS__RDY.set<bool>(true);t->p_ROM__BUS__RDDATA.set<uint16_t>(ra&1?rom[ra]|rom[ra^1]<<8:rom[ra]|rom[ra|1]<<8);}
  if(mr||mW){ma=mA&0x1ffff;mw=mW;md=mD;ml=lat;t->p_RAM__BUS__RDY.set<bool>(false);if(mW)ram[ma]=mD;}
  else if(ml&&!--ml){t->p_RAM__BUS__RDY.set<bool>(true);t->p_RAM__BUS__RDDATA.set<u8>(ram[ma]);}
  U pc=t->p_PBR__r.curr.get<U>()<<16|t->p_PC__r.curr.get<U>();
  if(pc!=lpc){lpc=pc;ring[rp++&63]=pc|t->p_E__r.curr.get<U>()<<24;if(tr)fprintf(stderr,"%06x E%d A%04x X%04x Y%04x S%04x P%02x\n",pc,(int)t->p_E__r.curr.get<U>(),t->p_A__r.curr.get<U>(),t->p_X__r.curr.get<U>(),t->p_Y__r.curr.get<U>(),t->p_S__r.curr.get<U>(),t->p_P__r.curr.get<U>());}
}
static void run(int n){while(n--)tick();}
static void wr(U a,u8 d){t->p_SNES__ADDR.set<U>(a);t->p_DATA__IN.set<u8>(d);run(8);t->p_SNES__WRITE.set<bool>(false);run(16);t->p_SNES__WRITE.set<bool>(true);t->p_SNES__WR__end.set<bool>(true);tick();t->p_SNES__WR__end.set<bool>(false);run(7);}
static u8 rd(U a){t->p_SNES__ADDR.set<U>(a);run(8);t->p_SNES__READ.set<bool>(false);t->p_SNES__RD__start.set<bool>(true);tick();t->p_SNES__RD__start.set<bool>(false);run(16);u8 v=t->p_DATA__OUT.get<u8>();t->p_SNES__READ.set<bool>(true);run(7);return v;}
#define IR(x) (0x3000+(x))
static long fstart;static const long FR=1428000; static long line(){return (clk-fstart)*262/FR;}
static void send(int m){while(rd(IR(0x7b3))){if(line()>255)return;}wr(IR(0x7b3),m-0x10+1-1?1:1);wr(0x2200,m);}
int main(int c,char**v){
  rom=(u8*)malloc(8<<20);FILE*f=fopen(v[1],"rb");fread(rom,1,8<<20,f);fclose(f);int N=atoi(v[2]);
  static p_sa1 T;t=&T;t->p_SNES__READ.set<bool>(true);t->p_SNES__WRITE.set<bool>(true);t->p_ROM__BUS__RDY.set<bool>(true);t->p_RAM__BUS__RDY.set<bool>(true);
  t->p_SAVERAM__MASK.set<U>(0x1ffff);t->p_ROM__MASK.set<U>(0x7fffff);t->p_RST.set<bool>(true);run(20);t->p_RST.set<bool>(false);run(20);
  memset(ram,0,sizeof ram);if(getenv("TR"))tr=true;
  wr(0x2200,0x20);wr(0x2201,0);for(int i=0;i<4;i++)wr(0x2220+i,4+i);wr(0x2224,0);wr(0x2226,0x80);wr(0x2228,0);wr(0x2229,0xff);
  for(int i=0;i<0x800;i++)wr(IR(i),0);
  // vectors
  FILE*l=fopen(v[3],"r");char q[256];U a,rs=0,nm=0;while(fgets(q,256,l)){char n[128];if(sscanf(q,"al %x .%127s",&a,n)==2){if(!strcmp(n,"sa1_reset"))rs=a;if(!strcmp(n,"sa1_nmi"))nm=a;}}
  printf("reset %x nmi %x\n",rs,nm);
  wr(IR(0x7b3),1);wr(0x2203,rs);wr(0x2204,rs>>8);wr(0x2205,nm);wr(0x2206,nm>>8);wr(0x2207,nm);wr(0x2208,nm>>8);wr(0x2200,0);
  int start=c>4?atoi(v[4]):-1;
  for(int n=0;n<N;n++){fstart=clk;
    u8 p=(start>0&&n>=start&&n<start+8)?0x10:0;wr(IR(0x7b4),0);wr(IR(0x7b5),p);     // Start: high byte
    if(rd(IR(0x7d8))){U q=rd(IR(0x7d0))|rd(IR(0x7d1))<<8;wr(IR(0x7d2),q);wr(IR(0x7d3),q>>8);q=rd(IR(0x7d4))|rd(IR(0x7d5))<<8;wr(IR(0x7d6),q);wr(IR(0x7d7),q>>8);wr(IR(0x7d8),0);}
    send(0x11);while(line()<100&&(rd(IR(0x7b3))||rd(IR(0x7ff))))run(500);
    send(0x14);if(rd(IR(0x7e9))){wr(IR(0x7e9),0);wr(IR(0x7e8),0xd4);}
    bool done=false;while(line()<128&&!done){wr(IR(0x7f6),0);send(0x15);while(rd(IR(0x7b3))&&line()<200)run(200);if(rd(IR(0x7f6)))done=true;run(3000);}
    if(!done)send(0x12);
    while(clk-fstart<FR)run(64);
    if(n%5==0||n==N-1){unsigned h=0,nz=0;for(int i=0;i<0x800;i++){nz+=ram[0x15000%0x20000+i]!=0;}
      printf("f%d pc %06x E%d S%04x ack %d innmi %02x idle %d intrap %d curb %02x nt %u\n",n,lpc,(int)t->p_E__r.curr.get<U>(),t->p_S__r.curr.get<U>(),rd(IR(0x7b3)),rd(IR(0x7ff)),rd(IR(0x7f6)),rd(IR(0x77c)),rd(IR(0x74f)),nz);fflush(stdout);}
  }
  for(int i=0;i<64;i++)printf("%07x ",ring[(rp+i)&63]);puts("");
  f=fopen("bw.bin","wb");fwrite(ram,1,0x20000,f);fclose(f);f=fopen("ir.bin","wb");for(int i=0;i<0x800;i++)fputc(rd(IR(i)),f);fclose(f);
}
