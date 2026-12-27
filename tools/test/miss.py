import sys
m=open(sys.argv[1]+'.mem0','rb').read();B=0x10000;w=lambda a:m[B+a]|m[B+a+1]<<8
print('dropped vblanks',w(0xb200),'gfx misses',w(0xb202),'strobes',w(0xb210)//2)
print('win',sorted({w(0xb300+2*i) for i in range(64)}));print('gfx',sorted({w(0xb380+2*i) for i in range(64)}))
