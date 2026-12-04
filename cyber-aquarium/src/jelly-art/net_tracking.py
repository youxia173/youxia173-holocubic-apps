"""Locate the bamboo-to-hoop lashing in a Wan frame, independent of facing."""
import cv2
import numpy as np

def locate(im):
    rgb=np.asarray(im.convert('RGB').resize((640,448))).astype('int16')
    r,g,b=rgb.transpose(2,0,1)
    cyan=((b>r*1.12+5)&(g>r*1.12+5)&(g>b*.88)&(g>46)&(b>46)).astype('uint8')
    count,labels,stats,_=cv2.connectedComponentsWithStats(cv2.dilate(cyan,np.ones((5,5),np.uint8)))
    seg=max(range(1,count),key=lambda i: stats[i,4])
    mask=(labels==seg).astype('uint8')
    cy,cx=np.nonzero(mask&cyan)
    center=np.array([np.mean(cx),np.mean(cy)])
    amber=((r>70)&(g>45)&(g>.53*r)&(g<1.01*r)&(b<.77*g)&(r>b+25)).astype('uint8')
    dist=cv2.distanceTransform(1-mask,cv2.DIST_L2,3)
    lines=cv2.HoughLinesP(amber,1,np.pi/180,threshold=17,minLineLength=22,maxLineGap=6)
    best=None
    if lines is not None:
        for x0,y0,x1,y1 in lines.reshape(-1,4):
            p,q=np.array([x0,y0]),np.array([x1,y1])
            if dist[y0,x0]<dist[y1,x1]:p,q=q,p
            d0,d1=dist[p[1],p[0]],dist[q[1],q[0]]
            length=np.linalg.norm(q-p)
            approach=d0-d1
            if approach<length*.44 or d1>34:continue
            score=length*.50+approach*.55-3*d1
            if best is None or score>best[0]:best=(score,p,q)
    if best is None:raise ValueError('bamboo shaft not found')
    _,p,q=best
    axis=(q-p)/np.linalg.norm(q-p)
    # Fit just the portion of the shaft bordering the net, away from the face.
    y,x=np.nonzero(amber)
    dx,dy=x-q[0],y-q[1]
    along=dx*axis[0]+dy*axis[1]
    across=dx*axis[1]-dy*axis[0]
    band=(np.abs(across)<3.3)&(along>-20)&(along<35)&(dist[y,x]<30)
    if np.any(band):
        use=np.percentile(along[band],96)
        pin=q+axis*use
    else:pin=q
    return pin,axis,mask,center



def repair_heads(frames,wide,markers=None):
    """Keep the generated arm and bamboo motion; pin the original open mesh to the lashing."""
    from PIL import Image,ImageChops,ImageFilter
    from keyframes import NET
    import pymupdf
    mesh=NET[NET.index('<path d="M84 0'):NET.index('</g>')]
    svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="144" height="108"><g transform="translate(12 78) scale(2) translate(-84 0)" fill="none" stroke-linejoin="round" stroke-linecap="round">{mesh}</g></svg>'
    with pymupdf.open(stream=svg.encode(),filetype='svg') as doc:
        pix=doc[0].get_pixmap(alpha=True)
    rgba=Image.frombytes('RGBa',(pix.width,pix.height),pix.samples).convert('RGBA')
    base=Image.new('RGB',rgba.size);base.paste(rgba,mask=rgba.getchannel('A'))
    stamp=np.asarray(ImageChops.screen(base,base.filter(ImageFilter.GaussianBlur(2))))
    tracks=[];masks=[]
    for im in frames:
        try:
            pin,axis,mask,_=locate(im)
            tracks.append([*pin,*axis]);masks.append(mask)
        except ValueError:
            tracks.append([np.nan]*4);masks.append(None)
    tracks=np.array(tracks)
    valid=np.flatnonzero(np.isfinite(tracks[:,0]))
    if len(valid)<len(frames)*.9:raise ValueError("too few tracked bamboo tips")
    for col in range(4):
        v=np.interp(np.arange(len(frames)),valid,tracks[valid,col])
        median=np.median(np.lib.stride_tricks.sliding_window_view(np.pad(v,1,mode='edge'),3),axis=1)
        tracks[:,col]=np.convolve(np.pad(median,1,mode='edge'),[.16,.68,.16],mode='valid')
    k=.70 if wide else 1
    results=[]
    for i,(im,(x,y,ux,uy),mask) in enumerate(zip(frames,tracks,masks)):
        rgb=np.array(im.convert('RGB').resize((640,448),Image.Resampling.BICUBIC))
        if mask is None:
            # Recover the actual teal pixels nearest the tracked joint on a blurred frame.
            yy,xx=np.indices(rgb.shape[:2])
            r,g,b=rgb.astype('int16').transpose(2,0,1)
            mask=((g>r+7)&(b>r+7)&((xx-x)**2+(yy-y)**2<(100*k)**2)).astype('uint8')
        contours,_=cv2.findContours(mask,cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_SIMPLE)
        erase=np.zeros(mask.shape,dtype='uint8')
        cv2.drawContours(erase,contours,-1,1,-1)
        erase=cv2.dilate(erase,np.ones((7,7),np.uint8))
        r,g,b=rgb.astype('int16').transpose(2,0,1)
        rgb[(erase!=0)&(b>r*.76)&(g>r*.76)]=0
        length=np.hypot(ux,uy)
        ux,uy=k*ux/length,k*uy/length
        mat=np.float32([[ux,-uy,x-12*ux+78*uy],[uy,ux,y-12*uy-78*ux]])
        if markers is not None:
            markers.append(np.array([[68,52,1],[64,78,1]])@mat.T)
        head=cv2.warpAffine(stamp,mat,(640,448),flags=cv2.INTER_LINEAR)
        results.append(Image.fromarray(np.maximum(head,rgb)))
    return results
