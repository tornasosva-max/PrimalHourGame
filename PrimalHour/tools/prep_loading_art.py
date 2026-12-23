import sys,os
import numpy as np
from PIL import Image, ImageFilter
s=sys.argv[1]; out=os.path.join(s,'serve')
INK=(18,16,43)
def prep(n,w,ink=7):
    im=Image.open(os.path.join(s,'art',n+'.png')).convert('RGBA')
    im=im.crop(im.getchannel('A').point(lambda v:255 if v>20 else 0).getbbox())
    p=ink*3+4
    c=Image.new('RGBA',(im.width+2*p,im.height+2*p),(0,0,0,0)); c.paste(im,(p,p),im)
    k=w/max(c.size); c=c.resize((round(c.width*k),round(c.height*k)),Image.LANCZOS)
    a=c.getchannel('A')
    if ink:
        r=max(3,round(ink))
        big=a.filter(ImageFilter.GaussianBlur(r*0.75)).point(lambda v:max(0,min(255,int((v-18)*6))))
        base=Image.new('RGBA',c.size,(*INK,0)); base.putalpha(big)
        base.alpha_composite(c); c=base
    n2=np.array(c); z=n2[...,3]==0; n2[z,:3]=INK
    Image.fromarray(n2).save(os.path.join(out,n+'.png')); print(n,c.size, os.path.getsize(os.path.join(out,n+'.png')))
prep('Primal',1024,5); prep('Hour',1024,5); prep('Clockface',420,3)
prep('Rex',900); prep('Raptor',640,6); prep('Trike',720,6); prep('Baby',560,6)
for f in ('sky','hills','jungle'):
    Image.open(os.path.join(s,'back',f+'.png')).save(os.path.join(out,'load_'+f+'.png'))
for i in range(1,6):
    Image.open(os.path.join(s,'packed',f'icons{i}.png')).save(os.path.join(out,f'icons{i}.png'))
