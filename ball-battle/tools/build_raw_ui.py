"""Build opaque little-endian RGB565 UI assets for the device canvas.

PNG sources remain authoritative. Alpha is composited onto the game's background
before quantization; no image decoder or file-backed image cache is used at runtime.
"""
from pathlib import Path
import json
import re
import zlib
from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "代码" / "assets"
BACKGROUND = (0x0C, 0x14, 0x20, 255)


def pixels565(image):
    rgba = image.convert("RGBA")
    opaque = Image.new("RGBA", rgba.size, BACKGROUND)
    opaque.alpha_composite(rgba)
    data = bytearray()
    for r, g, b, _ in opaque.getdata():
        packed = ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)
        data.extend((packed & 255, packed >> 8))
    return bytes(data)


def build():
    target = ROOT / "raw"
    target.mkdir(parents=True, exist_ok=True)
    index = ["-- Generated: width, height, raw CRC32, compressed bytes, full offset, optional combat offset.\nreturn {\n"]
    packs = {locale + suffix: bytearray() for locale in ("zh", "en", "tw", "ja") for suffix in ("", "-combat")}
    count = total = compressed = 0
    for source in sorted(ROOT.rglob("*.png")):
        if target in source.parents:
            continue
        relative = source.relative_to(ROOT).with_suffix("")
        with Image.open(source) as image:
            data = pixels565(image)
            width, height = image.size
        packed = zlib.compress(data, 9)
        locale = relative.parts[0] if len(relative.parts) > 1 else "zh"
        offset = len(packs[locale])
        packs[locale].extend(packed)
        combat_offset = ""
        if not re.fullmatch(r"(?:guide|card)\d+", relative.name):
            combat = packs[locale + "-combat"]
            combat_offset = f",{len(combat)}"
            combat.extend(packed)
        key = json.dumps(relative.as_posix(), ensure_ascii=False)
        index.append(f'  [{key}]={{{width},{height},"{zlib.crc32(data):08x}",{len(packed)},{offset}{combat_offset}}},\n')
        count += 1
        total += len(data)
        compressed += len(packed)
    index.append("}, {\n")
    for locale, data in packs.items():
        (target / f"{locale}.pack").write_bytes(data)
        index.append(f'  ["{locale}"]={len(data)},\n')
    index.append("}\n")
    (target / "index.lua").write_text("".join(index), encoding="utf8")
    # Remove only the raw files produced by the earlier version of this builder.
    checked_target = target.resolve()
    assert checked_target == ROOT.resolve() / "raw"
    for old in target.rglob("*.rgb"):
        assert old.resolve().is_relative_to(checked_target)
        old.unlink()
    print(f"Generated {count} RGB565 assets, {compressed} compressed bytes ({total} raw)")
    print("Language packs:", {locale: len(data) for locale, data in packs.items()})


if __name__ == "__main__":
    build()
