// voices game.nes out.msu : IMA ADPCM voice pack -> BRR, for streaming through MSU-1.
// out: 2 banks x 256 entries of { u32 offset, u16 chunks, u16 0 }, then 162-byte chunks (18 blocks).
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
static const short st[89]={7,8,9,10,11,12,13,14,16,17,19,21,23,25,28,31,34,37,41,45,50,55,60,66,73,80,88,97,107,118,130,143,157,173,190,209,230,253,279,307,337,371,408,449,494,544,598,658,724,796,876,963,1060,1166,1282,1411,1552,1707,1878,2066,2272,2499,2749,3024,3327,3660,4026,4428,4871,5358,5894,6484,7132,7845,8630,9493,10442,11487,12635,13899,15289,16818,18500,20350,22385,24623,27086,29794,32767};
static int cl(int v,int a,int b){return v<a?a:v>b?b:v;}
static int pred(int f,int a,int b){ // DSP filters on 15-bit samples
  if(f==1)return a+((-a)>>4);
  if(f==2)return a*2+((-a*3)>>5)-b+(b>>4);
  if(f==3)return a*2+((-a*13)>>6)-b+((b*3)>>4);
  return 0;}
static void enc(const short*s,uint8_t*o,int*pa,int*pb,int first){
  double best=1e30;int ba=0,bb=0;uint8_t t[9];
  for(int f=0;f<(first?1:4);f++)for(int r=0;r<13;r++){
    int a=*pa,b=*pb;double e=0;t[0]=r<<4|f<<2;
    for(int i=0;i<16&&e<best;i++){
      int w=s[i]>>1,p=pred(f,a,b),d=(w-p)*2,n=r?(d+(1<<(r-1)))>>r:d;n=cl(n,-8,7);
      int v=cl(p+((n<<r)>>1),-32768,32767);v=(int16_t)(v*2)>>1;
      e+=(double)(w-v)*(w-v);b=a;a=v;
      if(i&1)t[1+i/2]|=n&15;else t[1+i/2]=(n&15)<<4;}
    if(e<best){best=e;ba=a;bb=b;memcpy(o,t,9);}}
  *pa=ba;*pb=bb;}
static uint32_t l24(const uint8_t*p){return p[0]|p[1]<<8|p[2]<<16;}
int main(int c,char**v){
  FILE*f=fopen(v[1],"rb");fseek(f,0,2);long z=ftell(f)-16-(17L<<20);fseek(f,16+(17L<<20),0);
  uint8_t*d=malloc(z);if(z<4096||fread(d,1,z,f)!=(size_t)z||memcmp(d,"RC12IMA",7)){fputs("no voice pack\n",stderr);return 1;}
  uint32_t base=strtoul(v[3],0,0),out=4096;uint8_t*dir=calloc(1,4096);FILE*o=fopen(v[2],"wb");fwrite(dir,1,4096,o);int clips=0;
  int dual=!memcmp(d+2048,"RC12IMA2",8);
  for(int k=1;k<(dual?512:256);k++){const uint8_t*e=d+k*8;if(k==256||e[6]!=0x66||e[7]!=0x12)continue;
    uint32_t p=(l24(e)-base)&0xffffff,n=l24(e+3);if(p<2048||p>=z||n>z-p||!n)continue;
    int m=n*2,ch=(m+287)/288;short*s=calloc(ch*288,2);int l=0,ix=0;
    for(int i=0;i<m;i++){int q=d[p+i/2];q=i&1?q&15:q>>4;int t=st[ix],x=(t>>3)+(q&1?t>>2:0)+(q&2?t>>1:0)+(q&4?t:0);
      l=cl(l+(q&8?-x:x),-32768,32767);ix=cl(ix+(q&4?2+2*(q&3):-1),0,88);s[i]=l;}
    uint8_t*b=malloc(ch*162);int a1=0,b1=0;for(int i=0;i<ch*18;i++)enc(s+i*16,b+i*9,&a1,&b1,!i);
    fwrite(b,162,ch,o);uint8_t*q=dir+k*8;q[0]=out;q[1]=out>>8;q[2]=out>>16;q[3]=out>>24;q[4]=ch;q[5]=ch>>8;out+=ch*162;free(b);free(s);clips++;}
  rewind(o);fwrite(dir,1,4096,o);fclose(o);printf("voice clips %d, %u bytes\n",clips,out);}
