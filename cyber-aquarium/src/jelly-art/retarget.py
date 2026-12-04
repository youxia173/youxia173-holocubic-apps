"""Transfer Patrick's Wan poses to his original hollow silhouette when the model adds extra points."""
import numpy as np
from PIL import Image,ImageChops,ImageFilter
import pymupdf
from keyframes import HERE,NET
from net_tracking import locate

def raster(svg):
    with pymupdf.open(stream=svg.encode(),filetype="svg") as doc:
        p=doc[0].get_pixmap(matrix=pymupdf.Matrix(2,2),alpha=True)
    rgba=Image.frombytes('RGBa',(p.width,p.height),p.samples).convert('RGBA')
    core=Image.new('RGB',rgba.size);core.paste(rgba,mask=rgba.getchannel('A'))
    return np.array(ImageChops.screen(core,core.filter(ImageFilter.GaussianBlur(2))))

def relaxed(values):
    a=np.array(values)
    ids=np.flatnonzero(np.all(np.isfinite(a),axis=1))
    if len(ids)<len(a)*.85:raise ValueError('incomplete Patrick pose track')
    out=[]
    for v in a.T:
        v=np.interp(np.arange(len(v)),ids,v[ids])
        v=np.median(np.lib.stride_tricks.sliding_window_view(np.pad(v,1,mode='edge'),3),axis=1)
        out.append(np.convolve(np.pad(v,2,mode='edge'),[.08,.22,.40,.22,.08],mode='valid'))
    return np.array(out).T

def rotate(p,degrees):
    t=np.deg2rad(degrees);c,s=np.cos(t),np.sin(t)
    return (p-[107,203])@np.array([[c,s],[-s,c]])+[107,203]

def mesh_points(grip, angle, lean, wide):
    # Pocket and mouth centres in the same SVG coordinates as the painted net.
    rad=np.deg2rad(angle)
    rot=np.array([[np.cos(rad),np.sin(rad)],[-np.sin(rad),np.cos(rad)]])
    points=rotate(np.array([[112,-13],[110,0]])@rot+grip,lean)
    return points*1.4+[96,100] if wide else points*2

def transfer(frames,wide,phase,markers=None):
    svg=(HERE/'patrick.svg').read_text('utf8')
    body=svg[svg.index("<g "):svg.rindex("</svg>")]
    first=body.index('d="M65 157')
    end=body.index('"/>',first)
    scale=.70 if wide else 1
    origin=np.array([96,100]) if wide else np.zeros(2)
    samples=[]
    for im in frames:
        try:
            pin,axis,_,_=locate(im)
            rgb=np.asarray(im.convert('RGB').resize((640,448))).astype('int16')
            r,g,b=rgb.transpose(2,0,1)
            gy,gx=np.where((g>r*1.10+9)&(g>b*1.2+10)&(g>70))
            if len(gx)<8:raise ValueError()
            hip=(np.array([np.median(gx),np.median(gy)])-origin)/(2*scale)
            yy,xx=np.where((r>95)&(b>75)&(r>g*1.20)&(b>g*1.08))
            pink=(np.column_stack((xx,yy))-origin)/(2*scale)
            rear=pink[(pink[:,0]<hip[0]-7)&(pink[:,1]>hip[1]-78)&(pink[:,1]<hip[1]-7)]
            tip=rear[rear[:,0]<=np.percentile(rear[:,0],7)].mean(axis=0) if len(rear)>4 else [33,111]
            wrist=(pin-origin)/(2*scale)-axis*83
            # A long lunge can stretch the generated shaft: follow the pink grip locally.
            cost=np.linalg.norm(pink-wrist,axis=1)
            nearby=pink[cost<cost.min()+3]
            wrist=nearby.mean(axis=0)
            wy,wx=np.where((r>138)&(g>138)&(b>118)&(np.maximum(r,b)-g<34))
            white=(np.column_stack((wx,wy))-origin)/(2*scale)
            face=white[(white[:,1]<hip[1]-38)&(white[:,1]>hip[1]-92)&(abs(white[:,0]-hip[0])<35)]
            fx=np.median(face[:,0]) if len(face)>5 else hip[0]+5
            samples.append([*hip,*tip,*wrist,*axis,fx])
        except ValueError:samples.append([np.nan]*9)
    poses=relaxed(samples)
    result=[]
    def pt(x,y,dx,dy,w):
        return f'{x+w*dx:.2f} {y+w*dy:.2f}'
    for i,(hx,hy,lx,ly,wx,wy,ux,uy,fx) in enumerate(poses):
        t=i/(len(poses)-1)
        edge=min(1,min(t,1-t)*8)
        edge=edge*edge*(3-2*edge)
        strike=(phase=='cast' and t>.5) or (phase=='lift' and t<=.5)
        anchor=7 if strike else -2
        lean=anchor+edge*(np.clip((fx-hx-5)*.72,-13,14)-anchor)
        yaw=np.arctan2(uy,ux)
        nominal=np.deg2rad(-2 if strike else -45)
        theta=nominal+edge*np.arctan2(np.sin(yaw-nominal),np.cos(yaw-nominal))
        # Alter just the two star points forming the arms. Crown, eyes, smile
        # and shorts share the same torso transform, preserving their silhouette.
        left=rotate(np.array([lx,ly]),-lean)
        right=rotate(np.array([wx,wy]),-lean)
        dx,dy=np.clip(left-[27,108],[-8,-25],[21,18])*edge
        ex,ey=np.clip(right-[156,140],[-10,-22],[13,10])*edge
        path='M65 157Q60 144 66 130Q'+pt(53,133,dx,dy,.35)+' '+pt(41,125,dx,dy,.7)
        path+='Q'+pt(29,118,dx,dy,.9)+' '+pt(26,110,dx,dy,1)+'Q'+pt(24,105,dx,dy,1)+' '+pt(30,106,dx,dy,1)
        path+='L'+pt(59,114,dx,dy,.34)+'Q70 117 79 108q8-12 10-28 4-25 17-40 9-11 15-8 6 2 0 12-8 17 1 42 3 12 14 21'
        path+='Q'+pt(143,115,ex,ey,.35)+' '+pt(147,125,ex,ey,.60)+'L'+pt(157,136,ex,ey,1)
        path+='Q'+pt(161,142,ex,ey,1)+' '+pt(159,147,ex,ey,1)+'Q'+pt(154,153,ex,ey,.9)+' '+pt(148,147,ex,ey,.65)
        path+='L'+pt(144,143,ex,ey,.24)+'Q147 151 144 160'
        pose=body[:first]+'d="'+path+body[end:]
        target_angle=np.rad2deg(theta)-lean
        camera='translate(48 50) scale(.7)' if wide else ''
        scene=f'<svg xmlns="http://www.w3.org/2000/svg" width="320" height="224"><g transform="{camera}"><g transform="rotate({lean} 107 203)">{pose}<g transform="translate({156+ex} {140+ey}) rotate({target_angle})">{NET}<path fill="#08070b" stroke="#ffa5c5" stroke-width="2.2" stroke-linejoin="round" d="M-5 2q-2-5 1-7 2-1 3 2 3-4 5-1l1 5q0 4-5 4Z"/></g></g></g></svg>'
        if markers is not None:
            markers.append(mesh_points([156+ex,140+ey],target_angle,lean,wide))
        result.append(Image.fromarray(raster(scene)))
    return result
