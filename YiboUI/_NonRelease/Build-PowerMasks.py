"""Generate two small alpha masks for interpolated status bars."""
from pathlib import Path
import math
import struct

out = Path(__file__).resolve().parents[1] / "Media"
size = 64
for shape in ("Pearl", "Diamond"):
    data = bytearray(struct.pack("<BBB9xHHBB", 0, 0, 2, size, size, 32, 8))
    for y in range(size):
        for x in range(size):
            dx, dy = abs(x - 31.5), abs(y - 31.5)
            d = math.hypot(dx, dy) if shape == "Pearl" else dx + dy
            alpha = round(255 * max(0, min(1, 31.5 - d)))
            data.extend((255, 255, 255, alpha))
    (out / (shape + ".tga")).write_bytes(data)
