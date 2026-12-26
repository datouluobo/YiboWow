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
STATS_GRADIENT = (0.80, 0.53)
ROUNDED_RADIUS = 2  # texture px == slice margin == Style.deep.barRadius  # Docs/03 statistic bars: alpha left -> right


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


FILL_GRADIENT = (0.80, 1.0)  # v2 mock bars: same hue, darker left -> full right


def fill_gradient_pixel(width, height):
    gloss = highlight_pixel(height)
    left, right = FILL_GRADIENT

    def pixel(x, y):
        k = left + (right - left) * (x + 0.5) / width
        value = round(gloss(x, y)[0] * k)
        return value, value, value, 255
    return pixel


SAMPLES = 4  # supersampling per axis for anti-aliased shapes


def coverage(size, inside):
    """Anti-aliased alpha (0..255) of pixel (x, y) for inside(u, v), u/v in 0..size."""
    def alpha(x, y):
        hits = 0
        for sy in range(SAMPLES):
            for sx in range(SAMPLES):
                if inside(x + (sx + 0.5) / SAMPLES, y + (sy + 0.5) / SAMPLES):
                    hits += 1
        return round(255 * hits / (SAMPLES * SAMPLES))
    return alpha


def dot_pixel(size):
    """Docs/03 signature dot: solid disc (core 6 of 8 units) with a soft glow ring."""
    centre, core = size / 2, size * 0.375

    def pixel(x, y):
        d = ((x + 0.5 - centre) ** 2 + (y + 0.5 - centre) ** 2) ** 0.5
        if d <= core - 0.5:
            a = 1.0
        elif d <= core + 0.5:
            a = core + 0.5 - d + (d - core + 0.5) * 0.35
        else:
            a = 0.35 * max(0.0, 1 - (d - core) / (centre - core)) ** 2
        return 255, 255, 255, round(255 * max(0.0, min(1.0, a)))
    return pixel


def check_pixel(size):
    """Check mark as a thick polyline (two strokes), white on transparent."""
    points = [(0.18, 0.52), (0.42, 0.76), (0.84, 0.28)]
    width = 0.11

    def segment_distance(px, py, ax, ay, bx, by):
        dx, dy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
        return ((px - ax - t * dx) ** 2 + (py - ay - t * dy) ** 2) ** 0.5

    def inside(u, v):
        px, py = u / size, v / size
        return min(segment_distance(px, py, *points[i], *points[i + 1]) for i in range(2)) <= width / 2

    alpha = coverage(size, inside)
    return lambda x, y: (255, 255, 255, alpha(x, y))


def corner_pixel(size, corner):
    """Rounded-corner mask: opaque inside the quarter circle whose centre is the
    inner corner of the square, transparent in the cut-off corner."""
    cx = size if "L" in corner else 0
    cy = size if "T" in corner else 0
    alpha = coverage(size, lambda u, v: (u - cx) ** 2 + (v - cy) ** 2 <= size * size)

    def pixel(x, y):
        a = alpha(x, y)  # shape in both RGB and alpha, whichever the mask samples
        return a, a, a, a
    return pixel


def rounded_pixel(size, radius):
    """Rounded-rectangle mask for 9-slice use (SetTextureSliceMargins = radius):
    opaque inside, transparent outside the rounded corners. One mask instead of
    four keeps a texture under the client limit of 3 masks."""
    def inside(u, v):
        cx = min(max(u, radius), size - radius)
        cy = min(max(v, radius), size - radius)
        return (u - cx) ** 2 + (v - cy) ** 2 <= radius * radius
    alpha = coverage(size, inside)

    def pixel(x, y):
        a = alpha(x, y)
        return a, a, a, a
    return pixel


def gradient_pixel(width):
    """Horizontal alpha mask for the statistic-bar gradient (masks multiply alpha)."""
    left, right = STATS_GRADIENT

    def pixel(x, _):
        a = round(255 * (left + (right - left) * (x + 0.5) / width))
        return a, a, a, a
    return pixel


def icon_pixel(size):
    """Retired placeholder icon (dark tile + three bars + dot), no longer written by main().

    Since 2026-12-26 the addon icon (YiboUIIcon*.tga/png, YiboUILogo) comes from the external
    logo pipeline: Docs/Design/YiboUI-Logo/export-final.cjs. Kept only for reference."""
    accent = (0x3D, 0xD6, 0xA3)
    bg = (0x12, 0x16, 0x19)
    pad, r = size * 0.06, size * 0.18

    def rounded(u, v, x0, y0, x1, y1, rad):
        cx = min(max(u, x0 + rad), x1 - rad)
        cy = min(max(v, y0 + rad), y1 - rad)
        return (u - cx) ** 2 + (v - cy) ** 2 <= rad * rad and x0 <= u <= x1 and y0 <= v <= y1

    bars = [(0.30, 0.86), (0.48, 0.66), (0.66, 0.78)]  # (top fraction, length fraction)
    bh = size * 0.11

    def sample(u, v):
        if not rounded(u, v, pad, pad, size - pad, size - pad, r):
            return None
        for top, length in bars:
            y0 = size * top
            x0, x1 = size * 0.20, size * 0.20 + (size * 0.62) * length
            if rounded(u, v, x0, y0, x1, y0 + bh, bh / 2):
                k = 0.80 + 0.20 * (u - x0) / max(1.0, x1 - x0)
                return tuple(c * k for c in accent)
        if (u - size * 0.26) ** 2 + (v - size * 0.17) ** 2 <= (size * 0.055) ** 2:
            return accent
        return bg

    def pixel(x, y):
        acc = [0.0, 0.0, 0.0, 0.0]
        for sy in range(SAMPLES):
            for sx in range(SAMPLES):
                c = sample(x + (sx + 0.5) / SAMPLES, y + (sy + 0.5) / SAMPLES)
                if c:
                    acc[0] += c[0]; acc[1] += c[1]; acc[2] += c[2]; acc[3] += 1
        n = SAMPLES * SAMPLES
        if acc[3] == 0:
            return 0, 0, 0, 0
        return (round(acc[0] / acc[3]), round(acc[1] / acc[3]), round(acc[2] / acc[3]), round(255 * acc[3] / n))
    return pixel


def main():
    os.makedirs(MEDIA, exist_ok=True)
    write_tga(os.path.join(MEDIA, "YiboBarGloss.tga"), 256, 32, highlight_pixel(32))
    write_tga(os.path.join(MEDIA, "YiboBarGradient.tga"), 256, 32, fill_gradient_pixel(256, 32))
    write_tga(os.path.join(MEDIA, "YiboBarFlat.tga"), 256, 32, lambda x, y: (255, 255, 255, 255))
    write_tga(os.path.join(MEDIA, "YiboBorder1px.tga"), 8, 8, lambda x, y: (255, 255, 255, 255))
    # Deep skins (overlay adapters)
    write_tga(os.path.join(MEDIA, "YiboDot.tga"), 32, 32, dot_pixel(32))
    write_tga(os.path.join(MEDIA, "YiboCheck.tga"), 32, 32, check_pixel(32))
    write_tga(os.path.join(MEDIA, "YiboMaskGradient.tga"), 256, 16, gradient_pixel(256))
    write_tga(os.path.join(MEDIA, "YiboMaskRounded.tga"), 8, 8, rounded_pixel(8, ROUNDED_RADIUS))
    # Addon icon is NOT generated here any more: run Docs/Design/YiboUI-Logo/export-final.cjs.
    print("written to", MEDIA)


if __name__ == "__main__":
    main()
