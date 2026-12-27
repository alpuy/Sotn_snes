import sys,glob
from PIL import Image,ImageDraw
fs=sorted(glob.glob(sys.argv[1]));n=int(sys.argv[3]) if len(sys.argv)>3 else 5
W=Image.new('RGB',(n*256,((len(fs)+n-1)//n)*250))
d=ImageDraw.Draw(W)
for i,f in enumerate(fs):
  x,y=i%n*256,i//n*250;W.paste(Image.open(f),(x,y));d.text((x+3,y+239),f.split('/')[-1],fill='white')
W.save(sys.argv[2])
