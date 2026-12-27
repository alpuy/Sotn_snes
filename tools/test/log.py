# log.py file : per picture, how many vblanks were dropped, strobes read and pictures converted (LOGF=file for lr)
import numpy as np,sys
a=np.fromfile(sys.argv[1],'<u2').reshape(-1,16).astype(int);N=int(sys.argv[2]) if len(sys.argv)>2 else 100
d=np.diff(a[:,0]);s=np.diff(a[:,8])//2;c=np.diff(a[:,2])
for i in range(0,len(d),N):print(i+1,'dropped',d[i:i+N].sum(),'strobes',s[i:i+N].sum(),'pictures',c[i:i+N].sum(),end=' | ' if (i//N)%3<2 else '\n')
