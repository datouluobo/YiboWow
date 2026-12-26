// YiboUI 第 1 轮（2026-12-26）：主体（subj-*.png，品红底）抠底后合成进系列六边形环（复用 YiboRoster round2/ring-only.png）
// 做法同 YiboTransmog 第 3 轮：按像素二分最大缩放，所有不透明像素落在环内缘尖顶六边形内（留 MARGIN）。
// 方向：A 纯条（内部透明，同系列其它图标）、AD = A + 内部深色六边形底（保留原程序图标“深色底”）、B 深色面板、C 金色端盖（圆点在前）
// 输出：YU-{K}-1024.png、YU-{K}-{64,32}.png（P2 近似预览，非正式导出）、showcase.png
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node compose.cjs
const fs = require('fs');
const path = require('path');
const { key, fit, sharp } = require('../../YiboLegacy-Logo/round3/lib.cjs');
const D = __dirname;
const RING = path.join(D, '../../YiboRoster-Logo/round2/ring-only.png');
const INNER = 301;
const MARGIN = Number(process.env.MARGIN || 40);

const VARIANTS = {
  A: { label: 'A 纯青绿条（内部透明，同系列）', subj: 'A', darkFill: false },
  AD: { label: 'AD 纯青绿条 + 深色六边形底', subj: 'A', darkFill: true },
  B: { label: 'B 深色金属面板 + 发光条', subj: 'B', darkFill: false },
  C: { label: 'C 金色端盖（圆点在前）', subj: 'C', darkFill: false },
};
const KEYS = (process.env.KEYS || Object.keys(VARIANTS).join(',')).split(',');
const inHex = (x, y, r) => Math.abs(x) <= r && Math.abs(x) * 0.5 + Math.abs(y) * 0.8660254 <= r;

async function p2(buf, n) {
  const mid = await sharp(buf).resize(n * 4, n * 4, { kernel: 'lanczos3' }).linear(1.12, -10).png().toBuffer();
  return sharp(mid).resize(n, n, { kernel: 'lanczos3' }).modulate({ saturation: 1.25 }).sharpen({ sigma: n <= 32 ? 0.9 : 0.5, m1: 1.2, m2: 2.5 }).png().toBuffer();
}

function hexFill(r, color) {
  const pts = [];
  for (let i = 0; i < 6; i++) { const a = Math.PI / 180 * (60 * i - 90); pts.push(`${512 + r * Math.cos(a)},${512 + r * Math.sin(a)}`); }
  return Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024"><polygon points="${pts.join(' ')}" fill="${color}"/></svg>`);
}

(async () => {
  const ring = fs.readFileSync(RING);
  const keyedCache = {};
  const masters = {}, small = {}, info = {};
  for (const k of KEYS) {
    const v = VARIANTS[k];
    if (!keyedCache[v.subj]) {
      const clean = await sharp(path.join(D, `subj-${v.subj}.png`)).png().toBuffer();
      const tmp = path.join(D, `.clean-${v.subj}.png`); fs.writeFileSync(tmp, clean);
      const { data: kd, info: ki } = await (await key(tmp)).raw().toBuffer({ resolveWithObject: true });
      fs.unlinkSync(tmp);
      for (let i = 3; i < kd.length; i += 4) if (kd[i] < 48) kd[i] = 0;
      const keyed = await sharp(kd, { raw: { width: ki.width, height: ki.height, channels: 4 } }).png().toBuffer();
      keyedCache[v.subj] = await sharp(keyed).trim({ threshold: 1 }).raw().toBuffer({ resolveWithObject: true });
    }
    const t = keyedCache[v.subj];
    const { width: w, height: h } = t.info;
    const pts = [];
    for (let y = 0; y < h; y += 2) for (let x = 0; x < w; x += 2) if (t.data[(y * w + x) * 4 + 3] > 40) pts.push([x - w / 2, y - h / 2]);
    const r = INNER - MARGIN;
    let lo = 0.05, hi = 4;
    for (let i = 0; i < 30; i++) { const m = (lo + hi) / 2; if (pts.every(([x, y]) => inHex(x * m, y * m, r))) lo = m; else hi = m; }
    const tw = Math.round(w * lo), th = Math.round(h * lo);
    info[k] = [tw, th];
    const sub = await sharp(t.data, { raw: { width: w, height: h, channels: 4 } }).resize(tw, th, { kernel: 'lanczos3' }).png().toBuffer();
    const layers = [];
    if (v.darkFill) layers.push({ input: hexFill(INNER + 8, '#15191c') });
    layers.push({ input: sub, left: Math.round((1024 - tw) / 2), top: Math.round((1024 - th) / 2) }, { input: ring });
    const comp = await sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite(layers).png().toBuffer();
    const m = await fit(sharp(comp), 1024);
    fs.writeFileSync(path.join(D, `YU-${k}-1024.png`), m);
    masters[k] = m;
    small[k] = { 64: await p2(m, 64), 32: await p2(m, 32) };
    fs.writeFileSync(path.join(D, `YU-${k}-64.png`), small[k][64]);
    fs.writeFileSync(path.join(D, `YU-${k}-32.png`), small[k][32]);
  }

  // 总览：每行 = 深底大图 + 棋盘格 + 深 / 暖褐 / 浅灰底上的 64 与 32 + 系列参照（Mounts）
  const ref = path.join(D, '../../../../YiboMounts/Media/YiboMountsIcon-1024.png');
  const ref64 = await p2(fs.readFileSync(ref), 64), ref32 = await p2(fs.readFileSync(ref), 32);
  const big = 280, rowH = big + 50, bgs = ['#1a2226', '#5a4632', '#8a8f93'];
  const comp = []; let svg = '';
  for (let i = 0; i < KEYS.length; i++) {
    const k = KEYS[i], gy = 60 + i * rowH, gx = 20;
    svg += `<text x="${gx}" y="${gy - 14}" fill="#fff" font-size="22" font-family="Microsoft YaHei, sans-serif">${VARIANTS[k].label}</text>`;
    svg += `<rect x="${gx + big}" y="${gy}" width="${big}" height="${big}" fill="url(#ck)"/>`;
    const b = await sharp(masters[k]).resize(big, big).png().toBuffer();
    comp.push({ input: b, left: gx, top: gy }, { input: b, left: gx + big, top: gy });
    for (let j = 0; j < bgs.length; j++) {
      const bx = gx + big * 2 + 20 + j * 200;
      svg += `<rect x="${bx}" y="${gy + 40}" width="190" height="200" rx="6" fill="${bgs[j]}"/>`;
      comp.push({ input: small[k][64], left: bx + 14, top: gy + 60 }, { input: small[k][32], left: bx + 30, top: gy + 170 });
      comp.push({ input: ref64, left: bx + 110, top: gy + 60 }, { input: ref32, left: bx + 126, top: gy + 170 });
    }
  }
  const W = 20 + big * 2 + 20 + 3 * 200 + 20, H = 60 + KEYS.length * rowH;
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
