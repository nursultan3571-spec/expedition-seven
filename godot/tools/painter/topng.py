import sys
from PIL import Image
import numpy as np
def pam(f):
    b=open(f,'rb').read();i=b.index(b'ENDHDR\n');h=dict(l.split() for l in b[:i].decode().split('\n')[1:] if len(l.split())==2);return Image.fromarray(np.frombuffer(b[i+7:],np.uint8).reshape(int(h['HEIGHT']),int(h['WIDTH']),4))
if __name__=='__main__':
    out,n,*fs=sys.argv[1:];ims=[pam(f) for f in fs];n=int(n);W=max(i.width for i in ims);H=max(i.height for i in ims);S=Image.new('RGB',(W*n,H*-(-len(ims)//n)),(226,205,160))
    for k,i in enumerate(ims):
        if fs[k].endswith('_s.pam'):a=np.array(i);i=Image.fromarray(np.dstack([np.full(a.shape[:2],v,np.uint8) for v in(60,40,25)]+[a[:,:,0]]))
        S.paste(i,(W*(k%n),H*(k//n)+H-i.height),i)
    S.save(out)
