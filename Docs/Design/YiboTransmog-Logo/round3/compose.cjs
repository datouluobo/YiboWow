// YiboTransmog 第 3 轮（2026-12-10）：只改 C1。用户要求：破旧半边换颜色；整体再放大，尽量撑满六边形，只留一点空间。
// 不重新生成：直接对第 2 轮 C1 主体（round2/subj-C1-keyed.png）的锈红半边重着色，构图与用户选中的那版完全一致。
// 修正第 2 轮 bug：round2/compose.cjs 的 maxScale 用的是 PNG 编码字节而非像素，放大比例实际无效。
// 本轮按像素计算，环内缘用 ring-only.png 实测值（中心水平到内缘 301px/1024，尖顶六边形），留 MARGIN 像素。
// 输出：YT-C1-{K}-1024.png、YT-C1-{K}-64.png、YT-C1-{K}-32.png、showcase.png
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node compose.cjs
const fs = require('fs');
const path = require('path');
const { fit, sharp } = require('../../YiboLegacy-Logo/round3/lib.cjs');
const D = __dirname;
const SRC = path.join(D, '../round2/subj-C1-keyed.png');
const RING = path.join(D, '../../YiboRoster-Logo/round2/ring-only.png');
const INNER = 301; // 实测：环带（含深色描边）水平方向从 301 开始
const MARGIN = Number(process.env.MARGIN || 10);

// 破旧半边配色方案：h 目标色相（null 不改色相），sat 饱和度倍数，light 明度倍数
const VARIANTS = {
  R0: { label: 'R0 原版锈红（对照）', h: null, sat: 1, light: 1 },
  K: { label: 'K 黑铁', h: 220, sat: 0.12, light: 0.72 },
  S: { label: 'S 蓝灰旧铁', h: 210, sat: 0.38, light: 0.9 },
  O: { label: 'O 暗橄榄铜锈', h: 75, sat: 0.45, light: 0.82 },
  T: { label: 'T 灰褐旧皮铁', h: 28, sat: 0.32, light: 0.85 },
};
const KEYS = (process.env.KEYS || Object.keys(VARIANTS).join(',')).split(',');

function rgb2hsl(r, g, b) {
  r /= 255; g /= 255; b /= 255;
  const mx = Math.max(r, g, b), mn = Math.min(r, g, b), l = (mx + mn) / 2, d = mx - mn;
  if (d === 0) return [0, 0, l];
  const s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
  let h = mx === r ? ((g - b) / d + (g < b ? 6 : 0)) : mx === g ? (b - r) / d + 2 : (r - g) / d + 4;
  return [h * 60, s, l];
}
function hsl2rgb(h, s, l) {
  const f = (n) => { const k = (n + h / 30) % 12, a = s * Math.min(l, 1 - l); return Math.round(255 * (l - a * Math.max(-1, Math.min(k - 3, 9 - k, 1)))); };
  return [f(0), f(8), f(4)];
}

// 锈红判定：色相 330–360 / 0–25；只在接缝左侧（x < 0.62W）生效，避免碰到右半金色暗部；紫色接缝（270–320）不动
function recolor(data, W, H, v) {
  if (v.h === null) return;
  for (let y = 0; y < H; y++) for (let x = 0; x < W * 0.62; x++) {
    const i = (y * W + x) * 4;
    if (data[i + 3] === 0) continue;
    const [h, s, l] = rgb2hsl(data[i], data[i + 1], data[i + 2]);
    const rust = h >= 330 || h <= 25;
    if (!rust || s < 0.08) continue;
    // 接缝附近的偏紫锈（330–345）按距离线性过渡，避免出现硬边
    const w = h >= 330 && h < 345 ? (h - 330) / 15 : 1;
    const [r2, g2, b2] = hsl2rgb(v.h, Math.min(1, s * v.sat), Math.min(1, l * v.light));
    data[i] = Math.round(data[i] * (1 - w) + r2 * w);
    data[i + 1] = Math.round(data[i + 1] * (1 - w) + g2 * w);
    data[i + 2] = Math.round(data[i + 2] * (1 - w) + b2 * w);
  }
}

const inHex = (x, y, r) => Math.abs(x) <= r && Math.abs(x) * 0.5 + Math.abs(y) * 0.8660254 <= r;

async function p2(buf, n) {
  const mid = await sharp(buf).resize(n * 4, n * 4, { kernel: 'lanczos3' }).linear(1.12, -10).png().toBuffer();
  return sharp(mid).resize(n, n, { kernel: 'lanczos3' }).modulate({ saturation: 1.25 }).sharpen({ sigma: n <= 32 ? 0.9 : 0.5, m1: 1.2, m2: 2.5 }).png().toBuffer();
}

(async () => {
  const ring = fs.readFileSync(RING);
  const trimmed = await sharp(SRC).trim({ threshold: 1 }).raw().toBuffer({ resolveWithObject: true });
  const { width: w, height: h } = trimmed.info;

  // 最大缩放：所有 alpha>40 的像素都落进 (INNER - MARGIN) 的尖顶六边形
  const pts = [];
  for (let y = 0; y < h; y += 2) for (let x = 0; x < w; x += 2) if (trimmed.data[(y * w + x) * 4 + 3] > 40) pts.push([x - w / 2, y - h / 2]);
  const r = INNER - MARGIN;
  let lo = 0.05, hi = 4;
  for (let i = 0; i < 30; i++) { const m = (lo + hi) / 2; if (pts.every(([x, y]) => inHex(x * m, y * m, r))) lo = m; else hi = m; }
  const tw = Math.round(w * lo), th = Math.round(h * lo);

  const masters = {}, small = {}, info = { subjectPx: [tw, th], round2Px: [429, 424], innerRadius: r };
  for (const k of KEYS) {
    const data = Buffer.from(trimmed.data);
    recolor(data, w, h, VARIANTS[k]);
    const sub = await sharp(data, { raw: { width: w, height: h, channels: 4 } }).resize(tw, th, { kernel: 'lanczos3' }).png().toBuffer();
    const comp = await sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
      .composite([{ input: sub, left: Math.round((1024 - tw) / 2), top: Math.round((1024 - th) / 2) }, { input: ring }]).png().toBuffer();
    const m = await fit(sharp(comp), 1024);
    fs.writeFileSync(path.join(D, `YT-C1-${k}-1024.png`), m);
    masters[k] = m;
    small[k] = { 64: await p2(m, 64), 32: await p2(m, 32) };
    fs.writeFileSync(path.join(D, `YT-C1-${k}-64.png`), small[k][64]);
    fs.writeFileSync(path.join(D, `YT-C1-${k}-32.png`), small[k][32]);
  }

  // 总览：每行一个配色 = 深底大图 + 棋盘格 + 深 / 暖褐 / 浅灰底上的 64 与 32
  const big = 280, rowH = big + 50, bgs = ['#1a2226', '#5a4632', '#8a8f93'];
  const comp = []; let svg = '';
  for (let i = 0; i < KEYS.length; i++) {
    const k = KEYS[i], gy = 60 + i * rowH, gx = 20;
    svg += `<text x="${gx}" y="${gy - 14}" fill="#fff" font-size="22" font-family="Microsoft YaHei, sans-serif">${VARIANTS[k].label}</text>`;
    svg += `<rect x="${gx + big}" y="${gy}" width="${big}" height="${big}" fill="url(#ck)"/>`;
    const b = await sharp(masters[k]).resize(big, big).png().toBuffer();
    comp.push({ input: b, left: gx, top: gy }, { input: b, left: gx + big, top: gy });
    for (let j = 0; j < bgs.length; j++) {
      const bx = gx + big * 2 + 20 + j * 150;
      svg += `<rect x="${bx}" y="${gy + 40}" width="140" height="200" rx="6" fill="${bgs[j]}"/>`;
      comp.push({ input: small[k][64], left: bx + 38, top: gy + 60 }, { input: small[k][32], left: bx + 54, top: gy + 170 });
    }
  }
  const W = 20 + big * 2 + 20 + 3 * 150 + 20, H = 60 + KEYS.length * rowH;
  const ck = '<pattern id="ck" width="20" height="20" patternUnits="userSpaceOnUse"><rect width="20" height="20" fill="#bfc3c6"/><rect width="10" height="10" fill="#8e9396"/><rect x="10" y="10" width="10" height="10" fill="#8e9396"/></pattern>';
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><defs>${ck}</defs><rect width="100%" height="100%" fill="#161c1f"/>${svg}</svg>`)).composite(comp).png().toFile(path.join(D, 'showcase.png'));

  info.edgeAlphaMax = {};
  for (const k of KEYS) {
    const { data } = await sharp(masters[k]).raw().toBuffer({ resolveWithObject: true });
    let e = 0;
    for (let i = 0; i < 1024; i++) for (const [x, y] of [[i, 0], [i, 1023], [0, i], [1023, i]]) e = Math.max(e, data[(y * 1024 + x) * 4 + 3]);
    info.edgeAlphaMax[k] = e;
  }
  console.log(JSON.stringify(info));
})();
