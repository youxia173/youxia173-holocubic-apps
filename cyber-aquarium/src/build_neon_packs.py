"""Build independently inflatable, black-keyed device poses from the transparent artwork."""
from pathlib import Path
import struct
import zlib

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "代码/neon"


def visible_runs(pixels):
    """Store horizontal RGB565 spans. Black pixels leave the tank underneath visible."""
    runs = bytearray()
    for y, row in enumerate(pixels):
        edges = np.flatnonzero(np.diff(np.r_[False, row != 0, False]))
        for x, end in zip(edges[::2], edges[1::2]):
            runs.extend((x, y, end-x))
            runs.extend(row[x:end].tobytes())
    return runs


def write_pack(name, poses, spans=False, run_indices=()):
    offsets = [0]
    chunks = []
    for index,image in enumerate(poses):
        rgba = np.asarray(image.convert("RGBA"), dtype=np.uint16)
        rgb = (rgba[:, :, :3] * rgba[:, :, 3:] + 127) // 255
        r, g, b = rgb.transpose(2, 0, 1)
        pixels = ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)
        pixels = pixels.astype("<u2")
        chunk = zlib.compress(visible_runs(pixels) if spans or index in run_indices else pixels.tobytes(), 6)
        chunks.append(chunk)
        offsets.append(offsets[-1] + len(chunk))
    header = len(offsets) * 4
    table = b"".join(struct.pack("<I", header + offset) for offset in offsets)
    (ROOT / (name + ".pack")).write_bytes(table + b"".join(chunks))


def main():
    previews = {"buddies", "choices", "reef-life", "plants"}
    sprites = [p for p in sorted(ROOT.glob("*.png")) if p.stem not in previews]
    floor_poses={i for i,p in enumerate(sprites) if p.stem.startswith(("crab","starfish-","snail-"))}
    write_pack("sprites", (Image.open(p) for p in sprites), run_indices=floor_poses)
    index = []
    for i, p in enumerate(sprites, 1):
        with Image.open(p) as im:
            index.append(f'  ["{p.stem}"]={{{i},{im.width},{im.height}}},')
    (ROOT / "sprite-index.lua").write_text("return {\n" + "\n".join(index) + "\n}\n", encoding="utf8")
    for name in ("spongebob", "patrick"):
        frames = []
        for side in ("l", "r"):
            pages = sorted((ROOT / "buddy-frames").glob(f"{name}-{side}[0-9]*.png"),
                           key=lambda p: int(p.stem.split("-")[1][1:]))
            for p in pages:
                with Image.open(p) as page:
                    h = page.height // 6
                    frames.extend(page.crop((0, j*h, page.width, (j+1)*h)) for j in range(6))
        write_pack(name, frames, spans=True)


if __name__ == "__main__":
    main()
