"""Export the approved pause treatment as a single LDB texture."""

import argparse
from pathlib import Path
import struct


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addon", choices=("YiboAutoOpen", "YiboNPCInteract"))
    addon = parser.parse_args().addon
    media = Path(__file__).resolve().parents[1] / addon / "Media"
    source = (media / f"{addon}Icon.tga").read_bytes()
    header = struct.unpack("<BBBHHBHHHHBB", source[:18])
    if header != (0, 0, 2, 0, 0, 0, 0, 0, 64, 64, 32, 8):
        raise ValueError("Expected a 64px, uncompressed, bottom-origin RGBA TGA")

    size = 64
    pixels = bytearray(source[18 : 18 + size * size * 4])
    for offset in range(0, len(pixels), 4):
        blue, green, red = pixels[offset : offset + 3]
        gray = 0.299 * red + 0.587 * green + 0.114 * blue
        pixels[offset : offset + 3] = bytes(round(0.68 * value + 0.32 * gray) for value in (blue, green, red))

    # Leave room for host clipping. Four texels separate the strokes so they
    # are still distinct when an external bar renders the texture at 16px.
    def rectangle(x, y, width, height, rgba):
        red, green, blue, alpha = rgba
        scanline = bytes((blue, green, red, alpha)) * width
        for row in range(y, y + height):
            offset = ((size - 1 - row) * size + x) * 4
            pixels[offset : offset + len(scanline)] = scanline

    rectangle(36, 36, 24, 24, (17, 19, 22, 255))
    rectangle(40, 40, 6, 16, (230, 245, 247, 255))
    rectangle(50, 40, 6, 16, (230, 245, 247, 255))
    (media / f"{addon}BrokerPaused.tga").write_bytes(source[:18] + pixels + source[18 + len(pixels) :])


if __name__ == "__main__":
    main()
