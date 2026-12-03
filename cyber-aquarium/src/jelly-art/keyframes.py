"""Render original hollow neon artwork on black for the Wan first/last-frame workflow."""
from pathlib import Path
import pymupdf as fitz
from PIL import Image, ImageChops, ImageFilter

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1] / "归档" / "捕水母AI原画"
NET = """
<g stroke-linecap="round" stroke-linejoin="round" fill="none">
<path d="M-7 -1.4L82 -1 82 1 -7 1.6Z" stroke="#e8ad54" stroke-width="1.5"/>
<path d="M9 -2v4m19-4v4m22-4v4m20-4v4" stroke="#f7d17a" stroke-width="1.6"/>
<path d="M80 -2l2 4m1-4 2 4" stroke="#fff0b4" stroke-width="2.4"/>
<path d="M84 0Q85 -10 104 -25Q110 -32 116 -32Q130 -26 137 -2" stroke="#5de5df" stroke-width="2"/>
<path d="M88 -8l11 3 12-11 15-9m-31 7 13 5 16 7 9-5m-27-15 11 5 10 4m-23-8 4-8m8 26 10-11m-31 12 10-10 9-14" stroke="#55c1d5" stroke-width="1.65"/>
<ellipse cx="110" cy="0" rx="26" ry="7" stroke="#8cffff" stroke-width="2.7"/>
</g>"""

def frame(name, strike):
    svg = (HERE / (name+".svg")).read_text("utf8")
    body = svg[svg.index("<g "):svg.rindex("</svg>")]
    sponge = name=="spongebob"
    x,y=(161,142) if sponge else (156,140)
    hand = "#ffdf50" if sponge else "#ffa5c5"
    angle = -9 if strike else -43
    lean = 7 if strike else -2
    scene = f'<svg xmlns="http://www.w3.org/2000/svg" width="320" height="224"><g transform="rotate({lean} 107 203)">{body}<g transform="translate({x} {y}) rotate({angle})">{NET}<path fill="#08070b" stroke="{hand}" stroke-width="2.2" stroke-linejoin="round" d="M-5 2q-2-5 1-7 2-1 3 2 3-4 5-1l1 5q0 4-5 4Z"/></g></g></svg>'
    with fitz.open(stream=scene.encode(),filetype="svg") as doc:
        pix=doc[0].get_pixmap(matrix=fitz.Matrix(4,4),alpha=True)
    rgba=Image.frombytes("RGBa",(pix.width,pix.height),pix.samples).convert("RGBA")
    black=Image.new("RGB",rgba.size)
    black.paste(rgba,mask=rgba.getchannel("A"))
    core=black.resize((640,448),Image.Resampling.LANCZOS)
    return ImageChops.screen(core,core.filter(ImageFilter.GaussianBlur(2.4)).point(lambda x:round(.9*x)))

if __name__=="__main__":
    for name in ("spongebob","patrick"):
        folder=OUT/name
        folder.mkdir(parents=True,exist_ok=True)
        for phase in ("ready","strike"):
            frame(name,phase=="strike").save(folder/(phase+".png"))
