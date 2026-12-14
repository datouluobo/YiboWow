// 第 4 轮 B 方案：小图专用重绘母版（gen-simple.ps1 以第 3 轮 S 主体为参考，让模型重画成大块面、粗轮廓、无纹理的简化版）
// subj-P*.png 已是透明底（模型直接输出 alpha），若四角不透明则按品红抠底。
// 主体最大化放进环内缘（与第 3 轮相同：内缘 301px/1024，留 MARGIN），合成系列环，导出 24/32/64 预览。
// 对比板 compare-p.png：S0（第 3 轮原样）、S2（算法简化，最好的一版）、P1、P2；每行 = 64/32 放大 + 三种底的 24/32/64 实尺寸
// 运行：$env:NODE_PATH='D:\Program\Alma\alma-server\lib\node_modules'; node compose-p.cjs
const fs = require('fs');
const path = require('path');
const { key, fit, sharp } = require('../../YiboLegacy-Logo/round3/lib.cjs');
const D = __dirname;
const RING = path.join(D, '../../YiboRoster-Logo/round2/ring-only.png');
const INNER = 301, MARGIN = Number(process.env.MARGIN || 10);
const LABEL = { S0: 'S0 第 3 轮原样（对照）', S2: 'S2 算法简化（抹纹理 + 亮中缝 + 左半提亮）', P1: 'P1 重绘简化版：单条大裂纹 + 细亮紫中缝', P2: 'P2 重绘简化版：肩部缺口 + 宝石' };
const GEN = ['P1', 'P2'].filter((k) => fs.existsSync(path.join(D, `subj-${k}.png`)));

const inHex = (x, y, r) => Math.abs(x) <= r && Math.abs(x) * 0.5 + Math.abs(y) * 0.8660254 <= r;

async function small(buf, n) {
  const mid = await sharp(buf).resize(n * 4, n * 4, { kernel: 'lanczos3' }).linear(1.12, -10).png().toBuffer();
  const img = sharp(mid).resize(n, n, { kernel: 'lanczos3' }).modulate({ saturation: 1.25 }).sharpen({ sigma: n <= 32 ? 0.9 : 0.5, m1: 1.2, m2: 2.5 });
  const { data } = await img.ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  for (let i = 3; i < data.length; i += 4) data[i] = data[i] < 24 ? 0 : data[i] > 220 ? 255 : data[i];
  for (let k = 0; k < n; k++) for (const [x, y] of [[k, 0], [k, n - 1], [0, k], [n - 1, k]]) data[(y * n + x) * 4 + 3] = 0;
  return sharp(data, { raw: { width: n, height: n, channels: 4 } }).png().toBuffer();
}

(async () => {
  const ring = fs.readFileSync(RING);
  const out = {}, info = {};
  for (const k of GEN) {
    const f = path.join(D, `subj-${k}.png`);
    const { data: raw0, info: i0 } = await sharp(f).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
    const cornerOpaque = raw0[3] > 0 || raw0[(i0.width - 1) * 4 + 3] > 0;
    let keyed;
    if (cornerOpaque) {
      const clean = path.join(D, `.clean-${k}.png`);
      fs.writeFileSync(clean, await sharp(f).png().toBuffer());
      keyed = await (await key(clean)).png().toBuffer();
      fs.unlinkSync(clean);
    } else keyed = await sharp(f).png().toBuffer();
    // 去掉模型留下的极淡噪点，避免 trim 失效
    const { data: kd, info: ki } = await sharp(keyed).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
    for (let i = 3; i < kd.length; i += 4) if (kd[i] < 48) kd[i] = 0;
    const trimmed = await sharp(kd, { raw: { width: ki.width, height: ki.height, channels: 4 } }).png().toBuffer()
      .then((b) => sharp(b).trim({ threshold: 1 }).raw().toBuffer({ resolveWithObject: true }));
    const { width: w, height: h } = trimmed.info;
    const pts = [];
    for (let y = 0; y < h; y += 2) for (let x = 0; x < w; x += 2) if (trimmed.data[(y * w + x) * 4 + 3] > 40) pts.push([x - w / 2, y - h / 2]);
    let lo = 0.05, hi = 4;
    for (let i = 0; i < 30; i++) { const m = (lo + hi) / 2; if (pts.every(([x, y]) => inHex(x * m, y * m, INNER - MARGIN))) lo = m; else hi = m; }
    const tw = Math.round(w * lo), th = Math.round(h * lo);
    const sub = await sharp(trimmed.data, { raw: { width: w, height: h, channels: 4 } }).resize(tw, th, { kernel: 'lanczos3' }).png().toBuffer();
    const comp = await sharp({ create: { width: 1024, height: 1024, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
      .composite([{ input: sub, left: Math.round((1024 - tw) / 2), top: Math.round((1024 - th) / 2) }, { input: ring }]).png().toBuffer();
    const m = await fit(sharp(comp), 1024);
    fs.writeFileSync(path.join(D, `YT-S-${k}-1024.png`), m);
    out[k] = {};
    for (const n of [24, 32, 64]) { out[k][n] = await small(m, n); fs.writeFileSync(path.join(D, `YT-S-${k}-${n}.png`), out[k][n]); }
    const { data: md } = await sharp(m).raw().toBuffer({ resolveWithObject: true });
    let e = 0;
    for (let i = 0; i < 1024; i++) for (const [x, y] of [[i, 0], [i, 1023], [0, i], [1023, i]]) e = Math.max(e, md[(y * 1024 + x) * 4 + 3]);
    info[k] = { keyed: cornerOpaque, subjectPx: [tw, th], edgeAlphaMax: e };
  }
  // 对照：直接读 small.cjs 已导出的 S0、S2
  for (const k of ['S0', 'S2']) { out[k] = {}; for (const n of [24, 32, 64]) out[k][n] = fs.readFileSync(path.join(D, `YT-S-${k}-${n}.png`)); }

  const KEYS = ['S0', 'S2', ...GEN];
  const rowH = 300, bgs = ['#1a2226', '#5a4632', '#8a8f93'];
  const comp = []; let svg = '';
  for (let r = 0; r < KEYS.length; r++) {
    const k = KEYS[r], y = 50 + r * rowH;
    svg += `<text x="20" y="${y - 14}" fill="#fff" font-size="20" font-family="Microsoft YaHei, sans-serif">${LABEL[k]}</text>`;
    comp.push({ input: await sharp(out[k][64]).resize(256, 256, { kernel: 'nearest' }).png().toBuffer(), left: 20, top: y });
    comp.push({ input: await sharp(out[k][32]).resize(256, 256, { kernel: 'nearest' }).png().toBuffer(), left: 296, top: y });
    for (let j = 0; j < bgs.length; j++) {
      const bx = 580 + j * 170;
      svg += `<rect x="${bx}" y="${y}" width="160" height="256" rx="6" fill="${bgs[j]}"/>`;
      comp.push({ input: out[k][64], left: bx + 48, top: y + 20 }, { input: out[k][32], left: bx + 64, top: y + 110 }, { input: out[k][24], left: bx + 68, top: y + 180 });
    }
  }
  const W = 580 + 3 * 170 + 10, H = 50 + KEYS.length * rowH;
  await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><rect width="100%" height="100%" fill="#161c1f"/>${svg}</svg>`)).composite(comp).png().toFile(path.join(D, 'compare-p.png'));
  console.log(JSON.stringify(info));
})();
