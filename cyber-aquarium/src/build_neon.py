"""Build straight-alpha neon sprites and the keyed RGB565 glass backdrop."""
from math import cos, exp, hypot, pi, sin
from pathlib import Path
from random import Random

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps
from lupa.lua53 import LuaRuntime
from build_espresso import bmp565

OUT = Path(__file__).resolve().parents[1] / "代码" / "neon"
KINDS = [
    ("blue_dart", 27, 16, "#04cfff"), ("pink_tetra", 27, 18, "#fe52cf"),
    ("minnow", 35, 19, "#b9ddff"), ("tetra", 30, 21, "#aa74ff"),
    ("plume", 61, 37, "#ff558e"), ("x_tail", 43, 53, "#ffd648"),
    ("large", 73, 49, "#478dff"), ("jelly", 29, 43, "#f660ff"),
]
S = 6
REEF_LIFE = [
    ("starfish", 24, 19, "#ff9659"), ("snail", 30, 18, "#ffd650"),
    ("seahorse", 25, 46, "#ff9950"),
]


class Tubes:
    """Coordinates run from 0 to 100 on each axis of a portrait."""
    def __init__(self, w, h, ink, *, outline=False, stroke=None):
        self.w, self.h, self.ink = w, h, ink
        self.outline = outline
        self.stroke = stroke
        self.mask = Image.new("L", (w*S, h*S))
        self.fill = Image.new("L", self.mask.size)
        self.pen = ImageDraw.Draw(self.mask)
        self.accents = {}

    def line(self, points, width=1, body=False, ink=None):
        if self.stroke is not None:
            # A wave starts behind the gills and widens towards the tail.
            # Keep the eyes, mouth and belly registration steady across poses.
            def bend(x, y):
                tail = max(0, (72-x)/72)
                return x, y + 11*tail*tail*sin(self.stroke-2.6*tail)
            points = [bend(x,y) for x,y in points]
        pts = [(round(x/100*(self.w-1)*S), round(y/100*(self.h-1)*S)) for x, y in points]
        if body:
            ImageDraw.Draw(self.fill).polygon(pts, fill=255 if self.outline else 42)
        pen = self.pen
        if ink:
            if ink not in self.accents:
                self.accents[ink] = Image.new("L", self.mask.size)
            pen = ImageDraw.Draw(self.accents[ink])
        pen.line(pts, fill=255, width=max(1, round(width*S)), joint="curve")

    def curve(self, x, y, *segments, width=1, body=False, ink=None):
        points = [(x, y)]
        for cx, cy, end_x, end_y in zip(*[iter(segments)]*4):
            for n in range(1, 13):
                t = n/12
                points.append(((1-t)**2*x + 2*(1-t)*t*cx + t*t*end_x,
                               (1-t)**2*y + 2*(1-t)*t*cy + t*t*end_y))
            x, y = end_x, end_y
        self.line(points, width, body, ink)

    def oval(self, x, y, rx, ry, width=1, ink=None):
        self.line([(x+rx*cos(i*pi/20), y+ry*sin(i*pi/20)) for i in range(41)], width, ink=ink)

    def image(self,bell_pulse=None):
        core = self.mask
        def halo(radius, gain):
            return core.filter(ImageFilter.GaussianBlur(S*radius)).point(lambda n: min(255, n*gain))
        if self.outline:
            # At display resolution two broad halos merge across a small belly.
            # Keep the luminous edge narrow enough to leave keyed water between strokes.
            energy = ImageChops.add(halo(1.15, .48), halo(.48, .90))
        else:
            energy = ImageChops.add(self.fill, ImageChops.add(halo(2.1, 1.7), halo(.63, 1.8)))
        energy = ImageChops.add(energy, core)
        image = ImageOps.colorize(energy, "black", self.ink)
        highlight = "#8293a8" if self.outline else "#b8bed0"
        image = ImageChops.screen(image, ImageOps.colorize(core, "black", highlight))
        for ink,mask in self.accents.items():
            glow = mask.filter(ImageFilter.GaussianBlur(S*1.1))
            image = ImageChops.screen(image,ImageOps.colorize(ImageChops.add(mask,glow),"black",ink))
        image = image.resize((self.w, self.h), Image.Resampling.LANCZOS)
        if bell_pulse is not None:
            radial = Image.new("L",image.size)
            radial.putdata([round((20+92*bell_pulse)*max(0,1-hypot(
                (x/self.w-.50)/.45,(y/self.h-.28)/.32))**1.2)
                for y in range(self.h) for x in range(self.w)])
            bell = ImageChops.multiply(radial,self.fill.resize(image.size,Image.Resampling.LANCZOS))
            image = ImageChops.screen(image,ImageOps.colorize(bell,"black","#ff50dc"))
        # The RGB channels above describe light on black. Unmatte the color so
        # the faint halo contributes a little light instead of painting a dark rim.
        rgba = Image.new("RGBA", image.size)
        pixels = []
        for r,g,b in image.getdata():
            alpha = max(r,g,b)
            if alpha <= 5:
                pixels.append((0,0,0,0))
            else:
                pixels.append((round(r*255/alpha),round(g*255/alpha),round(b*255/alpha),alpha))
        rgba.putdata(pixels)
        return rgba


def portrait(kind, w, h, ink, pose):
    swimming = kind not in ("snail","starfish","jelly","seahorse")
    stroke = 2*pi*pose/6 if swimming else None
    tube = Tubes(w, h, ink, outline=kind not in ("snail","starfish"), stroke=stroke)
    q, o = tube.curve, tube.oval
    swing = 4+5*sin(stroke) if swimming else pose*7
    bell_pulse = None
    if kind == "large":
        q(22,61, 33,45,48,43, 83,28,90,54, 93,59,91,65, 84,70,77,68,
          82,76,93,70, 88,88,63,88, 41,91,22,70, 21,65,22,61, body=True)
        q(24,60, 13,53,5+swing,48, 10+swing,65,7+swing,83, 13,79,24,69)
        q(33,51, 34,43,38,37, 39,45,44,44, 46,35,49,33, 49,41,53,41, width=.8)
        q(58,42, 62,8,77,13, 85,14,86,25)
        o(76,53,3.5,4.3,ink="#b6dcff")
        q(60,62, 48,57,48,65, 51,73,58,74, 55,69,60,62, width=.85)
        tube.line([(79,68),(82,72),(83,68),(86,70),(87,66)], .75)
    elif kind == "x_tail":
        q(29,49, 40,32,56,31, 75,31,90,45, 83,55,71,62, 46,77,29,53, 26,51,29,49, body=True)
        q(38,39, 34,23,24+swing,7, 49,14,61,31)
        q(42,62, 42,76,34+swing,94, 57,82,67,65)
        q(30,48, 19,45,9+swing,37, 16+swing,50,10+swing,65, 20,61,30,53)
        for x in (47,61):
            q(x,35, x-5,46,x+3,63, width=1.25,ink="#7bdfff")
        o(77,44,2.3,2,ink="#fff5cc")
    elif kind == "plume":
        q(26,55, 47,29,69,40, 87,43,93,54, 90,70,68,73, 48,77,27,61, 22,58,26,55, body=True)
        q(26,55, 12,41,7+swing,43, 3+swing,53,8+swing,73, 16,72,27,61)
        for i in range(7):
            x = 34+i*6
            y = 42-4*sin(i*.51)
            q(x,y+4, x-2,y-6,x-8-swing*.35,y-16-8*sin(i*.53),width=.86)
            o(x-8-swing*.35,y-16-8*sin(i*.53),.65,.9,.7,ink="#ffbfda")
            if i%2==0:
                q(x+6,y+4, x+12,58,x+3,70, width=.8)
        for i in range(4):
            q(48+i*6,72, 45+i*6,79,42+i*6,86+i%2*4,width=.8)
        o(81,52,2.3,3.2,ink="#ffe1ee")
    elif kind == "seahorse":
        # Crown, trumpet snout and a curling, prehensile tail.
        q(33,32, 21,23,39,15, 47,10,56,14, 64,18,67,23,
          77,27,91,26, 94,27,91,32, 79,34,63,31, 54,32,52,37,
          79,52,61,70, 46,80,49,85, 52,92,62,85, 62,82,60,81,
          71,80,69,87, 62,99,47,93, 33,87,41,73, 46,64,35,55,
          22,44,33,32, body=True)
        tube.line([(34,17),(33,8),(42,12),(50,5),(54,14)],.8)
        q(30,38, 23,34,12+swing,32, 11+swing,44,32,49,width=.8)
        for x,y in ((36,43),(39,49),(43,55),(47,61)):
            q(x,y, x+7,y+2,x+15,y-1,width=.65,ink="#ffc46c")
        o(54,23,2,1.5,ink="#fff0cf")
    elif kind == "snail":
        q(9,79, 24,77,50,72, 68,74,70,57, 78,48,86,56,
          92,66,81,74, 70,88,43,87, 22,89,9,79,body=True)
        o(40,52,24,27)
        tube.line([(40+19*t*cos(t*2.8*pi),52+22*t*sin(t*2.8*pi))
                   for t in (i/40 for i in range(41))],.75)
        for x,y in ((84+pose*3,25),(71-pose*3,31)):
            q(77,56, 78,45,x,y,width=.85)
            o(x,y,1.5,2,1.4)
    elif kind == "starfish":
        points=[]
        lean=(-1,1,0)[pose]
        for i in range(11):
            a=i*pi/5-pi/2
            r=40 if i%2==0 else 19
            y=51+r*sin(a)
            points.append((50+r*cos(a)+lean*(88-y)*.105,y))
        tube.line(points,1.1,body=True)
        for i in range(5):
            a=i*2*pi/5-pi/2
            y=51+20*sin(a)
            o(50+20*cos(a)+lean*(88-y)*.105,y,1.5,1.5,.7)
    elif kind == "jelly":
        angle=2*pi*pose/8
        bell_pulse=(1-cos(angle))/2
        squeeze=5*bell_pulse
        q(15+squeeze,43, 11+squeeze,13-3*bell_pulse,41,10-3*bell_pulse, 77-squeeze,3-2*bell_pulse,86-squeeze,37,
          87-squeeze,45,82-squeeze,46, 74,39,67,46, 59,39,51,47, 43,40,35,47, 25,41,18+squeeze,46, 15+squeeze,46,15+squeeze,43,body=True)
        for k in range(5):
            x = 25+12*k
            length = (38,46,33,44,37)[k]
            tube.line([(x+(5*sin(t*6+k*.8+angle)-8)*t,45+length*t)
                       for t in (i/24 for i in range(25))], .8,ink="#d268ff" if k%2 else None)
        q(29,37, 32,19,44,31, 52,13,61,30, 67,19,74,35,width=.75)
    elif kind == "minnow":
        # Slender silver body, raised back and a forked tail flexing at the wrist.
        q(27,53, 36,47,46,36, 59,24,73,32, 84,34,93,47,
          89,55,79,60, 65,76,47,66, 36,61,27,60, 25,57,27,53,width=.9)
        q(27,54, 19,50,6+swing,29, 8+swing,45,15+swing,54,
          10+swing,64,6+swing,79, 18,70,27,60,width=.83)
        q(45,37, 48,29,49,16, 56,21,61,30,width=.76)
        q(48,67, 48,75,44,81, 53,76,58,69,width=.68)
        o(77,47,1.6,2.6,width=.75,ink="#eefaff")
    else:
        depth = {"blue_dart":27, "pink_tetra":30, "tetra":33}[kind]
        q(28,48, 56,49-depth,70,51-depth*.72, 83,35,92,51,
          71,54+depth,49,54+depth*.52, 35,59,28,54, 26,50,28,48, body=True)
        q(28,48, 16,44,7+swing,25, 12+swing,50,7+swing,76, 18,68,28,54,width=.85)
        if kind in ("pink_tetra","tetra"):
            q(46,34, 46,23,43,16, 58,21,64,31,width=.82)
        if kind == "blue_dart":
            q(38,54, 46,54,52,51,width=.64)
        else:
            q(60,37, 55,50,62,61,width=.8)
        o(77,45,1.8,2.4,ink="#e6faff")
    return tube.image(bell_pulse)


def lure_light(level):
    # A white pinpoint inside a cool blue halo. Straight alpha all the way to
    # the outer transparent pixels so the lamp can cross another fish.
    image = Image.new("RGBA",(33,33))
    intensity = .12+.88*level/7
    pixels = []
    for y in range(33):
        for x in range(33):
            radius = hypot(x-16,y-16)
            core = exp(-.5*(radius/1.25)**2)
            halo = max(0,1-radius/16)**2
            alpha = min(255,round(intensity*165*halo+(76+190*intensity)*core))
            white = min(1,core*1.6)
            pixels.append((round(78+177*white),round(146+109*white),255,alpha))
    image.putdata(pixels)
    return image


def bubble_frames():
    """Small straight-alpha sprites, supersampled once for the RGB565 display."""
    def tile(size):
        img=Image.new("RGBA",(size*S,size*S))
        pen=ImageDraw.Draw(img)
        center=(size*S-1)/2
        def ellipse(rx,ry,color,width=0,dx=0,dy=0,angles=None):
            x,y=center+dx*S,center+dy*S
            box=(x-rx*S,y-ry*S,x+rx*S,y+ry*S)
            if angles:
                pen.arc(box,*angles,fill=color,width=max(1,round(width*S)))
            elif width:
                pen.ellipse(box,outline=color,width=max(1,round(width*S)))
            else:
                pen.ellipse(box,fill=color)
        return img,ellipse

    def save(img,key):
        size=img.width//S
        img.resize((size,size),Image.Resampling.LANCZOS).save(OUT/f"bubble-{key}.png")

    for index in range(7):
        radius=.75+index*.375
        for pose,aspect in enumerate((.90,1,1.10)):
            img,ellipse=tile(11)
            if radius<1.2:
                ellipse(radius,radius,(196,226,248,174))
            else:
                rx,ry=radius*aspect,radius/aspect
                ellipse(rx,ry,(134,195,229,158),.62)
                ellipse(rx,ry,(208,237,255,208),.72,angles=(168,286))
                ellipse(.48,.40,(249,253,255,246),dx=-rx*.38,dy=-ry*.43)
            save(img,f"rise{index}-{pose}")
    for level in range(3):
        img,ellipse=tile(5)
        ellipse(1.1-.2*level,1.0-.2*level,(194,226,248,150-50*level))
        save(img,f"fade{level}")
    for radius in range(2,5):
        for pose,flat in enumerate((.95,.70,.48)):
            img,ellipse=tile(13)
            ellipse(radius+.3,radius*flat,(188,225,252,225),.78,angles=(180,360))
            ellipse(radius+.3,radius*flat*.65,(160,209,247,92),.60,angles=(0,180))
            save(img,f"cap{radius}-{pose}")
    for pose in range(10):
        t=pose/10
        img,ellipse=tile(29)
        rx=2.4+10*t**.65
        ellipse(rx,max(.75,rx*.17),(162,213,250,round(200*(1-t)**1.4)),.75)
        if pose<6:
            for sign in (-1,1):
                ellipse(.55,.65,(187,227,255,round(160*(1-t))),
                        dx=sign*(1.4+6*t),dy=-1.1-19*t+37*t*t)
        save(img,f"pop{pose}")


def crab(pose):
    t = Tubes(34,19,"#ff466e")
    t.curve(29,58, 32,38,50,40, 68,37,71,58, 58,84,39,73, 31,69,29,58,body=True)
    for sign in (-1,1):
        def mirror(pts):
            return [(50+sign*x,y) for x,y in pts]
        t.line(mirror([(16,53),(27,47),(36,29),(35,19),(29,27),(26,15),(25,33),(31,37)]),.9)
        for k in range(3):
            t.line(mirror([(16,55+k*5),(29+k*4,54+k*7),(33+k*3+pose*3,62+k*8)]),.7)
        t.line(mirror([(7,40),(8,32)]))
        t.oval(50+sign*8,30,1.5,2,1.2)
    return t.image()


def scenery():
    # Only the glass, sand grains and ornaments emit light.
    rng = Random(173)
    scene = Image.new("RGB", (320,240), "black")
    def bed(x):
        return 222 + 1.5*sin(x*.062) + .7*sin(x*.14)
    sand = ImageDraw.Draw(scene)
    for _ in range(560):
        x = rng.randrange(8,313)
        y = min(232,int(bed(x)+1+rng.expovariate(.4)))
        sand.point((x,y), fill=rng.choice(("#603a26","#382221","#94633c")))
    mask = Image.new("L",scene.size)
    ImageDraw.Draw(mask).line([(x,round(bed(x))) for x in range(7,314)],fill=255)
    glow = mask.filter(ImageFilter.GaussianBlur(2)).point(lambda n:min(255,n*3))
    scene = ImageChops.screen(scene,ImageOps.colorize(ImageChops.add(mask,glow),"black","#ffac39"))
    shell = Tubes(24,15,"#da478f")
    shell.curve(8,83, 13,37,49,27, 76,15,92,79, 48,69,8,83)
    for n in (21,39,58,74):
        shell.curve(n,70, n+2,55,n+6,49,width=.7)
    item=shell.image()
    scene.paste(item,(219,int(bed(219))-item.height+3),item)
    frame = ImageDraw.Draw(scene)
    for x,color in enumerate(("#080b10","#263447","#b1c3d4","#576371","#29323c","#1a2532","#50657d")):
        for side in (x,319-x):
            frame.line((side,4,side,233),fill=color)
    for y,color in ((3,"#8a9bad"),(4,"#48505f"),(233,"#647580"),(234,"#243241"),(235,"#121923"),(238,"#080a11")):
        frame.line((2,y,317,y),fill=color)
    for x in (2,317):
        frame.line((x-1,3,x+1,3),fill="#e7e8f0")
    # The keyed BMP encoder reserves nonzero words for opaque pixels.
    scene.putalpha(scene.convert("L").point(lambda v: 255 if v >= 8 else 0))
    return scene


def plant_choices():
    """Render picker cards through the Lua functions used by the live tank."""
    lua = LuaRuntime()
    root = OUT.parent
    plant = lua.execute((root/"neon.lua").read_text(encoding="utf-8-sig")).plant
    leaves = lua.execute((root/"plants.lua").read_text(encoding="utf-8-sig"))
    sheet = Image.new("RGB", (64*4,48), "black")
    for i,(kind,height) in enumerate((("kelp",68),("pennywort",29),("feather",40),("coral",30))):
        frame = Image.new("RGBA",(64,height+8))
        pen = ImageDraw.Draw(frame)
        def line(canvas, coords, count, style):
            points = [coords[j] for j in range(1,2*count+1)]
            color = style.color
            pen.line(points, fill=(color>>16,(color>>8)&255,color&255), width=style.width)
        lua.globals().lv_canvas_draw_line = line
        plant(0,lua.table_from(dict(x=32,kind=kind,height=height)),height+3,-2,leaves)
        icon = frame.crop(frame.getbbox())
        scale = min(56/icon.width,40/icon.height)
        icon = icon.resize((round(icon.width*scale),round(icon.height*scale)),Image.Resampling.LANCZOS)
        sheet.paste(icon,(64*i+(64-icon.width)//2,(48-icon.height)//2),icon)
    sheet.save(OUT/"plants.png",optimize=True)


class BuddyTubes(Tubes):
    """Bend the upper body around the planted feet before rasterizing its outline."""
    def __init__(self, ink, pose):
        super().__init__(40, 40, ink, outline=True)
        self.lean, self.squash = [(0,0),(5,3),(-3,1),(-12,17),(13,8),(-3,-3)][pose]

    def line(self, points, width=1, body=False, ink=None):
        shaped = []
        for x,y in points:
            height = (95-y)/95
            shaped.append((x+self.lean*height, y+self.squash*height))
        super().line(shaped,width,body,ink)


def buddy_portrait(kind, pose):
    gold, pink = "#ffdc26", "#ff80ad"
    white, blue = "#fff7df", "#69caff"
    p = BuddyTubes(gold if kind == "spongebob" else pink, pose)
    stride = [0,13,-13,7,-14,3][pose]
    if kind == "spongebob":
        # Scallops and a handful of pores keep the sponge readable at native size.
        p.curve(21,13, 23,3,32,9, 37,13,43,8, 49,3,56,8, 62,12,68,8,
                80,4,79,15, 76,22,80,27, 84,31,79,37, 76,42,80,47,
                83,55,77,60, 50,65,21,58, 16,54,20,47, 24,42,19,36,
                15,31,20,26, 24,21,21,13, width=1.25)
        for x,y,r in [(27,20,3),(26,47,3.3),(73,15,2.4),(71,52,3.1)]:
            p.oval(x,y,r,r*.82,.66,"#e5ac31")
        for x in (45,60):
            p.oval(x,28,7.8,10.5,1,white)
            p.oval(x+1.6,28,2.4,3.5,.92,blue)
            p.line([(x-2,17),(x-4,12)],.75,white)
        p.curve(57,39,70,33,63,41,width=.85)
        p.curve(32,41,47,57,68,42,width=.95,ink="#ffc55a")
        p.line([(46,48),(46,54),(51,55),(52,49),(53,55),(58,54),(58,48)],.73,ink=white)
        p.line([(20,59),(21,69),(77,70),(78,60)],1,ink=white)
        p.line([(35,61),(40,67),(47,61),(54,68),(61,61)],.7,ink=white)
        p.line([(49,63),(46,69),(50,74),(53,69),(49,63)],1,ink="#ff6248")
        p.line([(21,69),(23,77),(75,77),(77,70)],1.2,ink="#e99c4d")
        for x,shift in [(35,stride),(63,-stride)]:
            lift = 7 if shift<0 and pose in (1,2) else 0
            p.line([(x,78),(x+max(2,shift*.7),84-lift/2),(x+shift,89-lift)],1)
            p.line([(x+shift,87-lift),(x+shift,94-lift)],1.2,ink=white)
            p.line([(x+shift-2,95-lift),(x+shift+8,95-lift),(x+shift+9,93-lift)],1.5,ink="#9caee2")
        p.curve(19,61,15,65,12,72,9,75,8,72,width=.9)
        # Leave the forearm to the renderer so the hand follows the rotating pole.
        p.line([(79,60),(84,56)],1)
    else:
        # One continuous pink contour ties the crown, raised arms and belly together.
        p.curve(21,66,24,57,19,52,8,45,5,35,4,31,10,34,
                24,40,31,40,34,24,48,7,54,0,56,11,58,26,65,40,
                74,42,86,34,96,28,89,41,86,48,77,53,75,58,79,66,width=1.3)
        for x,y in [(46,36),(56,35)]:
            p.oval(x,y,4.6,8, .91,white)
            p.line([(x+1,y),(x+1,y+3)],.85,ink="#8fbaff")
        p.line([(40,25),(46,24)],.84)
        p.line([(53,22),(58,23)],.84)
        p.curve(39,47,51,56,66,45,59,60,48,54,width=.9)
        p.curve(48,61,51,64,54,61,width=.67)
        p.curve(21,66,50,73,79,66,85,73,79,82,67,86,61,82,
                51,77,39,84,28,87,20,81,18,75,21,66,width=1.25,ink="#a1f052")
        for x,y in [(30,74),(66,76)]:
            p.line([(x-5,y),(x-1,y-1),(x,y-4),(x+2,y-1),(x+5,y),(x+2,y+2),(x,y+5),(x-1,y+2),(x-5,y)],.7,ink="#da76fc")
        for x,shift in [(33,stride),(67,-stride)]:
            lift = 6 if shift<0 and pose in (1,2) else 0
            p.curve(x-6,84,x-5,93-lift,x+shift,95-lift,x+shift+4,96-lift,x+6,85,width=1.1)
    return p.image()


def build_buddies():
    sheet = Image.new("RGBA",(128,48))
    for i,name in enumerate(("spongebob","patrick")):
        for pose in range(6):
            art = buddy_portrait(name,pose)
            art.save(OUT/f"{name}-r{pose}.png")
            ImageOps.mirror(art).save(OUT/f"{name}-l{pose}.png")
            if pose == 0:
                sheet.alpha_composite(art,(i*64+12,4))
    sheet.save(OUT/"buddies.png")
    net = Tubes(25,19,"#53f1f5",outline=True)
    net.oval(50,29,44,19,1.1)
    net.curve(6,29,12,88,48,91,81,93,94,29,width=.8,ink="#53bebf")
    for x in (30,50,70):
        net.curve(x,47,x+6,72,50+(x-50)*.46,88,width=.52,ink="#4ca3ba")
    net.curve(17,62,52,78,84,59,width=.55,ink="#55bdc6")
    mesh=ImageOps.flip(net.image())
    mesh.save(OUT/"jelly-net.png")
    tile=Image.new("RGBA",(29,29))
    tile.alpha_composite(mesh,(2,5))
    for tilt in (-2,-1,1,2):
        tile.rotate(tilt*23,Image.Resampling.BICUBIC).save(OUT/f"jelly-net-{tilt}.png")
    for i in range(4):
        bell=portrait("jelly",29,43,"#f660ff",2*i)
        bell.resize((15,21),Image.Resampling.LANCZOS).save(OUT/f"buddy-jelly{i}.png")


def build_creatures(kinds, sheet_name):
    choices = Image.new("RGBA", (len(kinds)*80,48))
    for index,(kind,w,h,ink) in enumerate(kinds):
        poses=6 if kinds is KINDS and kind!="jelly" else {"jelly":8,"starfish":3}.get(kind,2)
        for pose in range(poses):
            image = portrait(kind,w,h,ink,pose)
            for side,art in (("r",image),("l",ImageOps.mirror(image))):
                art.save(OUT/f"{kind}-{side}{pose}.png")
                if poses==6 and pose==0:
                    for bank,ratio in enumerate((.78,.50),1):
                        art.resize((int(w*ratio+.5),h),Image.Resampling.LANCZOS).save(
                            OUT/f"{kind}-{side}-bank{bank}.png")
                if kind=="snail":
                    # Precompute curved-corner and wall poses for the native keyed blitter.
                    tile=Image.new("RGBA",(36,36))
                    tile.paste(art,((36-w)//2,(36-h)//2))
                    for tilt in (-2,-1,1,2):
                        rotated=tile.rotate(-45*tilt,Image.Resampling.BICUBIC)
                        rotated.save(OUT/f"snail-{side}{pose}-t{tilt}.png")
            if pose==0:
                icon = image.copy()
                if kind=="large":
                    icon.alpha_composite(lure_light(6),(round(.86*(w-1))-16,round(.26*(h-1))-16))
                elif kind=="jelly":
                    icon=portrait(kind,w,h,ink,4)
                icon.thumbnail((76,46), Image.Resampling.LANCZOS)
                choices.paste(icon,(index*80+(80-icon.width)//2,(48-icon.height)//2))
                if kinds is KINDS and kind!="jelly":
                    # Draw a front view at its final width so the side markings
                    # don't collapse into a solid stripe during a turn.
                    edge=Tubes(max(10,w//4),h,ink,outline=True)
                    _,top,_,bottom=image.getbbox()
                    cy=(top+bottom)*50/h
                    edge.oval(50,cy,34,(bottom-top)*37/h,width=.8)
                    edge.line([(22,cy),(5,cy+8),(20,cy+4)],.65)
                    edge.line([(78,cy),(95,cy+8),(80,cy+4)],.65)
                    if kind=="large":
                        edge.curve(50,cy-18,30,12,45,11,56,9,50,16,width=.8)
                    edge.image().save(OUT/f"{kind}-edge.png")
    choices.save(OUT/sheet_name)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    build_creatures(KINDS, "choices.png")
    build_creatures(REEF_LIFE, "reef-life.png")
    for level in range(8):
        lure_light(level).save(OUT/f"lure{level}.png")
    build_buddies()
    bubble_frames()
    plant_choices()
    bmp565(OUT/"glass.bmp",scenery())
    for pose in range(2):
        crab(pose).save(OUT/f"crab{pose}.png")
