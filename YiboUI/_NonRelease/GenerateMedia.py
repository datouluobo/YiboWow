"""Generate YiboUI statusbar / border textures (Docs/03 "条").

Run from the repository root:  python YiboUI/_NonRelease/GenerateMedia.py

Statusbar textures are white so the consuming addon can tint them with its
own bar colour (class colour, power colour ...). The "highlight" bar keeps the
fill flat and adds the Docs/03 top highlight as a luminance lift: the top edge
is full white, fading over the top 55% to the base value, i.e. the lower part
of the bar is drawn 18% darker than the top. Tinting multiplies, so this is the
closest a single white texture gets to "white 18% -> 0 over the fill".

Output: uncompressed 32-bit TGA, top-left origin, power-of-two size.
"""
import os
import struct

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "Media")

HIGHLIGHT = 0.18      # Docs/03: white 18% -> 0
HIGHLIGHT_SPAN = 0.55  # over the top ~55% of the bar


def write_tga(path, width, height, pixel):
    """pixel(x, y) -> (r, g, b, a) in 0..255, y = 0 is the top row."""
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    rows = bytearray()
    for y in range(height):
        for x in range(width):
            r, g, b, a = pixel(x, y)
            rows += bytes((b, g, r, a))
    with open(path, "wb") as handle:
        handle.write(header)
        handle.write(rows)


def smooth(t):
    return t * t * (3 - 2 * t)


def highlight_pixel(height):
    base = 1.0 - HIGHLIGHT

    def pixel(_, y):
        t = (y + 0.5) / height             # 0 at the top, 1 at the bottom
        lift = 0.0
        if t < HIGHLIGHT_SPAN:
            lift = HIGHLIGHT * smooth(1.0 - t / HIGHLIGHT_SPAN)
        value = round(255 * min(1.0, base + lift))
        return value, value, value, 255
    return pixel


def main():
    os.makedirs(MEDIA, exist_ok=True)
    write_tga(os.path.join(MEDIA, "YiboBarGloss.tga"), 256, 32, highlight_pixel(32))
    write_tga(os.path.join(MEDIA, "YiboBarFlat.tga"), 256, 32, lambda x, y: (255, 255, 255, 255))
    write_tga(os.path.join(MEDIA, "YiboBorder1px.tga"), 8, 8, lambda x, y: (255, 255, 255, 255))
    print("written to", MEDIA)


if __name__ == "__main__":
    main()
