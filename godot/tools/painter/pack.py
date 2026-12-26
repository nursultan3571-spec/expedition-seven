import json,base64,io,sys
from topng import pam
from PIL import Image
import numpy as np
from concurrent.futures import ProcessPoolExecutor
big=['gr','mL','mR','bL','bR','pk','f1','f2','f3','h1','h2','c1','c2','w1','w2','w3','w4','w5','ledge']
at=['t0','t1','t2','t3','t4','t5','t6','t7','tower','tent0','tent1','tent2','sign','cl0','cl1','cl2','tb0','tb1']
def enc(im,q):
    b=io.BytesIO();im.save(b,'WEBP',quality=q,method=6,alpha_quality=88);return base64.b64encode(b.getvalue()).decode()
def bleed(im): return im
def job(a):
    n,s=a
    if n=='atlas':
        W=1240;x=y=h=0;rc={};ims={k:pam(f'out/{k}_{s}.pam') for k in at};pos={}
        for k in sorted(at,key=lambda k:-ims[k].height):
            i=ims[k]
            if x+i.width+4>W:x=0;y+=h+4;h=0
            pos[k]=[x,y,i.width,i.height];x+=i.width+4;h=max(h,i.height)
        S=Image.new('RGBA',(W,y+h),(0,0,0,0))
        for k in at:S.paste(ims[k],tuple(pos[k][:2]))
        rc=pos;im=S
    else: im=pam(f'out/{n}_{s}.pam');rc=[im.width,im.height]
    if s=='s': return n,s,enc(im.getchannel('R'),68),rc
    return n,s,enc(im,76 if n=='gr' else 80),rc
if __name__=='__main__':
    jobs=[(n,s) for n in big+['atlas'] for s in 'wgs']
    D={'w':{},'g':{},'s':{}};R={}
    with ProcessPoolExecutor(4) as ex:
        for n,s,b,rc in ex.map(job,jobs):D[s][n]=b;R[n]=rc
    for s in D:print(s,sum(map(len,D[s].values()))//1024,'КБ',{k:len(v)//1024 for k,v in D[s].items()})
    open('assets.js','w').write('const RECT='+json.dumps(R)+';\nconst TREES='+open('trees.json').read()+';\nconst ART={\n'+',\n'.join('"%s":{\n%s}'%(s,',\n'.join('"%s":"%s"'%(k,v) for k,v in D[s].items())) for s in D)+'};\n')
