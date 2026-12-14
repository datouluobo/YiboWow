// YiboTransmog 第 4 轮（2026-12-10）：用户定 C1 配色 S（蓝灰旧铁），大图没问题，小图不行。
// 诊断（inspect.png）：32/64px 下 ① 破旧半边的裂纹/缺口/锯齿下摆变成噪点，外轮廓不连续；② 蓝灰左半在环内深色底上发暗、融进背景；
// ③ 中缝是暗紫缝，把主体劈成两块；④ 锈迹、划痕、碎高光等纹理被 P2 锐化放大。
// 做法：不重新生成，基于第 2 轮 C1 抠底主体做“小图专用母版”（WoW小图标工作流：小图不能直接由大图缩小定稿）：
//   重着色 S → 中值滤波抹掉纹理 → alpha 闭运算补齐破损轮廓 → 左半提亮 → 中缝改成加宽的亮紫光 → 合成进系列环
//   小尺寸（≤64）用简化母版，大图仍用第 3 轮 S。
// 输出：YT-S-{K}-small-1024.png（小图母版，仅用于缩小）、YT-S-{K}-{24,32,64}.png、compare.png
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node small.cjs
const fs = require('fs');
const path = require('path');
const { fit, sharp } = require('../../YiboLegacy-Logo/round3/lib.cjs');
const D = __dirname;
const SRC = path.join(D, '../round2/subj-C1-keyed.png');
const RING = path.join(D, '../../YiboRoster-Logo/round2/ring-only.png');
const INNER = 301, MARGIN = 10;
const WORK = 512; // 简化处理的工作分辨率（主体长边）

// 方案：median 中值滤波窗口（工作分辨率下），close 闭运算半径，light 左半明度倍数，seam 是否做亮紫中缝，sharpen 小图锐化
const VARIANTS = {
  S0: { label: 'S0 第 3 轮原样（对照）', simplify: false },
  S1: { label: 'S1 抹纹理 + 补轮廓 + 亮中缝', simplify: true, median: 7, close: 4, light: 0.9, seam: true, sharpen: true },
  S2: { label: 'S2 = S1 + 左半提亮', simplify: true, median: 7, close: 4, light: 1.25, seam: true, sharpen: true },
  S3: { label: 'S3 = S2 + 更平（中值 11）+ 不锐化', simplify: true, median: 11, close: 5, light: 1.25, seam: true, sharpen: false },
};
const KEYS = (process.env.KEYS || Object.keys(VARIANTS).join(',')).split(',');

function rgb2hsl(r, g, b) {
  r /= 255; g /= 255; b /= 255;
  const mx = Math.max(r, g, b), mn = Math.min(r, g, b), l = (mx + mn) / 2, d = mx - mn;
  if (d === 0) return [0, 0, l];
  const s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
  const h = mx === r ? ((g - b) / d + (g < b ? 6 : 0)) : mx === g ? (b - r) / d + 2 : (r - g) / d + 4;
  return [h * 60, s, l];
}
function hsl2rgb(h, s, l) {
  const f = (n) => { const k = (n + h / 30) % 12, a = s * Math.min(l, 1 - l); return Math.round(255 * (l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1)))); };
  return [f(0), f(8), f(4)];
}

// 与第 3 轮 compose.cjs 相同的 S 重着色（锈红 → 蓝灰），light 可调
function recolorS(data, W, H, light) {
  for (let y = 0; y < H; y++) for (let x = 0; x < W * 0.62; x++) {
    const i = (y * W + x) * 4;
    if (data[i + 3] === 0) continue;
    const [h, s, l] = rgb2hsl(data[i], data[i + 1], data[i + 2]);
    if (!(h >= 330 || h <= 25) || s < 0.08) continue;
    const w = h >= 330 && h < 345 ? (h - 330) / 15 : 1;
    const [r2, g2, b2] = hsl2rgb(210, Math.min(1, s * 0.38), Math.min(0.92, l * light));
    data[i] = Math.round(data[i] * (1 - w) + r2 * w);
    data[i + 1] = Math.round(data[i + 1] * (1 - w) + g2 * w);
    data[i + 2] = Math.round(data[i + 2] * (1 - w) + b2 * w);
  }
}

// 中缝：中间带（0.40–0.60 W）里的紫色像素 → 横向加宽 2px → 改成亮紫
function brightSeam(data, W, H) {
  const mask = new Uint8Array(W * H);
  for (let y = 0; y < H; y++) for (let x = Math.round(W * 0.4); x < W * 0.6; x++) {
    const i = (y * W + x) * 4;
    if (data[i + 3] < 128) continue;
    const [h, s] = rgb2hsl(data[i], data[i + 1], data[i + 2]);
    if (h >= 260 && h <= 320 && s > 0.25) mask[y * W + x] = 1;
  }
  for (let y = 0; y < H; y++) for (let x = 2; x < W - 2; x++) {
    const p = y * W + x;
    if (!(mask[p] || mask[p - 1] || mask[p + 1] || mask[p - 2] || mask[p + 2])) continue;
    const i = p * 4;
    if (data[i + 3] < 128) continue;
    // 中心亮、两侧稍暗：越靠近原紫像素越亮
    const core = mask[p] ? 1 : 0.7;
    const [r, g, b] = hsl2rgb(282, 0.85, 0.5 + 0.22 * core);
    data[i] = r; data[i + 1] = g; data[i + 2] = b;
  }
}

// alpha 闭运算（先膨胀后腐蚀，可分离最大/最小滤波），补上破损缺口；新补出的像素取最近的已有颜色（向左右/上下扩散）
function closeAlpha(data, W, H, r) {
  const a = new Uint8Array(W * H);
  for (let p = 0; p < W * H; p++) a[p] = data[p * 4 + 3];
  const pass = (src, op, horiz) => {
    const out = new Uint8Array(W * H);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      let v = op === 'max' ? 0 : 255;
      for (let k = -r; k <= r; k++) {
        const xx = horiz ? x + k : x, yy = horiz ? y : y + k;
        const s = xx < 0 || yy < 0 || xx >= W || yy >= H ? 0 : src[yy * W + xx];
        v = op === 'max' ? Math.max(v, s) : Math.min(v, s);
      }
      out[y * W + x] = v;
    }
    return out;
  };
  const closed = pass(pass(pass(pass(a, 'max', true), 'max', false), 'min', true), 'min', false);
  // 填色：新增不透明像素用邻近不透明像素颜色（迭代扩散几次）
  for (let it = 0; it < r + 2; it++) {
    for (let y = 1; y < H - 1; y++) for (let x = 1; x < W - 1; x++) {
      const p = y * W + x, i = p * 4;
      if (data[i + 3] >= 128 || closed[p] < 128) continue;
      for (const q of [p - 1, p + 1, p - W, p + W]) {
        const j = q * 4;
        if (data[j + 3] >= 128) { data[i] = data[j]; data[i + 1] = data[j + 1]; data[i + 2] = data[j + 2]; data[i + 3] = 255; break; }
      }
    }
  }
  for (let p = 0; p < W * H; p++) data[p * 4 + 3] = Math.max(data[p * 4 + 3], closed[p]);
}

const inHex = (x, y, r) => Math.abs(x) <= r && Math.abs(x) * 0.5 + Math.abs(y) * 0.8660254 <= r;

async function small(buf, n, sharpen) {
  const mid = await sharp(buf).resize(n * 4, n * 4, { kernel: 'lanczos3' }).linear(1.12, -10).png().toBuffer();
  let img = sharp(mid).resize(n, n, { kernel: 'lanczos3' }).modulate({ saturation: 1.25 });
  if (sharpen) img = img.sharpen({ sigma: n <= 32 ? 0.9 : 0.5, m1: 1.2, m2: 2.5 });
  const { data, info } = await img.ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  for (let i = 3; i < data.length; i += 4) data[i] = data[i] < 24 ? 0 : data[i] > 220 ? 255 : data[i];
  for (let k = 0; k < n; k++) for (const [x, y] of [[k, 0], [k, n - 1], [0, k], [n - 1, k]]) data[(y * n + x) * 4 + 3] = 0;
  return sharp(data, { raw: { width: n, height: n, channels: 4 } }).png().toBuffer();
}

(async () => {
  const ring = fs.readFileSync(RING);
  const trimmed = await sharp(SRC).trim({ threshold: 1 }).raw().toBuffer({ resolveWithObject: true });
  const { width: w0, height: h0 } = trimmed.info;

  // 与第 3 轮相同的最大缩放（保证小图母版与大图同位置、同大小）
  const pts = [];
  for (let y = 0; y < h0; y += 2) for (let x = 0; x < w0; x += 2) if (trimmed.data[(y * w0 + x) * 4 + 3] > 40) pts.push([x - w0 / 2, y - h0 / 2]);
  let lo = 0.05, hi = 4;
  for (let i = 0; i < 30; i++) { const m = (lo + hi) / 2; if (pts.every(([x, y]) => inHex(x * m, y * m, INNER - MARGIN))) lo = m; else hi = m; }
  const tw = Math.round(w0 * lo), th = Math.round(h0 * lo);

  const out = {};
  for (const k of KEYS) {
    const v = VARIANTS[k];
    let subBuf;
    if (!v.simplify) {
      const data = Buffer.from(trimmed.data);
      recolorS(data, w0, h0, 0.9);
      subBuf = await sharp(data, { raw: { width: w0, height: h0, channels: 4 } }).resize(tw, th, { kernel: 'lanczos3' }).png().toBuffer();
    } else {
      // 降到工作分辨率处理
      const ww = WORK, wh = Math.round(h0 * WORK / w0);
      const { data } = await sharp(trimmed.data, { raw: { width: w0, height: h0, channels: 4 } }).resize(ww, wh, { kernel: 'lanczos3' }).raw().toBuffer({ resolveWithObject: true });
      recolorS(data, ww, wh, v.light);
      // 中值滤波只作用于颜色（alpha 单独保留），避免边缘被吃掉
      const alpha = Buffer.alloc(ww * wh);
      for (let p = 0; p < ww * wh; p++) alpha[p] = data[p * 4 + 3];
      const rgb = await sharp(data, { raw: { width: ww, height: wh, channels: 4 } }).removeAlpha().median(v.median).raw().toBuffer();
      for (let p = 0; p < ww * wh; p++) { data[p * 4] = rgb[p * 3]; data[p * 4 + 1] = rgb[p * 3 + 1]; data[p * 4 + 2] = rgb[p * 3 + 2]; data[p * 4 + 3] = alpha[p]; }
      closeAlpha(data, ww, wh, v.close);
      if (v.seam) brightSeam(data, ww, wh);
      subBuf = await sharp(data, { raw: { width: ww, height: wh, channels: 4 } }).resize(tw, th, { kernel: 'lanczos3' }).png().toBuffer();
    }
    const comp = await sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
      .composite([{ input: subBuf, left: Math.round((1024 - tw) / 2), top: Math.round((1024 - th) / 2) }, { input: ring }]).png().toBuffer();
    const m = await fit(sharp(comp), 1024);
    if (v.simplify) fs.writeFileSync(path.join(D, `YT-S-${k}-small-1024.png`), m);
    out[k] = {};
    for (const n of [24, 32, 64]) {
      out[k][n] = await small(m, n, v.sharpen !== false);
      fs.writeFileSync(path.join(D, `YT-S-${k}-${n}.png`), out[k][n]);
    }
  }

  // 对比板：每行一个方案 = 64/32 的 4 倍 / 8 倍最近邻放大 + 深 / 暖褐 / 浅灰底上的 24/32/64 实尺寸
  const rowH = 300, bgs = ['#1a2226', '#5a4632', '#8a8f93'];
  const comp = []; let svg = '';
  for (let r = 0; r < KEYS.length; r++) {
    const k = KEYS[r], y = 50 + r * rowH;
    svg += `<text x="20" y="${y - 14}" fill="#fff" font-size="20" font-family="Microsoft YaHei, sans-serif">${VARIANTS[k].label}</text>`;
    comp.push({ input: await sharp(out[k][64]).resize(256, 256, { kernel: 'nearest' }).png().toBuffer(), left: 20, top: y });
    comp.push({ input: await sharp(out[k][32]).resize(256, 256, { kernel: 'nearest' }).png().toBuffer(), left: 296, top: y });
    for (let j = 0; j < bgs.length; j++) {
      const bx = 580 + j * 170;
      svg += `<rect x="${bx}" y="${y}" width="160" height="256" rx="6" fill="${bgs[j]}"/>`;
      comp.push({ input: out[k][64], left: bx + 48, top: y + 20 }, { input: out[k][32], left: bx + 64, top: y + 110 }, { input: out[k][24], left: bx + 68, top: y + 180 });
    }
  }
  const W = 580 + 3 * 170 + 10, H = 50 + KEYS.length * rowH;
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><rect width="100%" height="100%" fill="#161c1f"/>${svg}</svg>`)).composite(comp).png().toFile(path.join(D, 'compare.png'));
  console.log('subject', tw, th, 'variants', KEYS.join(','));
})();
