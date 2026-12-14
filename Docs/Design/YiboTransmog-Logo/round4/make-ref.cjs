// 生成参考图 ref-S.png：第 3 轮 S 配色的主体（无环），铺在品红底上，供 gen-simple.ps1 作 --reference
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node make-ref.cjs
const path = require('path');
const sharp = require('sharp');
const D = __dirname;
(async () => {
  // 从第 3 轮 S 大图中挖出环内区域：直接用 S 1024 母版，环外与环带用品红覆盖不现实，改为重新上色主体
  const { data, info } = await sharp(path.join(D, '../round2/subj-C1-keyed.png')).raw().toBuffer({ resolveWithObject: true });
  const W = info.width, H = info.height;
  const hsl = (r, g, b) => { r /= 255; g /= 255; b /= 255; const mx = Math.max(r, g, b), mn = Math.min(r, g, b), l = (mx + mn) / 2, d = mx - mn; if (!d) return [0, 0, l]; const s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn); const h = mx === r ? ((g - b) / d + (g < b ? 6 : 0)) : mx === g ? (b - r) / d + 2 : (r - g) / d + 4; return [h * 60, s, l]; };
  const rgb = (h, s, l) => { const f = (n) => { const k = (n + h / 30) % 12, a = s * Math.min(l, 1 - l); return Math.round(255 * (l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1)))); }; return [f(0), f(8), f(4)]; };
  for (let y = 0; y < H; y++) for (let x = 0; x < W * 0.62; x++) {
    const i = (y * W + x) * 4; if (!data[i + 3]) continue;
    const [h, s, l] = hsl(data[i], data[i + 1], data[i + 2]);
    if (!(h >= 330 || h <= 25) || s < 0.08) continue;
    const w = h >= 330 && h < 345 ? (h - 330) / 15 : 1;
    const [r2, g2, b2] = rgb(210, Math.min(1, s * 0.38), Math.min(1, l * 0.9));
    data[i] = Math.round(data[i] * (1 - w) + r2 * w); data[i + 1] = Math.round(data[i + 1] * (1 - w) + g2 * w); data[i + 2] = Math.round(data[i + 2] * (1 - w) + b2 * w);
  }
  await sharp(data, { raw: { width: W, height: H, channels: 4 } }).flatten({ background: '#ff00ff' }).png().toFile(path.join(D, 'ref-S.png'));
  console.log('ref-S.png', W, H);
})();
