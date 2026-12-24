"""Regenerate the two analytic coverage masks for the native vertical bars."""
from math import hypot
from pathlib import Path
from struct import pack

width, height = 128, 512
for side in ('Left', 'Right', 'Shield'):
    header = pack('<BBB5x4xHHBB', 0, 0, 2, width, height, 32, 8)
    data = bytearray(header)
    for y in range(height):
        for x in range(width):
            u = x + .5 if side != 'Right' else width - x - .5
            distance = abs(hypot(404 - u, y + .5 - height / 2) - 390)
            alpha = round(255 * min(1, max(0, (4.5 if side == 'Shield' else 12.5) - distance)))
            data.extend((255, 255, 255, alpha))
    path = Path(__file__).resolve()
    path.with_name(side + '.tga').write_bytes(data)
    if side != 'Shield':
        (path.parents[2] / 'YiboUI' / 'Media' / (side + '.tga')).write_bytes(data)
