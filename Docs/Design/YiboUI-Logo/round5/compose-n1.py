# YiboUI 第 5 轮（2026-12-26）：P 画笔再出几个，允许主体压到 / 超出六边形，处理好交界。
# 主体：round4/subj-P.png（原 P）、round5/subj-N.png（单支大画笔 + 笔触）、round5/subj-V.png（竖构图：面板 + 竖笔）
# 合成：系列环 ../../YiboRoster-Logo/round2/ring-only.png 固定居中；环内铺深色六边形底；
#   破框交界：主体下方加一层深藏青描边 + 柔和投影（只在压到环上时看得见），让主体“浮”在环上而不是贴图感；
#   穿插（weave）：主体的一部分在环下（被环挡住），一部分在环上，形成穿过外框的立体感。
# 最终把整张图按“环中心不动”的方式对称裁切，使所有像素进 1024 且四边留透明。
# 第 5 轮追加（18:52）：用户选 N1，嫌深灰底难看 → 只保留 N1 的底色变体（N1/N1a/N1b/N1c）。P1/N2/V1/V2 的 1024 与小图已在仓库，不再重新生成。
# 运行：python compose.py   输出：YU-{K}-1024.png、YU-{K}-{64,32}.png、showcase.png
import os
from PIL import Image, ImageFilter, ImageChops, ImageDraw, ImageFont, ImageEnhance

D = os.path.dirname(os.path.abspath(__file__))
RING = Image.open(os.path.join(D, '../../YiboRoster-Logo/round2/ring-only.png')).convert('RGBA')
INNER = 301
DARK = (21, 25, 28, 255)


def key(path, crop=None):
    im = Image.open(path).convert('RGBA')
    if crop:
        im = im.crop(crop)  # 去掉生图两侧的白边（V 的原图左右是白条）
    W, H = im.size
    px = im.load()
    samples = [px[x, y][:3] for x, y in [(8, 8), (W - 9, 8), (8, H - 9), (W - 9, H - 9), (W // 2, 8), (W // 2, H - 9), (8, H // 2), (W - 9, H // 2)]]
    bg = [sum(s[c] for s in samples) / len(samples) for c in range(3)]
    for y in range(H):
        for x in range(W):
            r, g, b, a0 = px[x, y]
            mag = min(r, b) - g
            dist = ((r - bg[0]) ** 2 + (g - bg[1]) ** 2 + (b - bg[2]) ** 2) ** 0.5
            if dist < 60 and mag > 70:
                a = 0.0
            elif mag > 40 and dist < 150:
                a = min(1, max(0, (dist - 60) / 90))
            else:
                a = 1.0
            if (0 < a < 1) or (a == 1 and mag > 30):
                lim = g + 25
                if r > lim and b > lim:
                    r = int(min(r, max(g, (r + g) / 2 + 10)))
                    b = int(min(b, max(g, (b + g) / 2 + 10)))
            a = min(a, a0 / 255)
            a = 0 if a < 48 / 255 else a
            px[x, y] = (r, g, b, int(a * 255))
    return im.crop(im.getbbox())


def hex_poly(r, cx=512, cy=512):
    import math
    return [(cx + r * math.cos(math.radians(60 * i - 90)), cy + r * math.sin(math.radians(60 * i - 90))) for i in range(6)]


# 方向：subj 主体文件，size 主体长边像素（1024 环坐标系），dx/dy 主体中心偏移，weave 穿插规则（None = 主体整体在环上）
VARIANTS = {
    'N1': dict(label='N1 原版（深灰底）', subj='round5/subj-N.png', size=700, dx=0, dy=0, weave=None, fill='dark'),
    'N1a': dict(label='N1a 框内透明（同系列）', subj='round5/subj-N.png', size=700, dx=0, dy=0, weave=None, fill='none'),
    'N1b': dict(label='N1b 深青径向渐变底', subj='round5/subj-N.png', size=700, dx=0, dy=0, weave=None, fill='teal'),
    'N1c': dict(label='N1c 半透明青底', subj='round5/subj-N.png', size=700, dx=0, dy=0, weave=None, fill='glass'),
}


def make_fill(kind, CAN):
    # 环内底：dark 原深色；none 透明（同系列其它图标）；teal 深青径向渐变；glass 半透明青
    c = CAN // 2
    fill = Image.new('RGBA', (CAN, CAN))
    if kind == 'none':
        return fill
    mask = Image.new('L', (CAN, CAN), 0)
    ImageDraw.Draw(mask).polygon(hex_poly(INNER + 8, c, c), fill=255)
    if kind == 'dark':
        fill.paste(DARK, mask=mask)
        return fill
    if kind == 'glass':
        g = Image.new('RGBA', (CAN, CAN), (61, 214, 163, 0))
        g.putalpha(mask.point(lambda p: int(p * 0.18)))
        return g
    # teal：中心偏亮的深青，向边缘变暗（径向渐变）
    import math
    grad = Image.new('RGBA', (CAN, CAN))
    gp = grad.load()
    for y in range(c - INNER - 10, c + INNER + 10):
        for x in range(c - INNER - 10, c + INNER + 10):
            d = min(1, math.hypot(x - c, y - c - 40) / (INNER * 1.05))
            col = (round(24 + (10 - 24) * d), round(92 + (38 - 92) * d), round(86 + (42 - 86) * d), 255)
            gp[x, y] = col
    fill.paste(grad, mask=mask)
    return fill


def compose(v, subj):
    CAN = 1600
    off = (CAN - 1024) // 2
    w, h = subj.size
    s = v['size'] / max(w, h)
    sub = subj.resize((round(w * s), round(h * s)), Image.LANCZOS)
    layer = Image.new('RGBA', (CAN, CAN))
    layer.alpha_composite(sub, (CAN // 2 - sub.width // 2 + v['dx'], CAN // 2 - sub.height // 2 + v['dy']))

    ring = Image.new('RGBA', (CAN, CAN))
    ring.alpha_composite(RING, (off, off))
    fill = make_fill(v.get('fill', 'dark'), CAN)

    # 穿插：把主体分成“环下”和“环上”两部分
    under_mask = Image.new('L', (CAN, CAN), 0)
    dr = ImageDraw.Draw(under_mask)
    c = CAN // 2
    if v['weave'] == 'topright-under':
        # 右上半平面（x - y > 0，即笔杆那一侧）在环下：环从笔杆上横穿过去
        dr.polygon([(0, 0), (CAN, CAN), (CAN, 0)], fill=255)  # y < x 半平面
    elif v['weave'] == 'top-under':
        dr.rectangle([0, 0, CAN, c - INNER + 30], fill=255)  # 上方那一截在环下
    # 环内（内缘六边形里）永远算“在环上”，避免内部被裁
    inner = Image.new('L', (CAN, CAN), 0)
    ImageDraw.Draw(inner).polygon(hex_poly(INNER, c, c), fill=255)
    under_mask = ImageChops.subtract(under_mask, inner)
    a = layer.getchannel('A')
    under = layer.copy(); under.putalpha(ImageChops.multiply(a, under_mask))
    over = layer.copy(); over.putalpha(ImageChops.multiply(a, ImageChops.invert(under_mask)))

    # 交界处理：主体在环上的部分加深藏青描边（膨胀 6px）+ 下方柔和投影
    # 描边/投影按整体轮廓算再只留“环上”那部分，避免在穿插切口处出现一道描边线
    oa = over.getchannel('A')
    keep = ImageChops.invert(under_mask)
    outline_a = ImageChops.multiply(a.filter(ImageFilter.MaxFilter(13)), keep)
    outline = Image.new('RGBA', (CAN, CAN), (12, 20, 38, 0)); outline.putalpha(outline_a)
    shadow_a = ImageChops.multiply(a.filter(ImageFilter.MaxFilter(9)), keep).filter(ImageFilter.GaussianBlur(14)).point(lambda p: int(p * 0.7))
    shadow = Image.new('RGBA', (CAN, CAN), (0, 0, 0, 0)); shadow.putalpha(shadow_a)
    shadow = ImageChops.offset(shadow, 6, 10)
    # 环下部分：被环遮住的地方，环边缘也投一点影到主体上
    ring_shadow_a = ring.getchannel('A').filter(ImageFilter.GaussianBlur(8)).point(lambda p: int(p * 0.55))
    ring_shadow = Image.new('RGBA', (CAN, CAN), (0, 0, 0, 0)); ring_shadow.putalpha(ImageChops.multiply(ring_shadow_a, under.getchannel('A')))

    out = Image.new('RGBA', (CAN, CAN))
    out.alpha_composite(fill)
    out.alpha_composite(under)
    out.alpha_composite(ring_shadow)
    out.alpha_composite(ring)
    out.alpha_composite(shadow)
    out.alpha_composite(outline)
    out.alpha_composite(over)

    # 对称裁切：环中心不动，包住全部像素，四边留 3% 透明
    x0, y0, x1, y1 = out.getbbox()
    half = max(c - x0, x1 - c, c - y0, y1 - c)
    half = int(half / 0.97)
    out = out.crop((c - half, c - half, c + half, c + half)).resize((1024, 1024), Image.LANCZOS)
    return out


def p2(im, n):
    mid = im.resize((n * 4, n * 4), Image.LANCZOS)
    mid = ImageEnhance.Contrast(mid).enhance(1.12)
    s = mid.resize((n, n), Image.LANCZOS)
    s = ImageEnhance.Color(s).enhance(1.25)
    return s.filter(ImageFilter.UnsharpMask(radius=0.9 if n <= 32 else 0.5, percent=120, threshold=2))


def main():
    cache = {}
    masters = {}
    for k, v in VARIANTS.items():
        ck_ = (v['subj'], v.get('crop'))
        if ck_ not in cache:
            cache[ck_] = key(os.path.join(D, '..', v['subj']), v.get('crop'))
        m = compose(v, cache[ck_])
        m.save(os.path.join(D, f'YU-{k}-1024.png'))
        for n in (64, 32):
            p2(m, n).save(os.path.join(D, f'YU-{k}-{n}.png'))
        masters[k] = m
        a = m.getchannel('A')
        edge = max(max(a.getpixel((i, 0)), a.getpixel((i, 1023)), a.getpixel((0, i)), a.getpixel((1023, i))) for i in range(1024))
        print(k, 'edgeAlphaMax', edge)

    ref = Image.open(os.path.join(D, '../../../../YiboMounts/Media/YiboMountsIcon-1024.png')).convert('RGBA')
    big, rowH, bgs = 280, 330, [(26, 34, 38), (90, 70, 50), (138, 143, 147)]
    W, H = 20 + big * 2 + 20 + 3 * 200 + 20, 60 + len(masters) * rowH
    sheet = Image.new('RGBA', (W, H), (22, 28, 31, 255))
    dr = ImageDraw.Draw(sheet)
    f = ImageFont.truetype('C:/Windows/Fonts/msyh.ttc', 22)
    ck = Image.new('RGBA', (big, big))
    for y in range(0, big, 10):
        for x in range(0, big, 10):
            ImageDraw.Draw(ck).rectangle([x, y, x + 9, y + 9], fill=(142, 147, 150) if (x // 10 + y // 10) % 2 else (191, 195, 198))
    r64, r32 = p2(ref, 64), p2(ref, 32)
    for i, (k, m) in enumerate(masters.items()):
        gy, gx = 60 + i * rowH, 20
        dr.text((gx, gy - 34), VARIANTS[k]['label'], fill='white', font=f)
        b = m.resize((big, big), Image.LANCZOS)
        sheet.alpha_composite(b, (gx, gy))
        c2 = ck.copy(); c2.alpha_composite(b); sheet.alpha_composite(c2, (gx + big, gy))
        for j, col in enumerate(bgs):
            bx = gx + big * 2 + 20 + j * 200
            dr.rounded_rectangle([bx, gy + 40, bx + 190, gy + 240], 6, fill=col)
            sheet.alpha_composite(p2(m, 64), (bx + 14, gy + 60)); sheet.alpha_composite(p2(m, 32), (bx + 30, gy + 170))
            sheet.alpha_composite(r64, (bx + 110, gy + 60)); sheet.alpha_composite(r32, (bx + 126, gy + 170))
    sheet.convert('RGB').save(os.path.join(D, 'showcase-n1.png'))


if __name__ == '__main__':
    main()
