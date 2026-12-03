"""Export RIFE animation pages and measured net positions for 30/60 Hz playback."""
from pathlib import Path
import cv2
import numpy as np
from PIL import Image, ImageOps
from keyframes import OUT, HERE
from net_tracking import repair_heads
from retarget import transfer

DEVICE=HERE.parents[1]/"代码"/"neon"
SIZE=(180,126)
SCALE=.1875
LEFT,TOP=-160,-176
FOOT=(round((214-LEFT)*SCALE),round((405-TOP)*SCALE))
PER_PAGE=6
# The wide take leaves room above the actor for the whole raised net.

def read_frames(path):
    video=cv2.VideoCapture(str(path))
    frames=[]
    while True:
        ok,bgr=video.read()
        if not ok:break
        frames.append(Image.fromarray(cv2.cvtColor(bgr,cv2.COLOR_BGR2RGB)))
    video.release()
    if len(frames)<6:raise ValueError(f"short clip: {path}")
    return frames

def register(im,wide):
    rgb=np.asarray(im.convert('RGB').resize((640,448),Image.Resampling.LANCZOS))
    scale=.70 if wide else 1
    ox,oy=(96,100) if wide else (0,0)
    region=rgb[round(oy+scale*340):,round(ox+scale*50):round(ox+scale*360)]
    ys=np.where(region.max(axis=2)>65)[0]
    foot=round(oy+scale*340)+np.percentile(ys,99.6) if len(ys) else oy+scale*405
    foot=np.clip(foot,oy+scale*369,oy+scale*435)
    # Draw into an enlarged black field so the wide take keeps its overhead swing.
    mat=np.float32([[SCALE/scale,0,-(ox/scale+LEFT)*SCALE],
                    [0,SCALE/scale,FOOT[1]-foot*SCALE/scale]])
    hi=cv2.warpAffine(rgb,mat*3,(SIZE[0]*3,SIZE[1]*3),flags=cv2.INTER_LINEAR)
    return Image.fromarray(hi).resize(SIZE,Image.Resampling.LANCZOS)

def game_frame(im):
    rgb=np.asarray(im).astype('float32')
    peak=rgb.max(axis=2)
    alpha=np.where(peak>12,np.minimum(255,peak*1.18),0)
    straight=np.clip(rgb*255/np.maximum(alpha[:,:,None],1),0,255)
    straight[alpha==0]=0
    return Image.fromarray(np.dstack((straight,alpha)).astype('uint8'))

def pocket(im):
    rgb=np.asarray(im).astype('int16')
    r,g,b=rgb.transpose(2,0,1)
    cyan=((b>r*1.12+5)&(g>r*1.12+5)&(g>b*.88)&(g>47)&(b>47)).astype('uint8')
    n,labels,stats,centers=cv2.connectedComponentsWithStats(cv2.dilate(cyan,np.ones((3,3),np.uint8)))
    ids=[i for i in range(1,n) if stats[i,4]>20]
    if not ids:raise ValueError("cyan net missing from shot")
    component=max(ids,key=lambda i:stats[i,4])
    y,x=np.nonzero((labels==component)&(cyan!=0))
    return round(float(x.mean())-FOOT[0],2), round(float(y.mean())-FOOT[1]+17,2)

def step_pose(im,side):
    rgb=np.asarray(im)
    y,x=np.indices(rgb.shape[:2],dtype='float32')
    height=np.clip((y-FOOT[1]+14)/14,0,1)
    leg=np.clip((x-FOOT[0])/4,-1,1)*side
    return Image.fromarray(cv2.remap(rgb,x-leg*2.7*height,y+np.maximum(0,leg)*1.6*height,cv2.INTER_LINEAR))

def take(root,phase,first,last):
    take_name=phase+'-wide'
    raw=read_frames(root/take_name/'smooth.mp4')
    count=100 if phase=='cast' else 92
    if len(raw)<count:
        raise ValueError(f"{take_name} has too few interpolated frames for the 60 Hz timeline")
    wide=True
    samples=[raw[round(i*(len(raw)-1)/(count-1))] for i in range(count)]
    if root.name=='patrick':
        selected=[register(im,wide) for im in transfer(samples,wide,phase)]
    else:selected=[register(im,wide) for im in repair_heads(samples,wide)]
    selected[0],selected[-1]=first,last
    return selected

def export():
    out=DEVICE/'buddy-frames';out.mkdir(exist_ok=True)
    meta=['-- Generated from the mesh in each 60 Hz animation frame.','return {']
    atlas=Image.new('RGBA',(128,48))
    for cell,name in enumerate(('spongebob','patrick')):
        root=OUT/name
        ready=register(Image.open(root/'ready.png'),False)
        strike=register(Image.open(root/'strike.png'),False)
        cast=take(root,'cast',ready,strike)
        lift=take(root,'lift',strike,ready)
        frames=cast+lift[1:]
        last=len(frames)
        frames+= [step_pose(ready,1),step_pose(ready,-1)]
        coords=[pocket(f) for f in frames]
        sprites=[game_frame(f) for f in frames]
        bounds=np.array([s.getbbox() for s in sprites])
        box=tuple(map(int,(*bounds[:,:2].min(axis=0),*bounds[:,2:].max(axis=0))))
        sprites=[s.crop(box) for s in sprites]
        w,h=sprites[0].size
        for idx in range(0,len(sprites),PER_PAGE):
            sheet=Image.new('RGBA',(w,h*PER_PAGE))
            for row,im in enumerate(sprites[idx:idx+PER_PAGE]):sheet.paste(im,(0,row*h))
            for side,art in [('r',sheet),('l',ImageOps.mirror(sheet))]:
                art.save(out/f'{name}-{side}{idx//PER_PAGE}.png')
        for side,im in [('r',sprites[0]),('l',ImageOps.mirror(sprites[0]))]:im.save(out/f'{name}-{side}-ready.png')
        icon=sprites[0].crop(sprites[0].getbbox());icon.thumbnail((62,46),Image.Resampling.LANCZOS)
        atlas.alpha_composite(icon,(cell*64+(64-icon.width)//2,(48-icon.height)//2))
        apex=min(range(len(cast)-1),key=lambda i:coords[i][1])
        meta+=[f'  {name}={{w={w},h={h},footX={FOOT[0]-box[0]},footY={FOOT[1]-box[1]},perPage={PER_PAGE},',
               f'    apex={apex+1},bottom={len(cast)},release={len(cast)+20},last={last},',
               '    '+','.join('{%s,%s}'%p for p in coords)+'},']
        print(name,'frames',last,'apex',apex+1,'box',box,'range',coords[apex],coords[len(cast)-1])
    meta.append('}')
    (DEVICE/'buddy-motion.lua').write_text('\n'.join(meta)+'\n',encoding='utf8')
    atlas.save(DEVICE/'buddies.png')

if __name__=='__main__':export()
