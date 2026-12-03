"""Build original neon-tube fish and their picker portraits for the RGB565 display."""
from pathlib import Path
from math import sin, cos, pi
from PIL import Image, ImageDraw, ImageFilter, ImageChops, ImageOps
from build_espresso import bmp565

OUT=Path(__file__).resolve().parents[1]/'代码'/'neon'
KINDS=[
    ('blue_dart',40,16,'#23caff'),('pink_tetra',36,18,'#ff50b8'),
    ('minnow',36,15,'#65ffda'),('tetra',38,18,'#ba89ff'),
    ('plume',70,34,'#ff5292'),('x_tail',62,38,'#ffdf42'),
    ('large',78,40,'#518cff'),('jelly',38,44,'#f35fff')]
S=4

def sprite(kind,w,h,ink,pose):
    mask=Image.new('L',(w*S,h*S))
    pen=ImageDraw.Draw(mask)
    def path(points):
        pen.line([(int(x*(w-1)*S),int(y*(h-1)*S)) for x,y in points],fill=255,width=S,joint='curve')
    def ring(x,y,rx,ry):
        path([(x+rx*cos(i*pi/16),y+ry*sin(i*pi/16)) for i in range(33)])
    if kind=='jelly':
        path([(.5+.38*cos(i*pi/28),.45-.33*sin(i*pi/28)) for i in range(29)])
        path([(.12+i*.76/36,.45+.035*sin(i*pi/6)) for i in range(37)])
        for k in range(5):
            path([(.2+k*.15+.038*sin(i*.34+k+pose),.46+i*(.023-.003*(k%2))) for i in range(20)])
        for x in (.35,.55):path([(x,.37),(x+.025,.25),(x+.08,.24),(x+.105,.37)])
    else:
        tall=kind in ('x_tail','plume','large')
        path([(.28,.53),(.42,.32),(.61,.24),(.79,.30),(.94,.49),(.89,.57),(.72,.70),(.52,.73),(.36,.63),(.28,.53)])
        stretch=.055*pose
        path([(.29,.49),(.06+stretch,.18),(.12+stretch,.49),(.06+stretch,.82),(.30,.57)])
        ring(.79,.43,.024,.043)
        if kind=='x_tail':
            path([(.40,.34),(.68,.06),(.59,.26)]);path([(.48,.70),(.74,.95),(.65,.70)])
        if kind=='plume':
            for i in range(6):path([(.33+i*.067,.43-.13*sin(i*.5)),(.26+i*.075,.20-.13*sin(i*.5))])
        if kind=='large':
            path([(.42,.31),(.38,.14),(.50,.21),(.54,.09),(.63,.24)])
            path([(.83,.53),(.87,.57),(.91,.51)])
        if tall or kind=='tetra':
            for i in range(2):path([(.49+.11*i,.34),(.46+.11*i,.52),(.51+.11*i,.67)])
        else:path([(.38,.54),(.58,.50),(.67,.43)])
    glow=ImageChops.add(mask.filter(ImageFilter.GaussianBlur(2*S)),mask.filter(ImageFilter.GaussianBlur(.68*S)))
    intensity=ImageChops.add(glow,mask)
    im=ImageOps.colorize(intensity,'black',ink)
    im=ImageChops.screen(im,ImageOps.colorize(mask,'black','#686868'))
    im=im.resize((w,h),Image.Resampling.LANCZOS)
    im.putalpha(im.convert('L').point(lambda v:255 if v>5 else 0))
    return im

if __name__=='__main__':
    OUT.mkdir(exist_ok=True)
    choices=Image.new('RGB',(8*80,48),'#061021')
    for index,(kind,w,h,ink) in enumerate(KINDS):
        for pose in range(2):
            im=sprite(kind,w,h,ink,pose)
            for side,img in [('r',im),('l',ImageOps.mirror(im))]:
                bmp565(OUT/f'{kind}-{side}{pose}.bmp',img)
            if pose==0:choices.paste(im,(index*80+(80-w)//2,(48-h)//2),im)
    choices.save(OUT/'choices.png')
