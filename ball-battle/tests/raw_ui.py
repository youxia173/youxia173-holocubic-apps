"""Verify generated RGB565 pixels and bounded UI caching without a device."""
from pathlib import Path
import zlib
from PIL import Image
from lupa.lua54 import LuaRuntime

root = Path(__file__).resolve().parents[1] / "代码"
assets = root / "assets"
lua = LuaRuntime(encoding=None)
index, pack_sizes = lua.execute((assets / "raw/index.lua").read_bytes())
packs = {name + suffix: (assets / "raw" / (name + suffix + ".pack")).read_bytes()
         for name in ("zh", "en", "tw", "ja") for suffix in ("", "-combat")}
for name, data in packs.items():
    assert len(data) == pack_sizes[name.encode()]
count = 0
for source in sorted(assets.rglob("*.png")):
    relative = source.relative_to(assets)
    entry = index[relative.with_suffix("").as_posix().encode()]
    pack_name = relative.parts[0] if len(relative.parts) > 1 else "zh"
    packed = packs[pack_name][entry[5]:entry[5] + entry[4]]
    if entry[6] is not None:
        assert packed == packs[pack_name + "-combat"][entry[6]:entry[6] + entry[4]]
    data = zlib.decompress(packed)
    assert f"{zlib.crc32(data):08x}".encode() == entry[3]
    with Image.open(source) as im:
        rgba = im.convert("RGBA")
        bg = Image.new("RGBA", rgba.size, (12, 20, 32, 255))
        image = Image.alpha_composite(bg, rgba)
        assert len(data) == image.width * image.height * 2, relative
        for i in range(0, image.width * image.height, 97):
            r, g, b, _ = image.getpixel((i % image.width, i // image.width))
            pixel = int.from_bytes(data[2*i:2*i+2], "little")
            assert (pixel >> 11, (pixel >> 5) & 63, pixel & 31) == (r // 8, g // 4, b // 8), relative
    count += 1

lua.globals().readAsset = lambda path: (root / path.decode().split("/ball_battle/")[1]).read_bytes()
lua.globals().inflateAsset = zlib.decompress
lua.globals().crcAsset = zlib.crc32
lua.execute(b'''
reads=0;blits=0
zlib={inflate=inflateAsset,crc32=crcAsset}
resources={
 load=function(path) return load(readAsset(path),'@'..path) end,
 read=function(path,limit)
  reads=reads+1
  local data=readAsset(path)
  assert(#data<=limit)
  return data
 end
}
function lv_canvas_blit_rgb565(canvas,x,y,w,h,data,options)
 assert(canvas==2 and #data==w*h*2 and options.byte_order=='little')
 blits=blits+1
 return true
end
''')
for locale in ("", "en/", "tw/", "ja/"):
    initial_reads = lua.globals().reads
    manager = lua.execute((root / "raw_ui.lua").read_bytes(),
                          b"/sd/apps/ball_battle/", lua.globals().resources,
                          2, ("S:/apps/ball_battle/assets/" + locale).encode())
    assert lua.globals().reads == initial_reads + 1
    lua.globals().draw = manager[b"draw"]
    lua.globals().manager = manager
    lua.execute(b'''
    local initial=reads
    assert(manager.stats().browse_bytes==0 and manager.stats().combat_bytes>0)
    draw(0,0,'menu_arena');draw(0,0,'menu_arena')
    assert(reads==initial and manager.stats().hits==1)
    for i=1,77 do
      draw(0,0,'guide'..i)
      assert(manager.stats().bytes<=320*1024)
      assert(reads==initial+1,'browse pack must be read exactly once')
    end
    assert(manager.stats().evictions>0)
    for i=1,77 do
      draw(13,58,'card'..i);draw(0,210,'name'..i)
      assert(manager.stats().bytes<=320*1024)
    end
    assert(reads==initial+1,'UI rendering must not reread files')
    assert(manager.stats().packed_bytes>0)
    manager.releaseBrowse()
    assert(manager.stats().browse_bytes==0 and manager.stats().combat_bytes>0)
    for i=1,77 do draw(0,210,'name'..i) end
    draw(0,0,'p1win');draw(0,0,'next')
    assert(reads==initial+1,'combat UI must not reload after releaseBrowse')
    manager.clear();assert(manager.stats().bytes==0 and manager.stats().entries==0 and manager.stats().packed_bytes==0)
    local original=resources.read
    resources.read=function()return 'short' end
    assert(not pcall(draw,0,0,'p1win'))
    assert(manager.stats().bytes==0)
    resources.read=original
    draw(0,0,'p1win')
    assert(manager.stats().entries==1)
    manager.clear()
    local crc32=zlib.crc32
    zlib.crc32=function()return 0 end
    assert(not pcall(draw,0,0,'p1win'))
    assert(manager.stats().bytes==0)
    zlib.crc32=crc32
    ''')
assert not list((assets/'raw').rglob('*.rgb'))
print(f"PASS: {count} packed RGB565 assets, pixels/alpha/lengths/CRC, one read per locale, UI draws with zero I/O, bounded caches and short-read rejection")
