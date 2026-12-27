// minimal libretro runner: lr core rom frames script outprefix [shot_every] [ram.bin]
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <stdarg.h>
#include <dlfcn.h>
#include "libretro.h"
static int fmt=0,fr=0,W,H;static uint8_t img[512*480*4];static uint16_t pad;static FILE*wav;static long nsamp;static char dir[]=".";
static void lg(enum retro_log_level l,const char*f,...){if(l<RETRO_LOG_WARN)return;va_list a;va_start(a,f);vfprintf(stderr,f,a);va_end(a);}
static bool env(unsigned c,void*d){switch(c){case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT:fmt=*(int*)d;return 1;case RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY:case RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY:*(const char**)d=dir;return 1;case RETRO_ENVIRONMENT_GET_VARIABLE:{struct retro_variable*q=d;static const char*kv[][2]={{"bsnes_video_gamma","100%"},{"bsnes_video_luminance","100%"},{"bsnes_video_saturation","100%"},{"bsnes_ppu_fast","OFF"},{"bsnes_dsp_fast","OFF"},{"bsnes_coprocessor_delayed_sync","OFF"},{"bsnes_coprocessor_prefer_hle","OFF"},{"bsnes_entropy","Low"},{"bsnes_cpu_overclock","100"},{"bsnes_cpu_sa1_overclock","100"},{"bsnes_ppu_overscan_v","0"},{"snes9x_overscan","disabled"},{0}};for(int i=0;kv[i][0];i++)if(!strcmp(kv[i][0],q->key)){q->value=kv[i][1];return 1;}q->value=0;return 0;}case RETRO_ENVIRONMENT_GET_LOG_INTERFACE:((struct retro_log_callback*)d)->log=lg;return 1;}return 0;}
static void vid(const void*p,unsigned w,unsigned h,size_t pt){if(!p)return;W=w;H=h;for(unsigned y=0;y<h;y++)for(unsigned x=0;x<w;x++){uint8_t*o=img+(y*w+x)*3;const uint8_t*r=(const uint8_t*)p+y*pt;if(fmt==1){uint32_t v=((uint32_t*)r)[x];o[0]=v>>16;o[1]=v>>8;o[2]=v;}else{uint16_t v=((uint16_t*)r)[x];if(fmt==2){o[0]=(v>>11)<<3;o[1]=((v>>6)&31)<<3;o[2]=(v&31)<<3;}else{o[0]=((v>>10)&31)<<3;o[1]=((v>>5)&31)<<3;o[2]=(v&31)<<3;}}}}
static void as(int16_t l,int16_t r){int16_t b[2]={l,r};fwrite(b,4,1,wav);nsamp++;}
static size_t ab(const int16_t*d,size_t n){fwrite(d,4,n,wav);nsamp+=n;return n;}
static void poll(){}static int16_t inp(unsigned p,unsigned d,unsigned i,unsigned id){if(p||d!=1)return 0;if(id==RETRO_DEVICE_ID_JOYPAD_MASK)return pad;return pad>>id&1;}
int main(int c,char**v){void*h=dlopen(v[1],RTLD_NOW);if(!h){puts(dlerror());return 1;}
#define S(t,n) __typeof__((t)0) n=(t)dlsym(h,#n)
S(void(*)(retro_environment_t),retro_set_environment);S(void(*)(retro_video_refresh_t),retro_set_video_refresh);S(void(*)(retro_audio_sample_t),retro_set_audio_sample);S(void(*)(retro_audio_sample_batch_t),retro_set_audio_sample_batch);S(void(*)(retro_input_poll_t),retro_set_input_poll);S(void(*)(retro_input_state_t),retro_set_input_state);S(void(*)(void),retro_init);S(void(*)(void),retro_run);S(bool(*)(const struct retro_game_info*),retro_load_game);S(void*(*)(unsigned),retro_get_memory_data);S(size_t(*)(unsigned),retro_get_memory_size);S(size_t(*)(void),retro_serialize_size);S(bool(*)(void*,size_t),retro_serialize);S(void(*)(struct retro_system_av_info*),retro_get_system_av_info);
int N=atoi(v[3]),ev=c>6?atoi(v[6]):60;char fn[300];
struct{int a,b,m;}s[20000];int ns=0;FILE*f=fopen(v[4],"r");while(f&&fscanf(f,"%d %d %x",&s[ns].a,&s[ns].b,&s[ns].m)==3)ns++;
retro_set_environment(env);retro_init();retro_set_video_refresh(vid);retro_set_audio_sample(as);retro_set_audio_sample_batch(ab);retro_set_input_poll(poll);retro_set_input_state(inp);
f=fopen(v[2],"rb");fseek(f,0,2);long z=ftell(f);rewind(f);void*r=malloc(z);fread(r,1,z,f);fclose(f);struct retro_game_info g={v[2],r,z,""};
if(!retro_load_game(&g)){puts("load failed");return 1;}
struct retro_system_av_info av;retro_get_system_av_info(&av);sprintf(fn,"%s.raw",v[5]);wav=fopen(fn,"wb");printf("rate %f fps %f\n",av.timing.sample_rate,av.timing.fps);
for(fr=1;fr<=N;fr++){pad=0;for(int i=0;i<ns;i++)if(fr>=s[i].a&&fr<s[i].b)pad|=s[i].m;retro_run();
 {static FILE*q;static int t;if(!t){t=1;if(getenv("LOGF"))q=fopen(getenv("LOGF"),"wb");}if(q)fwrite((char*)retro_get_memory_data(0)+0x1b200,1,32,q);}
 {static FILE*q;static int t;if(!t){t=1;if(getenv("RAWOUT"))q=fopen(getenv("RAWOUT"),"wb");}if(q){int hd[2]={W,H};fwrite(hd,4,2,q);fwrite(img,3,W*H,q);}}
 if(fr%ev==0){sprintf(fn,"%s_%05d.ppm",v[5],fr);f=fopen(fn,"wb");fprintf(f,"P6 %d %d 255\n",W,H);fwrite(img,3,W*H,f);fclose(f);}
 if(c>7&&fr%60==0){} }
fclose(wav);for(int i=0;i<4;i++)if(retro_get_memory_data(i)){sprintf(fn,"%s.mem%d",v[5],i);f=fopen(fn,"wb");fwrite(retro_get_memory_data(i),1,retro_get_memory_size(i),f);fclose(f);printf("mem%d %zu\n",i,retro_get_memory_size(i));}
size_t ss=retro_serialize_size();void*sb=malloc(ss);if(retro_serialize(sb,ss)){sprintf(fn,"%s.state",v[5]);f=fopen(fn,"wb");fwrite(sb,1,ss,f);fclose(f);}printf("samples %ld state %zu\n",nsamp,ss);fflush(0);_exit(0);}
