// YiboTransmog 第 2 轮：主体抠底后合成进系列六边形环（YiboRoster round2/ring-only.png）
// 与第 1 轮不同：主体不再按固定框（1.55·AP × 1.5·AP）缩放，而是二分查找“最大且所有不透明像素都落在环内缘六边形内”的比例，
// 即主体尽量放大贴近环内缘（用户要求 B 整体放大；其余方向同样处理以便公平对比）。GAP 为与环内缘的留白。
// 用户要求本轮只看 64px：showcase.png 每方向 = 深底大图 + 棋盘格大图 + 深 / 暖褐 / 浅灰三种底上的 64px（P2 近似）。
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node compose.cjs
const fs = require('fs');
const path = require('path');
const { key, fit, sharp } = require('../../YiboLegacy-Logo/round3/lib.cjs');
const D = __dirname;
const RING = path.join(D, '../../YiboRoster-Logo/round2/ring-only.png');
const AP = 313; // 环内缘内切半径（1024 下，尖顶六边形）
const GAP = Number(process.env.GAP || 22);
const SRC = { B: path.join(D, '../round1/subj-B.png') }; // B 复用第 1 轮主体，只放大
const LABEL = { B: 'B 幻化魔镜（放大）', C1: 'C1 板甲：破旧 | 史诗', C2: 'C2 布甲：破旧 | 史诗', G: 'G 魔镜 + 半破半史诗板甲', H: 'H 45° 镜外破板 / 镜内史诗板' };
const src = (k) => SRC[k] || path.join(D, `subj-${k}.png`);
const KEYS = (process.env.KEYS || Object.keys(LABEL).join(',')).split(',').filter((k) => fs.existsSync(src(k)));

// 尖顶六边形（左右为竖直平边）内部判定，坐标以 1024 画布中心为原点
const inHex = (x, y, r) => Math.abs(x) <= r && Math.abs(x) * 0.5 + Math.abs(y) * 0.8660254 <= r;

async function prepare(k) {
  const clean = await sharp(src(k)).png().toBuffer(); // 去掉 C2PA 等附加块
  const tmp = path.join(D, `.clean-${k}.png`); fs.writeFileSync(tmp, clean);
  const { data: kd, info: ki } = await (await key(tmp)).raw().toBuffer({ resolveWithObject: true });
  fs.unlinkSync(tmp);
  for (let i = 3; i < kd.length; i += 4) if (kd[i] < 48) kd[i] = 0;
  const keyed = await sharp(kd, { raw: { width: ki.width, height: ki.height, channels: 4 } }).png().toBuffer();
  fs.writeFileSync(path.join(D, `subj-${k}-keyed.png`), keyed);
  return sharp(keyed).trim({ threshold: 1 }).toBuffer({ resolveWithObject: true });
}

// 出框（OVER）：B、G 是竖长镜子，严格留在环内缘时高度早已顶满（首版 B 主体只有第 1 轮框的 0.76×0.98，没有变大）。
// 这两个方向允许主体压到环上（环带外沿附近），并画在环的上层，即“破框”放大。环带约 AP..AP+60（1024 下）。
const OVER = { B: 52, G: 52 };
function maxScale(trim, k) {
  const { data, info } = trim; const { width: w, height: h } = info;
  const pts = [];
  for (let y = 0; y < h; y += 2) for (let x = 0; x < w; x += 2) if (data[(y * w + x) * 4 + 3] > 40) pts.push([x - w / 2, y - h / 2]);
  const r = OVER[k] ? AP + OVER[k] : AP - GAP;
  const ok = (s) => pts.every(([x, y]) => inHex(x * s, y * s, r));
  let lo = 0.05, hi = 4;
  for (let i = 0; i < 30; i++) { const mid = (lo + hi) / 2; if (ok(mid)) lo = mid; else hi = mid; }
  return lo;
}

async function p2(buf, n) {
  const mid = await sharp(buf).resize(n * 4, n * 4, { kernel: 'lanczos3' }).linear(1.12, -10).png().toBuffer();
  return sharp(mid).resize(n, n, { kernel: 'lanczos3' }).modulate({ saturation: 1.25 }).sharpen({ sigma: n <= 32 ? 0.9 : 0.5, m1: 1.2, m2: 2.5 }).png().toBuffer();
}

(async () => {
  const ring = fs.readFileSync(RING);
  const masters = {}; const info = {};
  for (const k of KEYS) {
    const trim = await prepare(k);
    const s = maxScale(trim, k);
    const tw = Math.round(trim.info.width * s), th = Math.round(trim.info.height * s);
    const sub = await sharp(trim.data).resize(tw, th, { kernel: 'lanczos3' }).png().toBuffer();
    const subLayer = { input: sub, left: Math.round((1024 - tw) / 2), top: Math.round((1024 - th) / 2) };
    const layers = OVER[k] ? [{ input: ring }, subLayer] : [subLayer, { input: ring }];
    const comp = await sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
      .composite(layers).png().toBuffer();
    const m = await fit(sharp(comp), 1024);
    fs.writeFileSync(path.join(D, `YT-${k}-1024.png`), m);
    masters[k] = m;
    info[k] = { subjectPx: [tw, th], vsRound1Box: [+(tw / (AP * 1.55)).toFixed(2), +(th / (AP * 1.5)).toFixed(2)] };
  }

  // 总览：两列，每格 = 深底大图 + 棋盘格大图 + 三种底的 64px
  const big = 300, per = 2, colW = big * 2 + 3 * 110 + 60, rowH = big + 56;
  const bgs = ['#1a2226', '#5a4632', '#8a8f93'];
  const comp = []; let svg = '';
  for (let i = 0; i < KEYS.length; i++) {
    const k = KEYS[i];
    const gx = 20 + (i % per) * colW, gy = 62 + Math.floor(i / per) * rowH;
    svg += `<text x="${gx}" y="${gy - 14}" fill="#fff" font-size="22" font-family="Microsoft YaHei, sans-serif">${LABEL[k]}</text>`;
    svg += `<rect x="${gx + big}" y="${gy}" width="${big}" height="${big}" fill="url(#ck)"/>`;
    const b = await sharp(masters[k]).resize(big, big).png().toBuffer();
    comp.push({ input: b, left: gx, top: gy }, { input: b, left: gx + big, top: gy });
    const s64 = await p2(masters[k], 64);
    fs.writeFileSync(path.join(D, `YT-${k}-64.png`), s64); // 实尺寸预览文件（P2 近似，非正式导出）
    for (let j = 0; j < bgs.length; j++) {
      const bx = gx + big * 2 + 20 + j * 110;
      svg += `<rect x="${bx}" y="${gy + big / 2 - 50}" width="100" height="100" rx="6" fill="${bgs[j]}"/>`;
      comp.push({ input: s64, left: bx + 18, top: Math.round(gy + big / 2 - 32) });
    }
  }
  const W = per * colW + 20, H = 62 + Math.ceil(KEYS.length / per) * rowH;
  const ck = '<pattern id="ck" width="20" height="20" patternUnits="userSpaceOnUse"><rect width="20" height="20" fill="#bfc3c6"/><rect width="10" height="10" fill="#8e9396"/><rect x="10" y="10" width="10" height="10" fill="#8e9396"/></pattern>';
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><defs>${ck}</defs><rect width="100%" height="100%" fill="#161c1f"/>${svg}</svg>`)).composite(comp).png().toFile(path.join(D, 'showcase.png'));

  for (const k of KEYS) {
    const { data } = await sharp(masters[k]).raw().toBuffer({ resolveWithObject: true });
    let e = 0;
    for (let i = 0; i < 1024; i++) for (const [x, y] of [[i, 0], [i, 1023], [0, i], [1023, i]]) e = Math.max(e, data[(y * 1024 + x) * 4 + 3]);
    info[k].edgeAlphaMax = e;
  }
  console.log(JSON.stringify(info));
})();
